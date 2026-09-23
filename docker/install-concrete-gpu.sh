#!/usr/bin/env bash
#
# Install a package that depends on concrete-python into a venv, then replace
# the concrete-python wheel with the CUDA build.
#
#   install-concrete-gpu <venv-path> <pip-spec>
#
# Why not just `pip install --extra-index-url <gpu index>`?
# Because the CPU wheel on PyPI and the CUDA wheel carry the SAME version
# string. With both visible, pip's choice between them is arbitrary, so you can
# silently end up with a CPU-only build. Instead:
#
#   1. resolve and install everything from PyPI (correct dependency graph),
#   2. force-replace only the concrete-python wheel with the CUDA wheel,
#   3. assert the result actually reports GPU support.
#
# Where the CUDA wheel comes from
# -------------------------------
# NOT from https://pypi.zama.ai/gpu. That host's TLS certificate expired on
# 2026-04-29 and was still expired as of 2026-09-23, so pip cannot reach it
# without disabling certificate verification -- unacceptable for the library
# that performs the encryption.
#
# The same wheels are published as GitHub release assets under a `-gpu` tag,
# served over valid TLS with a SLSA provenance file alongside them. That is
# what this script uses. If Zama renews the index certificate, the index is
# still the more maintainable source; switching back means restoring a
# `pip install --index-url "${ZAMA_GPU_INDEX}"` in place of the curl below.
#
# Environment:
#   GPU_REQUIRED=1        fail the build if the CUDA wheel cannot be installed
#   GPU_REQUIRED=0        warn and keep the CPU wheel (used for the concrete-ml
#                         venv, whose pinned concrete-python has no -gpu release)
#   EXPECT_SHA256=<hex>   verify the downloaded wheel against this digest

set -euo pipefail

VENV="${1:?usage: install-concrete-gpu <venv-path> <pip-spec>}"
SPEC="${2:?usage: install-concrete-gpu <venv-path> <pip-spec>}"

RELEASE_BASE="${ZAMA_GPU_RELEASE_BASE:-https://github.com/zama-ai/concrete/releases/download}"
GPU_REQUIRED="${GPU_REQUIRED:-1}"
EXPECT_SHA256="${EXPECT_SHA256:-}"
PIP="${VENV}/bin/pip"
PY="${VENV}/bin/python"

echo "==> ${VENV}: installing ${SPEC}"
# concrete/__init__.py does `__import__("pkg_resources").declare_namespace(...)`,
# and setuptools >= 81 no longer ships pkg_resources. An unpinned `-U setuptools`
# therefore makes `from concrete import fhe` fail with ModuleNotFoundError --
# the whole package, not just the GPU check. Upstream's own deprecation warning
# says to pin. Revisit when Concrete drops the pkg_resources namespace shim.
"${PIP}" install --no-cache-dir -q -U pip wheel "setuptools<81"
"${PIP}" install --no-cache-dir "${SPEC}"

VERSION="$("${PY}" -c 'import importlib.metadata as m; print(m.version("concrete-python"))')"
echo "==> resolved concrete-python==${VERSION} (CPU wheel)"

# cp310 on Ubuntu 22.04. Derived, not hardcoded, so a base image bump does not
# silently fetch a wheel for the wrong interpreter.
CPTAG="$("${PY}" -c 'import sys; print(f"cp{sys.version_info.major}{sys.version_info.minor}")')"
WHEEL="concrete_python-${VERSION}-${CPTAG}-${CPTAG}-manylinux_2_28_x86_64.whl"
URL="${RELEASE_BASE}/v${VERSION}-gpu/${WHEEL}"

GPU_INSTALLED=0

echo "==> fetching CUDA wheel: ${URL}"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

if curl -fsSL --retry 3 --retry-delay 2 -o "${TMP}/${WHEEL}" "${URL}"; then
    GOT="$(sha256sum "${TMP}/${WHEEL}" | cut -d' ' -f1)"
    echo "==> sha256 ${GOT}"
    if [ -n "${EXPECT_SHA256}" ] && [ "${GOT}" != "${EXPECT_SHA256}" ]; then
        echo "!!  DIGEST MISMATCH for ${WHEEL}"
        echo "!!    expected ${EXPECT_SHA256}"
        echo "!!    got      ${GOT}"
        echo "!!  Refusing to install. Either the pin is stale or the asset changed."
        exit 1
    fi
    "${PIP}" install --no-cache-dir --force-reinstall --no-deps "${TMP}/${WHEEL}"
    GPU_INSTALLED=1
else
    echo "!!  No CUDA wheel published for concrete-python==${VERSION}."
    echo "!!  Tried: ${URL}"
    echo "!!  Zama publishes GPU builds only for selected versions (as of"
    echo "!!  2026-09-23: v2.11.0-gpu and v2.9.0-gpu)."
    if [ "${GPU_REQUIRED}" = "1" ]; then
        echo "!!  GPU_REQUIRED=1, so this is a build failure rather than a"
        echo "!!  silent CPU fallback: use_gpu=True would quietly run on CPU"
        echo "!!  and make every GPU measurement meaningless."
        exit 1
    fi
    echo "!!  GPU_REQUIRED=0 -- keeping the CPU wheel for this venv."
fi

# Verify GPU support is compiled in. check_gpu_enabled() is a property of the
# wheel, so it is meaningful even on a build machine with no GPU -- unlike
# check_gpu_available(), which needs a real device.
#
# libcuda.so ships with the driver, not the toolkit, so on a GPU-less builder
# we point at the CUDA stub library to let the import succeed.
if [ "${GPU_INSTALLED}" = "1" ]; then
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
fi

echo "==> ${VENV}: done (gpu_wheel=${GPU_INSTALLED})"
