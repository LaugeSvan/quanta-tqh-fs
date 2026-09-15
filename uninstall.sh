#!/usr/bin/env bash
set -euo pipefail

BPF_OBJECT="/etc/udev-hid-bpf/0010-Quanta__HID-TQH-FS.bpf.o"
UDEV_RULE="/etc/udev/rules.d/99-hid-bpf-0010-Quanta__HID-TQH-FS.rules"

die()
{
    echo "ERROR: $*" >&2
    exit 1
}

if [[ "$EUID" -eq 0 ]]; then
    die "Do not run this script with sudo. Run it normally; it will use sudo when needed."
fi

if ! command -v sudo >/dev/null 2>&1; then
    die "sudo is required."
fi

echo "Removing Quanta HID-TQH-FS HID-BPF fix..."

sudo rm -f "$BPF_OBJECT"
sudo rm -f "$UDEV_RULE"

sudo udevadm control --reload

echo
echo "Removed:"
echo "  $BPF_OBJECT"
echo "  $UDEV_RULE"
echo
echo "The fix will no longer load for newly attached devices."
echo
echo "Reboot to ensure any currently loaded BPF program is gone."
echo
