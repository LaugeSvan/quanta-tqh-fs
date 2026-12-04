# Quanta HID-TQH-FS

A Linux HID-BPF workaround for the Quanta HID-TQH-FS touchscreen.

## Hardware

| Property | Value |
|---|---|
| Device | Quanta HID-TQH-FS |
| USB Vendor ID | `0408` |
| USB Product ID | `3027` |
| Bus | USB |
| Touchscreen interface | `0003:0408:3027.0001` |
| Kernel driver | `hid-multitouch` |
| HID report descriptor | 594 bytes |

## Problem

The touchscreen can produce inconsistent multitouch reports.

A report may indicate that multiple contacts are active through Contact Count while all contact Tip Switch flags are cleared.

This causes the Linux multitouch driver to release active tracking IDs prematurely, resulting in `TOUCH_CANCEL` events during continuous touch.

## Fix

The HID-BPF program filters contradictory multitouch reports.

It counts the active Tip Switch flags in Report ID 2 and compares that count against Contact Count.

If the number of active contacts is lower than the reported Contact Count, the report is discarded.

The filter only targets the touchscreen interface and ignores other report IDs.

## Report layout

Report ID 2 contains five contact slots.

| Field | Offset |
|---|---:|
| Report ID | 0 |
| Contact slot 0 | 1 |
| Contact slot 1 | 11 |
| Contact slot 2 | 21 |
| Contact slot 3 | 31 |
| Contact slot 4 | 41 |
| Contact Count | 51 |
| Scan Time | 52–54 |

Each contact slot is 10 bytes.

The first byte contains the Tip Switch flag in bit 0.

## Installation

Clone this repository:

```bash
git clone https://github.com/LaugeSvan/quanta-tqh-fs.git
cd quanta-tqh-fs
```

Run the installer:

```bash
./install.sh
```

The installer installs the required build dependencies, retrieves the pinned upstream `udev-hid-bpf` revision, copies this repository's BPF source into it, builds the program, and installs it.

Reboot after installation.

## Uninstallation

Run:

```bash
./uninstall.sh
```

Reboot to ensure any currently loaded BPF program is removed.

## Development

The BPF source is located at:

`src/bpf/testing/0010-Quanta__HID-TQH-FS.bpf.c`

The project uses the upstream [udev-hid-bpf](https://gitlab.freedesktop.org/libevdev/udev-hid-bpf) project.

The installer pins upstream revision `481dd20` to keep builds reproducible.

## Testing

Tested successfully on an HP ProOne 400 G1 running Ubuntu with Linux 7.0.

The fix has been tested with sustained multitouch and confirmed to survive a reboot.
