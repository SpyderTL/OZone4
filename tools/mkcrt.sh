#!/usr/bin/env bash
# Wrap a 16K cartridge ROM image in a VICE .crt file.
# Usage: mkcrt.sh <rom.bin> <out.crt> <name>
set -e

rom="$1"
out="$2"
name="${3:-OZone4}"

size=$(stat -c %s "$rom")
if [ "$size" -ne 16384 ]; then
    echo "error: $rom is $size bytes, need 16384" >&2
    exit 1
fi

{
    # 64-byte CRT header, multi-byte fields are high byte first
    printf 'C64 CARTRIDGE   '
    printf '\x00\x00\x00\x40'      # header length
    printf '\x01\x00'              # CRT version 1.0
    printf '\x00\x00'              # hardware type: normal cartridge
    printf '\x00\x00'              # EXROM, GAME: 16K game cartridge
    printf '\x00'                  # hardware revision
    printf '\x00\x00\x00\x00\x00'  # reserved
    printf '%s' "$name"
    for ((i = ${#name}; i < 32; i++)); do printf '\x00'; done

    # CHIP packet: one 16K ROM at $8000
    printf 'CHIP'
    printf '\x00\x00\x40\x10'      # packet length 16 + 16384
    printf '\x00\x00'              # chip type: ROM
    printf '\x00\x00'              # bank 0
    printf '\x80\x00'              # load address $8000
    printf '\x40\x00'              # image size 16384
    dd if="$rom" status=none
} > "$out"
