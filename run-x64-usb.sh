#!/usr/bin/env bash
# Boot the OZone4 x86-64 PC image in QEMU with USB keyboard and USB network.
set -e
cd "$(dirname "$0")"

IMAGE=build/x64.img
if [ ! -f "$IMAGE" ]; then
    echo "missing $IMAGE; run ./build.sh first"
    exit 1
fi

if [ -z "$QEMU" ]; then
    QEMU="$(command -v qemu-system-x86_64 || true)"
fi
if [ -z "$QEMU" ]; then
    QEMU="/c/Program Files/qemu/qemu-system-x86_64.exe"
fi
if [ ! -x "$QEMU" ]; then
    echo "qemu-system-x86_64 not found; add QEMU to PATH or set QEMU=/path/to/qemu-system-x86_64"
    exit 1
fi

exec "$QEMU" -M pc -m 512M -drive format=raw,file="$IMAGE" \
    -nic none -usb -device usb-kbd \
    -device usb-net,netdev=net0 -netdev user,id=net0 "$@"
