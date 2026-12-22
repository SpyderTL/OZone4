; OZone4 - x86-64 bare-metal kernel.
; Assembled as a flat binary loaded at 0x10000.  Starts in 32-bit protected
; mode from the boot sector, sets up paging/long mode, then runs the core.

BITS 32
ORG 0x10000

default rel

%include "defs.inc"


start32:
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax
    mov esp, 0x7F000
    lgdt [gdt_desc64]

    ; Build identity page tables: 4 GiB with 2 MiB pages.
    mov eax, pml4
    mov dword [eax], pdpt + 3
    mov eax, pdpt
    mov edx, pd + 3
    mov ecx, 4
.fill_pdpt:
    mov dword [eax], edx
    mov dword [eax+4], 0
    add eax, 8
    add edx, 4096
    dec ecx
    jnz .fill_pdpt
    mov eax, pd
    mov edx, 0x83
    mov ecx, 2048
.fill_pd:
    mov dword [eax], edx
    mov dword [eax+4], 0
    add eax, 8
    add edx, 0x200000
    dec ecx
    jnz .fill_pd

    ; Enable PAE.
    mov eax, cr4
    or eax, 1 << 5
    mov cr4, eax
    mov eax, pml4
    mov cr3, eax

    ; Enable long mode in EFER.
    mov ecx, 0xC0000080
    rdmsr
    or eax, 1 << 8
    wrmsr

    ; Enable paging and protected mode.
    mov eax, cr0
    or eax, 0x80000000
    mov cr0, eax
    jmp dword 0x08:start64

BITS 64
start64:
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax
    mov rsp, STACK_TOP

    call platform_init
    call core_init
    call shell_run
.hang:
    hlt
    jmp .hang

align 8
gdt64:
    dq 0
    dq 0x00AF9A000000FFFF       ; 0x08 64-bit code
    dq 0x00CF92000000FFFF       ; 0x10 data
gdt64_end:
gdt_desc64:
    dw gdt64_end - gdt64 - 1
    dd gdt64

align 4096
pml4:   resb 4096
pdpt:   resb 4096
pd:     resb 4096*4

%include "platform.asm"
%include "core.asm"
%include "classes.asm"
%include "x64_classes.asm"
%include "handlers.asm"
%include "e1000.asm"
%include "usb.asm"
%include "net.asm"
