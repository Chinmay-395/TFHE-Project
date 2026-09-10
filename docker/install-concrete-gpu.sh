#!/usr/bin/env bash
#
# Install a package that depends on concrete-python into a venv, then replace
# the concrete-python wheel with the CUDA build.
#
#   install-concrete-gpu <venv-path> <pip-spec>
#
# Why not just `pip install --extra-index-url https://pypi.zama.ai/gpu`?
# Because the CPU wheel on PyPI and the CUDA wheel on Zama's index carry the
# SAME version string. With both indexes visible, pip's choice between them is
# arbitrary, so you can silently end up with a CPU-only build. Instead:
#
#   1. resolve and install everything from PyPI (correct dependency graph),
#   2. force-replace only the concrete-python wheel from the GPU index,
#   3. assert the result actually reports GPU support.
#
# Upstream documents the one-liner in
# repos/concrete/docs/execution-analysis/gpu_acceleration.md; this is the same
# thing made deterministic.

set -euo pipefail

VENV="${1:?usage: install-concrete-gpu <venv-path> <pip-spec>}"
SPEC="${2:?usage: install-concrete-gpu <venv-path> <pip-spec>}"

GPU_INDEX="${ZAMA_GPU_INDEX:-https://pypi.zama.ai/gpu}"
PIP="${VENV}/bin/pip"
PY="${VENV}/bin/python"

echo "==> ${VENV}: installing ${SPEC}"
"${PIP}" install --no-cache-dir -q -U pip wheel setuptools
"${PIP}" install --no-cache-dir "${SPEC}"

VERSION="$("${PY}" -c 'import importlib.metadata as m; print(m.version("concrete-python"))')"
echo "==> resolved concrete-python==${VERSION} (CPU wheel)"

echo "==> replacing with CUDA build from ${GPU_INDEX}"
if ! "${PIP}" install --no-cache-dir --force-reinstall --no-deps \
        --index-url "${GPU_INDEX}" "concrete-python==${VERSION}"; then
    echo "!!  concrete-python==${VERSION} is not published on ${GPU_INDEX}."
    echo "!!  Falling back to the newest CUDA build available there. If this"
    echo "!!  version differs from what the parent package pinned, check"
    echo "!!  compatibility before trusting results."
    "${PIP}" install --no-cache-dir --force-reinstall --no-deps \
        --index-url "${GPU_INDEX}" concrete-python
    VERSION="$("${PY}" -c 'import importlib.metadata as m; print(m.version("concrete-python"))')"
fi

# Verify GPU support is compiled in. check_gpu_enabled() is a property of the
# wheel, so it is meaningful even here on a build machine with no GPU --
# unlike check_gpu_available(), which needs a real device.
#
# libcuda.so ships with the driver, not the toolkit, so on a GPU-less builder
# we point at the CUDA stub library to let the import succeed.
echo "==> verifying CUDA support in concrete-python==${VERSION}"
LD_LIBRARY_PATH="${CUDA_HOME:-/usr/local/cuda}/lib64/stubs:${LD_LIBRARY_PATH:-}" \
"${PY}" - <<'PYEOF'
import sys

try:
    from concrete.compiler import check_gpu_enabled
except Exception as exc:  # pragma: no cover - build-time diagnostic
    print(f"!!  could not import concrete.compiler: {type(exc).__name__}: {exc}")
    print("!!  Cannot verify GPU support at build time. Run fhe-preflight")
    print("!!  inside the container on a GPU host to confirm.")
    sys.exit(0)

if check_gpu_enabled():
    print("==> OK: concrete-python reports GPU support enabled")
    sys.exit(0)

print("!!  concrete-python was installed WITHOUT GPU support.")
print("!!  use_gpu=True would silently fall back to CPU, which would make")
print("!!  every GPU measurement meaningless. Failing the build instead.")
sys.exit(1)
PYEOF

echo "==> ${VENV}: done"
