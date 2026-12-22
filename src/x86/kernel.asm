; OZone4 - x86 (386) bare-metal kernel.
; Assembled as a flat binary loaded at 0x10000 in 32-bit flat protected mode.

BITS 32
ORG 0x10000

%include "defs.inc"

start32:
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax
    mov esp, 0x7C00

    call platform_init
    call core_init
    call shell_run
.hang:
    cli
    hlt
    jmp .hang

%include "platform.asm"
%include "core.asm"
%include "classes.asm"
%include "handlers.asm"
%include "x86_classes.asm"
