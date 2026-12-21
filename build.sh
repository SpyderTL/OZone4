#!/usr/bin/env bash
# Build the OZone4 Commodore 64 cartridge and/or PRG image.
# Usage: ./build.sh [all|cartridge|prg]   (default: all)
set -e
cd "$(dirname "$0")"

TARGET="${1:-all}"
case "$TARGET" in
    all|cartridge|prg) ;;
    *) echo "usage: $0 [all|cartridge|prg]" >&2; exit 2 ;;
esac

CC65="${CC65:-$HOME/AppData/Local/ozone4-tools/cc65}"
CA65="$CC65/bin/ca65.exe"
LD65="$CC65/bin/ld65.exe"

mkdir -p build build/prg

if [ "$TARGET" != "prg" ]; then
    rm -f build/*.o build/payload.bin build/extra.bin build/extra2.bin build/low.bin build/block.bin build/cart.bin build/ozone4.crt
fi
if [ "$TARGET" != "cartridge" ]; then
    rm -f build/prg/*.o build/prg.bin build/ozone4.prg
fi

# Cartridge build.
if [ "$TARGET" != "prg" ]; then
    # 1. operating system image, linked to run at $4000
    for f in ram screen keyboard objects lookup eval classes ints shell devices devices2 files; do
        "$CA65" --cpu 6502 -I src/c64 -o "build/$f.o" "src/c64/$f.s"
    done
    "$LD65" -C src/c64/ram.cfg -o build/payload.bin \
        build/ram.o build/screen.o build/keyboard.o build/objects.o build/lookup.o \
        build/eval.o build/classes.o build/ints.o build/shell.o build/devices.o build/devices2.o build/files.o

    # 2. compress the RAM image segments and build the cartridge ROM
    if command -v node >/dev/null 2>&1; then
        PACK_CMD=node
    else
        PACK_CMD="$FREEBUFF_BUN"
    fi
    "$PACK_CMD" tools/pack.js
    "$CA65" --cpu 6502 -I src/c64 -I . -o build/cart.o src/c64/cart.s
    "$LD65" -C src/c64/cart.cfg -o build/cart.bin build/cart.o

    # 3. VICE cartridge file
    bash tools/mkcrt.sh build/cart.bin build/ozone4.crt OZone4

    echo "payload: $(stat -c %s build/payload.bin) bytes"
    echo "built build/ozone4.crt ($(stat -c %s build/ozone4.crt) bytes)"
fi

# PRG build: code starts at $0810 after the BASIC stub, heap at $A000.
if [ "$TARGET" != "cartridge" ]; then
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
    prg_capacity=$((0x7800 - 0x0810))
    echo "program: $program_size bytes, PRG free: $((prg_capacity - program_size)) bytes"
    echo "built build/ozone4.prg ($(stat -c %s build/ozone4.prg) bytes)"
fi
