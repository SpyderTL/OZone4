; OZone4 - x86 (32-bit) platform layer.
; COM1 serial, VGA text console (80x25), PS/2 keyboard, PIT clock,
; VGA/Bochs graphics modes, reset/shutdown.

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
    EPILOG

serial_init:
    push eax
    push edx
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
    pop edx
    pop eax
    ret

; eax = character.  Blocking write to COM1.
uart_putc:
    push eax
    push edx
    mov ah, al
.wait:
    mov dx, COM1+5
    in al, dx
    test al, 0x20
    jz .wait
    mov dx, COM1
    mov al, ah
    out dx, al
    pop edx
    pop eax
    ret

; Returns eax = character 0..255, or -1 when no byte is ready.
uart_getc:
    push edx
    mov dx, COM1+5
    in al, dx
    test al, 1
    jz .none
    mov dx, COM1
    in al, dx
    movzx eax, al
    pop edx
    ret
.none:
    mov eax, -1
    pop edx
    ret

; ---------------------------------------------------------------
; VGA text console.
vga_update_cursor:
    push eax
    push edx
    mov eax, [con_y]
    imul eax, eax, CON_COLS
    add eax, [con_x]
    movzx eax, ax
    push eax
    mov dx, 0x3D4
    mov al, 0x0F
    out dx, al
    mov dx, 0x3D5
    pop eax
    push eax
    out dx, al
    mov dx, 0x3D4
    mov al, 0x0E
    out dx, al
    mov dx, 0x3D5
    pop eax
    shr eax, 8
    out dx, al
    pop edx
    pop eax
    ret

; Copy the saved text cells to VGA text memory.
console_redraw_text:
    push eax
    push ecx
    push esi
    push edi
    mov esi, text_cells
    mov edi, VGA_TEXT
    mov ecx, CON_COLS*CON_ROWS
.loop:
    mov al, [esi]
    mov ah, 0x07
    mov [edi], ax
    inc esi
    add edi, 2
    dec ecx
    jnz .loop
    pop edi
    pop esi
    pop ecx
    pop eax
    ret

console_clear:
    push eax
    push ecx
    push edi
    mov edi, text_cells
    mov ecx, CON_COLS*CON_ROWS
    mov al, ' '
    rep stosb
    mov dword [con_x], 0
    mov dword [con_y], 0
    cmp dword [gfx_mode], 0
    jne .done
    call console_redraw_text
    call vga_update_cursor
.done:
    pop edi
    pop ecx
    pop eax
    ret

console_newline:
    push eax
    push ecx
    push esi
    push edi
    mov dword [con_x], 0
    inc dword [con_y]
    cmp dword [con_y], CON_ROWS
    jb .no_scroll
    mov edi, text_cells
    mov esi, text_cells + CON_COLS
    mov ecx, CON_COLS*(CON_ROWS-1)
    rep movsb
    mov edi, text_cells + CON_COLS*(CON_ROWS-1)
    mov ecx, CON_COLS
    mov al, ' '
    rep stosb
    mov dword [con_y], CON_ROWS-1
.no_scroll:
    cmp dword [gfx_mode], 0
    jne .done
    call console_redraw_text
    call vga_update_cursor
.done:
    pop edi
    pop esi
    pop ecx
    pop eax
    ret

; eax = character (ASCII / CR).
console_write:
    PROLOG
    mov edi, eax
    cmp edi, 13
    jne .ser
    mov eax, 13
    call uart_putc
    mov eax, 10
    call uart_putc
    jmp .vga
.ser:
    mov eax, edi
    call uart_putc
.vga:
    cmp edi, 13
    je cw_newline
    cmp edi, 0x20
    jb cw_done
    cmp edi, 0x7e
    ja cw_done
    mov eax, [con_x]
    cmp eax, CON_COLS
    jb .room
    call console_newline
.room:
    mov eax, [con_y]
    imul eax, eax, CON_COLS
    add eax, [con_x]
    mov esi, text_cells
    mov edx, edi
    mov [esi + eax], dl
    cmp dword [gfx_mode], 0
    jne .no_vga
    mov esi, VGA_TEXT
    lea esi, [esi + eax*2]
    mov [esi], dl
    mov byte [esi+1], 0x07
.no_vga:
    inc dword [con_x]
    cmp dword [gfx_mode], 0
    jne .check_wrap
    call vga_update_cursor
.check_wrap:
    cmp dword [con_x], CON_COLS
    jne cw_done
cw_newline:
    call console_newline
cw_done:
    EPILOG

console_backspace:
    push eax
    push ecx
    push esi
    push edi
    mov eax, [con_x]
    test eax, eax
    jnz .dec
    cmp dword [con_y], 0
    je .done
    dec dword [con_y]
    mov dword [con_x], CON_COLS-1
    jmp .erase
.dec:
    dec dword [con_x]
.erase:
    mov eax, [con_y]
    imul eax, eax, CON_COLS
    add eax, [con_x]
    mov esi, text_cells
    mov byte [esi + eax], ' '
    cmp dword [gfx_mode], 0
    jne .serial
    mov esi, VGA_TEXT
    lea esi, [esi + eax*2]
    mov byte [esi], ' '
    mov byte [esi+1], 0x07
.serial:
    mov eax, 8
    call uart_putc
    mov eax, ' '
    call uart_putc
    mov eax, 8
    call uart_putc
    cmp dword [gfx_mode], 0
    jne .done
    call vga_update_cursor
.done:
    pop edi
    pop esi
    pop ecx
    pop eax
    ret

; ---------------------------------------------------------------
; PS/2 keyboard poll.  Returns eax = character or -1.
ps2_poll:
    PROLOG
    in al, 0x64
    test al, 1
    jz .none
    in al, 0x60
    movzx ebx, al
    cmp bl, 0xE0
    je .prefix
    cmp bl, 0xE1
    je .none
    mov ecx, [ps2_ext]
    mov dword [ps2_ext], 0
    test bl, 0x80
    jnz .release
    cmp bl, 0x01
    je .stop
    test ecx, ecx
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
    mov ecx, [shift_state]
    mov eax, sc_lower
    test ecx, ecx
    jz .lookup
    mov eax, sc_upper
.lookup:
    movzx eax, byte [eax + ebx]
    test eax, eax
    jz .none
    EPILOG
.prefix:
    mov dword [ps2_ext], 1
    jmp .none
.release:
    cmp bl, 0xAA
    je .shift_off
    cmp bl, 0xB6
    je .shift_off
    jmp .none
.shift_on:
    mov dword [shift_state], 1
    jmp .none
.shift_off:
    mov dword [shift_state], 0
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
    EPILOG

; Returns eax = input key code, or KEY_NONE.
platform_keyboard_poll:
    PROLOG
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

; Push one input code into the queue.
; eax = code.
input_push:
    push eax
    push ecx
    push edx
    mov eax, [in_count]
    cmp eax, 64
    jae .done
    mov ecx, [in_tail]
    mov edx, eax
    mov eax, edi
    mov [in_buf + ecx], al
    inc ecx
    and ecx, 63
    mov [in_tail], ecx
    inc dword [in_count]
.done:
    pop edx
    pop ecx
    pop eax
    ret

; ---------------------------------------------------------------
; Clock and power.  PIT channel 0 free-running counter.
platform_ticks:
    push edx
    mov al, 0
    out 0x43, al
    in al, 0x40
    mov dl, al
    in al, 0x40
    mov dh, al
    movzx eax, dx
    and eax, 0x7fff
    pop edx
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

; Switch VGA registers.  eax = table (misc, seq[5], crtc[25], gc[9], ac[21]).
vga_set_mode:
    PROLOG
    mov edi, eax
    mov dx, 0x3C2
    mov al, [edi]
    out dx, al
    inc edi
    xor ebx, ebx
.seq:
    mov dx, 0x3C4
    mov eax, ebx
    out dx, al
    inc dx
    mov al, [edi + ebx]
    out dx, al
    inc ebx
    cmp ebx, 5
    jb .seq
    add edi, 5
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
    mov eax, ebx
    out dx, al
    inc dx
    mov al, [edi + ebx]
    out dx, al
    inc ebx
    cmp ebx, 25
    jb .crtc
    add edi, 25
    xor ebx, ebx
.gc:
    mov dx, 0x3CE
    mov eax, ebx
    out dx, al
    inc dx
    mov al, [edi + ebx]
    out dx, al
    inc ebx
    cmp ebx, 9
    jb .gc
    add edi, 9
    xor ebx, ebx
.ac:
    mov dx, 0x3DA
    in al, dx
    mov dx, 0x3C0
    mov eax, ebx
    out dx, al
    mov al, [edi + ebx]
    out dx, al
    inc ebx
    cmp ebx, 21
    jb .ac
    mov dx, 0x3DA
    in al, dx
    mov dx, 0x3C0
    mov al, 0x20
    out dx, al
    EPILOG

; Save the 256-entry VGA DAC palette into RAM.
vga_save_palette:
    push eax
    push ecx
    push edx
    push edi
    mov dx, 0x3C7
    xor al, al
    out dx, al
    mov dx, 0x3C9
    mov edi, vga_palette
    mov ecx, 256*3
.loop:
    in al, dx
    mov [edi], al
    inc edi
    dec ecx
    jnz .loop
    pop edi
    pop edx
    pop ecx
    pop eax
    ret

; Save the 8 KB text font from VGA plane 2 into RAM.
vga_save_font:
    PROLOG
    mov dx, 0x3C4
    mov al, 4
    out dx, al
    inc dx
    mov al, 0x06
    out dx, al
    mov dx, 0x3CE
    mov al, 4
    out dx, al
    inc dx
    mov al, 2
    out dx, al
    mov dx, 0x3CE
    mov al, 5
    out dx, al
    inc dx
    xor al, al
    out dx, al
    mov dx, 0x3CE
    mov al, 6
    out dx, al
    inc dx
    mov al, 0x04
    out dx, al
    mov esi, 0xA0000
    mov edi, font_backup
    mov ecx, 8192
    rep movsb
    mov eax, vga_mode3
    call vga_set_mode
    EPILOG

; Put the graphics controller in plane-2 write setup at A0000.
vga_font_plane2_setup:
    push eax
    push edx
    mov dx, 0x3C4
    mov al, 2
    out dx, al
    inc dx
    mov al, 0x04
    out dx, al
    mov dx, 0x3C4
    mov al, 4
    out dx, al
    inc dx
    mov al, 0x06
    out dx, al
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
    mov dx, 0x3CE
    mov al, 5
    out dx, al
    inc dx
    xor al, al
    out dx, al
    mov dx, 0x3CE
    mov al, 6
    out dx, al
    inc dx
    mov al, 0x04
    out dx, al
    pop edx
    pop eax
    ret

; Restore the text font and text mode registers.
vga_restore_font:
    PROLOG
    mov eax, vga_mode3
    call vga_set_mode
    call vga_font_plane2_setup
    mov esi, font_backup
    mov edi, 0xA0000
    mov ecx, 8192
    rep movsb
    mov eax, vga_mode3
    call vga_set_mode
    EPILOG

; Prepare planar registers for direct 640x480 16-color drawing.
vga_mode12_setup:
    push eax
    push edx
    mov dx, 0x3C4
    mov al, 4
    out dx, al
    inc dx
    mov al, 0x06
    out dx, al
    mov dx, 0x3C4
    mov al, 2
    out dx, al
    inc dx
    mov al, 0x0F
    out dx, al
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
    pop edx
    pop eax
    ret

; ---------------------------------------------------------------
; PCI and Bochs VGA / VBE support.
; eax = bus, edx = device, ecx = function, ebx = offset.  Returns eax.
pci_read32:
    PROLOG
    mov edi, eax
    mov esi, edx
    mov ebp, ecx
    mov eax, edi
    shl eax, 16
    mov ecx, esi
    shl ecx, 11
    or eax, ecx
    mov ecx, ebp
    shl ecx, 8
    or eax, ecx
    or eax, ebx
    and eax, 0xFFFFFFFC
    or eax, 0x80000000
    mov dx, 0xCF8
    out dx, eax
    mov dx, 0xCFC
    in eax, dx
    EPILOG

; eax = bus, edx = device, ecx = function, ebx = offset, [esp+20] = value.
pci_write32:
    PROLOG
    mov edi, eax
    mov esi, edx
    mov ebp, ecx
    mov eax, edi
    shl eax, 16
    mov ecx, esi
    shl ecx, 11
    or eax, ecx
    mov ecx, ebp
    shl ecx, 8
    or eax, ecx
    or eax, ebx
    and eax, 0xFFFFFFFC
    or eax, 0x80000000
    mov dx, 0xCF8
    out dx, eax
    mov eax, [esp + 20]
    mov dx, 0xCFC
    out dx, eax
    EPILOG

; Find the Bochs PCI VGA device (1234:1111) and enable memory space.
; Returns eax = BAR0 framebuffer address, or 0 when not found.
bochs_pci_find:
    PROLOG
    xor ebp, ebp
.slot:
    xor eax, eax
    mov edx, ebp
    xor ecx, ecx
    xor ebx, ebx
    call pci_read32
    cmp eax, 0x11111234
    je .found
    inc ebp
    cmp ebp, 32
    jb .slot
    xor eax, eax
    EPILOG
.found:
    xor eax, eax
    mov edx, ebp
    xor ecx, ecx
    mov ebx, 0x10
    call pci_read32
    and eax, 0xFFFFFFF0
    test eax, eax
    jz .none
    mov edi, eax
    xor eax, eax
    mov edx, ebp
    xor ecx, ecx
    mov ebx, 0x04
    call pci_read32
    or eax, 0x00000003
    push eax
    xor eax, eax
    mov edx, ebp
    xor ecx, ecx
    mov ebx, 0x04
    call pci_write32
    add esp, 4
    mov eax, edi
    EPILOG
.none:
    xor eax, eax
    EPILOG

; eax = register index, edx = value.
bochs_vbe_write:
    mov dx, 0x1CE
    out dx, ax
    mov dx, 0x1CF
    mov eax, edx
    out dx, ax
    ret

; eax = register index. Returns eax = value.
bochs_vbe_read:
    mov dx, 0x1CE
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

bochs_leave_if_active:
    cmp dword [gfx_mode], 4
    jne .done
    call bochs_vbe_disable
.done:
    ret

; eax = colour index. Returns eax = 32-bit XRGB pixel value.
bochs_color_pixel:
    push edi
    push esi
    movzx eax, al
    lea eax, [eax + eax*2]
    mov ecx, vga_palette
    movzx edx, byte [ecx + eax]
    movzx edi, byte [ecx + eax + 1]
    movzx esi, byte [ecx + eax + 2]
    push ecx
    mov ecx, edx
    shl edx, 2
    shr ecx, 4
    or edx, ecx
    shl edx, 16
    mov ecx, edi
    shl edi, 2
    shr ecx, 4
    or edi, ecx
    shl edi, 8
    or edx, edi
    mov ecx, esi
    shl esi, 2
    shr ecx, 4
    or esi, ecx
    or edx, esi
    mov eax, edx
    pop ecx
    pop esi
    pop edi
    ret

; Activate the Bochs PCI VGA device in 1920x1080 32-bit mode.
; Returns eax = 0 on success, -1 when the device is not available.
bochs_gfx_enable:
    PROLOG
    cmp dword [gfx_mode], 4
    je .ok
    call bochs_pci_find
    test eax, eax
    jz .fail
    mov [bochs_fb_addr], eax
    xor eax, eax
    call bochs_vbe_read
    cmp eax, 0xFFFF
    je .fail
    cmp eax, 0xB0C0
    jb .fail
    call bochs_vbe_disable
    mov eax, 1
    mov edx, 1920
    call bochs_vbe_write
    mov eax, 2
    mov edx, 1080
    call bochs_vbe_write
    mov eax, 3
    mov edx, 32
    call bochs_vbe_write
    mov eax, 6
    mov edx, 1920
    call bochs_vbe_write
    mov eax, 7
    mov edx, 1080
    call bochs_vbe_write
    mov eax, 4
    mov edx, 0x41
    call bochs_vbe_write
    mov dword [bochs_w], 1920
    mov dword [bochs_h], 1080
    mov dword [gfx_mode], 4
    xor eax, eax
    call gfx_clear
.ok:
    xor eax, eax
    EPILOG
.fail:
    mov eax, -1
    EPILOG

; Switch to a 256x256, 256-color linear (chain-4) mode and clear.
gfx_enter_modeq:
    PROLOG
    cmp dword [gfx_mode], 3
    je .done
    call bochs_leave_if_active
    mov eax, vga_modeq
    call vga_set_mode
    mov dword [gfx_mode], 3
    xor eax, eax
    call gfx_clear
.done:
    EPILOG

; Switch to VGA mode 12h (640x480, 16 colors) and clear.
gfx_enter_mode12:
    PROLOG
    cmp dword [gfx_mode], 2
    je .done
    call bochs_leave_if_active
    mov eax, vga_mode12
    call vga_set_mode
    mov dword [gfx_mode], 2
    xor eax, eax
    call gfx_clear
.done:
    EPILOG

gfx_enable:
    PROLOG
    cmp dword [gfx_mode], 1
    je .done
    call bochs_leave_if_active
    mov eax, vga_mode13
    call vga_set_mode
    mov dword [gfx_mode], 1
    mov esi, gfx_buf
    mov edi, 0xA0000
    mov ecx, 320*200
    rep movsb
.done:
    EPILOG

gfx_disable:
    PROLOG
    cmp dword [gfx_mode], 0
    je .done
    call bochs_leave_if_active
    call vga_restore_font
    mov dword [gfx_mode], 0
    call console_redraw_text
    call vga_update_cursor
.done:
    EPILOG

; eax = colour index.
gfx_clear:
    PROLOG
    mov edi, eax
    and edi, 0xFF
    cmp dword [gfx_mode], 4
    je .bochs
    cmp dword [gfx_mode], 2
    je .mode12
    cmp dword [gfx_mode], 3
    je .modeq
    mov eax, edi
    mov edi, gfx_buf
    mov ecx, 320*200
    rep stosb
    cmp dword [gfx_mode], 0
    je .done
    mov esi, gfx_buf
    mov edi, 0xA0000
    mov ecx, 320*200
    rep movsb
    jmp .done
.modeq:
    mov eax, edi
    mov edi, gfx_buf_q
    mov ecx, 256*256
    rep stosb
    mov esi, gfx_buf_q
    mov edi, 0xA0000
    mov ecx, 256*256
    rep movsb
    jmp .done
.bochs:
    mov eax, edi
    call bochs_color_pixel
    mov ebx, eax
    mov edi, [bochs_fb_addr]
    mov eax, [bochs_w]
    imul eax, [bochs_h]
    mov ecx, eax
    mov eax, ebx
    rep stosd
    jmp .done
.mode12:
    mov ebp, edi
    call vga_mode12_setup
    xor ebx, ebx
.plane:
    mov ecx, ebx
    mov eax, 1
    shl eax, cl
    mov edi, eax
    mov dx, 0x3C4
    mov al, 2
    out dx, al
    inc dx
    mov eax, edi
    out dx, al
    mov eax, ebp
    mov ecx, ebx
    shr eax, cl
    and eax, 1
    neg eax
    mov edi, 0xA0000
    mov ecx, 640*480/8
    rep stosb
    inc ebx
    cmp ebx, 4
    jb .plane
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
    EPILOG

; eax = x, edx = y, ecx = colour.  Returns eax = 0, or -1 out of bounds.
gfx_plot:
    PROLOG
    cmp dword [gfx_mode], 4
    je .bochs
    cmp dword [gfx_mode], 2
    je .mode12
    cmp dword [gfx_mode], 3
    je .modeq
    cmp eax, 320
    jae .fail
    cmp edx, 200
    jae .fail
    mov edi, edx
    imul edi, edi, 320
    add edi, eax
    mov esi, gfx_buf
    mov [esi + edi], cl
    cmp dword [gfx_mode], 0
    je .ok
    mov esi, 0xA0000
    mov [esi + edi], cl
.ok:
    xor eax, eax
    EPILOG
.mode12:
    cmp eax, 640
    jae .fail
    cmp edx, 480
    jae .fail
    mov ebp, eax            ; x
    mov edi, edx            ; y
    mov ebx, ecx            ; colour
    and ebx, 0x0F
    imul edi, edi, 80
    mov eax, ebp
    shr eax, 3
    add edi, eax            ; byte offset
    mov ecx, ebp
    and ecx, 7
    mov eax, 0x80
    shr eax, cl             ; bit mask
    mov ebp, eax
    mov esi, 0xA0000
    mov cl, [esi + edi]     ; load latches
    mov dx, 0x3CE
    mov al, 8
    out dx, al
    inc dx
    mov eax, ebp
    out dx, al              ; bit mask
    mov dx, 0x3CE
    mov al, 0
    out dx, al
    inc dx
    mov al, bl
    out dx, al              ; set/reset colour
    mov byte [esi + edi], 0
    xor eax, eax
    EPILOG
.modeq:
    cmp eax, 256
    jae .fail
    cmp edx, 256
    jae .fail
    mov edi, edx
    shl edi, 8
    add edi, eax
    mov esi, gfx_buf_q
    mov [esi + edi], cl
    mov esi, 0xA0000
    mov [esi + edi], cl
    xor eax, eax
    EPILOG
.bochs:
    cmp eax, [bochs_w]
    jae .fail
    cmp edx, [bochs_h]
    jae .fail
    mov ebx, edx
    imul ebx, [bochs_w]
    add ebx, eax
    shl ebx, 2
    mov edi, ecx
    mov eax, edi
    call bochs_color_pixel
    mov edi, [bochs_fb_addr]
    mov [edi + ebx], eax
    xor eax, eax
    EPILOG
.fail:
    mov eax, -1
    EPILOG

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
con_x:          resd 1
con_y:          resd 1
shift_state:    resd 1
ps2_ext:        resd 1
in_head:        resd 1
in_tail:        resd 1
in_count:       resd 1
in_buf:         resb 64
gfx_mode:       resd 1
text_cells:     resb 80*25
gfx_buf:        resb 320*200
gfx_buf_q:      resb 256*256
font_backup:    resb 8192
vga_palette:    resb 768
bochs_fb_addr:  resd 1
bochs_w:        resd 1
bochs_h:        resd 1
