; OZone4 - x86-64 BIOS boot sector.
; Loads kernel.bin from LBA 1 (raw disk image) to 0x10000, enables A20,
; enters 32-bit protected mode and jumps to the kernel.

BITS 16
ORG 0x7C00

start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    sti
    mov [boot_drive], dl

    mov si, msg_loading
    call print_z

    mov ax, [kernel_sectors]
    mov [remaining], ax
    mov word [dap+2], 64
    mov word [dap+4], 0
    mov word [dap+6], 0x1000
    mov dword [dap+8], 1
    mov dword [dap+12], 0
    mov word [load_seg], 0x1000
    mov dword [cur_lba], 1

read_loop:
    mov ax, [remaining]
    test ax, ax
    jz loaded
    cmp ax, 64
    jbe .chunk
    mov ax, 64
.chunk:
    mov [dap+2], ax
    movzx ebx, ax
    mov eax, [cur_lba]
    mov [dap+8], eax
    push bx
    mov dl, [boot_drive]
    mov si, dap
    mov ah, 0x42
    int 0x13
    pop bx
    jc disk_error
    mov ax, [remaining]
    sub ax, bx
    mov [remaining], ax
    add [cur_lba], ebx
    adc dword [cur_lba+4], 0
    mov ax, bx
    shl ax, 5
    add [load_seg], ax
    mov ax, [load_seg]
    mov [dap+6], ax
    jmp read_loop

loaded:
    ; Enable A20 through the fast A20 gate.
    in al, 0x92
    or al, 2
    and al, 0xFD
    out 0x92, al

    cli
    lgdt [gdt_desc]
    mov eax, cr0
    or eax, 1
    mov cr0, eax
    jmp dword 0x08:pm_entry

disk_error:
    mov si, msg_error
    call print_z
    jmp hang

print_z:
    pusha
.next:
    lodsb
    test al, al
    jz .done
    mov ah, 0x0E
    mov bh, 0
    int 0x10
    jmp .next
.done:
    popa
    ret

hang:
    cli
    hlt
    jmp hang

BITS 32
pm_entry:
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax
    mov esp, 0x7C00
    jmp 0x00010000

align 8
gdt:
    dq 0
    dq 0x00CF9A000000FFFF       ; 0x08 32-bit code
    dq 0x00CF92000000FFFF       ; 0x10 data
gdt_end:
gdt_desc:
    dw gdt_end - gdt - 1
    dd gdt

msg_loading: db "OZone4 x86-64 boot...", 13, 10, 0
msg_error:   db "Disk read error", 13, 10, 0

boot_drive:  db 0
remaining:   dw 0
load_seg:    dw 0
cur_lba:     dd 1
             dd 0
align 4
dap:
    db 0x10, 0
    dw 64
    dw 0
    dw 0x1000
    dq 1

times 500-($-$$) db 0
kernel_sectors: dw 0
times 510-($-$$) db 0
dw 0xAA55
