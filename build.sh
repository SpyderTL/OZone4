#!/usr/bin/env bash
# Build the OZone4 Commodore 64 PRG image and Raspberry Pi 1 kernel image.
set -e
cd "$(dirname "$0")"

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

# Raspberry Pi 1 (ARMv6) raw kernel loaded by the firmware at 0x8000.
ARM_BIN="${ARM_BIN:-$HOME/AppData/Local/ozone4-tools/arm/xpack-arm-none-eabi-gcc-13.2.1-1.1/bin}"
mkdir -p build/rpi
rm -f build/rpi/*.o build/kernel.elf build/kernel.img build/kernel-qemu.elf build/kernel-qemu.img
for f in platform usb core classes handlers pi_classes net; do
    "$ARM_BIN/arm-none-eabi-as" -march=armv6 -I src/rpi -o "build/rpi/$f.o" "src/rpi/$f.s"
done
"$ARM_BIN/arm-none-eabi-ld" -T src/rpi/kernel.ld -o build/kernel.elf \
    build/rpi/platform.o build/rpi/usb.o build/rpi/core.o \
    build/rpi/classes.o build/rpi/handlers.o build/rpi/pi_classes.o build/rpi/net.o
"$ARM_BIN/arm-none-eabi-objcopy" -O binary build/kernel.elf build/kernel.img
echo "built build/kernel.img ($(stat -c %s build/kernel.img) bytes)"

# QEMU's raspi1ap machine loads a raw kernel at 0x10000 instead of 0x8000.
"$ARM_BIN/arm-none-eabi-ld" -T src/rpi/kernel-qemu.ld -o build/kernel-qemu.elf \
    build/rpi/platform.o build/rpi/usb.o build/rpi/core.o \
    build/rpi/classes.o build/rpi/handlers.o build/rpi/pi_classes.o build/rpi/net.o
"$ARM_BIN/arm-none-eabi-objcopy" -O binary build/kernel-qemu.elf build/kernel-qemu.img
echo "built build/kernel-qemu.img ($(stat -c %s build/kernel-qemu.img) bytes)"

# Raspberry Pi 4 (BCM2711, Cortex-A72 AArch64) raw kernel loaded at 0x80000.
AARCH64_BIN="${AARCH64_BIN:-$HOME/AppData/Local/ozone4-tools/aarch64/xpack-aarch64-none-elf-gcc-13.2.1-1.1/bin}"
mkdir -p build/rpi4
rm -f build/rpi4/*.o build/kernel8.elf build/kernel8.img
for f in platform usb core classes handlers pi4_classes net genet; do
    "$AARCH64_BIN/aarch64-none-elf-as" -I src/rpi4 -o "build/rpi4/$f.o" "src/rpi4/$f.s"
done
"$AARCH64_BIN/aarch64-none-elf-ld" -T src/rpi4/kernel8.ld -o build/kernel8.elf \
    build/rpi4/platform.o build/rpi4/usb.o build/rpi4/core.o \
    build/rpi4/classes.o build/rpi4/handlers.o build/rpi4/pi4_classes.o build/rpi4/net.o build/rpi4/genet.o
"$AARCH64_BIN/aarch64-none-elf-objcopy" -O binary build/kernel8.elf build/kernel8.img
echo "built build/kernel8.img ($(stat -c %s build/kernel8.img) bytes)"

# Raspberry Pi 4 standalone XR18 meter viewer image.
mkdir -p build/rpi4-xr18
rm -f build/rpi4-xr18/*.o build/rpi4-xr18.elf build/rpi4-xr18.img
for f in kernel genet; do
    "$AARCH64_BIN/aarch64-none-elf-as" -I src/rpi4-xr18 -o "build/rpi4-xr18/$f.o" "src/rpi4-xr18/$f.s"
done
"$AARCH64_BIN/aarch64-none-elf-ld" -T src/rpi4/kernel8.ld -o build/rpi4-xr18.elf \
    build/rpi4-xr18/kernel.o build/rpi4-xr18/genet.o
"$AARCH64_BIN/aarch64-none-elf-objcopy" -O binary build/rpi4-xr18.elf build/rpi4-xr18.img
echo "built build/rpi4-xr18.img ($(stat -c %s build/rpi4-xr18.img) bytes)"

# Raspberry Pi 4 Linux XR18 meter viewer (.NET 11 + MonoGame, linux-arm64 ELF).
DOTNET11="${DOTNET11:-$HOME/AppData/Local/ozone4-tools/dotnet11/dotnet.exe}"
mkdir -p build/rpi4-xr18-linux
rm -rf build/rpi4-xr18-linux/*
DOTNET_CLI_TELEMETRY_OPTOUT=1 "$DOTNET11" publish src/rpi4-xr18-linux/rpi4-xr18-linux.csproj \
    -c Release -r linux-arm64 --self-contained true -o build/rpi4-xr18-linux
if [ ! -f build/rpi4-xr18-linux/rpi4-xr18-linux ]; then
    echo "missing build/rpi4-xr18-linux/rpi4-xr18-linux"
    exit 1
fi
echo "built build/rpi4-xr18-linux/rpi4-xr18-linux (ELF, $(du -sk build/rpi4-xr18-linux | cut -f1) KiB with runtime)"

# x86-64 bare-metal PC image: 512-byte boot sector plus flat kernel at 0x10000.
NASM="${NASM:-$HOME/AppData/Local/ozone4-tools/nasm/nasm-2.16.03/nasm.exe}"
mkdir -p build/x64
rm -f build/x64/*.bin build/x64.img build/x64/kernel.bin
"$NASM" -w-zeroing -f bin -I src/x64 -o build/x64/boot.bin src/x64/boot.asm
"$NASM" -w-zeroing -f bin -I src/x64 -o build/x64/kernel.bin src/x64/kernel.asm
kernel_size=$(stat -c %s build/x64/kernel.bin)
kernel_sectors=$(( (kernel_size + 511) / 512 ))
truncate -s $((kernel_sectors * 512)) build/x64/kernel.bin
# Patch the kernel sector count into the boot sector at offset 500.
b1=$(printf '%02x' $((kernel_sectors & 255)))
b2=$(printf '%02x' $(((kernel_sectors >> 8) & 255)))
printf "\\x${b1}\\x${b2}" | dd of=build/x64/boot.bin bs=1 seek=500 conv=notrunc status=none
cat build/x64/boot.bin build/x64/kernel.bin > build/x64.img
echo "built build/x64.img ($(stat -c %s build/x64.img) bytes, kernel $kernel_size bytes)"

# x86 (32-bit 386 protected mode) bare-metal PC image.
mkdir -p build/x86
rm -f build/x86/*.bin build/x86.img
"$NASM" -w-zeroing -f bin -I src/x86 -o build/x86/boot.bin src/x86/boot.asm
"$NASM" -w-zeroing -f bin -I src/x86 -o build/x86/kernel.bin src/x86/kernel.asm
x86_kernel_size=$(stat -c %s build/x86/kernel.bin)
x86_kernel_sectors=$(( (x86_kernel_size + 511) / 512 ))
truncate -s $((x86_kernel_sectors * 512)) build/x86/kernel.bin
b1=$(printf '%02x' $((x86_kernel_sectors & 255)))
b2=$(printf '%02x' $(((x86_kernel_sectors >> 8) & 255)))
cp build/x86/boot.bin build/x86/boot_patched.bin
printf "\\x${b1}\\x${b2}" | dd of=build/x86/boot_patched.bin bs=1 seek=500 conv=notrunc status=none
cat build/x86/boot_patched.bin build/x86/kernel.bin > build/x86.img
echo "built build/x86.img ($(stat -c %s build/x86.img) bytes, kernel $x86_kernel_size bytes)"

# 8086 (16-bit real mode) bare-metal IBM PC AT image.
mkdir -p build/8086
rm -f build/8086/*.bin build/8086.img
"$NASM" -w-zeroing -f bin -I src/8086 -o build/8086/boot.bin src/8086/boot.asm
"$NASM" -w-zeroing -f bin -I src/8086 -o build/8086/kernel.bin src/8086/kernel.asm
pc8086_kernel_size=$(stat -c %s build/8086/kernel.bin)
pc8086_kernel_sectors=$(( (pc8086_kernel_size + 511) / 512 ))
truncate -s $((pc8086_kernel_sectors * 512)) build/8086/kernel.bin
b1=$(printf '%02x' $((pc8086_kernel_sectors & 255)))
b2=$(printf '%02x' $(((pc8086_kernel_sectors >> 8) & 255)))
cp build/8086/boot.bin build/8086/boot_patched.bin
printf "\\x${b1}\\x${b2}" | dd of=build/8086/boot_patched.bin bs=1 seek=500 conv=notrunc status=none
cat build/8086/boot_patched.bin build/8086/kernel.bin > build/8086.img
echo "built build/8086.img ($(stat -c %s build/8086.img) bytes, kernel $pc8086_kernel_size bytes)"
