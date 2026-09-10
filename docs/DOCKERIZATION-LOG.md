# Dockerization work log

**Date:** 2026-09-10
**Branch:** `claude_setup_branch`
**Goal:** make the whole project runnable on any NVIDIA GPU (CloudLab or
elsewhere) from a container, with full control over compile-time and run-time
debugging, and shareable with other people.

This is the work log and handoff note. The *user guide* is
[DOCKER.md](DOCKER.md); read that to actually run things. Read this to
understand why it is built the way it is, and what is still unfinished.

---

## 1. Session summary

Three phases:

1. **Surveyed the codebase** to understand what actually needed containerising.
2. **Researched the GPU requirements** in the vendored upstream sources, which
   turned up two non-obvious traps that shaped the whole design.
3. **Built the Docker setup** — 13 new files, 2 modified — and statically
   verified everything that could be verified without a GPU.

The image was **never built**, because Docker is not installed on this machine
and installing it needs a password I cannot supply. See §7 and §8.

---

## 2. Codebase survey

### Scale

257,000 files in the tree, but only **160 tracked in git**. Everything else is
vendored upstream (`repos/`), virtualenvs (`.venvs/`), or a project-local Rust
toolchain (`.toolchains/`). The working tree is 15 GB.

`repos/concrete` and `repos/tfhe-rs` are committed as bare gitlinks with **no
`.gitmodules`**, so a fresh clone gets empty directories; `setup_all.sh`
re-clones them. `repos/concrete-ml` is not tracked at all.

### What the project actually is

A research environment for the Zama FHE stack, aimed at understanding how the
Concrete compiler lowers Python to encrypted binaries and where the runtime
cost lands — ultimately for GPU acceleration of PBS.

The compilation pipeline is visible directly in the committed artifacts:

```
artifacts_toy_cpu/toy.1.initial.graph.txt   %2 = power(%0, %1)  EncryptedScalar<uint1>
artifacts_toy_cpu/toy.2.final.graph.txt     %2 = power(%0, %1)  EncryptedScalar<uint6>  in [0, 49]
artifacts_toy_cpu/mlir.txt                  "FHE.apply_lookup_table"(%arg0, dense<[0,1,4,9,16,25,36,49]>)
                                            "FHE.add_eint_int"(%0, %c1_i2)
```

Bounds measurement widens `uint1` to `uint6`, then `x**2` becomes a single
table lookup (a PBS) while `+1` stays a cheap linear op.

### Three generations of experiments

| | Where | What |
|---|---|---|
| 1 | `add_demo.py`, `logreg_simulate.py`, `tfhe-rs-demo` | toolchain smoke tests |
| 2 | `stage2_trace_square.py`, `benchmark_toy.py` | dump every compiler stage via `fhe.DebugArtifacts` |
| 3 | `benchmarks/` then `benchmark-06-30/` | blind 64-combo sweep, replaced by five named hypotheses A–E |

### Benchmark findings already in the repo

From `benchmark-06-30/results/summary.csv`, median run time:

| | | |
|---|---|---|
| **A** linear `x+1` vs nonlinear `x**2+1` | 6 ms vs 243 ms | ~40x. PBS dominates. Keygen 4 ms vs 920 ms — no PBS means no bootstrap key |
| **B** width 4 to 32 | 143 to 363 ms | 8x data, 2.5x time — parallelism is real |
| **C** OMP threads 1 to 8 | 1026 to 413 ms | 2.5x, flattening past 4 (4 physical cores) |
| **D** `loop_parallelize` off to on | 1062 to 351 ms | 3x — biggest CPU knob |
| **E** `dataflow_parallelize` off to on | 406 to 1500 ms | 3.7x **slower** |

E is the interesting one: dataflow parallelism (RT/SDFG dialects) targets GPU
and distributed execution, so on two tiny CPU branches the task-scheduling
overhead swamps the work. Consistent with the older sweep.

### Incidental observations (not acted on)

- `run_bash.sh` is a near-duplicate of `setup_all.sh` — dead weight.
- `benchmarks/results/.~lock.summary.csv#` — a LibreOffice lock file is committed.
- `notes/progress.md` is 6 lines; the real notes live in the `.txt` files.
- `requirements.concrete.lock` lists `torch==2.11.0`, which looks wrong for a
  venv that should not need torch at all. Not investigated.

---

## 3. Requirements research

Read out of the vendored sources, not from memory. These findings drove the
design.

### Concrete-Python GPU is easy

`repos/concrete/docs/execution-analysis/gpu_acceleration.md`: the CUDA build is
a **prebuilt wheel** from `https://pypi.zama.ai/gpu`, built against CUDA 11.8
and forward-compatible with higher versions. No compilation. Genuinely
portable across GPUs.

### tfhe-rs GPU is not

`repos/tfhe-rs/backends/tfhe-cuda-backend/cuda/CMakeLists.txt:67`:

```cmake
if(${MULTI_ARCH})
  set(CUDA_ARCH "750")
  set(CMAKE_CUDA_ARCHITECTURES 75 80 86 89)
elseif(${CUDA_SUCCESS})
  set(CMAKE_CUDA_ARCHITECTURES native)     # bakes in the BUILD host's GPU
else()
  set(CMAKE_CUDA_ARCHITECTURES 70)         # GPU-less builder: sm_70 only
endif()
```

None of the three branches produces a portable binary:

- default bakes in whatever card built the image;
- the `gpu-experimental-multi-arch` feature covers only 75/80/86/89, **missing
  sm_70 (V100)** and **sm_90 (H100)** — and V100 nodes are common on CloudLab;
- CMake's `CUDAARCHS` environment variable does not help, because the explicit
  `set()` overrides it.

Other constraints from the same backend's README: CMake >= 3.24 (Ubuntu 22.04
ships 3.22), libclang >= 9 for rust-bindgen, `find_package(OpenMP REQUIRED)`,
Ubuntu-only (build.rs warns on other distros).

### The CUDA_ARCH shared-memory trap

`cuda/src/device.cu:481` uses `CUDA_ARCH` — a **host-side** `#define`, not
`__CUDA_ARCH__` — to select a hardcoded shared-memory size:

```c
#if   CUDA_ARCH == 900   max_shared_memory = 226000;
#elif CUDA_ARCH == 890   max_shared_memory = 100000;
#elif CUDA_ARCH == 860   max_shared_memory = 100000;
#elif CUDA_ARCH == 800   max_shared_memory = 163000;
#elif CUDA_ARCH == 700   max_shared_memory =  95000;
#else  cudaDeviceGetAttribute(...)          // query the real device
```

`750` is deliberately **absent** from that table, so upstream's multi-arch
value falls through to the runtime query. That is exactly the behaviour a
portable binary needs. "Correcting" it to a more accurate-looking value such
as `800` would hardcode 163 KB of shared memory and fail on a V100, which has
95 KB. **Left at 750 on purpose.**

### Concrete compiler from source

Entry point is `repos/concrete/compilers/concrete-compiler/compiler/Makefile`,
with `CUDA_SUPPORT?=OFF` at line 19 and targets `concretecompiler`, `runtime`,
`python-bindings`. Needs the `llvm-project` submodule
(`third_party/llvm-project`, from `zama-ai/concrete-compiler-internal-llvm-project`).
Hours-long build, tens of GB.

### Versions in play

```
concrete-python   2.11.0   (.venvs/concrete)
concrete-ml       1.9.0    -> pins concrete-python 2.10.0  (hence two venvs)
tfhe (crates.io)  1.6.1
rustc/cargo       1.95.0   (tfhe-rs repo itself pins 1.91.1 via rust-toolchain.toml)
Python            3.10.12  (Ubuntu 22.04 system Python)
```

---

## 4. What was built

### File inventory

**New:**

```
.dockerignore                      keeps 15 GB of tree out of the build context
Makefile                           the interface; `make help`
docker/Dockerfile                  5 stages: base -> python -> runtime -> tfhe-gpu -> compiler-src
docker/docker-compose.yml          dev / bench / preflight / tfhe-gpu services
docker/entrypoint.sh               derives SDFG_*/OMP_* from detected hardware
docker/preflight.sh                driver, GPU, compute cap, Concrete GPU support, profilers
docker/host-setup.sh               Docker + NVIDIA Container Toolkit on a fresh node
docker/install-concrete-gpu.sh     deterministic CUDA-wheel install
docker/patch-tfhe-cuda-archs.sh    widens the CUDA architecture list
docker/with-concrete-ml            run a command in the Concrete-ML venv
docs/DOCKER.md                     the user guide
examples/tfhe-rs-gpu-demo/         GPU counterpart to tfhe-rs-demo (Cargo.toml, src/main.rs, Cargo.lock)
```

**Modified:**

```
README.md                                          added section 0 pointing at the container
examples/concrete-python/benchmark-06-30/runtime_sweep.py   USE_GPU now reads FHE_USE_GPU
```

### Build stages

| Target | `make` | Time | Contents |
|---|---|---|---|
| `runtime` | `build` | ~10 min | Concrete-Python (CUDA wheel), Concrete-ML, CUDA toolkit, Rust, gdb/cuda-gdb/Nsight |
| `tfhe-gpu` | `build-tfhe-gpu` | tens of min to hours | + tfhe-rs compiled against the CUDA backend, multi-arch |
| `compiler-src` | `build-compiler` | hours, tens of GB | + Concrete MLIR compiler from source, CUDA enabled |

Layered rather than feature-flagged, so the long builds are opt-in and the
first build is usable in ten minutes. `runtime` alone is enough for real GPU
numbers on the A–E sweep, because the Concrete GPU wheel is the same binary
Zama ships.

### Design decisions and why

**Multi-arch CUDA list.** `docker/patch-tfhe-cuda-archs.sh` resolves the exact
`tfhe-cuda-backend` version from `Cargo.lock`, downloads that crate from
`static.crates.io`, rewrites the one architecture line, and redirects the build
at it with `[patch.crates-io]`. Default list:

```
70-real 75-real 80-real 86-real 89-real 90-real 90-virtual
```

`-real` emits SASS; `90-virtual` keeps PTX so the driver can JIT for GPUs newer
than this list. Covers V100, T4/RTX 20xx, A100, A40/A10/RTX 30xx, L40S/RTX
40xx, H100, and later cards via JIT. Overridable:
`make build-tfhe-gpu CUDA_ARCHS="80-real"`.

The demo crate's `gpu` feature includes `tfhe/gpu-experimental-multi-arch`,
which is what forwards `MULTI_ARCH=ON` to CMake so the patched branch is the
one taken.

**Deterministic GPU wheel install.** Upstream documents
`pip install concrete-python --extra-index-url https://pypi.zama.ai/gpu`. That
is not deterministic: the CPU wheel on PyPI and the CUDA wheel on Zama's index
carry the **same version string**, so with both indexes visible pip's choice
between them is arbitrary. A CPU wheel would make every `use_gpu=True`
measurement silently meaningless. `install-concrete-gpu.sh` instead:

1. installs from PyPI, resolving the dependency graph correctly;
2. force-replaces only the `concrete-python` wheel from the GPU index
   (`--force-reinstall --no-deps --index-url ...`);
3. asserts `check_gpu_enabled()` and **fails the build** if it is false.

`check_gpu_enabled()` is a property of the wheel, so it is meaningful even on
a GPU-less builder — unlike `check_gpu_available()`, which needs a device.
`libcuda.so` ships with the driver rather than the toolkit, so the check runs
with `LD_LIBRARY_PATH` pointed at CUDA's stub library.

**CUDA version as a build arg.** A container can run a CUDA runtime older than
the host driver supports, never newer, and CloudLab node drivers vary. Default
`CUDA_TAG=12.4.1` (driver >= 550); `make build CUDA_TAG=11.8.0` for older
drivers. `preflight.sh` compares the two and prints the command to rebuild
with if they do not line up.

**Two venvs**, mirroring the host setup, because Concrete-ML 1.9.0 pins
concrete-python 2.10.0 while the standalone environment uses 2.11.0. The
standalone one is the default `python` on `PATH`; `with-concrete-ml <cmd>`
switches.

**Runtime knobs derived from hardware.** `entrypoint.sh` sets `SDFG_NUM_GPUS`
to the visible GPU count and `SDFG_NUM_THREADS` to `nproc - num_gpus`,
following Concrete's own guidance that GPU scheduler threads otherwise contend
with CPU workers. Anything passed with `-e` wins.

**Everything degrades to CPU.** The dev laptop has no NVIDIA GPU, so the image
had to stay usable without one: `make` omits `--gpus all` when `nvidia-smi`
fails, `host-setup.sh --no-gpu` installs Docker alone, and `preflight.sh`
reports CPU-only rather than erroring.

### Fixes applied during self-review

- `CMAKE_BUILD_PARALLEL_LEVEL` was documented as a cap but always resolved to
  `$(nproc)`; now a real `BUILD_JOBS` build arg.
- `/workspace/repos` would have been a dangling symlink when `WITH_REPOS=0`.
- The Nsight package search was an unbounded `apt-cache` regex match; bounded
  to the two newest.
- `docker run -it` in the Makefile would fail under a pipe or in CI; `-it` is
  now conditional on a TTY.
- `host-setup.sh` hard-failed without a GPU, so it could not be used to install
  Docker on the dev laptop; added `--no-gpu`.

---

## 5. Changes to existing project code

Kept to the minimum needed for the goal.

**`benchmark-06-30/runtime_sweep.py`** had `USE_GPU = 0` hardcoded, so a GPU
container could not have exercised the GPU at all — the dockerization would
not have achieved its purpose. Now:

```python
USE_GPU = int(os.environ.get("FHE_USE_GPU", "0"))
```

Default is unchanged (0). `runtime_worker.py` already accepted `--use-gpu`, and
`command_for()` / `row_from_record()` already referenced `USE_GPU`, so the
value propagates to both the worker and every result row with no other edit.
The console-log header now states which mode ran, so CPU and GPU sweeps stay
distinguishable after the fact.

**`examples/tfhe-rs-gpu-demo/`** is a new sibling rather than a modification of
`tfhe-rs-demo`, so the existing CPU demo is untouched. Same `5 + 3 = 8` check,
but the server key is moved onto the GPU via `decompress_to_gpu()` and the
homomorphic add is timed. Uses `#[cfg(feature = "gpu")]` so the same source
also builds and runs CPU-only.

**`README.md`** gained a section 0 pointing at the container, and the
"CPU-first / GPU intentionally not configured" paragraph was narrowed to say
that applies to the *host* install.

---

## 6. Verification performed

Everything that can be checked without Docker or a GPU:

| Check | Result |
|---|---|
| `bash -n` on all 6 shell scripts | pass |
| `python3 -m py_compile runtime_sweep.py` | pass |
| YAML parse of `docker-compose.yml` | pass |
| `make help`, `make -n shell` (incl. non-TTY path) | pass |
| tfhe-rs API verified against vendored source | 4/4 call sites confirmed |
| `cargo check --release` on the new GPU demo (CPU path) | **exit 0**, 2m43s |
| Build context size with `.dockerignore` | **748 KB** vs 15 GB |

The tfhe-rs API confirmations, with the source lines they were checked against:

```
ClientKey::generate(config)          tfhe/src/high_level_api/keys/client.rs:37
CompressedServerKey::new(&ck)        tfhe/src/high_level_api/keys/server.rs:398
.decompress()      -> ServerKey      tfhe/src/high_level_api/keys/server.rs:453
.decompress_to_gpu() -> CudaServerKey tfhe/src/high_level_api/keys/server.rs:461
set_server_key(T: Into<InternalServerKey>)  global_state.rs:66
  + impl From<CudaServerKey> for InternalServerKey  server.rs:688
```

---

## 7. What we were unable to do

**The image was never built.** Docker is not installed on this machine, and
installing it requires `sudo` with a password that cannot be supplied from
this session (`sudo -n true` fails). This is the single blocking item.

Consequences — everything below is **written but unexercised**:

| Unverified | Why it could not be checked here |
|---|---|
| The `runtime` image build end to end | no Docker |
| `install-concrete-gpu.sh` against the real Zama index | no Docker; also needs to confirm `concrete-python==2.11.0` is actually published there |
| `preflight.sh` against real hardware | no GPU on this machine |
| `patch-tfhe-cuda-archs.sh` — never executed once | needs a Docker build |
| The `tfhe-gpu` stage (nvcc multi-arch compile) | needs a GPU build and more than the 51 GB free here |
| The `compiler-src` stage | hours-long, tens of GB; least certain stage of the three |
| Any actual GPU benchmark number | no GPU |

Also not done, and deliberately out of scope:

- No CloudLab node was ever provisioned or identified; the cluster and GPU
  model are still unknown, so `CUDA_TAG` and `CUDA_ARCHS` defaults are
  educated guesses rather than measured fits.
- The incidental repo issues from section 2 (`run_bash.sh` duplicate, committed
  LibreOffice lock file, suspicious `torch==2.11.0` pin) were noted but not
  touched.
- Nothing was committed to git. All changes are in the working tree on
  `claude_setup_branch`.

---

## 8. Where we left off

Exact state: all files written and statically verified; waiting on Docker.

### Next steps, in order

**1. Install Docker on this laptop** (needs your password, so you run it):

```bash
sudo ./docker/host-setup.sh --no-gpu
```

This dogfoods the script: Docker CE + buildx + compose from Docker's official
repo, skipping the container toolkit since there is no NVIDIA GPU here. It will
also add you to the `docker` group, and will warn that free disk is under its
60 GB threshold — correct, and fine for the `runtime` build.

**2. Restart the session** so the new `docker` group is visible:

```bash
claude --continue
```

Group membership is inherited when a process starts, so an existing session's
shells cannot see a group added after they launched.

**3. Build and iterate:**

```bash
make build          # runtime stage, CPU-only host, ~10 min
make preflight      # should report CPU-only, Concrete GPU wheel enabled
make demo           # 2 + 6 = 8
make demo-ml        # Concrete-ML simulation
```

**4. Then, on a CloudLab GPU node:**

```bash
sudo ./docker/host-setup.sh
make preflight                 # read the driver ceiling and compute capability
make build CUDA_TAG=<matching> # if the driver is below 12.4
make bench-gpu                 # first real GPU numbers
make build-tfhe-gpu            # long; do it here, not on the laptop
```

Step 4 is where the design assumptions finally get tested: the CUDA/driver
guess, the architecture list, and the arch patch script.

### Machine state for reference

```
Pop!_OS 22.04 (jammy), x86_64, 8 logical cores, 23 GB RAM
51 GB free on /   -- enough for `runtime`, not for tfhe-gpu or compiler-src
No NVIDIA GPU (Intel UHD 620)
No Docker installed
No passwordless sudo
```

---

## 9. Known risks for the first real build

Ranked by likelihood, with the expected failure mode:

1. **`concrete-python==2.11.0` may not exist on the GPU index.** The install
   script falls back to the newest CUDA build there and prints a warning
   rather than failing. If the fallback version differs from what Concrete-ML
   pinned, check compatibility before trusting results.
2. **Nsight package names vary by CUDA tag.** Best-effort loop with `|| true`;
   will not stop the build. `preflight.sh` reports what actually landed.
3. **`check_gpu_enabled()` import may fail on a GPU-less builder.** Mitigated
   with the CUDA stub library; if it still fails the script warns and
   continues rather than failing the build. Re-check with `fhe-preflight` on
   the GPU node.
4. **`patch-tfhe-cuda-archs.sh` is brittle by nature** — it string-matches one
   line of upstream CMake. It fails loudly with the current architecture
   handling printed if upstream changes that line, rather than silently
   producing a single-arch binary.
5. **`compiler-src` is the least certain stage.** It follows upstream's
   `make CUDA_SUPPORT=ON` but that build has many moving parts and was never
   attempted.
6. **Compose `gpus:` needs Docker Compose v2.30+.** Older versions need the
   `deploy.resources.reservations.devices` form instead. The Makefile path
   avoids this entirely.
