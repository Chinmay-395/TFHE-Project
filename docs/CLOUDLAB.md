# Running on a CloudLab GPU node

**Decision on record (2026-09-19):** dockerize. The ephemerality of CloudLab
nodes and the driver/toolkit decoupling make it clearly worth it, and nothing
about a container blocks interactive shells or telemetry. Accept up front that
**tuning the machine and kernel-level tracing happen on the host**, and that
profilers need explicit capabilities the default run flags don't grant.

This document is the operational consequence of that decision: what to set up
on the node, what access to secure, and which `make` target to use for which
kind of run.

---

## 1. Why a container at all, when CloudLab gives you bare metal

CloudLab is not a VM cloud — you get an exclusive physical node with real root,
so the usual "containers give me isolation on a shared cluster" argument does
not apply here. Two other properties decide it instead:

- **Nodes are reimaged on every instantiation and experiments expire.** The
  `setup_all.sh` path — clone Concrete, clone tfhe-rs, build a project-local
  Rust toolchain, populate two virtualenvs — is a multi-hour tax every single
  time you get a node. A container turns that into a `docker pull`.
- **The node's stock image ships whatever NVIDIA driver it ships.** In a
  container only the driver comes from the host; the CUDA toolkit, Concrete's
  GPU wheels and tfhe-rs all come from the image, so `CUDA_TAG` is ours to
  choose rather than the node's to dictate.

What a container costs us is listed in §4, and every item there has a
workaround that lives on the host.

## 2. Access to secure before the first experiment

| Need | How to get it | Blocks what |
|---|---|---|
| CloudLab project membership + node reservation | via the professor's project | everything |
| `sudo` on the node | automatic on CloudLab | all host tuning below |
| NVIDIA driver loaded | in the node's disk image | GPU runs |
| Docker + NVIDIA Container Toolkit | `sudo ./docker/host-setup.sh` | the container |
| NVIDIA counter access | `sudo ./docker/cloudlab-prep.sh --apply`, **then reboot** | Nsight Compute |
| Registry credentials (optional) | GHCR token, to `docker pull` instead of rebuild | 10 min per node |

The reboot is the item worth planning around: `NVreg_RestrictProfilingToAdminUsers`
is a driver module parameter, so unless the driver can be unloaded live, the
node has to come back up before `ncu` will collect anything.

## 3. Node bring-up, in order

```bash
# 1. software
sudo ./docker/host-setup.sh            # docker + nvidia container toolkit
#    log out and back in so the 'docker' group is visible

# 2. disk -- CloudLab root partitions are small; image builds will fill them
sudo mkdir -p /mnt/docker
echo '{"data-root": "/mnt/docker"}' | sudo tee /etc/docker/daemon.json
sudo systemctl restart docker

# 3. host tuning + profiling access
sudo ./docker/cloudlab-prep.sh --apply
#    reboot if it tells you to, then:
make cloudlab-check                    # must exit 0 before any measurement

# 4. the image -- pull if it is published, otherwise build here
make build
make preflight                         # driver ceiling, compute capability

# 5. runs
make bench            # correctness / smoke, default containment
make bench-measure    # the one you quote numbers from
```

Before releasing the node: `make cloudlab-revert`.

## 4. What the container cannot do, and where each workaround lives

| Limitation | Why | Workaround |
|---|---|---|
| Nsight Compute fails, `ERR_NVGPUCTRPERM` | driver restricts counters to admin | host module param + `--cap-add=SYS_ADMIN` — both handled by `cloudlab-prep.sh` and `$(MEASURE)` |
| `perf_event_open` denied | Docker's default seccomp profile blocks it | host `perf_event_paranoid=-1` + `--cap-add=PERFMON --security-opt seccomp=unconfined`, **or** `make perf-host` |
| `perf` version must match the host kernel | container userspace, host kernel | profile from the host; container threads are ordinary host threads |
| `nvidia-smi` process table empty | PID namespace | `--pid=host` (in `$(MEASURE)`) |
| CFS quota throttling distorts latency | cgroup bandwidth control at 100 ms periods | pin with `--cpuset-cpus`, never `--cpus`; check `cpu.stat`'s `nr_throttled` stays 0 |
| `SCHED_FIFO` / `numactl --membind` denied | missing capability | `--cap-add=SYS_NICE --ulimit rtprio=99` |
| governor, turbo, C-states, THP, GPU clocks | read-only sysfs / NVML in a container | host only — `cloudlab-prep.sh --apply` |
| ftrace, eBPF scheduler tracing | `/sys/kernel/tracing` unmounted, BTF must match host | run `bpftrace`/`trace-cmd` on the host; same kernel, sees every container thread |
| kernel scheduler modification, custom kernel, driver work | the kernel is shared, by definition | not a container job at all — you have root on the node |

The last row is the real boundary. Everything above it is a flag; that one is
architectural. If the research moves below the syscall interface, the container
stays for the userspace stack and the kernel work happens on the node.

## 5. Two run profiles, kept separate on purpose

`$(RUN)` in the Makefile is the correctness profile: default containment,
nothing special. `$(MEASURE)` grants the capabilities in the table above and
pins CPUs. They are deliberately not merged — weakened containment should be
something you opt into, so you always know which environment produced a number.

Every measurement target gates on `cloudlab-check` first. A number collected on
an unprepared node is worse than no number, because it looks valid.

```bash
make shell-measure              # interactive, with profiling caps
make bench-measure              # A-E sweep, GPU offload, pinned
make profile-nsys               # CUDA + OpenMP timeline
make profile-ncu                # per-kernel counters (slow)
make perf-host SECS=60          # host-side system-wide perf record
make bench-measure CPUSET=0-7 OMP_NUM_THREADS=8 SDFG_NUM_THREADS=8
```

**Set the thread counts explicitly for anything you intend to publish.**
`docker/entrypoint.sh` infers them from `nproc`, which follows the cpuset mask
for itself, but paths inside Concrete that read `/proc/cpuinfo` or `/sys`
topology still see every host core. On a 64-core node pinned to 8 that is an
8x oversubscription, and it lands right on top of experiment C's thread-scaling
curve.

## 6. Recording the environment with the results

The A–E numbers already in the repo came from a CPU-only laptop. GPU numbers
from a CloudLab node are only comparable to each other if the node state is
captured alongside them. `make cloudlab-check` prints everything that matters
in one block — keep its output with each results directory:

```bash
make cloudlab-check | tee examples/concrete-python/benchmark-06-30/results/node-state.txt
```

## 7. Related

- [DOCKER.md](DOCKER.md) — the image itself, and the compute-capability problem
- [DOCKERIZATION-LOG.md](DOCKERIZATION-LOG.md) — build rationale; §8 has the
  still-unfinished build steps
