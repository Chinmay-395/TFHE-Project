#!/usr/bin/env bash
#
# Make a tfhe-rs GPU build portable across NVIDIA compute capabilities.
#
#   CUDA_ARCHS="70-real;80-real;90-virtual" patch-tfhe-cuda-archs <crate-dir>
#
# The problem (repos/tfhe-rs/backends/tfhe-cuda-backend/cuda/CMakeLists.txt:67):
#
#     if(${MULTI_ARCH})
#       set(CUDA_ARCH "750")
#       set(CMAKE_CUDA_ARCHITECTURES 75 80 86 89)
#     elseif(${CUDA_SUCCESS})
#       set(CMAKE_CUDA_ARCHITECTURES native)      <- bakes in the BUILD host's GPU
#     else()
#       set(CMAKE_CUDA_ARCHITECTURES 70)          <- GPU-less builder: sm_70 only
#     endif()
#
# None of the three branches gives a binary that runs well everywhere. The
# default bakes in whatever card the build machine had. The multi-arch feature
# omits sm_70 (V100) and sm_90 (H100). CMake's CUDAARCHS environment variable
# does not help, because the explicit set() above overrides it.
#
# So: fetch the exact tfhe-cuda-backend the crate resolves to, rewrite that one
# line, and redirect the build at it with [patch.crates-io].
#
# CUDA_ARCH is deliberately NOT touched. It is a host-side #define, and
# cuda/src/device.cu:481 uses it to pick a hardcoded max-shared-memory value:
#
#     #if   CUDA_ARCH == 900 -> 226000
#     #elif CUDA_ARCH == 890 -> 100000
#     ...
#     #elif CUDA_ARCH == 700 ->  95000
#     #else  cudaDeviceGetAttribute(...)          <- queries the real device
#
# 750 is not in that table, so upstream's multi-arch value falls through to the
# runtime query -- which is exactly the behaviour a portable binary needs.
# "Correcting" it to e.g. 800 would hardcode 163 KB of shared memory and fail
# on a V100, which only has 95 KB.

set -euo pipefail

CRATE_DIR="${1:?usage: patch-tfhe-cuda-archs <crate-dir>}"
CUDA_ARCHS="${CUDA_ARCHS:-70-real;75-real;80-real;86-real;89-real;90-real;90-virtual}"
PATCH_ROOT="${PATCH_ROOT:-/opt/patched}"

cd "${CRATE_DIR}"

echo "==> resolving tfhe-cuda-backend version (features: gpu)"
cargo fetch --features gpu >/dev/null

VERSION="$(awk '
    /^name = "tfhe-cuda-backend"$/ { found = 1; next }
    found && /^version = / { gsub(/[",]/, "", $3); print $3; exit }
' Cargo.lock)"

if [ -z "${VERSION}" ]; then
    echo "!!  tfhe-cuda-backend is not in Cargo.lock."
    echo "!!  The 'gpu' feature did not pull it in; nothing to patch."
    exit 1
fi
echo "==> tfhe-cuda-backend ${VERSION}"

DEST="${PATCH_ROOT}/tfhe-cuda-backend-${VERSION}"
mkdir -p "${PATCH_ROOT}"
rm -rf "${DEST}"

echo "==> fetching crate source"
curl -fsSL \
    "https://static.crates.io/crates/tfhe-cuda-backend/tfhe-cuda-backend-${VERSION}.crate" \
    | tar -xz -C "${PATCH_ROOT}"

[ -d "${DEST}" ] || { echo "!!  expected ${DEST} after extract"; exit 1; }

CMAKELISTS="${DEST}/cuda/CMakeLists.txt"
[ -f "${CMAKELISTS}" ] || { echo "!!  ${CMAKELISTS} not found"; exit 1; }

# CMake takes the list either space- or semicolon-separated inside set().
ARCH_LIST="${CUDA_ARCHS//;/ }"

echo "==> setting CMAKE_CUDA_ARCHITECTURES to: ${ARCH_LIST}"
sed -i \
    "s/^\( *\)set(CMAKE_CUDA_ARCHITECTURES 75 80 86 89)/\1set(CMAKE_CUDA_ARCHITECTURES ${ARCH_LIST}) # patched: portable multi-arch/" \
    "${CMAKELISTS}"

if ! grep -q "patched: portable multi-arch" "${CMAKELISTS}"; then
    echo "!!  Could not find the expected MULTI_ARCH line in ${CMAKELISTS}."
    echo "!!  Upstream changed the file. Current architecture handling:"
    grep -n "CMAKE_CUDA_ARCHITECTURES\|CUDA_ARCH" "${CMAKELISTS}" || true
    exit 1
fi

grep -n "CMAKE_CUDA_ARCHITECTURES" "${CMAKELISTS}"

# [patch.crates-io] needs the replacement to carry the same version, which it
# does -- this is the same crate with one line changed. The demo crate is its
# own workspace root, so the section belongs in its manifest.
if ! grep -q "^\[patch.crates-io\]" Cargo.toml; then
    cat >> Cargo.toml <<EOF

# Injected by docker/patch-tfhe-cuda-archs.sh. Same crate, widened GPU
# architecture list -- see that script for why this cannot be done with an
# environment variable.
[patch.crates-io]
tfhe-cuda-backend = { path = "${DEST}" }
EOF
fi

echo "==> enabling MULTI_ARCH so the patched branch is the one taken"
# tfhe's gpu-experimental-multi-arch feature forwards MULTI_ARCH=ON to CMake.
if ! grep -q "gpu-experimental-multi-arch" Cargo.toml; then
    echo "!!  Add 'tfhe/gpu-experimental-multi-arch' to the crate's gpu feature,"
    echo "!!  otherwise build.rs passes MULTI_ARCH=OFF and CMake falls back to"
    echo "!!  'native' (the build host's GPU) or sm_70."
    exit 1
fi

cargo update -p tfhe-cuda-backend --precise "${VERSION}" 2>/dev/null || true
echo "==> patch applied"
