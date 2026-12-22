; OZone4 - x86-64 platform layer.
; COM1 serial, VGA text console (80x25), PS/2 keyboard, serial input,
; RDTSC clock, reset/shutdown and simple input translation.

%include "defs.inc"

%define COM1        0x3F8
%define CON_COLS    80
%define CON_ROWS    25
%define VGA_TEXT    0xB8000


; ---------------------------------------------------------------
; Initialization.
platform_init:
    PROLOG
    call serial_init
    call vga_save_palette
    call vga_save_font
    call console_clear
    call usb_init
    EPILOG

serial_init:
    push rax
    push rdx
    mov dx, COM1+1
    xor al, al
    out dx, al
    mov dx, COM1+3
    mov al, 0x80
    out dx, al
    mov dx, COM1+0
    mov al, 1
    out dx, al
    mov dx, COM1+1
    xor al, al
    out dx, al
    mov dx, COM1+3
    mov al, 3
    out dx, al
    mov dx, COM1+2
    mov al, 0xC7
    out dx, al
    mov dx, COM1+4
    mov al, 0x0B
    out dx, al
    pop rdx
    pop rax
    ret

; rdi = character.  Blocking write to COM1.
uart_putc:
    push rax
    push rdx
    mov eax, edi
    mov ah, al
.wait:
    mov dx, COM1+5
    in al, dx
    test al, 0x20
    jz .wait
    mov dx, COM1
    mov al, ah
    out dx, al
    pop rdx
    pop rax
    ret

; Returns rax = character 0..255, or -1 when no byte is ready.
uart_getc:
    push rdx
    mov dx, COM1+5
    in al, dx
    test al, 1
    jz .none
    mov dx, COM1
    in al, dx
    movzx rax, al
    pop rdx
    ret
.none:
    mov rax, -1
    pop rdx
    ret

; ---------------------------------------------------------------
; VGA text console.
vga_update_cursor:
    push rax
    push rdx
    mov rax, [con_y]
    imul rax, rax, CON_COLS
    add rax, [con_x]
    push rax
    mov rdx, 0x3D4
    mov al, 0x0F
    out dx, al
    mov rdx, 0x3D5
    pop rax
    push rax
    out dx, al
    mov rdx, 0x3D4
    mov al, 0x0E
    out dx, al
    mov rdx, 0x3D5
    pop rax
    shr rax, 8
    out dx, al
    pop rdx
    pop rax
    ret

; Copy the saved text cells to VGA text memory.
console_redraw_text:
    push rax
    push rcx
    push rsi
    push rdi
    lea rsi, [text_cells]
    mov rdi, VGA_TEXT
    mov rcx, CON_COLS*CON_ROWS
.loop:
    mov al, [rsi]
    mov ah, 0x07
    mov [rdi], ax
    inc rsi
    add rdi, 2
    dec rcx
    jnz .loop
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

console_clear:
    push rax
    push rcx
    push rdi
    lea rdi, [text_cells]
    mov rcx, CON_COLS*CON_ROWS
    mov al, ' '
    rep stosb
    mov qword [con_x], 0
    mov qword [con_y], 0
    cmp qword [gfx_mode], 0
    jne .done
    call console_redraw_text
    call vga_update_cursor
.done:
    pop rdi
    pop rcx
    pop rax
    ret

console_newline:
    push rax
    push rcx
    push rsi
    push rdi
    mov qword [con_x], 0
    inc qword [con_y]
    cmp qword [con_y], CON_ROWS
    jb .no_scroll
    lea rdi, [text_cells]
    lea rsi, [text_cells + CON_COLS]
    mov rcx, CON_COLS*(CON_ROWS-1)
    rep movsb
    lea rdi, [text_cells + CON_COLS*(CON_ROWS-1)]
    mov rcx, CON_COLS
    mov al, ' '
    rep stosb
    mov qword [con_y], CON_ROWS-1
.no_scroll:
    cmp qword [gfx_mode], 0
    jne .done
    call console_redraw_text
    call vga_update_cursor
.done:
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

; rdi = character (ASCII / CR).
console_write:
    push rbx
    push rcx
    push r12
    mov r12, rdi
    cmp r12d, 13
    jne .ser
    mov edi, 13
    call uart_putc
    mov edi, 10
    call uart_putc
    jmp .vga
.ser:
    mov edi, r12d
    call uart_putc
.vga:
    cmp r12d, 13
    je cw_newline
    cmp r12d, 0x20
    jb cw_done
    cmp r12d, 0x7e
    ja cw_done
    mov rax, [con_x]
    cmp rax, CON_COLS
    jb .room
    call console_newline
.room:
    mov rax, [con_y]
    imul rax, rax, CON_COLS
    add rax, [con_x]
    lea rcx, [text_cells]
    mov [rcx + rax], r12b
    cmp qword [gfx_mode], 0
    jne .no_vga
    mov rdi, VGA_TEXT
    lea rdi, [rdi + rax*2]
    mov byte [rdi], r12b
    mov byte [rdi+1], 0x07
.no_vga:
    inc qword [con_x]
    cmp qword [gfx_mode], 0
    jne .check_wrap
    call vga_update_cursor
.check_wrap:
    cmp qword [con_x], CON_COLS
    jne cw_done
cw_newline:
    call console_newline
cw_done:
    pop r12
    pop rcx
    pop rbx
    ret

console_backspace:
    push rax
    push rdi
    mov rax, [con_x]
    test rax, rax
    jnz .dec
    cmp qword [con_y], 0
    je .done
    dec qword [con_y]
    mov qword [con_x], CON_COLS-1
    jmp .erase
.dec:
    dec qword [con_x]
.erase:
    mov rax, [con_y]
    imul rax, rax, CON_COLS
    add rax, [con_x]
    lea rcx, [text_cells]
    mov byte [rcx + rax], ' '
    cmp qword [gfx_mode], 0
    jne .serial
    mov rdi, VGA_TEXT
    lea rdi, [rdi + rax*2]
    mov byte [rdi], ' '
    mov byte [rdi+1], 0x07
.serial:
    mov edi, 8
    call uart_putc
    mov edi, ' '
    call uart_putc
    mov edi, 8
    call uart_putc
    cmp qword [gfx_mode], 0
    jne .done
    call vga_update_cursor
.done:
    pop rdi
    pop rax
    ret

; ---------------------------------------------------------------
; PS/2 keyboard poll.  Returns eax = character or -1.
ps2_poll:
    push rbx
    push rcx
    in al, 0x64
    test al, 1
    jz .none
    in al, 0x60
    movzx ebx, al
    cmp bl, 0xE0
    je .prefix
    cmp bl, 0xE1
    je .none
    mov rcx, [ps2_ext]
    mov qword [ps2_ext], 0
    test bl, 0x80
    jnz .release
    cmp bl, 0x01
    je .stop
    test rcx, rcx
    jnz .ext_make
    cmp bl, 0x2A
    je .shift_on
    cmp bl, 0x36
    je .shift_on
    cmp bl, 0x0E
    je .del
    cmp bl, 0x0F
    je .tab
    cmp bl, 0x1C
    je .cr
    cmp bl, 0x39
    je .space
    cmp bl, 0x80
    jae .none
    mov rcx, [shift_state]
    lea rax, [rel sc_lower]
    test rcx, rcx
    jz .lookup
    lea rax, [rel sc_upper]
.lookup:
    movzx eax, byte [rax + rbx]
    test eax, eax
    jz .none
    pop rcx
    pop rbx
    ret
.prefix:
    mov qword [ps2_ext], 1
    jmp .none
.release:
    cmp bl, 0xAA
    je .shift_off
    cmp bl, 0xB6
    je .shift_off
    jmp .none
.shift_on:
    mov qword [shift_state], 1
    jmp .none
.shift_off:
    mov qword [shift_state], 0
    jmp .none
.ext_make:
    cmp bl, 0x48
    je .up
    cmp bl, 0x50
    je .down
    cmp bl, 0x01
    je .stop
    jmp .none
.up:
    mov eax, KEY_UP
    jmp .ret
.down:
    mov eax, KEY_UP_FWD
    jmp .ret
.stop:
    mov eax, KEY_STOP
    jmp .ret
.del:
    mov eax, 0x7f
    jmp .ret
.tab:
    mov eax, 9
    jmp .ret
.cr:
    mov eax, 13
    jmp .ret
.space:
    mov eax, ' '
    jmp .ret
.none:
    mov eax, -1
.ret:
    pop rcx
    pop rbx
    ret

; Returns rax = input key code, or KEY_NONE.
platform_keyboard_poll:
    PROLOG
    call usb_poll
    mov rax, [in_count]
    test rax, rax
    jz .try_ps2
    mov rcx, [in_head]
    lea rax, [rel in_buf]
    movzx eax, byte [rax + rcx]
    inc rcx
    and rcx, 63
    mov [in_head], rcx
    dec qword [in_count]
    EPILOG
.try_ps2:
    call ps2_poll
    cmp eax, -1
    jne .ret
    call uart_getc
    cmp eax, -1
    je .none
    cmp eax, 13
    je .ret
    cmp eax, 10
    je .cr
    cmp eax, 8
    je .del
    cmp eax, 127
    je .del
    cmp eax, 27
    je .stop
    cmp eax, 9
    je .ret
    cmp eax, 0x20
    jb .none
    cmp eax, 0x7f
    jae .none
    jmp .ret
.cr:
    mov eax, 13
    jmp .ret
.del:
    mov eax, 0x7f
    jmp .ret
.stop:
    mov eax, KEY_STOP
    jmp .ret
.none:
    mov eax, KEY_NONE
.ret:
    EPILOG

; Push one input code into the queue (not used by PS/2 direct path, kept
; for compatibility with platform code that calls input_push).
input_push:
    push rax
    push rcx
    push rdx
    mov rax, [in_count]
    cmp rax, 64
    jae .done
    mov rcx, [in_tail]
    mov rdx, rdi
    lea rax, [rel in_buf]
    mov byte [rax + rcx], dl
    inc rcx
    and rcx, 63
    mov [in_tail], rcx
    inc qword [in_count]
.done:
    pop rdx
    pop rcx
    pop rax
    ret

; ---------------------------------------------------------------
; Clock and power.
platform_ticks:
    rdtsc
    shl rdx, 32
    or rax, rdx
    shr rax, 8
    and eax, 0x7fff
    ret

platform_reset:
    mov dx, 0xCF9
    mov al, 0x06
    out dx, al
    mov dx, 0x64
    mov al, 0xFE
    out dx, al
.hang:
    cli
    hlt
    jmp .hang

platform_shutdown:
    mov dx, 0x604
    mov ax, 0x2000
    out dx, ax
    mov dx, 0xB004
    out dx, ax
    mov dx, 0x4004
    out dx, ax
.hang:
    cli
    hlt
    jmp .hang

; Switch VGA registers.  rdi = table (misc, seq[5], crtc[25], gc[9], ac[21]).
vga_set_mode:
    push rax
    push rbx
    push rdx
    push r12
    mov r12, rdi
    mov dx, 0x3C2
    mov al, [r12]
    out dx, al
    inc r12
    xor ebx, ebx
.seq:
    mov dx, 0x3C4
    mov al, bl
    out dx, al
    inc dx
    mov al, [r12 + rbx]
    out dx, al
    inc rbx
    cmp rbx, 5
    jb .seq
    add r12, 5
    mov dx, 0x3D4
    mov al, 0x11
    out dx, al
    inc dx
    in al, dx
    and al, 0x7F
    out dx, al
    xor ebx, ebx
.crtc:
    mov dx, 0x3D4
    mov al, bl
    out dx, al
    inc dx
    mov al, [r12 + rbx]
    out dx, al
    inc rbx
    cmp rbx, 25
    jb .crtc
    add r12, 25
    xor ebx, ebx
.gc:
    mov dx, 0x3CE
    mov al, bl
    out dx, al
    inc dx
    mov al, [r12 + rbx]
    out dx, al
    inc rbx
    cmp rbx, 9
    jb .gc
    add r12, 9
    xor ebx, ebx
.ac:
    mov dx, 0x3DA
    in al, dx
    mov dx, 0x3C0
    mov al, bl
    out dx, al
    mov al, [r12 + rbx]
    out dx, al
    inc rbx
    cmp rbx, 21
    jb .ac
    mov dx, 0x3DA
    in al, dx
    mov dx, 0x3C0
    mov al, 0x20
    out dx, al
    pop r12
    pop rdx
    pop rbx
    pop rax
    ret

; Save the 256-entry VGA DAC palette into RAM.
vga_save_palette:
    push rax
    push rcx
    push rdx
    push rdi
    mov dx, 0x3C7
    xor al, al
    out dx, al
    mov dx, 0x3C9
    lea rdi, [vga_palette]
    mov rcx, 256*3
.loop:
    in al, dx
    mov [rdi], al
    inc rdi
    dec rcx
    jnz .loop
    pop rdi
    pop rdx
    pop rcx
    pop rax
    ret

; Save the 8 KB text font from VGA plane 2 into RAM.
vga_save_font:
    push rax
    push rcx
    push rdx
    push rsi
    push rdi
    ; Sequencer: extended memory on, odd/even off, chain4 off.
    mov dx, 0x3C4
    mov al, 4
    out dx, al
    inc dx
    mov al, 0x06
    out dx, al
    ; GC: read map select = plane 2.
    mov dx, 0x3CE
    mov al, 4
    out dx, al
    inc dx
    mov al, 2
    out dx, al
    ; GC: read mode 0, write mode 0, odd/even off.
    mov dx, 0x3CE
    mov al, 5
    out dx, al
    inc dx
    xor al, al
    out dx, al
    ; GC: map A0000-AFFFF.
    mov dx, 0x3CE
    mov al, 6
    out dx, al
    inc dx
    mov al, 0x04
    out dx, al
    mov rsi, 0xA0000
    lea rdi, [font_backup]
    mov rcx, 8192
    rep movsb
    lea rdi, [vga_mode3]
    call vga_set_mode
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rax
    ret

; Put the graphics controller in plane-2 write setup at A0000.
vga_font_plane2_setup:
    push rax
    push rdx
    ; Sequencer: map mask = plane 2 only.
    mov dx, 0x3C4
    mov al, 2
    out dx, al
    inc dx
    mov al, 0x04
    out dx, al
    ; Sequencer: extended memory on, odd/even off, chain4 off.
    mov dx, 0x3C4
    mov al, 4
    out dx, al
    inc dx
    mov al, 0x06
    out dx, al
    ; GC: reset set/reset, enable set/reset, data rotate, bit mask.
    mov dx, 0x3CE
    mov al, 0
    out dx, al
    inc dx
    xor al, al
    out dx, al
    mov dx, 0x3CE
    mov al, 1
    out dx, al
    inc dx
    xor al, al
    out dx, al
    mov dx, 0x3CE
    mov al, 3
    out dx, al
    inc dx
    xor al, al
    out dx, al
    mov dx, 0x3CE
    mov al, 8
    out dx, al
    inc dx
    mov al, 0xFF
    out dx, al
    ; GC: read/write mode 0, odd/even off.
    mov dx, 0x3CE
    mov al, 5
    out dx, al
    inc dx
    xor al, al
    out dx, al
    ; GC: map A0000-AFFFF.
    mov dx, 0x3CE
    mov al, 6
    out dx, al
    inc dx
    mov al, 0x04
    out dx, al
    pop rdx
    pop rax
    ret

; Restore the text font and text mode registers.
vga_restore_font:
    push rax
    push rcx
    push rdx
    push rsi
    push rdi
    lea rdi, [vga_mode3]
    call vga_set_mode
    call vga_font_plane2_setup
    lea rsi, [font_backup]
    mov rdi, 0xA0000
    mov rcx, 8192
    rep movsb
    lea rdi, [vga_mode3]
    call vga_set_mode
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rax
    ret

; Prepare planar registers for direct 640x480 16-color drawing.
vga_mode12_setup:
    push rax
    push rdx
    ; Sequencer: extended memory, odd/even off, chain4 off.
    mov dx, 0x3C4
    mov al, 4
    out dx, al
    inc dx
    mov al, 0x06
    out dx, al
    ; Sequencer: map mask all planes.
    mov dx, 0x3C4
    mov al, 2
    out dx, al
    inc dx
    mov al, 0x0F
    out dx, al
    ; GC: set/reset value 0, set/reset enable 0, rotate 0.
    mov dx, 0x3CE
    mov al, 0
    out dx, al
    inc dx
    xor al, al
    out dx, al
    mov dx, 0x3CE
    mov al, 1
    out dx, al
    inc dx
    xor al, al
    out dx, al
    mov dx, 0x3CE
    mov al, 3
    out dx, al
    inc dx
    xor al, al
    out dx, al
    ; GC: read/write mode 0, bit mask 0xFF, map A0000-AFFF graphics.
    mov dx, 0x3CE
    mov al, 5
    out dx, al
    inc dx
    xor al, al
    out dx, al
    mov dx, 0x3CE
    mov al, 8
    out dx, al
    inc dx
    mov al, 0xFF
    out dx, al
    mov dx, 0x3CE
    mov al, 6
    out dx, al
    inc dx
    mov al, 0x05
    out dx, al
    pop rdx
    pop rax
    ret

; ---------------------------------------------------------------
; Bochs PCI VGA / VBE support.
; rdi = bus, rsi = device, rdx = function, rcx = offset.
; Returns eax = PCI config dword.
pci_read32:
    mov eax, edi
    shl eax, 16
    mov r10d, esi
    shl r10d, 11
    or eax, r10d
    mov r10d, edx
    shl r10d, 8
    or eax, r10d
    or eax, ecx
    and eax, 0xFFFFFFFC
    or eax, 0x80000000
    mov dx, 0xCF8
    out dx, eax
    mov dx, 0xCFC
    in eax, dx
    ret

; rdi = bus, rsi = device, rdx = function, rcx = offset, r8d = value.
pci_write32:
    mov eax, edi
    shl eax, 16
    mov r10d, esi
    shl r10d, 11
    or eax, r10d
    mov r10d, edx
    shl r10d, 8
    or eax, r10d
    or eax, ecx
    and eax, 0xFFFFFFFC
    or eax, 0x80000000
    mov dx, 0xCF8
    out dx, eax
    mov dx, 0xCFC
    mov eax, r8d
    out dx, eax
    ret

; Find the Bochs PCI VGA device (1234:1111) and enable memory space.
; Returns rax = BAR0 framebuffer address, or 0 when not found.
bochs_pci_find:
    PROLOG
    xor r12d, r12d
.slot:
    xor edi, edi
    mov esi, r12d
    xor edx, edx
    xor ecx, ecx
    call pci_read32
    cmp eax, 0x11111234
    je .found
    inc r12d
    cmp r12d, 32
    jb .slot
    xor eax, eax
    EPILOG
.found:
    xor edi, edi
    mov esi, r12d
    xor edx, edx
    mov ecx, 0x10
    call pci_read32
    and eax, 0xFFFFFFF0
    test eax, eax
    jz .none
    mov r13d, eax
    xor edi, edi
    mov esi, r12d
    xor edx, edx
    mov ecx, 0x04
    call pci_read32
    or eax, 0x00000003
    mov r8d, eax
    xor edi, edi
    mov esi, r12d
    xor edx, edx
    mov ecx, 0x04
    call pci_write32
    mov eax, r13d
    EPILOG
.none:
    xor eax, eax
    EPILOG

; rdi = register index, rsi = value.
bochs_vbe_write:
    mov dx, 0x1CE
    mov ax, di
    out dx, ax
    mov dx, 0x1CF
    mov ax, si
    out dx, ax
    ret

; rdi = register index. Returns eax = value.
bochs_vbe_read:
    mov dx, 0x1CE
    mov ax, di
    out dx, ax
    mov dx, 0x1CF
    in ax, dx
    movzx eax, ax
    ret

bochs_vbe_disable:
    mov dx, 0x1CE
    mov ax, 4
    out dx, ax
    mov dx, 0x1CF
    xor ax, ax
    out dx, ax
    ret

; Turn off Bochs VBE when it is the active graphics mode.
bochs_leave_if_active:
    cmp qword [gfx_mode], 4
    jne .done
    call bochs_vbe_disable
.done:
    ret

; rdi = colour index. Returns eax = 32-bit XRGB pixel value.
bochs_color_pixel:
    movzx eax, dil
    lea r10, [rax + rax*2]
    lea rcx, [vga_palette]
    movzx eax, byte [rcx + r10]
    movzx r8d, byte [rcx + r10 + 1]
    movzx r9d, byte [rcx + r10 + 2]
    mov ecx, eax
    shl eax, 2
    shr ecx, 4
    or eax, ecx
    shl eax, 16
    mov ecx, r8d
    shl r8d, 2
    shr ecx, 4
    or r8d, ecx
    shl r8d, 8
    or eax, r8d
    mov ecx, r9d
    shl r9d, 2
    shr ecx, 4
    or r9d, ecx
    or eax, r9d
    ret

; Activate the Bochs PCI VGA device in 1920x1080 32-bit mode.
; Returns rax = 0 on success, -1 when the device is not available.
bochs_gfx_enable:
    PROLOG
    cmp qword [gfx_mode], 4
    je .ok
    call bochs_pci_find
    test rax, rax
    jz .fail
    mov r12, rax
    mov edi, 0
    call bochs_vbe_read
    cmp eax, 0xFFFF
    je .fail
    cmp eax, 0xB0C0
    jb .fail
    mov [bochs_fb_addr], r12
    call bochs_vbe_disable
    mov edi, 1
    mov esi, 1920
    call bochs_vbe_write
    mov edi, 2
    mov esi, 1080
    call bochs_vbe_write
    mov edi, 3
    mov esi, 32
    call bochs_vbe_write
    mov edi, 6
    mov esi, 1920
    call bochs_vbe_write
    mov edi, 7
    mov esi, 1080
    call bochs_vbe_write
    mov edi, 4
    mov esi, 0x41
    call bochs_vbe_write
    mov qword [bochs_w], 1920
    mov qword [bochs_h], 1080
    mov qword [gfx_mode], 4
    xor edi, edi
    call gfx_clear
.ok:
    xor eax, eax
    EPILOG
.fail:
    mov rax, -1
    EPILOG

; Switch to a 256x256, 256-color linear (chain-4) mode and clear the screen.
gfx_enter_modeq:
    PROLOG
    cmp qword [gfx_mode], 3
    je .done
    call bochs_leave_if_active
    lea rdi, [vga_modeq]
    call vga_set_mode
    mov qword [gfx_mode], 3
    xor edi, edi
    call gfx_clear
.done:
    EPILOG

; Switch to VGA mode 12h (640x480, 16 colors) and clear the screen.
gfx_enter_mode12:
    PROLOG
    cmp qword [gfx_mode], 2
    je .done
    call bochs_leave_if_active
    lea rdi, [vga_mode12]
    call vga_set_mode
    mov qword [gfx_mode], 2
    xor edi, edi
    call gfx_clear
.done:
    EPILOG

gfx_enable:
    PROLOG
    cmp qword [gfx_mode], 1
    je .done
    call bochs_leave_if_active
    lea rdi, [vga_mode13]
    call vga_set_mode
    mov qword [gfx_mode], 1
    lea rsi, [gfx_buf]
    mov rdi, 0xA0000
    mov rcx, 320*200
    rep movsb
.done:
    EPILOG

gfx_disable:
    PROLOG
    cmp qword [gfx_mode], 0
    je .done
    call bochs_leave_if_active
    call vga_restore_font
    mov qword [gfx_mode], 0
    call console_redraw_text
    call vga_update_cursor
.done:
    EPILOG

; rdi = colour index.
gfx_clear:
    push rax
    push rcx
    push rdx
    push rsi
    push rdi
    mov eax, edi
    and eax, 0xFF
    cmp qword [gfx_mode], 4
    je .bochs
    cmp qword [gfx_mode], 2
    je .mode12
    cmp qword [gfx_mode], 3
    je .modeq
    lea rdi, [gfx_buf]
    mov rcx, 320*200
    rep stosb
    cmp qword [gfx_mode], 0
    je .done
    lea rsi, [gfx_buf]
    mov rdi, 0xA0000
    mov rcx, 320*200
    rep movsb
    jmp .done
.modeq:
    lea rdi, [gfx_buf_q]
    mov rcx, 256*256
    rep stosb
    lea rsi, [gfx_buf_q]
    mov rdi, 0xA0000
    mov rcx, 256*256
    rep movsb
    jmp .done
.bochs:
    mov edi, eax
    call bochs_color_pixel
    mov r8d, eax
    mov rdi, [bochs_fb_addr]
    mov rcx, [bochs_w]
    imul rcx, [bochs_h]
    mov eax, r8d
    rep stosd
    jmp .done
.mode12:
    mov r9, rax
    call vga_mode12_setup
    xor r10d, r10d
.plane:
    mov ecx, r10d
    mov eax, 1
    shl eax, cl
    mov r11d, eax
    mov dx, 0x3C4
    mov al, 2
    out dx, al
    inc dx
    mov al, r11b
    out dx, al
    mov rax, r9
    mov ecx, r10d
    shr rax, cl
    and eax, 1
    neg eax
    mov rdi, 0xA0000
    mov rcx, 640*480/8
    rep stosb
    inc r10d
    cmp r10d, 4
    jb .plane
    ; All planes again, set/reset enabled for pixel writes.
    mov dx, 0x3C4
    mov al, 2
    out dx, al
    inc dx
    mov al, 0x0F
    out dx, al
    mov dx, 0x3CE
    mov al, 1
    out dx, al
    inc dx
    mov al, 0x0F
    out dx, al
.done:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rax
    ret

; rdi = x, rsi = y, rdx = colour.  Returns rax = 0, or -1 out of bounds.
gfx_plot:
    cmp qword [gfx_mode], 4
    je .bochs
    cmp qword [gfx_mode], 2
    je .mode12
    cmp qword [gfx_mode], 3
    je .modeq
    cmp rdi, 320
    jae .fail
    cmp rsi, 200
    jae .fail
    mov rax, rsi
    imul rax, rax, 320
    add rax, rdi
    lea rcx, [gfx_buf]
    mov [rcx + rax], dl
    cmp qword [gfx_mode], 0
    je .ok
    mov rcx, 0xA0000
    mov [rcx + rax], dl
.ok:
    xor eax, eax
    ret
.mode12:
    cmp rdi, 640
    jae .fail
    cmp rsi, 480
    jae .fail
    mov r8d, edx
    and r8d, 0x0F
    mov r9, rsi
    imul r9, r9, 80
    mov rax, rdi
    shr rax, 3
    add r9, rax
    mov rcx, rdi
    and rcx, 7
    mov r10d, 0x80
    shr r10d, cl
    mov r11, 0xA0000
    mov al, [r11 + r9]      ; load latches
    mov dx, 0x3CE
    mov al, 8
    out dx, al
    inc dx
    mov al, r10b
    out dx, al
    mov dx, 0x3CE
    mov al, 0
    out dx, al
    inc dx
    mov al, r8b
    out dx, al
    mov byte [r11 + r9], 0
    xor eax, eax
    ret
.modeq:
    cmp rdi, 256
    jae .fail
    cmp rsi, 256
    jae .fail
    mov rax, rsi
    shl rax, 8
    add rax, rdi
    lea rcx, [gfx_buf_q]
    mov [rcx + rax], dl
    mov rcx, 0xA0000
    mov [rcx + rax], dl
    xor eax, eax
    ret
.bochs:
    cmp rdi, [bochs_w]
    jae .fail
    cmp rsi, [bochs_h]
    jae .fail
    mov r11, rsi
    imul r11, [bochs_w]
    add r11, rdi
    shl r11, 2
    mov rdi, rdx
    call bochs_color_pixel
    mov rcx, [bochs_fb_addr]
    mov [rcx + r11], eax
    xor eax, eax
    ret
.fail:
    mov rax, -1
    ret

align 8
vga_mode13:
    db 0x63
    db 0x03,0x01,0x0F,0x00,0x0E
    db 0x5F,0x4F,0x50,0x82,0x54,0x80,0xBF,0x1F,0x00,0x41,0x00,0x00,0x00,0x00,0x00,0x00,0x9C,0x0E,0x8F,0x28,0x40,0x96,0xB9,0xA3,0xFF
    db 0x00,0x00,0x00,0x00,0x00,0x40,0x05,0x0F,0xFF
    db 0x00,0x01,0x02,0x03,0x04,0x05,0x06,0x07,0x08,0x09,0x0A,0x0B,0x0C,0x0D,0x0E,0x0F,0x41,0x00,0x0F,0x00,0x00
vga_modeq:
    db 0x63
    db 0x03,0x01,0x0F,0x00,0x0E
    db 0x5F,0x3F,0x40,0x82,0x4A,0x9A,0x23,0xB2,0x00,0x61,0x00,0x00,0x00,0x00,0x00,0x00,0x0A,0xAC,0xFF,0x20,0x40,0x07,0x1A,0xE3,0xFF
    db 0x00,0x00,0x00,0x00,0x00,0x40,0x05,0x0F,0xFF
    db 0x00,0x01,0x02,0x03,0x04,0x05,0x06,0x07,0x08,0x09,0x0A,0x0B,0x0C,0x0D,0x0E,0x0F,0x41,0x00,0x0F,0x00,0x00
vga_mode12:
    db 0xE3
    db 0x03,0x01,0x0F,0x00,0x06
    db 0x5F,0x4F,0x50,0x82,0x54,0x80,0x0B,0x3E,0x00,0x40,0x00,0x00,0x00,0x00,0x00,0x00,0xEA,0x8C,0xDF,0x28,0x00,0xE7,0x04,0xE3,0xFF
    db 0x00,0x00,0x00,0x00,0x00,0x00,0x05,0x0F,0xFF
    db 0x00,0x01,0x02,0x03,0x04,0x05,0x14,0x07,0x38,0x39,0x3A,0x3B,0x3C,0x3D,0x3E,0x3F,0x01,0x00,0x0F,0x00,0x00
vga_mode3:
    db 0x67
    db 0x03,0x00,0x03,0x00,0x02
    db 0x5F,0x4F,0x50,0x82,0x55,0x81,0xBF,0x1F,0x00,0x4F,0x0D,0x0E,0x00,0x00,0x00,0x01,0x9C,0x8E,0x8F,0x28,0x1F,0x96,0xB9,0xA3,0xFF
    db 0x00,0x00,0x00,0x00,0x00,0x10,0x0E,0x0F,0xFF
    db 0x00,0x01,0x02,0x03,0x04,0x05,0x14,0x07,0x38,0x39,0x3A,0x3B,0x3C,0x3D,0x3E,0x3F,0x0C,0x00,0x0F,0x08,0x00
align 16
sc_lower:
    db 0x00,0x1B,0x31,0x32,0x33,0x34,0x35,0x36,0x37,0x38,0x39,0x30,0x2D,0x3D,0x7F,0x09
    db 0x71,0x77,0x65,0x72,0x74,0x79,0x75,0x69,0x6F,0x70,0x5B,0x5D,0x0D,0x00,0x61,0x73
    db 0x64,0x66,0x67,0x68,0x6A,0x6B,0x6C,0x3B,0x27,0x60,0x00,0x5C,0x7A,0x78,0x63,0x76
    db 0x62,0x6E,0x6D,0x2C,0x2E,0x2F,0x00,0x2A,0x00,0x20,0x00,0x00,0x00,0x00,0x00,0x00
    times 64 db 0
sc_upper:
    db 0x00,0x1B,0x21,0x40,0x23,0x24,0x25,0x5E,0x26,0x2A,0x28,0x29,0x5F,0x2B,0x7F,0x09
    db 0x51,0x57,0x45,0x52,0x54,0x59,0x55,0x49,0x4F,0x50,0x7B,0x7D,0x0D,0x00,0x41,0x53
    db 0x44,0x46,0x47,0x48,0x4A,0x4B,0x4C,0x3A,0x22,0x7E,0x00,0x7C,0x5A,0x58,0x43,0x56
    db 0x42,0x4E,0x4D,0x3C,0x3E,0x3F,0x00,0x2A,0x00,0x20,0x00,0x00,0x00,0x00,0x00,0x00
    times 64 db 0

align 8
con_x:          resq 1
con_y:          resq 1
shift_state:    resq 1
ps2_ext:        resq 1
in_head:        resq 1
in_tail:        resq 1
in_count:       resq 1
in_buf:         resb 64
gfx_mode:       resq 1
text_cells:     resb 80*25
gfx_buf:        resb 320*200
gfx_buf_q:      resb 256*256
font_backup:    resb 8192
vga_palette:    resb 768
bochs_fb_addr:  resq 1
bochs_w:        resq 1
bochs_h:        resq 1
