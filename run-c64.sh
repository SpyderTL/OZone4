#!/usr/bin/env bash
# Build the OZone4 Commodore 64 PRG image, put it on a D64 disk, mount the disk in VICE,
# and autostart the OS from drive 8.
# Extra arguments go to VICE, for example: ./run-c64.sh -warp
set -e
cd "$(dirname "$0")"

VICE="${VICE:-C:/Games/Commodore 64/GTK3VICE-3.7-win64/bin/x64sc.exe}"
C1541="${C1541:-$(dirname "$VICE")/c1541.exe}"
D64="$PWD/build/ozone4.d64"
CC65="${CC65:-$HOME/AppData/Local/ozone4-tools/cc65}"
CA65="$CC65/bin/ca65.exe"
LD65="$CC65/bin/ld65.exe"

mkdir -p build build/prg
rm -f build/prg/*.o build/prg.bin build/ozone4.prg

# PRG build: code starts at $0810 after the BASIC stub, heap at $A000.
for f in ram screen keyboard objects lookup eval classes ints shell devices devices2 files; do
    "$CA65" --cpu 6502 -D PRG_BUILD -I src/c64 -o "build/prg/$f.o" "src/c64/$f.s"
done
"$LD65" -C src/c64/prg.cfg -m build/prg.map -o build/prg.bin \
    build/prg/ram.o build/prg/screen.o build/prg/keyboard.o build/prg/objects.o build/prg/lookup.o \
    build/prg/eval.o build/prg/classes.o build/prg/ints.o build/prg/shell.o \
    build/prg/devices.o build/prg/devices2.o build/prg/files.o

# BASIC line 10 SYS 2064 at $0801, zeros up to $0810, then the program.
printf '\x01\x08\x0c\x08\x0a\x00\x9e\x20\x32\x30\x36\x34\x00\x00\x00' > build/ozone4.prg
truncate -s $((0x0810 - 0x0801 + 2)) build/ozone4.prg
cat build/prg.bin >> build/ozone4.prg

program_size=$(stat -c %s build/prg.bin)
prg_capacity=$((0x9a00 - 0x0810))
echo "program: $program_size bytes, PRG free: $((prg_capacity - program_size)) bytes"
echo "built build/ozone4.prg ($(stat -c %s build/ozone4.prg) bytes)"

rm -f "$D64"
"$C1541" -format "ozone4,oz" d64 "$(cygpath -m "$D64")" \
    -write "$(cygpath -m "$PWD/build/ozone4.prg")" ozone4.prg

D64_VICE="$(cygpath -m "$D64")"
exec "$VICE" -model newntsc -fs8 "$D64_VICE" -autostart "$D64_VICE" "$@"
