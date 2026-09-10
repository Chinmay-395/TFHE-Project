#!/usr/bin/env bash
#
# Prepare a fresh GPU host (CloudLab node, cloud VM, workstation) to run this
# image. Installs Docker and the NVIDIA Container Toolkit, then verifies that
# a container can see the GPU.
#
#   sudo ./docker/host-setup.sh            GPU host: Docker + container toolkit
#   sudo ./docker/host-setup.sh --no-gpu   CPU-only machine: Docker only
#
# Idempotent: safe to re-run. Does NOT install an NVIDIA driver -- CloudLab GPU
# images ship one, and installing a second one is a good way to break a node.
# If `nvidia-smi` fails on the host, pick a CloudLab profile with drivers
# preinstalled rather than fighting it here.

set -euo pipefail

[ "$(id -u)" = "0" ] || { echo "run with sudo" >&2; exit 1; }

WANT_GPU=1
[ "${1:-}" = "--no-gpu" ] && WANT_GPU=0

log() { printf '\n==> %s\n' "$*"; }

# --------------------------------------------------------------------------
log "Checking for an NVIDIA driver"
if ! command -v nvidia-smi >/dev/null 2>&1 || ! nvidia-smi >/dev/null 2>&1; then
    if [ "$WANT_GPU" = "0" ]; then
        echo "    none, and --no-gpu was passed. Installing Docker only."
        echo "    The image will build and run here, CPU-only."
    else
        cat >&2 <<'EOF'
No working NVIDIA driver on this host.

  - On CloudLab, choose a GPU profile whose image includes the driver
    (most do), or run the cluster's driver install step.
  - On Ubuntu generally: sudo ubuntu-drivers install

The container cannot supply a driver; it only supplies the CUDA runtime.
To set this machine up for CPU-only work instead, re-run with --no-gpu.
EOF
        exit 1
    fi
    WANT_GPU=0
fi

if [ "$WANT_GPU" = "1" ]; then

nvidia-smi --query-gpu=index,name,compute_cap,driver_version \
    --format=csv,noheader | sed 's/^/    /'

DRIVER_CUDA="$(nvidia-smi | grep -oE 'CUDA Version: [0-9.]+' | grep -oE '[0-9.]+' || true)"
echo "    driver supports CUDA up to ${DRIVER_CUDA:-unknown}"
fi

# --------------------------------------------------------------------------
log "Installing Docker"
if command -v docker >/dev/null 2>&1; then
    echo "    already present: $(docker --version)"
else
    apt-get update
    apt-get install -y ca-certificates curl gnupg
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
        | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    chmod a+r /etc/apt/keyrings/docker.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
        > /etc/apt/sources.list.d/docker.list
    apt-get update
    apt-get install -y docker-ce docker-ce-cli containerd.io \
        docker-buildx-plugin docker-compose-plugin
fi

# --------------------------------------------------------------------------
if [ "$WANT_GPU" = "1" ]; then
log "Installing the NVIDIA Container Toolkit"
if command -v nvidia-ctk >/dev/null 2>&1; then
    echo "    already present: $(nvidia-ctk --version | head -1)"
else
    curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey \
        | gpg --dearmor -o /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg
    curl -fsSL https://nvidia.github.io/libnvidia-container/stable/deb/nvidia-container-toolkit.list \
        | sed 's#deb https://#deb [signed-by=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg] https://#g' \
        > /etc/apt/sources.list.d/nvidia-container-toolkit.list
    apt-get update
    apt-get install -y nvidia-container-toolkit
fi

nvidia-ctk runtime configure --runtime=docker
systemctl restart docker
fi

# --------------------------------------------------------------------------
# CloudLab nodes give you a small root partition and a large one elsewhere.
# Docker images here run to tens of GB, so move the data root if / is tight.
log "Checking disk space for Docker images"
ROOT_FREE_GB="$(df -BG --output=avail /var/lib/docker 2>/dev/null || df -BG --output=avail /var/lib)"
ROOT_FREE_GB="$(echo "$ROOT_FREE_GB" | tail -1 | tr -dc '0-9')"
echo "    ${ROOT_FREE_GB}G free where Docker stores images"
if [ "${ROOT_FREE_GB:-0}" -lt 60 ]; then
    cat <<'EOF'

    ! Less than 60G free. The tfhe-gpu and compiler-src builds will not fit.
      On CloudLab the big partition is usually mounted elsewhere; point
      Docker at it:

        systemctl stop docker
        mkdir -p /mydata/docker
        printf '{\n  "data-root": "/mydata/docker"\n}\n' > /etc/docker/daemon.json
        nvidia-ctk runtime configure --runtime=docker
        systemctl start docker
EOF
fi

# --------------------------------------------------------------------------
if [ "$WANT_GPU" = "1" ]; then
    log "Verifying GPU access from inside a container"
    TEST_IMAGE="nvidia/cuda:12.4.1-base-ubuntu22.04"
    if docker run --rm --gpus all "$TEST_IMAGE" nvidia-smi -L; then
        echo
        echo "==> Host is ready."
    else
        echo
        echo "!!  The container could not reach the GPU." >&2
        echo "!!  Check: systemctl status docker; cat /etc/docker/daemon.json" >&2
        exit 1
    fi
else
    log "Skipping GPU verification (--no-gpu)"
    docker run --rm hello-world >/dev/null && echo "==> Docker works. Host is ready for CPU-only use."
fi

# --------------------------------------------------------------------------
if [ -n "${SUDO_USER:-}" ] && ! id -nG "$SUDO_USER" | grep -qw docker; then
    usermod -aG docker "$SUDO_USER"
    echo
    echo "==> Added ${SUDO_USER} to the docker group."
    echo "    Log out and back in (or run: newgrp docker) to use docker without sudo."
fi

cat <<EOF

Next:
    make build                 # ~10 min: Concrete GPU + CUDA + Rust
    make preflight             # confirm the container sees this GPU
    make build-tfhe-gpu        # optional, long: tfhe-rs CUDA backend

Driver here supports CUDA up to ${DRIVER_CUDA:-unknown}. If that is below the
image default (12.4), rebuild with a matching base, e.g.:
    make build CUDA_TAG=11.8.0
EOF
