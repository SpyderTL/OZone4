; OZone4 - 8086 platform layer.
; COM1 serial, VGA text console (80x25), PS/2 keyboard, PIT clock,
; VGA graphics modes (13h, 12h, 256x256 chain4), reset and shutdown.

%include "defs.inc"

%define COM1        0x3F8
%define CON_COLS    80
%define CON_ROWS    25

; ---------------------------------------------------------------
; Initialization.
platform_init:
    call serial_init
    call vga_save_palette
    call vga_save_font
    call console_clear
    ret

serial_init:
    push dx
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
    pop dx
    ret

; AL = character. Blocking write to COM1.
uart_putc:
    push ax
    push dx
    mov ah, al
.wait:
    mov dx, COM1+5
    in al, dx
    test al, 0x20
    jz .wait
    mov dx, COM1
    mov al, ah
    out dx, al
    pop dx
    pop ax
    ret

; Returns AX = character 0..255, or -1 when no byte is ready.
uart_getc:
    push dx
    mov dx, COM1+5
    in al, dx
    test al, 1
    jz .none
    mov dx, COM1
    in al, dx
    xor ah, ah
    pop dx
    ret
.none:
    mov ax, -1
    pop dx
    ret

; ---------------------------------------------------------------
; VGA text console.
vga_update_cursor:
    push ax
    push bx
    push cx
    push dx
    mov ax, [con_y]
    mov bx, CON_COLS
    mul bx                  ; DX:AX = y*80
    add ax, [con_x]
    mov bx, ax              ; BX = cursor position
    mov dx, 0x3D4
    mov al, 0x0F
    out dx, al
    mov dx, 0x3D5
    mov al, bl
    out dx, al
    mov dx, 0x3D4
    mov al, 0x0E
    out dx, al
    mov dx, 0x3D5
    mov al, bh
    out dx, al
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; Copy text_cells to VGA text memory.
console_redraw_text:
    push ax
    push cx
    push si
    push di
    push es
    mov ax, 0xB800
    mov es, ax
    xor di, di
    mov si, text_cells
    mov cx, CON_COLS*CON_ROWS
.loop:
    mov al, [si]
    mov ah, 0x07
    stosw
    inc si
    dec cx
    jnz .loop
    pop es
    pop di
    pop si
    pop cx
    pop ax
    ret

console_clear:
    push ax
    push cx
    push di
    push es
    mov ax, ds
    mov es, ax
    mov di, text_cells
    mov cx, CON_COLS*CON_ROWS
    mov al, ' '
    rep stosb
    mov word [con_x], 0
    mov word [con_y], 0
    cmp word [gfx_mode], 0
    jne .done
    call console_redraw_text
    call vga_update_cursor
.done:
    pop es
    pop di
    pop cx
    pop ax
    ret

console_newline:
    push ax
    push cx
    push si
    push di
    push es
    mov ax, ds
    mov es, ax
    mov word [con_x], 0
    inc word [con_y]
    cmp word [con_y], CON_ROWS
    jb .no_scroll
    mov si, text_cells + CON_COLS
    mov di, text_cells
    mov cx, CON_COLS*(CON_ROWS-1)
    cld
    rep movsb
    mov di, text_cells + CON_COLS*(CON_ROWS-1)
    mov cx, CON_COLS
    mov al, ' '
    rep stosb
    mov word [con_y], CON_ROWS-1
.no_scroll:
    cmp word [gfx_mode], 0
    jne .done
    call console_redraw_text
    call vga_update_cursor
.done:
    pop es
    pop di
    pop si
    pop cx
    pop ax
    ret

; AX = character (ASCII / CR).
console_write:
    push ax
    push bx
    push cx
    push si
    push es
    mov [tmp0], ax
    cmp al, 13
    jne .ser
    push ax
    mov al, 13
    call uart_putc
    mov al, 10
    call uart_putc
    pop ax
    jmp .vga
.ser:
    push ax
    call uart_putc
    pop ax
.vga:
    mov al, [tmp0]
    cmp al, 13
    je cw_newline
    cmp al, 0x20
    jb cw_done
    cmp al, 0x7e
    ja cw_done
    cmp word [con_x], CON_COLS
    jb .room
    call console_newline
.room:
    mov ax, [con_y]
    mov bx, CON_COLS
    mul bx
    add ax, [con_x]
    mov bx, ax
    mov si, text_cells
    add si, bx
    mov al, [tmp0]
    mov [si], al
    cmp word [gfx_mode], 0
    jne .no_vga
    mov dx, 0xB800
    mov es, dx
    mov si, bx
    shl si, 1
    mov [es:si], al
    mov byte [es:si+1], 0x07
.no_vga:
    inc word [con_x]
    cmp word [gfx_mode], 0
    jne .check_wrap
    call vga_update_cursor
.check_wrap:
    cmp word [con_x], CON_COLS
    jne cw_done
cw_newline:
    call console_newline
cw_done:
    pop es
    pop si
    pop cx
    pop bx
    pop ax
    ret

console_backspace:
    push ax
    push bx
    push dx
    push si
    push es
    mov ax, [con_x]
    test ax, ax
    jnz .dec
    cmp word [con_y], 0
    je .done
    dec word [con_y]
    mov word [con_x], CON_COLS-1
    jmp .erase
.dec:
    dec word [con_x]
.erase:
    mov ax, [con_y]
    mov bx, CON_COLS
    mul bx
    add ax, [con_x]
    mov bx, ax
    mov ax, ds
    mov es, ax
    mov si, text_cells
    add si, bx
    mov byte [si], ' '
    cmp word [gfx_mode], 0
    jne .serial
    push es
    mov dx, 0xB800
    mov es, dx
    mov si, bx
    shl si, 1
    mov byte [es:si], ' '
    mov byte [es:si+1], 0x07
    pop es
.serial:
    mov al, 8
    call uart_putc
    mov al, ' '
    call uart_putc
    mov al, 8
    call uart_putc
    cmp word [gfx_mode], 0
    jne .done
    call vga_update_cursor
.done:
    pop es
    pop si
    pop dx
    pop bx
    pop ax
    ret

; ---------------------------------------------------------------
; PS/2 keyboard poll. Returns AX = character or -1.
ps2_poll:
    push bx
    push cx
    push dx
    mov dx, 0x64
    in al, dx
    test al, 1
    jz .none
    mov dx, 0x60
    in al, dx
    xor ah, ah
    mov bx, ax
    cmp bl, 0xE0
    je .prefix
    cmp bl, 0xE1
    je .none
    mov cx, [ps2_ext]
    mov word [ps2_ext], 0
    test bl, 0x80
    jnz .release
    cmp bl, 0x01
    je .stop
    test cx, cx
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
    cmp word [shift_state], 0
    jne .use_upper
    mov si, sc_lower
    jmp .lookup
.use_upper:
    mov si, sc_upper
.lookup:
    xor bh, bh
    add si, bx
    mov al, [si]
    xor ah, ah
    test al, al
    jz .none
    jmp .ret
.prefix:
    mov word [ps2_ext], 1
    jmp .none
.release:
    cmp bl, 0xAA
    je .shift_off
    cmp bl, 0xB6
    je .shift_off
    jmp .none
.shift_on:
    mov word [shift_state], 1
    jmp .none
.shift_off:
    mov word [shift_state], 0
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
    mov ax, KEY_UP
    jmp .ret
.down:
    mov ax, KEY_UP_FWD
    jmp .ret
.stop:
    mov ax, KEY_STOP
    jmp .ret
.del:
    mov ax, 0x7F
    jmp .ret
.tab:
    mov ax, 9
    jmp .ret
.cr:
    mov ax, 13
    jmp .ret
.space:
    mov ax, ' '
    jmp .ret
.none:
    mov ax, -1
.ret:
    pop dx
    pop cx
    pop bx
    ret

; Returns AX = input key code, or KEY_NONE.
platform_keyboard_poll:
    call ps2_poll
    cmp ax, -1
    jne .ret
    call uart_getc
    cmp ax, -1
    je .none
    cmp al, 13
    je .ret
    cmp al, 10
    je .cr
    cmp al, 8
    je .del
    cmp al, 127
    je .del
    cmp al, 27
    je .stop
    cmp al, 9
    je .ret
    cmp al, 0x20
    jb .none
    cmp al, 0x7F
    jae .none
    jmp .ret
.cr:
    mov ax, 13
    ret
.del:
    mov ax, 0x7F
    ret
.stop:
    mov ax, KEY_STOP
    ret
.none:
    mov ax, KEY_NONE
.ret:
    ret

; ---------------------------------------------------------------
; Clock and power.
platform_ticks:
    mov al, 0x00
    out 0x43, al
    in al, 0x40
    mov bl, al
    in al, 0x40
    mov bh, al
    mov ax, bx
    not ax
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

; ---------------------------------------------------------------
; VGA register helpers.
; SI = table (misc, seq[5], crtc[25], gc[9], ac[21]).
vga_set_mode:
    push ax
    push bx
    push cx
    push dx
    push si
    mov dx, 0x3C2
    mov al, [si]
    out dx, al
    inc si
    xor bx, bx
.seq:
    mov dx, 0x3C4
    mov al, bl
    out dx, al
    inc dx
    mov al, [si + bx]
    out dx, al
    inc bx
    cmp bx, 5
    jb .seq
    add si, 5
    mov dx, 0x3D4
    mov al, 0x11
    out dx, al
    inc dx
    in al, dx
    and al, 0x7F
    out dx, al
    xor bx, bx
.crtc:
    mov dx, 0x3D4
    mov al, bl
    out dx, al
    inc dx
    mov al, [si + bx]
    out dx, al
    inc bx
    cmp bx, 25
    jb .crtc
    add si, 25
    xor bx, bx
.gc:
    mov dx, 0x3CE
    mov al, bl
    out dx, al
    inc dx
    mov al, [si + bx]
    out dx, al
    inc bx
    cmp bx, 9
    jb .gc
    add si, 9
    xor bx, bx
.ac:
    mov dx, 0x3DA
    in al, dx
    mov dx, 0x3C0
    mov al, bl
    out dx, al
    mov al, [si + bx]
    out dx, al
    inc bx
    cmp bx, 21
    jb .ac
    mov dx, 0x3DA
    in al, dx
    mov dx, 0x3C0
    mov al, 0x20
    out dx, al
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; Save the 256-entry VGA DAC palette.
vga_save_palette:
    push ax
    push cx
    push dx
    push di
    push es
    mov dx, 0x3C7
    xor al, al
    out dx, al
    mov dx, 0x3C9
    mov ax, ds
    mov es, ax
    mov di, vga_palette
    mov cx, 768
.loop:
    in al, dx
    stosb
    dec cx
    jnz .loop
    pop es
    pop di
    pop dx
    pop cx
    pop ax
    ret

; Save the 8 KB text font from VGA plane 2.
vga_save_font:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es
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
    mov ax, 0xA000
    mov es, ax
    xor di, di
    mov si, font_backup
    mov cx, 8192
    cld
    rep movsb
    mov si, vga_mode3
    call vga_set_mode
    mov ax, ds
    mov es, ax
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; Set up VGA plane 2 writes at A000:0000 for font restore.
vga_font_plane2_setup:
    push ax
    push dx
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
    pop dx
    pop ax
    ret

vga_restore_font:
    push ax
    push cx
    push dx
    push si
    push di
    push es
    mov si, vga_mode3
    call vga_set_mode
    call vga_font_plane2_setup
    mov ax, 0xA000
    mov es, ax
    xor di, di
    mov si, font_backup
    mov cx, 8192
    cld
    rep movsb
    mov si, vga_mode3
    call vga_set_mode
    mov ax, ds
    mov es, ax
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop ax
    ret

; Prepare planar registers for 640x480 16-color drawing.
vga_mode12_setup:
    push ax
    push dx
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
    pop dx
    pop ax
    ret

; ---------------------------------------------------------------
; Graphics mode switches and drawing.
gfx_enter_modeq:
    cmp word [gfx_mode], 3
    je .done
    mov si, vga_modeq
    call vga_set_mode
    mov word [gfx_mode], 3
    xor ax, ax
    call gfx_clear
.done:
    ret

gfx_enter_mode12:
    cmp word [gfx_mode], 2
    je .done
    mov si, vga_mode12
    call vga_set_mode
    mov word [gfx_mode], 2
    xor ax, ax
    call gfx_clear
.done:
    ret

gfx_enable:
    cmp word [gfx_mode], 1
    je .done
    mov si, vga_mode13
    call vga_set_mode
    mov word [gfx_mode], 1
    xor ax, ax
    call gfx_clear
.done:
    ret

gfx_disable:
    cmp word [gfx_mode], 0
    je .done
    call vga_restore_font
    mov word [gfx_mode], 0
    call console_redraw_text
    call vga_update_cursor
.done:
    ret

; AX = color index.
gfx_clear:
    push ax
    push bx
    push cx
    push di
    push es
    cmp word [gfx_mode], 2
    je .mode12
    cmp word [gfx_mode], 3
    je .modeq
    cmp word [gfx_mode], 1
    je .mode13
    jmp .done
.mode13:
    mov ah, al
    mov bx, 0xA000
    mov es, bx
    xor di, di
    mov cx, 320*200/2
    cld
    rep stosw
    jmp .done
.modeq:
    mov ah, al
    mov bx, 0xA000
    mov es, bx
    xor di, di
    mov cx, 32768
    cld
    rep stosw
    jmp .done
.mode12:
    mov [tmp0], ax
    call vga_mode12_setup
    xor bx, bx          ; plane index 0..3
.plane:
    mov cl, bl
    mov ax, 1
    shl ax, cl
    mov dx, 0x3C4
    push ax
    mov al, 2
    out dx, al
    inc dx
    pop ax
    out dx, al          ; map mask
    mov ax, [tmp0]
    mov cl, bl
    shr ax, cl
    and al, 1
    neg al              ; 0xFF if bit set, 0x00 else
    mov ah, al
    mov dx, 0xA000
    mov es, dx
    xor di, di
    mov cx, 640*480/8/2
    cld
    rep stosw
    inc bx
    cmp bx, 4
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
    pop es
    pop di
    pop cx
    pop bx
    pop ax
    ret

; AX = x, BX = y, CX = color. Returns AX = 0 or -1 out of bounds.
gfx_plot:
    push bp
    mov bp, sp
    push bx
    push cx
    push dx
    push si
    push di
    push es
    sub sp, 8
    mov [bp-14], ax     ; x
    mov [bp-16], bx     ; y
    mov [bp-18], cx     ; color
    cmp word [gfx_mode], 2
    je .mode12
    cmp word [gfx_mode], 3
    je .modeq
    cmp ax, 320
    jae .fail
    cmp bx, 200
    jae .fail
    mov ax, [bp-16]
    mov bx, 320
    mul bx
    add ax, [bp-14]
    mov di, ax
    mov dx, 0xA000
    mov es, dx
    mov cx, [bp-18]
    mov [es:di], cl
    xor ax, ax
    jmp .ret
.modeq:
    mov ax, [bp-14]
    cmp ax, 256
    jae .fail
    mov bx, [bp-16]
    cmp bx, 256
    jae .fail
    mov di, bx
    push cx
    mov cl, 8
    shl di, cl
    pop cx
    add di, ax
    mov dx, 0xA000
    mov es, dx
    mov cx, [bp-18]
    mov [es:di], cl
    xor ax, ax
    jmp .ret
.mode12:
    mov ax, [bp-14]
    cmp ax, 640
    jae .fail
    mov bx, [bp-16]
    cmp bx, 480
    jae .fail
    ; SI = y*80 + x/8
    mov ax, bx
    mov bx, 80
    mul bx
    mov si, ax
    mov ax, [bp-14]
    mov cl, 3
    shr ax, cl
    add si, ax
    ; DX = 0x80 >> (x & 7)
    mov ax, [bp-14]
    and ax, 7
    mov cl, al
    mov dx, 0x80
    shr dx, cl
    ; load latches from VGA memory
    push dx
    mov dx, 0xA000
    mov es, dx
    mov al, [es:si]
    pop dx
    ; GC bit mask
    push dx
    mov dx, 0x3CE
    mov al, 8
    out dx, al
    inc dx
    pop ax
    out dx, al
    ; GC set/reset = color & 0x0F
    mov ax, [bp-18]
    and al, 0x0F
    mov dx, 0x3CE
    push ax
    mov al, 0
    out dx, al
    inc dx
    pop ax
    out dx, al
    mov dx, 0xA000
    mov es, dx
    mov byte [es:si], 0
    xor ax, ax
    jmp .ret
.fail:
    mov ax, -1
.ret:
    add sp, 8
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop bp
    ret
