#!/usr/bin/env bash
# Build the OZone4 Commodore 64 cartridge.
set -e
cd "$(dirname "$0")"

CC65="${CC65:-$HOME/AppData/Local/ozone4-tools/cc65}"
CA65="$CC65/bin/ca65.exe"
LD65="$CC65/bin/ld65.exe"

mkdir -p build
rm -f build/*.o build/payload.bin build/cart.bin build/ozone4.crt

# 1. operating system image, linked to run at $4000
for f in ram screen keyboard objects lookup eval classes ints shell devices devices2; do
    "$CA65" --cpu 6502 -I src/c64 -o "build/$f.o" "src/c64/$f.s"
done
"$LD65" -C src/c64/ram.cfg -o build/payload.bin \
    build/ram.o build/screen.o build/keyboard.o build/objects.o build/lookup.o \
    build/eval.o build/classes.o build/ints.o build/shell.o build/devices.o build/devices2.o
# pad the image to the full 8K cartridge bank
dd if=/dev/zero bs=1 count=$((8192 - $(stat -c %s build/payload.bin))) status=none \
    | tr '\0' '\377' >> build/payload.bin

# 2. cartridge ROM that copies the image to RAM and starts it
"$CA65" --cpu 6502 -I src/c64 -o build/cart.o src/c64/cart.s
"$LD65" -C src/c64/cart.cfg -o build/cart.bin build/cart.o

# 3. VICE cartridge file
bash tools/mkcrt.sh build/cart.bin build/ozone4.crt OZone4

echo "payload: $(stat -c %s build/payload.bin) bytes"
echo "built build/ozone4.crt ($(stat -c %s build/ozone4.crt) bytes)"
