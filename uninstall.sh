#!/usr/bin/env bash
set -euo pipefail

BPF_OBJECT="/etc/udev-hid-bpf/0010-Quanta__HID-TQH-FS.bpf.o"
UDEV_RULE="/etc/udev/rules.d/99-hid-bpf-0010-Quanta__HID-TQH-FS.rules"

if [[ "$EUID" -eq 0 ]]; then
    echo "Do not run this script with sudo." >&2
    exit 1
fi

command -v sudo >/dev/null 2>&1 || {
    echo "sudo is required." >&2
    exit 1
}

echo "Removing Quanta HID-TQH-FS fix..."

sudo rm -f "$BPF_OBJECT" "$UDEV_RULE"
sudo udevadm control --reload

echo
echo "The BPF object and udev rule have been removed."
echo "The installed udev-hid-bpf executable has been left in place."
echo "Reboot to ensure any currently loaded BPF program is gone."
