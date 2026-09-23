# syntax=docker/dockerfile:1.7
#
# Zama FHE research environment, GPU-capable and portable across NVIDIA cards.
#
# Build targets (docker build --target <name>):
#
#   runtime      default. Concrete-Python (CUDA wheel), Concrete-ML, CUDA
#                toolchain, Rust, debuggers, profilers. ~10 min build.
#   tfhe-gpu     adds tfhe-rs compiled against the CUDA backend for every
#                common compute capability. Long build (tens of minutes to
#                hours); do this on the GPU node, not a laptop.
#   compiler-src adds the Concrete MLIR compiler built from source with
#                CUDA support. Very long build, tens of GB. Only needed to
#                modify compiler passes.
#
# See docs/DOCKER.md.

# ---------------------------------------------------------------------------
# CUDA version is a build arg on purpose. A container can run a CUDA runtime
# OLDER than the host driver supports, never newer, and CloudLab node drivers
# vary. docker/preflight.sh reports what a given host can take.
# ---------------------------------------------------------------------------
ARG CUDA_TAG=12.4.1
ARG UBUNTU_TAG=ubuntu22.04

# ===========================================================================
# base -- system toolchain shared by every later stage
# ===========================================================================
FROM nvidia/cuda:${CUDA_TAG}-devel-${UBUNTU_TAG} AS base

ARG RUST_VERSION=1.95.0
ARG WITH_PROFILERS=1

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    VENV_ROOT=/opt/venvs \
    RUSTUP_HOME=/opt/rust/rustup \
    CARGO_HOME=/opt/rust/cargo \
    CUDA_HOME=/usr/local/cuda \
    CUDA_PATH=/usr/local/cuda

ENV PATH=${CARGO_HOME}/bin:${CUDA_HOME}/bin:${PATH}

# libclang-dev is required by rust-bindgen, which tfhe-cuda-backend runs.
# libomp-dev satisfies the CMake `find_package(OpenMP REQUIRED)` in that
# backend. gdb/numactl/compute-sanitizer are for the debugging workflow.
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        ca-certificates \
        clang \
        curl \
        file \
        gdb \
        git \
        gnupg \
        htop \
        jq \
        less \
        libclang-dev \
        libomp-dev \
        libssl-dev \
        lld \
        ninja-build \
        numactl \
        pkg-config \
        python3 \
        python3-dev \
        python3-pip \
        python3-venv \
        time \
        tree \
        unzip \
        vim-tiny \
        zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

# tfhe-cuda-backend needs CMake >= 3.24; Ubuntu 22.04 ships 3.22.
RUN curl -fsSL https://apt.kitware.com/keys/kitware-archive-latest.asc \
        | gpg --dearmor -o /usr/share/keyrings/kitware-archive-keyring.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/kitware-archive-keyring.gpg] https://apt.kitware.com/ubuntu/ jammy main" \
        > /etc/apt/sources.list.d/kitware.list \
    && apt-get update && apt-get install -y --no-install-recommends cmake \
    && rm -rf /var/lib/apt/lists/* \
    && cmake --version

# Nsight Systems / Compute for kernel-level profiling of PBS work. Package
# names are CUDA-version suffixed and not present in every base image, so this
# is best-effort and never fails the build -- preflight.sh reports what landed.
RUN if [ "${WITH_PROFILERS}" = "1" ]; then \
        apt-get update; \
        CANDIDATES="nsight-systems-cli nsight-compute $(apt-cache --names-only search '^cuda-nsight-(systems|compute)-[0-9]' 2>/dev/null | cut -d' ' -f1 | sort -Vr | head -2)"; \
        for pkg in $CANDIDATES; do \
            apt-get install -y --no-install-recommends "$pkg" 2>/dev/null \
                && echo "installed profiler: $pkg" || true; \
        done; \
        rm -rf /var/lib/apt/lists/*; \
    fi

# Rust. Kept in /opt so a non-root user can still use it.
RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs \
        | sh -s -- -y --no-modify-path --profile minimal \
          --default-toolchain "${RUST_VERSION}" \
          --component rustfmt --component clippy \
    && chmod -R a+rX,a+w "${CARGO_HOME}" "${RUSTUP_HOME}" \
    && rustc --version && cargo --version

# ===========================================================================
# python -- the two Concrete virtualenvs, both on CUDA wheels
# ===========================================================================
FROM base AS python

ARG CONCRETE_VERSION=2.11.0
ARG CONCRETE_ML_VERSION=1.9.0

# CUDA wheels come from the GitHub release assets, not pypi.zama.ai -- that
# index's TLS certificate expired 2026-04-29. See install-concrete-gpu.sh.
ARG ZAMA_GPU_RELEASE_BASE=https://github.com/zama-ai/concrete/releases/download
# sha256 of concrete_python-2.11.0-cp310-cp310-manylinux_2_28_x86_64.whl from
# the v2.11.0-gpu release, verified 2026-09-23. Bump alongside CONCRETE_VERSION.
ARG CONCRETE_GPU_SHA256=2d7267355240effdec1ecc34fac1dd21da342806dadb9b7aa481e938b7db06b2

COPY docker/install-concrete-gpu.sh /usr/local/bin/install-concrete-gpu
RUN chmod +x /usr/local/bin/install-concrete-gpu

# Two separate venvs because concrete-ml pins an older concrete-python than
# the standalone one (1.9.0 -> 2.10.0, vs 2.11.0 here). Same split the host
# setup uses.
# The benchmarks run in this venv, so a missing CUDA wheel is a build failure:
# use_gpu=True would otherwise fall back to CPU without saying so.
RUN python3 -m venv "${VENV_ROOT}/concrete" \
    && ZAMA_GPU_RELEASE_BASE="${ZAMA_GPU_RELEASE_BASE}" \
       GPU_REQUIRED=1 EXPECT_SHA256="${CONCRETE_GPU_SHA256}" \
       install-concrete-gpu \
        "${VENV_ROOT}/concrete" "concrete-python==${CONCRETE_VERSION}" \
    && "${VENV_ROOT}/concrete/bin/pip" install --no-cache-dir numpy pandas matplotlib pytest

# concrete-ml 1.9.0 pins concrete-python==2.10.0, and Zama published no
# v2.10.0-gpu release -- only v2.9.0-gpu and v2.11.0-gpu exist. Forcing 2.11.0
# in here would break that pin, so this venv stays on the CPU wheel. It is used
# for Concrete-ML *simulation* (examples/concrete-ml/logreg_simulate.py), which
# does not execute FHE on a GPU anyway.
RUN python3 -m venv "${VENV_ROOT}/concrete-ml" \
    && ZAMA_GPU_RELEASE_BASE="${ZAMA_GPU_RELEASE_BASE}" \
       GPU_REQUIRED=0 \
       install-concrete-gpu \
        "${VENV_ROOT}/concrete-ml" "concrete-ml==${CONCRETE_ML_VERSION}"

# The concrete venv is the default interpreter; the benchmarks run in it.
ENV PATH=${VENV_ROOT}/concrete/bin:${PATH}

# ===========================================================================
# runtime -- default image
# ===========================================================================
FROM python AS runtime

ARG WITH_REPOS=1

COPY docker/entrypoint.sh docker/preflight.sh /usr/local/bin/
COPY docker/with-concrete-ml /usr/local/bin/
RUN chmod +x /usr/local/bin/entrypoint.sh \
             /usr/local/bin/preflight.sh \
             /usr/local/bin/with-concrete-ml \
    && ln -sf /usr/local/bin/preflight.sh /usr/local/bin/fhe-preflight

# Upstream sources for code reading. Shallow, no submodules -- the compiler
# submodules (llvm-project) are only pulled in the compiler-src stage.
RUN if [ "${WITH_REPOS}" = "1" ]; then \
        mkdir -p /opt/repos && cd /opt/repos && \
        git clone --depth 1 https://github.com/zama-ai/concrete.git      concrete    && \
        git clone --depth 1 https://github.com/zama-ai/concrete-ml.git   concrete-ml && \
        git clone --depth 1 https://github.com/zama-ai/tfhe-rs.git       tfhe-rs     ; \
    fi

WORKDIR /workspace

# Baked copy, so the image is self-contained for anyone you hand it to. A bind
# mount over /workspace shadows this for day-to-day development.
COPY examples/ ./examples/
COPY scripts/  ./scripts/
COPY notes/    ./notes/
COPY README.md env.sh ./
COPY requirements/ ./requirements/

# Concrete writes compilation artifacts relative to cwd; keep that writable
# for non-root users too.
RUN chmod -R a+rwX /workspace \
    && if [ -d /opt/repos ]; then ln -sfn /opt/repos /workspace/repos; fi

# Defaults tuned per-container at run time by entrypoint.sh; see docs/DOCKER.md
# for what each one does (they come from Concrete's GPU offload scheduler).
ENV FHE_IN_CONTAINER=1 \
    OMP_NUM_THREADS= \
    SDFG_NUM_GPUS= \
    SDFG_NUM_THREADS= \
    SDFG_MAX_BATCH_SIZE= \
    SDFG_DEVICE_TO_CORE_RATIO=

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["bash"]

# ===========================================================================
# tfhe-gpu -- tfhe-rs with the CUDA backend, built for every common GPU
# ===========================================================================
FROM runtime AS tfhe-gpu

# CMake architecture list. `-real` emits SASS, `-virtual` emits PTX that the
# driver JITs for anything newer. 90-virtual is the forward-compatibility
# escape hatch for GPUs that do not exist yet.
#   70 V100 | 75 T4/RTX20 | 80 A100 | 86 A40/A10/RTX30 | 89 L40S/RTX40 | 90 H100
# Upstream's own multi-arch feature only covers 75/80/86/89, which silently
# excludes the V100 and P100 nodes CloudLab has plenty of.
ARG CUDA_ARCHS="70-real;75-real;80-real;86-real;89-real;90-real;90-virtual"
# nvcc peaks around 2 GB per translation unit. Lower this if the builder OOMs.
ARG BUILD_JOBS=

COPY docker/patch-tfhe-cuda-archs.sh /usr/local/bin/patch-tfhe-cuda-archs
RUN chmod +x /usr/local/bin/patch-tfhe-cuda-archs

# Built out-of-tree so a later bind mount over /workspace cannot shadow the
# binary, and so the CUDA compile is not redone on every source edit.
RUN cp -r /workspace/examples/tfhe-rs-gpu-demo /opt/tfhe-rs-gpu-demo

WORKDIR /opt/tfhe-rs-gpu-demo

RUN --mount=type=cache,target=/opt/rust/cargo/registry,sharing=locked \
    CUDA_ARCHS="${CUDA_ARCHS}" patch-tfhe-cuda-archs .

# CMake parallelism follows the builder; cap it so a 4-core laptop does not
# thrash. nvcc peaks around 2 GB per translation unit.
RUN --mount=type=cache,target=/opt/rust/cargo/registry,sharing=locked \
    CMAKE_BUILD_PARALLEL_LEVEL="${BUILD_JOBS:-$(nproc)}" \
    cargo build --release --features gpu \
    && install -m 0755 target/release/tfhe-rs-gpu-demo /usr/local/bin/tfhe-rs-gpu-demo \
    && rm -rf target/release/build target/release/deps

# Record what actually got baked in, so preflight can verify against the GPU.
RUN cuobjdump --list-elf /usr/local/bin/tfhe-rs-gpu-demo 2>/dev/null \
        | grep -oE 'sm_[0-9]+' | sort -u | tr '\n' ' ' \
        > /opt/tfhe-gpu-archs.txt || true \
    && echo "tfhe-rs GPU archs: $(cat /opt/tfhe-gpu-archs.txt)"

WORKDIR /workspace

# ===========================================================================
# compiler-src -- Concrete MLIR compiler from source, CUDA enabled
# ===========================================================================
FROM tfhe-gpu AS compiler-src

# Only needed to modify compiler passes (e.g. the DialEgg / e-graph work).
# Pulls the llvm-project submodule and builds it: hours, tens of GB.
ARG CONCRETE_REF=main

RUN git clone --recurse-submodules --shallow-submodules --depth 1 \
        --branch "${CONCRETE_REF}" \
        https://github.com/zama-ai/concrete.git /opt/concrete-src

WORKDIR /opt/concrete-src/compilers/concrete-compiler/compiler

RUN make CUDA_SUPPORT=ON CUDA_PATH=/usr/local/cuda \
         BUILD_TYPE=Release \
         concretecompiler runtime python-bindings

ENV PATH=/opt/concrete-src/compilers/concrete-compiler/compiler/build/bin:${PATH}

WORKDIR /workspace
