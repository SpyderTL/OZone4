#!/usr/bin/env bash
# Boot the OZone4 Raspberry Pi 4 AArch64 kernel in QEMU over the serial console.
set -e
cd "$(dirname "$0")/build"

if [ ! -f kernel8.img ]; then
    echo "missing build/kernel8.img; run ./build.sh first"
    exit 1
fi

if [ -z "$QEMU" ]; then
    QEMU="$(command -v qemu-system-aarch64 || true)"
fi
if [ -z "$QEMU" ]; then
    QEMU="/c/Program Files/qemu/qemu-system-aarch64.exe"
fi
if [ ! -x "$QEMU" ]; then
    echo "qemu-system-aarch64 not found; add QEMU to PATH or set QEMU=/path/to/qemu-system-aarch64"
    exit 1
fi

"$QEMU" -M raspi4b -m 2G -kernel kernel8.img -device usb-kbd "$@"
