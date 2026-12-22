; OZone4 - 8086 IBM PC AT BIOS boot sector.
; Loads kernel.bin from LBA 1 (raw disk image) to 1000:0000 using BIOS
; CHS reads, then jumps there. Uses 16-bit 8086 instructions only.

CPU 8086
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

    ; Ask the BIOS for drive geometry: sectors per track and head count.
    mov ah, 0x08
    mov dl, [boot_drive]
    xor bx, bx
    xor di, di
    mov es, di
    int 0x13
    jc .geometry_fail
    mov al, cl
    and al, 0x3F
    test al, al
    jnz .have_spt
    mov al, 63
.have_spt:
    mov [spt], al
    mov al, dh
    inc al
    mov [heads], al
    jmp .geometry_done
.geometry_fail:
    mov byte [spt], 18
    mov byte [heads], 2
.geometry_done:
    mov ax, [kernel_sectors]
    test ax, ax
    jz disk_error
    mov [remaining], ax
    mov word [load_off], 0
    mov byte [cur_cyl], 0
    mov byte [cur_head], 0
    mov byte [cur_sec], 2

read_loop:
    mov ax, [remaining]
    test ax, ax
    jz loaded
    mov ax, 0x1000
    mov es, ax
    mov bx, [load_off]
    mov ax, 0x0201            ; read one sector
    mov ch, [cur_cyl]
    mov cl, [cur_sec]
    mov dh, [cur_head]
    mov dl, [boot_drive]
    int 0x13
    jc disk_error
    add word [load_off], 512
    jc disk_error
    dec word [remaining]
    ; Advance CHS to the next sector.
    inc byte [cur_sec]
    mov al, [cur_sec]
    cmp al, [spt]
    jbe read_loop
    mov byte [cur_sec], 1
    inc byte [cur_head]
    mov al, [cur_head]
    cmp al, [heads]
    jb read_loop
    mov byte [cur_head], 0
    inc byte [cur_cyl]
    jmp read_loop

loaded:
    cli
    mov dl, [boot_drive]
    jmp 0x1000:0x0000

disk_error:
    mov si, msg_error
    call print_z
hang:
    cli
    hlt
    jmp hang

print_z:
    push ax
    push bx
    push si
.next:
    lodsb
    test al, al
    jz .done
    mov ah, 0x0E
    mov bx, 0x0007
    int 0x10
    jmp .next
.done:
    pop si
    pop bx
    pop ax
    ret

msg_error:   db "OZone4 8086 disk read error", 13, 10, 0

boot_drive:  db 0
spt:         db 0
heads:       db 0
remaining:   dw 0
load_off:    dw 0
cur_cyl:     db 0
cur_head:    db 0
cur_sec:     db 0

times 500-($-$$) db 0
kernel_sectors: dw 0
times 510-($-$$) db 0
dw 0xAA55
