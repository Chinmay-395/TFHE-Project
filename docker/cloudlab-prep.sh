#!/usr/bin/env bash
#
# Host-side preparation for a CloudLab GPU node.
#
# Everything here has to happen on the *host*, before the container starts:
# a container cannot set the CPU governor, unlock NVIDIA performance counters,
# relax perf_event_paranoid, or lock GPU clocks. Skipping this does not make
# the benchmarks fail -- it makes them quietly wrong, or makes Nsight refuse to
# collect counters with ERR_NVGPUCTRPERM.
#
#   sudo ./docker/cloudlab-prep.sh --apply     # set everything up
#        ./docker/cloudlab-prep.sh --check     # verify, exit 1 if not ready
#   sudo ./docker/cloudlab-prep.sh --revert    # put the node back
#
# --check needs no privileges and is what `make cloudlab-check` runs before a
# measurement sweep.

set -uo pipefail

MODE="${1:---check}"
SYSCTL_FILE=/etc/sysctl.d/99-fhe-profiling.conf
MODPROBE_FILE=/etc/modprobe.d/nvidia-profiler.conf

RED=$'\033[31m'; GRN=$'\033[32m'; YEL=$'\033[33m'; DIM=$'\033[2m'; OFF=$'\033[0m'
FAILED=0

say()  { printf '%s\n' "$*"; }
head2() { printf '\n%s== %s ==%s\n' "$DIM" "$*" "$OFF"; }
ok()   { printf '  %s[ ok ]%s %s\n' "$GRN" "$OFF" "$*"; }
warn() { printf '  %s[warn]%s %s\n' "$YEL" "$OFF" "$*"; }
bad()  { printf '  %s[FAIL]%s %s\n' "$RED" "$OFF" "$*"; FAILED=$((FAILED + 1)); }

# nvidia-smi is often installed on nodes whose driver is not loaded, so the
# binary existing proves nothing. Ask it for a device list instead.
has_gpu() { command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi -L >/dev/null 2>&1; }

need_root() {
    if [ "$(id -u)" -ne 0 ]; then
        say "This mode changes system state; re-run with sudo." >&2
        exit 1
    fi
}

# --------------------------------------------------------------- inventory --
inventory() {
    head2 "node"
    say "  host       $(hostname -f 2>/dev/null || hostname)"
    say "  kernel     $(uname -r)"
    say "  os         $(. /etc/os-release 2>/dev/null && echo "$PRETTY_NAME")"
    say "  cpu        $(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ *//')"
    say "  cpus       $(nproc) logical"
    if command -v numactl >/dev/null 2>&1; then
        say "  numa       $(numactl --hardware 2>/dev/null | grep -m1 'available:' | sed 's/^available: //')"
    fi
    say "  memory     $(free -g | awk '/^Mem:/{print $2" GB"}')"

    if has_gpu; then
        say "  driver     $(nvidia-smi --query-gpu=driver_version --format=csv,noheader | head -1)"
        nvidia-smi --query-gpu=index,name,compute_cap,memory.total \
                   --format=csv,noheader 2>/dev/null \
            | while IFS= read -r line; do say "  gpu        $line"; done
    else
        warn "no usable GPU here -- nvidia-smi reports no devices, or the driver is not loaded"
    fi

    head2 "disk"
    df -h / $([ -d /mnt ] && echo /mnt) 2>/dev/null | awk '!seen[$1]++'
    # CloudLab nodes usually ship a large unpartitioned/unmounted local disk.
    local name size spare=""
    while read -r name size; do
        # Skip any disk with a mounted partition -- that is the system disk.
        [ -n "$(lsblk -nro MOUNTPOINT "/dev/$name" 2>/dev/null | tr -d '[:space:]')" ] && continue
        spare+="  $name  $size"$'\n'
    done < <(lsblk -dnro NAME,SIZE,TYPE 2>/dev/null | awk '$3=="disk"{print $1, $2}')
    if [ -n "$spare" ]; then
        say "  spare local disks (CloudLab usually leaves these for you to mount):"
        printf '%s' "$spare"
    fi
}

# ------------------------------------------------------------------ access --
check_access() {
    head2 "access"

    if [ "$(id -u)" -eq 0 ] || sudo -n true 2>/dev/null; then
        ok "root / passwordless sudo available"
    else
        bad "no passwordless sudo -- host tuning below cannot be applied"
    fi

    if command -v docker >/dev/null 2>&1; then
        ok "docker present ($(docker --version 2>/dev/null | cut -d, -f1))"
        if docker info >/dev/null 2>&1; then
            ok "docker daemon reachable as $(id -un)"
        else
            bad "cannot talk to the docker daemon -- run docker/host-setup.sh, then re-login for the 'docker' group"
        fi
    else
        bad "docker not installed -- run: sudo ./docker/host-setup.sh"
    fi

    if has_gpu; then
        if { docker info 2>/dev/null | grep -qi 'runtimes:.*nvidia'; } \
           || { [ -f /etc/docker/daemon.json ] && grep -qi nvidia /etc/docker/daemon.json; } 2>/dev/null; then
            ok "nvidia container runtime registered"
        else
            bad "NVIDIA Container Toolkit not registered with docker -- sudo ./docker/host-setup.sh"
        fi
    fi

    # Docker's data-root must not sit on a small CloudLab root partition.
    local root_free data_root
    root_free="$(df -BG --output=avail / | tail -1 | tr -dc '0-9')"
    data_root="$(docker info --format '{{.DockerRootDir}}' 2>/dev/null || echo /var/lib/docker)"
    if [ "${root_free:-0}" -lt 60 ] && [[ "$data_root" == /var/lib/docker* ]]; then
        bad "docker data-root is $data_root on a ${root_free}GB-free / -- image builds will fill the disk"
        say "       move it to the node's large disk, e.g.:"
        say "         sudo mkdir -p /mnt/docker"
        say "         echo '{\"data-root\": \"/mnt/docker\"}' | sudo tee /etc/docker/daemon.json"
        say "         sudo systemctl restart docker"
    else
        ok "docker data-root $data_root (${root_free}GB free on /)"
    fi
}

# ------------------------------------------------------- cpu counters/perf --
apply_perf() {
    need_root
    cat > "$SYSCTL_FILE" <<EOF
# Written by docker/cloudlab-prep.sh -- lets perf_event_open work inside the
# research container (Docker's default seccomp profile blocks it otherwise,
# and the container cannot relax these itself: /proc/sys is read-only there).
kernel.perf_event_paranoid = -1
kernel.kptr_restrict = 0
EOF
    sysctl -q --load="$SYSCTL_FILE" && ok "perf_event_paranoid=-1, kptr_restrict=0 (persisted in $SYSCTL_FILE)"
}

check_perf() {
    head2 "cpu performance counters"
    local p k
    p="$(cat /proc/sys/kernel/perf_event_paranoid 2>/dev/null || echo '?')"
    k="$(cat /proc/sys/kernel/kptr_restrict 2>/dev/null || echo '?')"
    if [ "$p" -le 0 ] 2>/dev/null; then ok "perf_event_paranoid=$p"
    else bad "perf_event_paranoid=$p -- perf inside the container will be denied (want <= 0)"; fi
    if [ "$k" = "0" ]; then ok "kptr_restrict=0"
    else warn "kptr_restrict=$k -- kernel symbols will show as unresolved addresses"; fi
}

# ------------------------------------------------------- gpu counters/nsight --
apply_nvidia_profiling() {
    need_root
    has_gpu || { warn "no GPU here; skipping NVIDIA profiling unlock"; return; }

    cat > "$MODPROBE_FILE" <<'EOF'
# Written by docker/cloudlab-prep.sh -- without this, Nsight Compute and any
# CUPTI counter collection fail with ERR_NVGPUCTRPERM, including for root
# inside a --cap-add=SYS_ADMIN container. This is a driver module parameter,
# so it can only be set from the host.
options nvidia NVreg_RestrictProfilingToAdminUsers=0
EOF
    update-initramfs -u >/dev/null 2>&1 || true

    # Try a live module reload so the node does not have to reboot. This only
    # works if nothing is holding the driver open.
    if rmmod nvidia_uvm nvidia_drm nvidia_modeset nvidia 2>/dev/null \
       && modprobe nvidia 2>/dev/null; then
        ok "NVIDIA profiling unlocked (driver reloaded live, no reboot needed)"
    else
        warn "wrote $MODPROBE_FILE but could not reload the driver in place"
        warn "REBOOT the node before profiling: sudo reboot"
    fi
}

check_nvidia_profiling() {
    has_gpu || return 0
    head2 "gpu performance counters"
    local v
    v="$(grep -m1 RestrictProfilingToAdminUsers /proc/driver/nvidia/params 2>/dev/null | cut -d: -f2 | tr -d ' ')"
    case "$v" in
        0) ok "NVreg_RestrictProfilingToAdminUsers=0 -- ncu/nsys can read counters" ;;
        "") warn "could not read /proc/driver/nvidia/params" ;;
        *) bad "NVreg_RestrictProfilingToAdminUsers=$v -- Nsight Compute will fail with ERR_NVGPUCTRPERM"
           say "       fix: sudo $0 --apply   (then reboot if it says so)" ;;
    esac
}

# ------------------------------------------------------------- determinism --
apply_determinism() {
    need_root
    head2 "clock stability"

    if command -v cpupower >/dev/null 2>&1; then
        cpupower frequency-set -g performance >/dev/null 2>&1 \
            && ok "cpu governor -> performance" \
            || warn "could not set the cpu governor (no cpufreq driver on this node?)"
    else
        local g; local set=0
        for g in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
            [ -w "$g" ] && { echo performance > "$g" 2>/dev/null && set=1; }
        done
        [ "$set" = 1 ] && ok "cpu governor -> performance" \
                       || warn "no cpufreq control on this node; skipping governor"
    fi

    if [ -w /sys/devices/system/cpu/intel_pstate/no_turbo ]; then
        echo 1 > /sys/devices/system/cpu/intel_pstate/no_turbo \
            && ok "intel turbo disabled (stable clocks beat peak clocks for A/B runs)"
    fi

    if has_gpu; then
        nvidia-smi -pm 1 >/dev/null 2>&1 && ok "gpu persistence mode on" \
            || warn "could not enable gpu persistence mode"
        # Lock to the highest supported application clock so thermal drift does
        # not show up as a scheduling effect between runs.
        local gclk mclk
        gclk="$(nvidia-smi --query-gpu=clocks.max.sm --format=csv,noheader,nounits 2>/dev/null | head -1)"
        mclk="$(nvidia-smi --query-gpu=clocks.max.mem --format=csv,noheader,nounits 2>/dev/null | head -1)"
        if [ -n "${gclk:-}" ] && [ "$gclk" != "[N/A]" ]; then
            nvidia-smi -lgc "$gclk" >/dev/null 2>&1 && ok "gpu sm clock locked at ${gclk} MHz" \
                || warn "could not lock the gpu sm clock (not supported on every card)"
            nvidia-smi -lmc "$mclk" >/dev/null 2>&1 && ok "gpu memory clock locked at ${mclk} MHz"
        fi
    fi

    if [ -r /sys/kernel/mm/transparent_hugepage/enabled ]; then
        say "  thp: $(cat /sys/kernel/mm/transparent_hugepage/enabled) ${DIM}(left as-is; record it with your results)${OFF}"
    fi
}

check_determinism() {
    head2 "clock stability"
    local g
    g="$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null || echo 'n/a')"
    [ "$g" = performance ] && ok "cpu governor=$g" \
        || warn "cpu governor=$g -- run-to-run variance will be high; prefer 'performance'"

    if [ -r /sys/devices/system/cpu/intel_pstate/no_turbo ]; then
        [ "$(cat /sys/devices/system/cpu/intel_pstate/no_turbo)" = 1 ] \
            && ok "turbo disabled" || warn "turbo enabled -- clocks will sag as the node heats up"
    fi

    if has_gpu; then
        nvidia-smi --query-gpu=persistence_mode,clocks.applications.graphics \
                   --format=csv,noheader 2>/dev/null \
            | while IFS= read -r l; do say "  gpu persistence/appclock: $l"; done
    fi
}

# ----------------------------------------------------------------- revert ---
revert() {
    need_root
    rm -f "$SYSCTL_FILE" "$MODPROBE_FILE"
    sysctl -q -w kernel.perf_event_paranoid=2 kernel.kptr_restrict=1 2>/dev/null
    command -v cpupower >/dev/null 2>&1 && cpupower frequency-set -g schedutil >/dev/null 2>&1
    [ -w /sys/devices/system/cpu/intel_pstate/no_turbo ] \
        && echo 0 > /sys/devices/system/cpu/intel_pstate/no_turbo
    if has_gpu; then
        nvidia-smi -rgc >/dev/null 2>&1; nvidia-smi -rmc >/dev/null 2>&1
    fi
    say "Reverted. The driver module parameter needs a reboot to take effect again."
}

# ------------------------------------------------------------------- main ---
case "$MODE" in
    --apply)
        need_root
        inventory
        apply_perf
        apply_nvidia_profiling
        apply_determinism
        check_access
        say ""
        say "Applied. Re-run './docker/cloudlab-prep.sh --check' to confirm, then:"
        say "  make build && make preflight && make bench-measure"
        ;;
    --check)
        inventory
        check_access
        check_perf
        check_nvidia_profiling
        check_determinism
        say ""
        if [ "$FAILED" -eq 0 ]; then
            say "${GRN}Node is ready for measurement runs.${OFF}"
        else
            say "${RED}$FAILED blocking item(s).${OFF} Fix with: sudo $0 --apply"
            exit 1
        fi
        ;;
    --revert) revert ;;
    *) say "usage: $0 [--check|--apply|--revert]" >&2; exit 2 ;;
esac
