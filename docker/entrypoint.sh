#!/usr/bin/env bash
#
# Container entrypoint. Sets the GPU offload knobs to sane defaults for the
# hardware actually present, prints a one-line status, then runs the command.
#
# Every variable set here is skipped if you already set it (docker run -e ...),
# so explicit values always win.

set -euo pipefail

if [ -z "${OMP_NUM_THREADS:-}" ] || [ -z "${SDFG_NUM_GPUS:-}" ] || [ -z "${SDFG_NUM_THREADS:-}" ]; then
    NPROC="$(nproc)"
    NGPU=0
    if command -v nvidia-smi >/dev/null 2>&1; then
        NGPU="$(nvidia-smi -L 2>/dev/null | grep -c '^GPU ' || echo 0)"
    fi

    # Concrete's guidance (docs/execution-analysis/gpu_acceleration.md):
    # undersubscribe CPU worker threads by the number of GPUs, because the GPU
    # scheduler threads otherwise contend with them.
    if [ -z "${SDFG_NUM_GPUS:-}" ] && [ "$NGPU" -gt 0 ]; then
        export SDFG_NUM_GPUS="$NGPU"
    fi
    if [ -z "${SDFG_NUM_THREADS:-}" ] && [ "$NGPU" -gt 0 ]; then
        WORKERS=$((NPROC - NGPU))
        [ "$WORKERS" -lt 1 ] && WORKERS=1
        export SDFG_NUM_THREADS="$WORKERS"
    fi
    if [ -z "${OMP_NUM_THREADS:-}" ]; then
        export OMP_NUM_THREADS="$NPROC"
    fi
fi

# Drop empty placeholders so Concrete sees "unset" rather than "".
for v in OMP_NUM_THREADS SDFG_NUM_GPUS SDFG_NUM_THREADS SDFG_MAX_BATCH_SIZE SDFG_DEVICE_TO_CORE_RATIO; do
    [ -z "${!v:-}" ] && unset "$v" || true
done

if [ "${FHE_SKIP_PREFLIGHT:-0}" != "1" ]; then
    /usr/local/bin/preflight.sh --brief || true
fi

exec "$@"
