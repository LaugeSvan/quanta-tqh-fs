#!/usr/bin/env bash
set -euo pipefail

# Quanta HID-TQH-FS touchscreen fix for Linux
# USB VID:PID 0408:3027

UPSTREAM_REPO="https://gitlab.freedesktop.org/libevdev/udev-hid-bpf.git"
UPSTREAM_COMMIT="481dd20"

BPF_NAME="0010-Quanta__HID-TQH-FS.bpf.o"
BPF_SOURCE="0010-Quanta__HID-TQH-FS.bpf.c"

WORKDIR="${XDG_CACHE_HOME:-$HOME/.cache}/quanta-tqh-fs-linux"
SRCDIR="$WORKDIR/udev-hid-bpf"
BUILDDIR="$SRCDIR/builddir"

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOCAL_SOURCE="$REPO_DIR/src/bpf/testing/$BPF_SOURCE"

die() {
    printf '\nERROR: %s\n' "$*" >&2
    exit 1
}

log() {
    printf '\n==> %s\n' "$*"
}

if [[ "$EUID" -eq 0 ]]; then
    die "Do not run this script with sudo."
fi

[[ -f "$LOCAL_SOURCE" ]] || die "BPF source not found: $LOCAL_SOURCE"

command -v sudo >/dev/null 2>&1 || die "sudo is required."
command -v udevadm >/dev/null 2>&1 || die "udevadm is required."

install_dependencies() {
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
        die "Unsupported package manager. Use apt, dnf, pacman, or zypper."
    fi
}

log "Checking for the Quanta HID-TQH-FS"

if compgen -G "/sys/bus/hid/devices/*:0408:3027.*" >/dev/null; then
    echo "Quanta HID-TQH-FS detected."
else
    echo "WARNING: Quanta HID-TQH-FS was not detected."
    echo "Continuing anyway."
fi

log "Checking kernel HID-BPF support"

KERNEL_CONFIG="/boot/config-$(uname -r)"

if [[ -r "$KERNEL_CONFIG" ]]; then
    grep -q '^CONFIG_HID_BPF=y$' "$KERNEL_CONFIG" ||
        die "Kernel $(uname -r) does not have CONFIG_HID_BPF=y."
else
    echo "Kernel configuration unavailable. Continuing."
fi

install_dependencies

for tool in git meson ninja clang bpftool cargo rustc pkg-config; do
    command -v "$tool" >/dev/null 2>&1 ||
        die "Required build tool '$tool' is unavailable."
done

log "Preparing upstream udev-hid-bpf"

mkdir -p "$WORKDIR"

if [[ ! -d "$SRCDIR/.git" ]]; then
    [[ ! -e "$SRCDIR" ]] ||
        die "$SRCDIR exists but is not a Git repository."

    git clone "$UPSTREAM_REPO" "$SRCDIR"
else
    git -C "$SRCDIR" fetch --all --tags
fi

git -C "$SRCDIR" checkout --detach "$UPSTREAM_COMMIT"

echo "Using upstream revision:"
git -C "$SRCDIR" log -1 --oneline

log "Copying repository BPF source"

UPSTREAM_SOURCE="$SRCDIR/src/bpf/testing/$BPF_SOURCE"
MESON_FILE="$SRCDIR/src/bpf/testing/meson.build"

[[ -f "$MESON_FILE" ]] || die "Upstream Meson file not found."

cp "$LOCAL_SOURCE" "$UPSTREAM_SOURCE"

if ! grep -Fqx "'$BPF_SOURCE'," "$MESON_FILE"; then
    printf "\n'%s',\n" "$BPF_SOURCE" >> "$MESON_FILE"
fi

log "Configuring clean build"

rm -rf "$BUILDDIR"

# Explicitly specify the upstream source directory.
meson setup "$BUILDDIR" "$SRCDIR" -Dbpfs=testing

log "Building BPF program"

meson compile -C "$BUILDDIR"

BPF_OBJECT="$BUILDDIR/src/bpf/$BPF_NAME"

[[ -s "$BPF_OBJECT" ]] ||
    die "Expected BPF object was not produced: $BPF_OBJECT"

log "Inspecting BPF object"

"$BUILDDIR/udev-hid-bpf" inspect "$BPF_OBJECT"

log "Installing BPF fix"

sudo "$BUILDDIR/udev-hid-bpf" install --install-exe "$BPF_OBJECT"
sudo udevadm control --reload

echo
echo "============================================================"
echo " Quanta HID-TQH-FS touchscreen fix installed successfully"
echo "============================================================"
echo
echo "Device: USB 0408:3027"
echo "BPF:    /etc/udev-hid-bpf/$BPF_NAME"
echo
echo "Enable an on-screen keyboard and reboot to ensure the fix is loaded."
