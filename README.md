# Quanta HID-TQH-FS touchscreen fix for Linux

A HID-BPF workaround for the Quanta HID-TQH-FS touchscreen found in
some laptops.

## The problem

On affected systems, Linux detects the touchscreen correctly and touch
events initially work, but a held touch is eventually cancelled even
though the finger is still on the screen.

The touchscreen appears as:

    Quanta HID-TQH-FS

with:

    USB VID:PID 0408:3027

On an affected installation, `evtest` may show a touch contact followed
by:

    ABS_MT_TRACKING_ID = -1
    BTN_TOUCH = 0

while the finger is still touching the screen.

This can make the touchscreen appear to stop working after a few seconds.

## The fix

This project installs a HID-BPF quirk for the device.

HID-BPF operates below the normal Linux input layer, allowing the HID
report to be corrected before it is interpreted by the Linux
`hid-multitouch` driver.

This means the fix does not require:

- a patched kernel
- a custom touchscreen driver
- GNOME configuration changes
- X11 configuration
- a Wayland workaround
- a userspace touchscreen daemon

## Affected hardware

    Name:       Quanta HID-TQH-FS
    USB vendor: 0408
    USB product: 3027

The affected HID interface identifies itself as a Windows 8
multitouch device.

## Requirements

The Linux kernel must have HID-BPF support enabled:

    CONFIG_HID_BPF=y

Check with:

    grep CONFIG_HID_BPF /boot/config-$(uname -r)

HID-BPF has been available in Linux since kernel 6.3, although individual
BPF programs may require newer kernel functionality.

## Installation

Clone this repository and run:

    ./install.sh

Do not run the installer with `sudo`.

The installer will:

1. Check for the Quanta touchscreen.
2. Check for kernel HID-BPF support.
3. Install the required build dependencies.
4. Download the known-good `udev-hid-bpf` source revision.
5. Build the HID-BPF loader and BPF programs.
6. Verify the Quanta BPF object.
7. Install the Quanta BPF object.
8. Install the corresponding udev rule.
9. Reload udev.

Then reboot:

    sudo reboot

## Verify the touchscreen

After reboot, touch the screen and hold your finger down for at least
10 seconds.

Move your finger around while keeping contact with the screen.

The contact should remain active instead of disappearing after a few
seconds.

You can also inspect the input device:

    sudo evtest

Look for:

    Quanta HID-TQH-FS

## Verify the BPF installation

Run:

    sudo udev-hid-bpf list-bpf-programs

You can also inspect the udev information for the HID device:

    udevadm info /sys/bus/hid/devices/0003:0408:3027.*

A loaded BPF program can also be inspected under:

    /sys/fs/bpf/hid/

## Uninstall

Run:

    ./uninstall.sh

Then reboot:

    sudo reboot

## Version used for the known-good fix

The working touchscreen fix was tested with:

    udev-hid-bpf
    commit 481dd20

Do not automatically change this revision without testing the Quanta
touchscreen again.

The installer deliberately refuses to silently use a different
revision if the expected Quanta source file is missing.

## Why this project exists

This is a hardware/firmware compatibility problem rather than a
GNOME-specific configuration issue.

The proper long-term solution is for the Quanta HID quirk to be
upstreamed into the Linux HID-BPF/kernel infrastructure.

Until then, this repository provides a reproducible way for affected
users to build and install the known-working fix.

## Troubleshooting

If the touchscreen still does not work after reboot, collect:

    uname -a

    sudo udev-hid-bpf list-bpf-programs

    udevadm info /sys/bus/hid/devices/0003:0408:3027.*

    sudo journalctl -b | grep -i -E 'hid|bpf|quanta'

Also report which of these describes the problem:

- The touchscreen is not detected at all.
- Touch never works.
- Touch works briefly and then stops.
- Touch works, but behaves incorrectly in another way.

## License

The HID-BPF program itself is part of the `udev-hid-bpf` project and
is covered by its GPL-2.0-only license.

This installer is provided as-is.
