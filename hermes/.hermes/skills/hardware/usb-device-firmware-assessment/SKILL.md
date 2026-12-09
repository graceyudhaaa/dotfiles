---
name: usb-device-firmware-assessment
description: "Use when identifying USB hardware or checking firmware."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux]
metadata:
  hermes:
    tags: [usb, HID, firmware, hardware, Linux]
---

# USB Device and Firmware Assessment

Use this skill to identify a connected USB peripheral and assess whether custom firmware can be changed or extracted. Keep conclusions bounded by what each evidence source actually shows.

## Workflow

1. Enumerate devices with `lsusb` and inspect the target using `lsusb -d VVVV:PPPP -v`. Note vendor/product IDs, manufacturer/product strings, device revision, interfaces, USB speed, and HID class.
2. Correlate the target to kernel/sysfs input devices using `/proc/bus/input/devices`, `/sys/bus/usb/devices/*/{idVendor,idProduct,manufacturer,product}`, and `/sys/class/hidraw/*/device/uevent`. Confirm whether the target is wired directly, a receiver, or another device; do not conflate similarly named keyboards.
3. If USB IDs are unfamiliar, perform an online database lookup using the exact four-digit VID:PID and report the source. Treat database labels as registry attribution, not proof of the product brand, ODM, PCB, or controller.
4. Read the HID report descriptor from `/sys/bus/hid/devices/<HID_ID>/report_descriptor` when accessible. This reveals host-facing report format only, not firmware contents or MCU identity.
5. Separate conclusions into confirmed USB identity, likely product/ODM association, and unknown internal hardware. A VID:PID, HID descriptor, or input-device name cannot identify the MCU or establish QMK/VIA compatibility.
6. For firmware feasibility, find documentation or an open-source target that explicitly matches the exact model and hardware revision. Otherwise request a PCB photo with legible chip markings and board revision; only then investigate MCU-specific bootloader/debug interfaces.
7. Do not initiate firmware writes, enter bootloader mode, send undocumented vendor HID commands, or attempt a dump until the MCU, interface, and recovery path are established. Explain that a descriptor read is not a firmware dump.

## Pitfalls

- Inspect USB descriptors before drawing conclusions from a product model: the connected device may enumerate under an ODM or receiver identity, and multiple keyboards may be attached.
- Do not equate a HID report descriptor with a firmware image; it specifies how reports are structured between device and host.
- Do not infer flashability from mass-production/ODM status or a matching VID:PID; the controller and bootloader can vary between revisions.
- If permission blocks descriptor access, use readable sysfs HID report descriptors where available rather than treating the partial `lsusb` output as full evidence.
