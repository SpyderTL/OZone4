#!/usr/bin/env bash
# Boot the OZone4 rpi4-xr18-linux meter viewer (.NET 11 + MonoGame, linux-arm64
# ELF) in a Debian arm64 QEMU VM. The guest uses KMS/DRM and Mesa software OpenGL.
# The first run downloads the Debian image (~435 MiB) and ARM64 packages.
set -e
cd "$(dirname "$0")"

export DOTNET_CLI_TELEMETRY_OPTOUT=1

DOTNET11="${DOTNET11:-$HOME/AppData/Local/ozone4-tools/dotnet11/dotnet.exe}"
if [ ! -x "$DOTNET11" ] && ! command -v "$DOTNET11" >/dev/null 2>&1; then
    echo "missing .NET 11 SDK; set DOTNET11=/path/to/dotnet"
    exit 1
fi

RUN=build/rpi4-xr18-linux-run
APP=build/rpi4-xr18-linux
mkdir -p "$APP" "$RUN/debs" "$RUN/seed"

# Build the standalone linux-arm64 ELF.
rm -rf "$APP"/*
"$DOTNET11" publish src/rpi4-xr18-linux/rpi4-xr18-linux.csproj \
    -c Release -r linux-arm64 --self-contained true -o "$APP" >/dev/null
if [ ! -f "$APP/rpi4-xr18-linux" ]; then
    echo "missing $APP/rpi4-xr18-linux"
    exit 1
fi
echo "built $APP/rpi4-xr18-linux"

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

QEMU_DIR="$(dirname "$QEMU")"
EDK2_CODE="$QEMU_DIR/share/edk2-aarch64-code.fd"
EDK2_VARS="$QEMU_DIR/share/edk2-aarch64-vars.fd"
if [ ! -f "$EDK2_CODE" ] || [ ! -f "$EDK2_VARS" ]; then
    echo "missing QEMU edk2-aarch64 firmware files in $QEMU_DIR/share"
    exit 1
fi

winpath() {
    if command -v cygpath >/dev/null 2>&1; then
        cygpath -m "$1"
    else
        echo "$1"
    fi
}

# Debian 12 arm64 cloud image (cached in build/).
if [ -n "$DEBIAN_IMAGE" ]; then
    IMG="$DEBIAN_IMAGE"
else
    IMG="$RUN/debian-12-generic-arm64.qcow2"
    if [ ! -f "$IMG" ]; then
        echo "downloading Debian 12 arm64 cloud image (435 MiB)..."
        curl -fL https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-arm64.qcow2 -o "$IMG.tmp"
        mv "$IMG.tmp" "$IMG"
    fi
fi
if [ ! -f "$IMG" ]; then
    echo "missing Debian image $IMG"
    exit 1
fi

# Mesa/EGL/GLES packages for software rendering on KMS/DRM (cached in build/).
if [ ! -f "$RUN/seed/debs.tar.gz" ]; then
    echo "downloading ARM64 Mesa/GL packages..."
    while read -r fn; do
        [ -n "$fn" ] || continue
        out="$RUN/debs/$(basename "$fn")"
        if [ ! -f "$out" ]; then
            curl -fsSL "https://deb.debian.org/debian/$fn" -o "$out.tmp"
            mv "$out.tmp" "$out"
        fi
    done < src/rpi4-xr18-linux/debs.txt
    tar -czf "$RUN/seed/debs.tar.gz" -C "$RUN/debs" .
fi

tar -czf "$RUN/seed/app.tar.gz" -C "$APP" .

# Network backend (same options as run-rpi4-xr18.sh):
# - Default: QEMU user network (guest IP 10.0.2.15, host at 10.0.2.2).
# - TAP_IF=<interface>: use a TAP adapter bridged to the physical LAN.
# - NETDEV=<spec>: use a complete QEMU -nic backend spec.
if [ -z "$NETDEV" ]; then
    if [ -n "$TAP_IF" ]; then
        NETDEV="tap,id=n0,ifname=$TAP_IF,script=no,downscript=no"
    else
        NETDEV="user,id=n0"
        echo "note: using QEMU user network (10.0.2.15); set TAP_IF to a bridged TAP adapter for a real mixer"
    fi
fi
# Cloud-init seed: runs inside the VM, installs the cached packages, unpacks the
# app from the seed CD-ROM and starts it on the DRM display.
mkdir -p "$RUN/seed"
cat > "$RUN/seed/meta-data" <<EOF
instance-id: xr18-linux-run
local-hostname: xr18vm
EOF
cat > "$RUN/seed/user-data" <<EOF
#cloud-config
runcmd:
  - [ sh, -c, "mkdir -p /mnt /opt/debs /opt/xr18; mount -o ro /dev/vdb /mnt; tar xzf /mnt/debs.tar.gz -C /opt/debs; DEBIAN_FRONTEND=noninteractive dpkg -i /opt/debs/*.deb >/tmp/dpkg.log 2>&1; tar xzf /mnt/app.tar.gz -C /opt/xr18; chmod +x /opt/xr18/rpi4-xr18-linux; echo APP_READY > /dev/ttyAMA0" ]
  - [ sh, -c, "modprobe virtio_gpu; cd /opt/xr18; XDG_RUNTIME_DIR=/tmp SDL_VIDEODRIVER=kmsdrm SDL_VIDEO_EGL_DRIVER=libEGL.so.1 SDL_VIDEO_GL_DRIVER=libGLESv2.so.2 XR_MIXER_IP=192.168.0.2 ./rpi4-xr18-linux >/tmp/xr18.log 2>&1 & echo APP_STARTED > /dev/ttyAMA0" ]
EOF
perl tools/miniiso9660.pl "$RUN/seed" "$RUN/seed.iso" >/dev/null
cp "$EDK2_VARS" "$RUN/vars.fd"

echo "booting Debian arm64 in QEMU; the meter viewer starts in about 3-4 minutes"
QEMU_BIN="$(winpath "$QEMU")"
"$QEMU_BIN" \
    -M virt -cpu max -m 2048 -smp 4 -accel tcg,thread=multi \
    -drive if=pflash,format=raw,unit=0,readonly=on,file="$(winpath "$EDK2_CODE")" \
    -drive if=pflash,format=raw,unit=1,file="$(winpath "$RUN/vars.fd")" \
    -drive if=virtio,file="$(winpath "$IMG")",format=qcow2,snapshot=on \
    -drive if=virtio,file="$(winpath "$RUN/seed.iso")",format=raw,readonly=on \
    -device virtio-gpu-pci,xres=1280,yres=720 \
    -nic "$NETDEV" \
    "$@"
