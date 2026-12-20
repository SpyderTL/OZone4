#!/usr/bin/env bash
# Build the OZone4 Commodore 64 cartridge.
set -e
cd "$(dirname "$0")"

CC65="${CC65:-$HOME/AppData/Local/ozone4-tools/cc65}"
CA65="$CC65/bin/ca65.exe"
LD65="$CC65/bin/ld65.exe"

mkdir -p build build/prg
rm -f build/*.o build/payload.bin build/extra.bin build/extra2.bin build/low.bin build/block.bin build/cart.bin build/ozone4.crt build/prg/*.o build/prg.bin build/ozone4.prg

# 1. operating system image, linked to run at $4000
for f in ram screen keyboard objects lookup eval classes ints shell devices devices2 files; do
    "$CA65" --cpu 6502 -I src/c64 -o "build/$f.o" "src/c64/$f.s"
done
"$LD65" -C src/c64/ram.cfg -o build/payload.bin \
    build/ram.o build/screen.o build/keyboard.o build/objects.o build/lookup.o \
    build/eval.o build/classes.o build/ints.o build/shell.o build/devices.o build/devices2.o build/files.o

# 2. cartridge ROM that copies the image to RAM and starts it
"$CA65" --cpu 6502 -I src/c64 -o build/cart.o src/c64/cart.s
"$LD65" -C src/c64/cart.cfg -o build/cart.bin build/cart.o

# 3. VICE cartridge file
bash tools/mkcrt.sh build/cart.bin build/ozone4.crt OZone4

# 4. PRG build: all code and data in one block at $4000, heap at $A000.
for f in ram screen keyboard objects lookup eval classes ints shell devices devices2 files; do
    "$CA65" --cpu 6502 -D PRG_BUILD -I src/c64 -o "build/prg/$f.o" "src/c64/$f.s"
done
"$LD65" -C src/c64/prg.cfg -m build/prg.map -o build/prg.bin \
    build/prg/ram.o build/prg/screen.o build/prg/keyboard.o build/prg/objects.o build/prg/lookup.o \
    build/prg/eval.o build/prg/classes.o build/prg/ints.o build/prg/shell.o \
    build/prg/devices.o build/prg/devices2.o build/prg/files.o
printf '\000\100' > build/ozone4.prg
cat build/prg.bin >> build/ozone4.prg

program_size=$(stat -c %s build/prg.bin)
echo "payload: $(stat -c %s build/payload.bin) bytes"
echo "built build/ozone4.crt ($(stat -c %s build/ozone4.crt) bytes)"
echo "program: $program_size bytes, PRG free: $((24576 - program_size)) bytes"
echo "built build/ozone4.prg ($(stat -c %s build/ozone4.prg) bytes)"
