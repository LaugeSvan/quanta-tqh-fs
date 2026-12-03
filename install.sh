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

UPSTREAM_REPO="https://gitlab.freedesktop.org/libevdev/udev-hid-bpf.git"
UPSTREAM_COMMIT="481dd20"

BPF_NAME="0010-Quanta__HID-TQH-FS.bpf.o"
BPF_SOURCE="0010-Quanta__HID-TQH-FS.bpf.c"

WORKDIR="${XDG_CACHE_HOME:-$HOME/.cache}/quanta-tqh-fs-linux"
SRCDIR="$WORKDIR/udev-hid-bpf"
BUILDDIR="$SRCDIR/builddir"

die()
{
    printf '\nERROR: %s\n' "$*" >&2
    exit 1
}

log()
{
    printf '\n==> %s\n' "$*"
}

if [[ "$EUID" -eq 0 ]]; then
    die "Do not run this script with sudo. Run it normally; it will use sudo when needed."
fi

command -v sudo >/dev/null 2>&1 || die "sudo is required."
command -v udevadm >/dev/null 2>&1 || die "udevadm was not found. This installer requires a systemd/udev based Linux system."

install_dependencies()
{
    log "Installing build dependencies"

    if command -v apt-get >/dev/null 2>&1; then
        sudo apt-get update
        sudo apt-get install -y \
            bpftool clang cargo git libbpf-dev libelf-dev libudev-dev \
            llvm meson ninja-build pkg-config rustc
    elif command -v dnf >/dev/null 2>&1; then
        sudo dnf install -y \
            bpftool clang cargo elfutils-libelf-devel git libbpf-devel \
            libudev-devel llvm meson ninja-build pkgconf-pkg-config rust
    elif command -v pacman >/dev/null 2>&1; then
        sudo pacman -S --needed --noconfirm \
            bpftool clang git libbpf libelf llvm meson ninja pkgconf rust
    elif command -v zypper >/dev/null 2>&1; then
        sudo zypper --non-interactive refresh
        sudo zypper --non-interactive install \
            bpftool clang cargo git libbpf-devel libelf-devel libudev-devel \
            llvm meson ninja pkg-config rust
    else
        die "No supported package manager found. Supported systems use apt, dnf, pacman, or zypper. On immutable systems, build dependencies must be provided separately."
    fi
}

log "Checking for the Quanta HID-TQH-FS"

if compgen -G "/sys/bus/hid/devices/*:0408:3027.*" >/dev/null; then
    echo "Quanta HID-TQH-FS detected."
else
    echo
    echo "WARNING: Quanta HID-TQH-FS (0408:3027) was not detected."
    echo "The installer will continue because the device may be disconnected"
    echo "or not yet enumerated."
fi

log "Checking kernel HID-BPF support"

KERNEL_CONFIG="/boot/config-$(uname -r)"
if [[ -r "$KERNEL_CONFIG" ]]; then
    grep -q '^CONFIG_HID_BPF=y$' "$KERNEL_CONFIG" ||
        die "Kernel $(uname -r) does not have CONFIG_HID_BPF=y."
    echo "CONFIG_HID_BPF=y"
else
    echo "Could not read $KERNEL_CONFIG."
    echo "Continuing; the BPF loader will report any kernel incompatibility."
fi

install_dependencies

for tool in git meson ninja clang bpftool cargo rustc pkg-config; do
    command -v "$tool" >/dev/null 2>&1 || die "Required build tool '$tool' is still unavailable after installing dependencies."
done

log "Preparing udev-hid-bpf source"
mkdir -p "$WORKDIR"

if [[ ! -d "$SRCDIR/.git" ]]; then
    if [[ -e "$SRCDIR" ]]; then
        die "$SRCDIR exists but is not a Git repository. Remove it and run the installer again."
    fi
    git clone "$UPSTREAM_REPO" "$SRCDIR"
else
    git -C "$SRCDIR" fetch --all --tags
fi

git -C "$SRCDIR" checkout --detach "$UPSTREAM_COMMIT"

echo "Using udev-hid-bpf commit:"
git -C "$SRCDIR" log -1 --oneline

SOURCE_PATH="$SRCDIR/src/bpf/testing/$BPF_SOURCE"
[[ -f "$SOURCE_PATH" ]] || die "The expected Quanta HID-BPF source was not found at $SOURCE_PATH. The pinned upstream revision may no longer contain the expected source."

log "Configuring a clean build"
rm -rf "$BUILDDIR"
meson setup "$BUILDDIR" -Dbpfs=testing
meson compile -C "$BUILDDIR"

BPF_OBJECT="$BUILDDIR/src/bpf/$BPF_NAME"
[[ -s "$BPF_OBJECT" ]] || die "The build did not produce the expected BPF object: $BPF_OBJECT"

log "Inspecting the BPF object"
"$BUILDDIR/udev-hid-bpf" inspect "$BPF_OBJECT"

log "Installing the Quanta HID-BPF fix"
sudo "$BUILDDIR/udev-hid-bpf" install --install-exe "$BPF_OBJECT"
sudo udevadm control --reload

echo
echo "============================================================"
echo " Quanta HID-TQH-FS touchscreen fix installed successfully"
echo "============================================================"
echo
echo "Device: Quanta HID-TQH-FS (USB VID:PID 0408:3027)"
echo "BPF:    /etc/udev-hid-bpf/$BPF_NAME"
echo "Rule:   /etc/udev/rules.d/99-hid-bpf-0010-Quanta__HID-TQH-FS.rules"
echo
echo "Reboot to load the fix."
