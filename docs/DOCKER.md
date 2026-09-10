# Running this project in Docker on an NVIDIA GPU

> Build rationale, verification status and open items:
> [DOCKERIZATION-LOG.md](DOCKERIZATION-LOG.md).

The host supplies an NVIDIA driver. Everything else — CUDA toolkit,
Concrete-Python with GPU support, Concrete-ML, Rust, tfhe-rs, debuggers,
profilers — comes from the image. That is the whole portability contract: any
machine with a working `nvidia-smi` can run this, and no machine needs the
`setup_all.sh` host install.

---

## Quick start

On a fresh GPU node (CloudLab or otherwise):

```bash
git clone <this repo> && cd hongyuan-liu-fhe

sudo ./docker/host-setup.sh   # Docker + NVIDIA Container Toolkit, verifies GPU
make build                    # ~10 min
make preflight                # confirms the container sees the GPU
make bench-gpu                # A–E sweep with GPU offload
```

On a laptop with no NVIDIA GPU, the same commands work and run CPU-only —
`make` detects the absence of a GPU and drops `--gpus all`.

```bash
make help                     # every target, plus whether a GPU was detected
```

---

## The one thing that is not portable: CUDA vs. driver

A container can run a CUDA runtime **older** than the host driver supports,
never newer. This is the single most common failure on an unfamiliar node.

```
$ nvidia-smi
| NVIDIA-SMI 535.129.03   Driver Version: 535.129.03   CUDA Version: 12.2  |
                                                       ^^^^^^^^^^^^^^^^^^
                                                       the ceiling
```

The image defaults to CUDA 12.4, which needs driver **≥ 550**. If the node's
ceiling is lower, rebuild against a lower base:

```bash
make build CUDA_TAG=12.2.2     # driver 535+
make build CUDA_TAG=11.8.0     # driver 520+, matches the Concrete wheel exactly
```

`make preflight` checks this for you and prints the command to run if the
versions do not line up. Note that CUDA 11.8 cannot target sm_90 (H100).

---

## Build targets

| Target | `make` | Time | Contents |
|---|---|---|---|
| `runtime` | `build` | ~10 min | Concrete-Python (CUDA wheel), Concrete-ML, CUDA toolkit, Rust, gdb/cuda-gdb/Nsight |
| `tfhe-gpu` | `build-tfhe-gpu` | tens of min – hours | above, plus tfhe-rs compiled against the CUDA backend |
| `compiler-src` | `build-compiler` | hours, tens of GB | above, plus the Concrete MLIR compiler built from source with CUDA |

`runtime` is enough for everything the current benchmarks measure — the
Concrete GPU wheel is the same binary Zama ships, so `use_gpu=True` gives real
GPU numbers with no compilation on your part.

Build `tfhe-gpu` when you want to read, modify, or profile the CUDA kernels
directly. Build `compiler-src` only when you need to change compiler passes
(the DialEgg / e-graph direction in `notes/`). Both are slow enough that you
want them running on the GPU node's many cores, not a 4-core laptop.

---

## Compute capability: why the CUDA build is patched

`tfhe-cuda-backend`'s CMake picks GPU architectures like this
(`cuda/CMakeLists.txt:67`):

```cmake
if(${MULTI_ARCH})
  set(CMAKE_CUDA_ARCHITECTURES 75 80 86 89)
elseif(${CUDA_SUCCESS})
  set(CMAKE_CUDA_ARCHITECTURES native)   # the BUILD machine's GPU
else()
  set(CMAKE_CUDA_ARCHITECTURES 70)       # GPU-less builder
endif()
```

None of those yields a binary that runs well everywhere. The default bakes in
whatever card built the image. The multi-arch feature omits **sm_70 (V100)**
and **sm_90 (H100)** — and V100 nodes are common on CloudLab. CMake's
`CUDAARCHS` environment variable does not help, because the explicit `set()`
overrides it.

`docker/patch-tfhe-cuda-archs.sh` fetches the exact `tfhe-cuda-backend` the
build resolves to, rewrites that one line, and redirects the build at it with
`[patch.crates-io]`. The default list:

```
70-real 75-real 80-real 86-real 89-real 90-real 90-virtual
```

`-real` emits SASS for that architecture; `90-virtual` keeps PTX so the driver
can JIT for GPUs newer than this list. Coverage: V100, T4/RTX 20xx, A100,
A40/A10/RTX 30xx, L40S/RTX 40xx, H100, and anything later via JIT.

To trade coverage for build time on a node you know:

```bash
make build-tfhe-gpu CUDA_ARCHS="80-real"     # A100 only, much faster
```

`make preflight` reads the architectures actually baked into the binary with
`cuobjdump` and warns if the present GPU is only reachable through PTX JIT.

### What is deliberately *not* patched

`CUDA_ARCH` stays at upstream's `750`. It is a host-side `#define`, and
`cuda/src/device.cu:481` uses it to select a hardcoded max-shared-memory value:

```c
#if   CUDA_ARCH == 900   max_shared_memory = 226000;
#elif CUDA_ARCH == 890   max_shared_memory = 100000;
#elif CUDA_ARCH == 800   max_shared_memory = 163000;
#elif CUDA_ARCH == 700   max_shared_memory =  95000;
#else  cudaDeviceGetAttribute(...)     // query the real device
```

`750` is absent from that table, so it falls through to the runtime query —
exactly what a portable binary needs. Setting it to a "more accurate" value
like `800` would hardcode 163 KB of shared memory and fail on a V100, which
has 95 KB.

---

## Why the Concrete GPU wheel is installed the way it is

The CUDA build of `concrete-python` is not on PyPI; it lives on
`https://pypi.zama.ai/gpu`. Upstream documents:

```bash
pip install concrete-python --extra-index-url https://pypi.zama.ai/gpu
```

That is not deterministic. The CPU wheel on PyPI and the CUDA wheel on Zama's
index carry the **same version string**, so with both indexes visible pip's
choice between them is arbitrary — and a CPU wheel would make every `use_gpu=True`
measurement silently meaningless. `docker/install-concrete-gpu.sh` instead:

1. installs from PyPI, to resolve the dependency graph correctly,
2. force-replaces only the `concrete-python` wheel from the GPU index,
3. asserts `check_gpu_enabled()` and **fails the build** if it is false.

---

## Runtime knobs

`docker/entrypoint.sh` sets these from the detected hardware unless you
override them. Anything you pass with `-e` wins.

| Variable | Default in container | Meaning |
|---|---|---|
| `SDFG_NUM_GPUS` | number of visible GPUs | GPUs to offload to |
| `SDFG_NUM_THREADS` | `nproc - num_gpus` | CPU workers running alongside the GPU. Undersubscribed on purpose: GPU scheduler threads otherwise contend with workers |
| `OMP_NUM_THREADS` | `nproc` | threads for the parts not yet GPU-offloadable |
| `SDFG_MAX_BATCH_SIZE` | unset | cap batch size when GPU memory is tight |
| `SDFG_DEVICE_TO_CORE_RATIO` | unset | CPU/GPU load balance; raise it if the GPU is idle |
| `FHE_USE_GPU` | `0` | makes `runtime_sweep.py` pass `use_gpu=1` |

Example — pin to one GPU and four CPU workers:

```bash
docker run --rm -it --gpus '"device=0"' \
  -e SDFG_NUM_GPUS=1 -e SDFG_NUM_THREADS=4 -e OMP_NUM_THREADS=4 \
  -v "$PWD/examples:/workspace/examples" \
  fhe-research:latest bash
```

---

## Debugging

### Compile time

Concrete's own artifact dump works unchanged inside the container — this is
what `stage2_trace_square.py` and `benchmark_toy.py` already use:

```python
fhe.Configuration(compiler_verbose_mode=True, compiler_debug_mode=True)
artifacts = fhe.DebugArtifacts("artifacts_dir")   # initial graph, final graph, MLIR
```

Because `examples/` is bind-mounted, those dumps land in your working tree on
the host.

With the `compiler-src` image you also get the compiler binaries on `PATH`:

```bash
concretecompiler --action=dump-fhe        prog.mlir
concretecompiler --action=dump-tfhe       prog.mlir
concretecompiler --action=dump-parametrized-tfhe prog.mlir
concretecompiler --action=dump-llvm-ir    prog.mlir
mlir-opt --help
```

For the CUDA side, `patch-tfhe-cuda-archs` leaves the patched source at
`/opt/patched/tfhe-cuda-backend-*/`, so you can edit kernels and rebuild in
place from `/opt/tfhe-rs-gpu-demo`:

```bash
cargo build --release --features gpu -vv     # -vv shows the nvcc lines
```

### Run time

```bash
cuda-gdb --args tfhe-rs-gpu-demo             # device-side breakpoints
compute-sanitizer tfhe-rs-gpu-demo           # races, OOB, leaks
nsys profile -o /workspace/trace tfhe-rs-gpu-demo    # timeline
ncu --set full -o /workspace/kernels tfhe-rs-gpu-demo  # per-kernel counters
```

`--ipc=host` and `--ulimit memlock=-1` are already set by the Makefile and
compose file; Nsight needs them. If `ncu` reports insufficient permissions,
the host needs `NVreg_RestrictProfilingToAdminUsers=0` — a CloudLab node you
have root on can do this:

```bash
echo 'options nvidia NVreg_RestrictProfilingToAdminUsers=0' \
  | sudo tee /etc/modprobe.d/nvidia-profiling.conf
sudo update-initramfs -u && sudo reboot
```

Profiler output is gitignored (`*.nsys-rep`, `*.sqlite`, `*.prof`).

---

## Sharing your work

The image is the reproducible unit. Three ways to hand it over, in order of
preference:

```bash
# 1. registry
docker tag fhe-research:latest ghcr.io/<you>/fhe-research:latest
docker push ghcr.io/<you>/fhe-research:latest

# 2. tarball, for an air-gapped or slow node
make save                    # -> fhe-research-latest.tar.gz
make load                    # on the other machine

# 3. just the recipe -- the repo builds the same image anywhere
make build
```

Pin `CUDA_TAG`, `CONCRETE_VERSION`, `CONCRETE_ML_VERSION` and `RUST_VERSION`
when you publish results, so the numbers stay attributable to a specific
stack. They are all build args with defaults in the `Makefile`.

---

## Layout

```
docker/
├── Dockerfile                  multi-stage: base → python → runtime → tfhe-gpu → compiler-src
├── docker-compose.yml          dev / bench / preflight / tfhe-gpu services
├── entrypoint.sh               derives SDFG_*/OMP_* from the hardware
├── preflight.sh                driver, GPU, compute cap, Concrete GPU support, profilers
├── host-setup.sh               Docker + NVIDIA Container Toolkit on a fresh node
├── install-concrete-gpu.sh     deterministic CUDA-wheel install
├── patch-tfhe-cuda-archs.sh    widens the CUDA architecture list
└── with-concrete-ml            run a command in the Concrete-ML venv
Makefile                        the interface; `make help`
.dockerignore                   keeps the 257k-file tree out of the build context
```

Inside the container:

| Path | |
|---|---|
| `/workspace` | the project; bind-mounted from the host during development |
| `/opt/venvs/concrete` | Concrete-Python, **default** `python` on `PATH` |
| `/opt/venvs/concrete-ml` | Concrete-ML; use `with-concrete-ml <cmd>` |
| `/opt/repos` | upstream `concrete`, `concrete-ml`, `tfhe-rs` for reading (`/workspace/repos`) |
| `/opt/rust` | `CARGO_HOME` and `RUSTUP_HOME` |
| `/opt/patched` | the CUDA backend source with the widened architecture list |

Two venvs because Concrete-ML 1.9.0 pins concrete-python 2.10.0 while the
standalone environment uses 2.11.0 — the same split `setup_all.sh` makes on
the host.

---

## Troubleshooting

**`could not select device driver "" with capabilities: [[gpu]]`**
The NVIDIA Container Toolkit is missing or Docker was not restarted after
configuring it. Run `sudo ./docker/host-setup.sh`.

**`CUDA driver version is insufficient for CUDA runtime version`**
Image CUDA > host driver ceiling. Rebuild with a lower `CUDA_TAG`; see above.

**`use_gpu=True` runs but is no faster than CPU**
Check `make preflight` — if `check_gpu_enabled()` is false you have a CPU
wheel. If it is true, the circuit may just be too small: a single PBS does not
fill a GPU, and launch overhead dominates. That is the same effect
`benchmark_toy.py:283` notes, and the reason width scaling is experiment B.

**tfhe-rs GPU binary aborts with an invalid device function**
The GPU's architecture is not in the compiled list and there is no usable PTX.
`make preflight` reports this. Rebuild with your `sm_XX` added to `CUDA_ARCHS`.

**Build runs out of disk**
CloudLab root partitions are small. `host-setup.sh` warns and prints how to
move Docker's data root to the large partition.
