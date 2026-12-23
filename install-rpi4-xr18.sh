#!/bin/bash
# Install the OZone4 XR18 meter viewer on a Raspberry Pi 4 with Raspberry Pi OS.
# Run on the Pi as root, from the boot partition:
#   sudo bash /boot/install-rpi4-xr18.sh
# On Raspberry Pi OS Bookworm the boot partition is /boot/firmware.
set -e

if [ "$(id -u)" -ne 0 ]; then
    echo "run with sudo: sudo bash $0"
    exit 1
fi

HERE="$(cd "$(dirname "$0")" && pwd)"
APP_SRC="$HERE/xr18"
if [ ! -f "$APP_SRC/rpi4-xr18-linux" ]; then
    echo "missing $APP_SRC/rpi4-xr18-linux"
    echo "run build-rpi4-xr18-flash.sh on the PC first"
    exit 1
fi

# Copy the app from the boot partition to /opt/xr18.
APP=/opt/xr18
rm -rf "$APP"
mkdir -p "$APP"
cp -r "$APP_SRC"/. "$APP"/
chmod +x "$APP/rpi4-xr18-linux"
echo "installed app in $APP"

# SDL on KMS/DRM needs EGL, GLES, DRM, GBM and the Mesa DRI drivers.
echo "installing display libraries..."
if apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
        --no-install-recommends libegl1 libgles2 libdrm2 libgbm1 libgl1-mesa-dri; then
    echo "display libraries installed"
elif compgen -G "$HERE/xr18-debs/*.deb" >/dev/null 2>&1; then
    # Offline install: all needed .deb files are in xr18-debs next to this script.
    echo "apt failed; installing local packages from $HERE/xr18-debs"
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
        --no-install-recommends "$HERE"/xr18-debs/*.deb || \
        DEBIAN_FRONTEND=noninteractive dpkg -i "$HERE"/xr18-debs/*.deb || true
else
    echo "warning: apt failed; install libegl1 libgles2 libdrm2 libgbm1 libgl1-mesa-dri by hand"
fi

# List any library that is still missing.
missing="$( { ldd "$APP/libSDL2-2.0.so.0" 2>/dev/null || true; } | awk '/not found/ {print $1}' | sort -u | tr '\n' ' ')"
if [ -n "$missing" ]; then
    echo "warning: missing libraries: $missing"
fi

# SDL KMSDRM needs the full KMS driver (vc4-kms-v3d), not the old fkms overlay.
if [ -f /boot/firmware/config.txt ]; then
    BOOTCFG=/boot/firmware/config.txt
else
    BOOTCFG=/boot/config.txt
fi
NEED_REBOOT=0
if [ -f "$BOOTCFG" ]; then
    if grep -q '^dtoverlay=vc4-fkms-v3d' "$BOOTCFG"; then
        sed -i 's/^dtoverlay=vc4-fkms-v3d/#&/' "$BOOTCFG"
        NEED_REBOOT=1
    fi
    if ! grep -q '^dtoverlay=vc4-kms-v3d' "$BOOTCFG"; then
        printf '\n# OZone4 XR18 meter viewer: KMS driver for SDL KMSDRM\ndtoverlay=vc4-kms-v3d\n' >> "$BOOTCFG"
        NEED_REBOOT=1
    fi
    if [ "$NEED_REBOOT" = 1 ]; then
        echo "changed $BOOTCFG: using dtoverlay=vc4-kms-v3d"
    fi
fi

# Start the viewer at boot and restart it if it stops.
cat > /etc/systemd/system/rpi4-xr18.service <<'EOF'
[Unit]
Description=OZone4 XR18 meter viewer
After=network-online.target
Wants=network-online.target
Conflicts=getty@tty1.service

[Service]
Type=simple
User=root
WorkingDirectory=/opt/xr18
Environment=XR_MIXER_IP=192.168.0.2
Environment=XDG_RUNTIME_DIR=/run/xr18
Environment=SDL_VIDEODRIVER=kmsdrm
Environment=SDL_VIDEO_EGL_DRIVER=libEGL.so.1
Environment=SDL_VIDEO_GL_DRIVER=libGLESv2.so.2
RuntimeDirectory=xr18
ExecStart=/opt/xr18/rpi4-xr18-linux
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable rpi4-xr18.service

# Stop any copy that was started by hand, so the service can take the display.
pkill -x rpi4-xr18-linux 2>/dev/null || true
sleep 1

if [ "$NEED_REBOOT" = 1 ]; then
    echo "boot config changed; reboot the Pi: sudo reboot"
    echo "the viewer starts on the HDMI screen after the reboot"
else
    systemctl restart rpi4-xr18.service || true
    sleep 3
    systemctl --no-pager status rpi4-xr18.service || true
    echo "log: journalctl -u rpi4-xr18 -b"
fi
