#!/usr/bin/env bash
# Boot the OZone4 Raspberry Pi kernel in QEMU.
set -e
cd "$(dirname "$0")"

KERNEL=build/kernel-qemu.img
if [ ! -f "$KERNEL" ]; then
    echo "missing $KERNEL; run ./build.sh first"
    exit 1
fi

if [ -z "$QEMU" ]; then
    QEMU="$(command -v qemu-system-arm || true)"
fi
if [ -z "$QEMU" ]; then
    QEMU="/c/Program Files/qemu/qemu-system-arm.exe"
fi
if [ ! -x "$QEMU" ]; then
    echo "qemu-system-arm not found; add QEMU to PATH or set QEMU=/path/to/qemu-system-arm"
    exit 1
fi

"$QEMU" -M raspi1ap -cpu arm1176 -m 512M -kernel "$KERNEL" -device usb-kbd -device usb-net,netdev=n0 -netdev user,id=n0 "$@"
