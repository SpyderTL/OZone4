; OZone4 - 8086 IBM PC AT bare-metal kernel.
; Assembled as a flat binary. Loaded by the boot sector at 1000:0000 in
; 16-bit real mode. Code runs in segment 1000, data in segment 2000, stack
; in segment 3000. All pointers are near 16-bit offsets in the data segment.

CPU 8086
BITS 16

%include "defs.inc"

section .text vstart=0 align=1

start:
    cli
    cld

    ; Copy the initialized data section from CS:data_image to DS=2000:0000.
    mov ax, 0x1000
    mov ds, ax
    mov ax, 0x2000
    mov es, ax
    mov si, data_image
    xor di, di
    mov cx, (data_total_size + 1) / 2
    rep movsw

    mov ax, 0x2000
    mov ds, ax
    mov ax, 0x2000
    mov es, ax
    mov ax, 0x3000
    mov ss, ax
    mov sp, 0xFFFE

    call platform_init
    call core_init
    call shell_run
.hang:
    hlt
    jmp .hang

%include "platform.asm"
%include "core.asm"
%include "classes.asm"
%include "handlers.asm"
%include "8086_classes.asm"

align 2
data_image:
%include "data.asm"
