#!/usr/bin/env bash
# Boot the standalone OZone4 rpi4-xr18 XR18 meter viewer in QEMU.
# The GENET network device is built into the QEMU raspi4b machine.
set -e
cd "$(dirname "$0")"

IMAGE=build/rpi4-xr18.img
if [ ! -f "$IMAGE" ]; then
    echo "missing $IMAGE; run ./build.sh first"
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

# Network backend:
# - Default: QEMU user network (guest IP 10.0.2.15). This does not see a real
#   mixer on the physical LAN.
# - TAP_IF=<interface>: use a TAP adapter bridged to the physical LAN so the
#   XR18 discovery broadcast reaches a real mixer.
# - NETDEV=<spec>: use a complete QEMU -nic backend spec.
if [ -z "$NETDEV" ]; then
    if [ -n "$TAP_IF" ]; then
        NETDEV="tap,id=n0,ifname=$TAP_IF,script=no,downscript=no"
    else
        NETDEV="user,id=n0"
        echo "note: using QEMU user network (10.0.2.15); set TAP_IF to a bridged TAP adapter for a real mixer"
    fi
fi

exec "$QEMU" -M raspi4b -m 2G -kernel "$IMAGE" -nic "$NETDEV" -serial stdio "$@"
