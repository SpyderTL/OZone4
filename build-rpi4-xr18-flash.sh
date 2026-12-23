#!/usr/bin/env bash
# Build the OZone4 rpi4-xr18-linux meter viewer (.NET 11 + MonoGame,
# linux-arm64 ELF) and copy it to the boot partition of the Raspberry Pi SD
# card. The card boots Raspberry Pi OS, so on the Pi the files are in
# /boot/xr18. On Windows the boot partition is drive D: (D:\xr18).
# Set BOOT_DIR to use another mount point.
set -e
cd "$(dirname "$0")"

export DOTNET_CLI_TELEMETRY_OPTOUT=1

DOTNET11="${DOTNET11:-$HOME/AppData/Local/ozone4-tools/dotnet11/dotnet.exe}"
if [ ! -x "$DOTNET11" ] && ! command -v "$DOTNET11" >/dev/null 2>&1; then
    echo "missing .NET 11 SDK; set DOTNET11=/path/to/dotnet"
    exit 1
fi

BOOT="${BOOT_DIR:-/d}"
if [ ! -f "$BOOT/config.txt" ] || [ ! -f "$BOOT/cmdline.txt" ]; then
    echo "$BOOT is not a Raspberry Pi boot partition (missing config.txt or cmdline.txt)"
    echo "insert the SD card or set BOOT_DIR=/path/to/boot"
    exit 1
fi

APP=build/rpi4-xr18-linux
mkdir -p "$APP"
rm -rf "$APP"/*

"$DOTNET11" publish src/rpi4-xr18-linux/rpi4-xr18-linux.csproj \
    -c Release -r linux-arm64 --self-contained true -o "$APP" >/dev/null
if [ ! -f "$APP/rpi4-xr18-linux" ]; then
    echo "missing $APP/rpi4-xr18-linux"
    exit 1
fi
echo "built $APP/rpi4-xr18-linux"

DEST="$BOOT/xr18"
mkdir -p "$DEST"
rm -rf "$DEST"/*
cp -r "$APP"/. "$DEST"/
if [ ! -f "$DEST/rpi4-xr18-linux" ]; then
    echo "missing $DEST/rpi4-xr18-linux"
    exit 1
fi
# Copy the on-Pi install script to the boot partition root with LF line endings.
sed 's/\r$//' install-rpi4-xr18.sh > "$BOOT/install-rpi4-xr18.sh"
sync
echo "copied $(du -sk "$APP" | cut -f1) KiB to $DEST (on the Pi: /boot/xr18)"
echo "copied $BOOT/install-rpi4-xr18.sh; on the Pi run: sudo bash /boot/install-rpi4-xr18.sh"
