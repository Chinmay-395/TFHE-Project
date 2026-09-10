#!/usr/bin/env bash
#
# Report what this container can actually use, and flag mismatches before they
# turn into a silent CPU fallback or a confusing crash.
#
#   fhe-preflight          full report
#   fhe-preflight --brief  one-line summary (used by the entrypoint)
#
# Exit status: 0 if a usable GPU path exists, 1 if GPU work would fail.
# Always 0 in --brief mode; it is informational only.

set -uo pipefail

BRIEF=0
[ "${1:-}" = "--brief" ] && BRIEF=1

RED=$'\033[31m'; YEL=$'\033[33m'; GRN=$'\033[32m'; DIM=$'\033[2m'; OFF=$'\033[0m'
[ -t 1 ] || { RED=""; YEL=""; GRN=""; DIM=""; OFF=""; }

ok()   { printf '  %s+%s %s\n' "$GRN" "$OFF" "$*"; }
warn() { printf '  %s!%s %s\n' "$YEL" "$OFF" "$*"; }
bad()  { printf '  %s-%s %s\n' "$RED" "$OFF" "$*"; }
head_() { printf '\n%s\n' "$*"; }

STATUS=0

# --------------------------------------------------------------------------
# GPU visibility
# --------------------------------------------------------------------------
HAVE_GPU=0
DRIVER=""
DRIVER_CUDA=""
CAPS=""

if command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi -L >/dev/null 2>&1; then
    HAVE_GPU=1
    DRIVER="$(nvidia-smi --query-gpu=driver_version --format=csv,noheader 2>/dev/null | head -1)"
    DRIVER_CUDA="$(nvidia-smi 2>/dev/null | grep -oE 'CUDA Version: [0-9.]+' | grep -oE '[0-9.]+')"
    CAPS="$(nvidia-smi --query-gpu=compute_cap --format=csv,noheader 2>/dev/null | tr -d '.' | sort -u | tr '\n' ' ')"
fi

if [ "$BRIEF" = "1" ]; then
    if [ "$HAVE_GPU" = "1" ]; then
        NAMES="$(nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null | paste -sd', ' -)"
        printf '%sFHE container: GPU ready -- %s (driver %s, sm_%s)%s\n' \
            "$DIM" "$NAMES" "$DRIVER" "${CAPS% }" "$OFF"
    else
        printf '%sFHE container: no GPU visible; CPU-only. Run with --gpus all. See fhe-preflight.%s\n' \
            "$DIM" "$OFF"
    fi
    exit 0
fi

echo "==================================================================="
echo " FHE container preflight"
echo "==================================================================="

head_ "Container CUDA toolchain"
if command -v nvcc >/dev/null 2>&1; then
    ok "nvcc $(nvcc --version | grep -oE 'release [0-9.]+' | cut -d' ' -f2)"
else
    warn "no nvcc (runtime-only image; fine unless you rebuild CUDA code)"
fi
[ -d /usr/local/cuda ] && ok "CUDA toolkit at $(readlink -f /usr/local/cuda)"

head_ "Host GPU"
if [ "$HAVE_GPU" = "0" ]; then
    bad "No GPU visible inside the container."
    echo
    echo "    Either the host has no NVIDIA GPU, or the container was started"
    echo "    without GPU access. On the host:"
    echo
    echo "      nvidia-smi                       # does the host see a GPU?"
    echo "      docker run --rm --gpus all \\"
    echo "        nvidia/cuda:12.4.1-base-ubuntu22.04 nvidia-smi"
    echo
    echo "    If the host works but the container does not, install the"
    echo "    container toolkit: sudo docker/host-setup.sh"
    STATUS=1
else
    nvidia-smi --query-gpu=index,name,compute_cap,memory.total,driver_version \
        --format=csv,noheader 2>/dev/null | while IFS= read -r line; do
        ok "$line"
    done
    [ -n "$DRIVER_CUDA" ] && ok "driver supports CUDA up to ${DRIVER_CUDA}"

    # A container CUDA runtime newer than the driver supports fails at
    # cudaGetDeviceCount with "CUDA driver version is insufficient".
    if command -v nvcc >/dev/null 2>&1 && [ -n "$DRIVER_CUDA" ]; then
        TOOLKIT="$(nvcc --version | grep -oE 'release [0-9.]+' | cut -d' ' -f2)"
        if [ -n "$TOOLKIT" ] && \
           [ "$(printf '%s\n%s\n' "$DRIVER_CUDA" "$TOOLKIT" | sort -V | head -1)" != "$TOOLKIT" ]; then
            bad "Container CUDA ${TOOLKIT} > driver limit ${DRIVER_CUDA}."
            echo "      Rebuild with a lower base image:"
            echo "        make build CUDA_TAG=${DRIVER_CUDA%%.*}.0.0"
            STATUS=1
        fi
    fi
fi

# --------------------------------------------------------------------------
# Concrete-Python
# --------------------------------------------------------------------------
head_ "Concrete-Python"
python - <<'PYEOF'
import sys

GRN, RED, YEL, OFF = "\033[32m", "\033[31m", "\033[33m", "\033[0m"
if not sys.stdout.isatty():
    GRN = RED = YEL = OFF = ""

def ok(m):   print(f"  {GRN}+{OFF} {m}")
def bad(m):  print(f"  {RED}-{OFF} {m}")
def warn(m): print(f"  {YEL}!{OFF} {m}")

try:
    import importlib.metadata as md
    ok(f"concrete-python {md.version('concrete-python')}")
except Exception as exc:
    bad(f"concrete-python not importable: {exc}")
    raise SystemExit(0)

try:
    from concrete.compiler import check_gpu_available, check_gpu_enabled
except Exception as exc:
    bad(f"concrete.compiler import failed: {type(exc).__name__}: {exc}")
    raise SystemExit(0)

if check_gpu_enabled():
    ok("wheel built with GPU support")
else:
    bad("wheel has NO GPU support -- use_gpu=True would silently run on CPU")
    bad("rebuild the image; docker/install-concrete-gpu.sh handles this")

if check_gpu_available():
    ok("Concrete can see a usable GPU")
else:
    warn("Concrete cannot see a GPU right now (expected if CPU-only)")
PYEOF

# --------------------------------------------------------------------------
# tfhe-rs
# --------------------------------------------------------------------------
head_ "tfhe-rs"
if [ -x /usr/local/bin/tfhe-rs-gpu-demo ]; then
    BUILT="$(cat /opt/tfhe-gpu-archs.txt 2>/dev/null | tr -d '\n')"
    if [ -n "$BUILT" ]; then
        ok "GPU demo built for: ${BUILT}"
        # Warn if the present GPU is not among the compiled architectures and
        # there is no PTX to JIT from.
        if [ "$HAVE_GPU" = "1" ]; then
            for cap in $CAPS; do
                if echo "$BUILT" | grep -q "sm_${cap}"; then
                    ok "sm_${cap} has native SASS"
                else
                    warn "sm_${cap} has no SASS; relies on PTX JIT (slower first run)"
                fi
            done
        fi
    else
        ok "GPU demo present (architecture list unavailable)"
    fi
else
    warn "no tfhe-rs GPU binary; build with: make build-tfhe-gpu"
fi

# --------------------------------------------------------------------------
# Runtime knobs
# --------------------------------------------------------------------------
head_ "Execution environment"
ok "$(nproc) CPU threads visible"
for v in OMP_NUM_THREADS SDFG_NUM_GPUS SDFG_NUM_THREADS SDFG_MAX_BATCH_SIZE SDFG_DEVICE_TO_CORE_RATIO; do
    val="${!v:-}"
    [ -n "$val" ] && ok "${v}=${val}" || printf '  %s.%s %s unset (Concrete picks a default)\n' "$DIM" "$OFF" "$v"
done

head_ "Profilers"
for tool in cuda-gdb compute-sanitizer nsys ncu gdb; do
    command -v "$tool" >/dev/null 2>&1 && ok "$tool" || printf '  %s.%s %s not installed\n' "$DIM" "$OFF" "$tool"
done

echo
if [ "$STATUS" = "0" ] && [ "$HAVE_GPU" = "1" ]; then
    echo "${GRN}GPU path looks usable.${OFF}"
elif [ "$HAVE_GPU" = "0" ]; then
    echo "${YEL}CPU-only. Everything runs, GPU measurements do not.${OFF}"
fi
echo

exit "$STATUS"
