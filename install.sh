#!/usr/bin/env bash
set -euo pipefail

# Quanta HID-TQH-FS touchscreen fix for Linux
#
# Tested:
#   Ubuntu 26.04
#   Linux 7.0
#   Quanta HID-TQH-FS
#   USB VID:PID 0408:3027
#
# Known-good udev-hid-bpf revision:
#   481dd20
#
# This script builds and installs only the Quanta HID-BPF fix.

UPSTREAM_REPO="https://gitlab.freedesktop.org/libevdev/udev-hid-bpf.git"
UPSTREAM_COMMIT="481dd20"

BPF_NAME="0010-Quanta__HID-TQH-FS.bpf.o"
BPF_SOURCE="0010-Quanta__HID-TQH-FS.bpf.c"

WORKDIR="${XDG_CACHE_HOME:-$HOME/.cache}/quanta-tqh-fs-linux"
SRCDIR="$WORKDIR/udev-hid-bpf"
BUILDDIR="$SRCDIR/builddir"

die()
{
    echo
    echo "ERROR: $*" >&2
    exit 1
}

log()
{
    echo
    echo "==> $*"
}

if [[ "$EUID" -eq 0 ]]; then
    die "Do not run this script with sudo. Run it normally; it will use sudo when needed."
fi

if ! command -v sudo >/dev/null 2>&1; then
    die "sudo is required."
fi

if ! command -v apt-get >/dev/null 2>&1; then
    die "This installer currently supports Debian/Ubuntu systems using apt."
fi

if ! command -v git >/dev/null 2>&1; then
    log "Installing git"
    sudo apt-get update
    sudo apt-get install -y git
fi

log "Checking for the Quanta HID-TQH-FS"

if compgen -G "/sys/bus/hid/devices/*:0408:3027.*" >/dev/null; then
    echo "Quanta HID-TQH-FS detected."
else
    echo
    echo "WARNING: Quanta HID-TQH-FS (0408:3027) was not detected."
    echo
    echo "The installer will continue because the device may simply be"
    echo "disabled, disconnected, or not yet enumerated."
    echo
fi

log "Checking kernel HID-BPF support"

KERNEL_CONFIG="/boot/config-$(uname -r)"

if [[ -r "$KERNEL_CONFIG" ]]; then
    if ! grep -q '^CONFIG_HID_BPF=y' "$KERNEL_CONFIG"; then
        die "Kernel $(uname -r) does not have CONFIG_HID_BPF=y."
    fi

    echo "CONFIG_HID_BPF=y"
else
    echo "Could not read $KERNEL_CONFIG."
    echo "Continuing; the BPF loader will report any kernel incompatibility."
fi

log "Installing build dependencies"

sudo apt-get update

sudo apt-get install -y \
    cargo \
    clang \
    bpftool \
    git \
    libbpf-dev \
    libelf-dev \
    libudev-dev \
    meson \
    ninja-build \
    pkg-config \
    rustc

log "Preparing udev-hid-bpf source"

mkdir -p "$WORKDIR"

if [[ ! -d "$SRCDIR/.git" ]]; then
    git clone "$UPSTREAM_REPO" "$SRCDIR"
else
    git -C "$SRCDIR" fetch --all --tags
fi

git -C "$SRCDIR" checkout --detach "$UPSTREAM_COMMIT"

echo "Using udev-hid-bpf commit:"
git -C "$SRCDIR" log -1 --oneline

SOURCE_PATH="$SRCDIR/src/bpf/testing/$BPF_SOURCE"

if [[ ! -f "$SOURCE_PATH" ]]; then
    die "The expected Quanta HID-BPF source was not found:

$SOURCE_PATH

The upstream source has changed. The installer will not silently use
a different version of the fix."
fi

log "Configuring the build"

# Start from a clean build directory so an old Meson configuration
# cannot accidentally affect the result.
rm -rf "$BUILDDIR"

meson setup "$BUILDDIR"

log "Building udev-hid-bpf"

meson compile -C "$BUILDDIR"

BPF_OBJECT="$BUILDDIR/src/bpf/$BPF_NAME"

if [[ ! -f "$BPF_OBJECT" ]]; then
    die "The build completed, but the expected BPF object was not produced:

$BPF_OBJECT"
fi

log "Inspecting the BPF object"

"$BUILDDIR/udev-hid-bpf" inspect "$BPF_OBJECT"

log "Installing the Quanta HID-BPF fix"

sudo "$BUILDDIR/udev-hid-bpf" install \
    --install-exe \
    "$BPF_OBJECT"

sudo udevadm control --reload

echo
echo "============================================================"
echo " Quanta HID-TQH-FS touchscreen fix installed successfully"
echo "============================================================"
echo
echo "Device:"
echo "  Quanta HID-TQH-FS"
echo "  USB VID:PID 0408:3027"
echo
echo "Installed BPF:"
echo "  /etc/udev-hid-bpf/$BPF_NAME"
echo
echo "Installed udev rule:"
echo "  /etc/udev/rules.d/99-hid-bpf-0010-Quanta__HID-TQH-FS.rules"
echo
echo "Next step:"
echo
echo "  sudo reboot"
echo
echo "After reboot, hold a finger on the touchscreen for 10+ seconds"
echo "and move it around to verify that the contact remains active."
echo
