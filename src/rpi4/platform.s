// OZone4 - Raspberry Pi 4 (BCM2711, Cortex-A72 AArch64) platform layer.
// Boot at EL2, PL011 UART0, mailbox framebuffer, embedded 8x8 font console,
// 320x200 2-colour graphics, system timer, power control and input queue.

.arch armv8-a
.include "defs.inc"

.equ UART0_BASE,        0xFE201000
.equ GPIO_BASE,         0xFE200000
.equ MBOX_BASE,         0xFE00B880
.equ SYSTEM_TIMER_BASE, 0xFE003000
.equ WDOG_BASE,         0xFE100000

.equ CON_COLS,          240
.equ CON_ROWS,          135
.equ SCROLL_COUNT,      (CON_ROWS-1)*CON_COLS
.equ FB_DEFAULT_W,      1920
.equ FB_DEFAULT_H,      1080
.equ GFX_W,             320
.equ GFX_H,             200

// ---------------------------------------------------------------
.section .text.start, "ax"
.global _start
_start:
        b       start
        .balign 128
        .rept 15
        b       hang_handler
        .endr

hang_handler:
        b       hang_handler

start:
        msr     daifset, #0xf
        ldr     x0, =vectors
        msr     vbar_el2, x0
        isb

        ldr     x0, =STACK_TOP
        mov     sp, x0

        // Zero BSS.
        ldr     x0, =__bss_start
        ldr     x1, =__bss_end
        mov     x2, #0
1:      cmp     x0, x1
        b.hs    2f
        str     x2, [x0], #8
        b       1b
2:
        bl      uart_init
        bl      fb_init
        bl      usb_init
        bl      core_init
        bl      shell_run
3:      b       3b

.balign 2048
vectors:
        .rept 16
        b       hang_handler
        .balign 128
        .endr

// ---------------------------------------------------------------
// UART0 (PL011) at 115200 8N1.
uart_init:
        ldr     x0, =GPIO_BASE
        ldr     w1, [x0, #4]
        ldr     w2, =0x3F000
        bic     w1, w1, w2
        ldr     w2, =0x24000
        orr     w1, w1, w2
        str     w1, [x0, #4]

        ldr     x0, =UART0_BASE
        mov     w1, #0
        str     w1, [x0, #0x30]
        mov     w1, #0x7FF
        str     w1, [x0, #0x44]
        mov     w1, #26
        str     w1, [x0, #0x24]
        mov     w1, #3
        str     w1, [x0, #0x28]
        mov     w1, #0x70
        str     w1, [x0, #0x2C]
        ldr     w1, =0x301
        str     w1, [x0, #0x30]
        ret

.global uart_putc
uart_putc:
        ldr     x1, =UART0_BASE
1:      ldr     w2, [x1, #0x18]
        tst     w2, #0x20
        b.ne    1b
        str     w0, [x1, #0x00]
        ret

.global uart_getc
uart_getc:
        ldr     x1, =UART0_BASE
        ldr     w2, [x1, #0x18]
        tst     w2, #0x10
        b.ne    1f
        ldr     w0, [x1, #0x00]
        and     w0, w0, #0xFF
        ret
1:      mov     w0, #-1
        ret

// ---------------------------------------------------------------
// Mailbox property call.  x0 = property buffer (16-byte aligned),
// x1 = channel.  Returns x0 = mailbox response value.
.global mailbox_call
mailbox_call:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        ldr     x21, =MBOX_BASE
        dsb     sy
1:      ldr     w0, [x21, #0x18]
        tst     w0, #0x80000000
        b.ne    1b
        and     x1, x19, #0xFFFFFFF0
        orr     x1, x1, x20
        str     w1, [x21, #0x20]
        dsb     sy
2:      ldr     w0, [x21, #0x18]
        tst     w0, #0x40000000
        b.ne    2b
        ldr     w0, [x21, #0x00]
        dsb     sy
        RESTORE_ALL

// Ask the GPU firmware to power on the USB power domain (id 3).
.global mailbox_power_on_usb
mailbox_power_on_usb:
        PROLOG
        ldr     x0, =usb_power_msg
        mov     x1, #8
        bl      mailbox_call
        EPILOG

// ---------------------------------------------------------------
// Framebuffer mailbox allocation (same 1920x1080x32 size as Pi 1 A).
.section .data
.balign 16
fb_msg:
        .word   140
        .word   0
        .word   0x00048003, 8, 0, FB_DEFAULT_W, FB_DEFAULT_H
        .word   0x00048004, 8, 0, FB_DEFAULT_W, FB_DEFAULT_H
        .word   0x00048009, 8, 0, 0, 0
        .word   0x00048005, 4, 0, 32
        .word   0x00048006, 4, 0, 1
        .word   0x00040001, 8, 0, 4096, 0
        .word   0x00040008, 4, 0, 0
        .word   0
.balign 16
usb_power_msg:
        .word   32
        .word   0
        .word   0x00028001, 8, 0, 3, 1
        .word   0

.section .text
.global fb_init, fb_redraw_text, fb_redraw_gfx
.global console_clear, console_write, console_backspace
.global gfx_enable, gfx_disable, gfx_clear, gfx_plot
.global platform_ticks, platform_reset, platform_shutdown
.global input_push, platform_keyboard_poll, usb_poll
.global fb_base, fb_pitch, fb_width, fb_height, gfx_mode, gfx_buf

fb_init:
        SAVE_ALL
        ldr     x0, =fb_msg
        mov     x1, #8
        bl      mailbox_call
        ldr     x19, =fb_msg
        ldr     w20, [x19, #112]          // response base (word 28)
        ldr     w21, [x19, #132]          // response pitch (word 33)
        ldr     x1, =0x3FFFFFFF
        and     x20, x20, x1
        ldr     x0, =fb_base
        str     x20, [x0]
        cbnz    x21, 1f
        ldr     x21, =FB_DEFAULT_W*4
1:      ldr     x0, =fb_pitch
        str     x21, [x0]
        ldr     w20, [x19, #20]           // actual width (word 5)
        cbnz    x20, 2f
        ldr     x20, =FB_DEFAULT_W
2:      ldr     x0, =fb_width
        str     x20, [x0]
        ldr     w20, [x19, #24]           // actual height (word 6)
        cbnz    x20, 3f
        ldr     x20, =FB_DEFAULT_H
3:      ldr     x0, =fb_height
        str     x20, [x0]
        bl      console_clear
        RESTORE_ALL

// Fill the whole framebuffer black.
fb_clear_black:
        ldr     x4, =fb_base
        ldr     x4, [x4]
        cbz     x4, 2f
        ldr     x5, =fb_pitch
        ldr     x5, [x5]
        ldr     x6, =fb_height
        ldr     x6, [x6]
        mul     x6, x5, x6
        lsr     x6, x6, #3
        mov     x1, #0
1:      cbz     x6, 2f
        str     x1, [x4], #8
        sub     x6, x6, #1
        b       1b
2:      ret

// Draw one 8x8 glyph.  x0 = cell x, x1 = cell y, x2 = ASCII character.
fb_draw_glyph:
        SAVE_ALL
        ldr     x3, =fb_base
        ldr     x3, [x3]
        cbz     x3, glyph_done
        ldr     x4, =gfx_mode
        ldr     x4, [x4]
        cbnz    x4, glyph_done
        lsl     x19, x0, #3               // px
        lsl     x20, x1, #3               // py
        ldr     x4, =((CON_COLS-1)*8)
        cmp     x19, x4
        b.hi    glyph_done
        ldr     x4, =((CON_ROWS-1)*8)
        cmp     x20, x4
        b.hi    glyph_done
        and     x2, x2, #0x7F
        lsl     x21, x2, #3
        ldr     x22, =font_data
        add     x21, x22, x21              // glyph bytes
        ldr     x22, =fb_pitch
        ldr     x22, [x22]
        mul     x23, x20, x22
        add     x23, x3, x23
        lsl     x24, x19, #2
        add     x23, x23, x24              // row pointer
        mov     x25, #0                    // row index
glyph_row:
        ldrb    w26, [x21, x25]
        mov     x27, #0                    // column
        ldr     x28, =0x00FFFFFF
glyph_col:
        mov     x4, #1
        lsl     x4, x4, x27
        tst     w26, w4
        mov     w5, #0
        csel    w5, w28, w5, ne
        str     w5, [x23], #4
        add     x27, x27, #1
        cmp     x27, #8
        b.ne    glyph_col
        add     x23, x23, x22
        sub     x23, x23, #32
        add     x25, x25, #1
        cmp     x25, #8
        b.ne    glyph_row
glyph_done:
        RESTORE_ALL

// Redraw all text cells to the framebuffer.
fb_redraw_text:
        SAVE_ALL
        bl      fb_clear_black
        mov     x19, #0                    // row
redraw_row:
        mov     x20, #0                    // col
redraw_col:
        mov     x0, #CON_COLS
        mul     x21, x19, x0
        add     x21, x21, x20
        ldr     x22, =text_cells
        ldrb    w2, [x22, x21]
        cmp     w2, #' '
        b.lo    1f
        cmp     w2, #0x7E
        b.hi    1f
        mov     x0, x20
        mov     x1, x19
        bl      fb_draw_glyph
1:      add     x20, x20, #1
        cmp     x20, #CON_COLS
        b.ne    redraw_col
        add     x19, x19, #1
        cmp     x19, #CON_ROWS
        b.ne    redraw_row
        RESTORE_ALL

// Redraw the 320x200 2-colour graphics buffer at 2x scale.
fb_redraw_gfx:
        SAVE_ALL
        bl      fb_clear_black
        ldr     x4, =fb_base
        ldr     x4, [x4]
        cbz     x4, redraw_gfx_done
        ldr     x5, =fb_pitch
        ldr     x5, [x5]
        ldr     x6, =gfx_buf
        mov     x7, #0                     // y
rg_y:
        mov     x8, #0                     // x
rg_x:
        ldrb    w9, [x6]
        add     x6, x6, #1
        cbz     w9, rg_next
        lsl     x10, x7, #1
        mul     x10, x10, x5
        lsl     x11, x8, #3
        add     x10, x10, x11
        add     x10, x4, x10
        ldr     x12, =0x00FFFFFF
        str     w12, [x10]
        str     w12, [x10, #4]
        add     x10, x10, x5
        str     w12, [x10]
        str     w12, [x10, #4]
rg_next:
        add     x8, x8, #1
        cmp     x8, #GFX_W
        b.ne    rg_x
        add     x7, x7, #1
        cmp     x7, #GFX_H
        b.ne    rg_y
redraw_gfx_done:
        RESTORE_ALL

// ---------------------------------------------------------------
// Console.
console_clear:
        SAVE_ALL
        ldr     x0, =con_x
        str     xzr, [x0]
        ldr     x0, =con_y
        str     xzr, [x0]
        ldr     x0, =text_cells
        ldr     x2, =CON_COLS*CON_ROWS
        mov     w3, #' '
1:      cbz     x2, 2f
        strb    w3, [x0], #1
        sub     x2, x2, #1
        b       1b
2:      ldr     x0, =gfx_mode
        ldr     x0, [x0]
        cbnz    x0, 3f
        bl      fb_clear_black
3:      RESTORE_ALL

console_newline:
        SAVE_ALL
        ldr     x0, =con_x
        str     xzr, [x0]
        ldr     x0, =con_y
        ldr     x1, [x0]
        add     x1, x1, #1
        str     x1, [x0]
        cmp     x1, #CON_ROWS
        b.ne    cnew_done
        ldr     x2, =text_cells
        mov     x3, x2
        add     x4, x2, #CON_COLS
        ldr     x5, =SCROLL_COUNT
1:      cbz     x5, 2f
        ldrb    w6, [x4], #1
        strb    w6, [x3], #1
        sub     x5, x5, #1
        b       1b
2:      mov     x5, #CON_COLS
        mov     w6, #' '
3:      cbz     x5, 4f
        strb    w6, [x3], #1
        sub     x5, x5, #1
        b       3b
4:      ldr     x0, =con_y
        mov     x1, #CON_ROWS-1
        str     x1, [x0]
        ldr     x0, =gfx_mode
        ldr     x0, [x0]
        cbnz    x0, cnew_done
        bl      fb_redraw_text
cnew_done:
        RESTORE_ALL

console_write:
        SAVE_ALL
        mov     x19, x0
        cmp     w19, #13
        b.ne    1f
        mov     w0, #13
        bl      uart_putc
        mov     w0, #10
        bl      uart_putc
        b       2f
1:      mov     w0, w19
        bl      uart_putc
2:      cmp     w19, #13
        b.eq    cw_newline
        cmp     w19, #0x20
        b.lo    cw_done
        cmp     w19, #0x7E
        b.hi    cw_done
        ldr     x20, =con_x
        ldr     x21, =con_y
        ldr     x22, [x20]
        cmp     x22, #CON_COLS
        b.lo    cw_room
        bl      console_newline
        ldr     x22, [x20]
cw_room:
        ldr     x23, [x21]
        mov     x0, #CON_COLS
        mul     x24, x23, x0
        add     x24, x24, x22
        ldr     x25, =text_cells
        strb    w19, [x25, x24]
        mov     x0, x22
        mov     x1, x23
        mov     x2, x19
        bl      fb_draw_glyph
        add     x22, x22, #1
        str     x22, [x20]
        cmp     x22, #CON_COLS
        b.ne    cw_done
cw_newline:
        bl      console_newline
cw_done:
        RESTORE_ALL

// Erase the character left of the cursor and leave the cursor there.
console_backspace:
        SAVE_ALL
        ldr     x19, =con_x
        ldr     x20, =con_y
        ldr     x21, [x19]
        cbnz    x21, 1f
        ldr     x22, [x20]
        cbz     x22, cb_done
        sub     x22, x22, #1
        str     x22, [x20]
        mov     x21, #CON_COLS-1
        str     x21, [x19]
        b       2f
1:      sub     x21, x21, #1
        str     x21, [x19]
2:      ldr     x22, [x20]
        mov     x0, #CON_COLS
        mul     x23, x22, x0
        add     x23, x23, x21
        ldr     x24, =text_cells
        mov     w0, #' '
        strb    w0, [x24, x23]
        mov     x0, x21
        mov     x1, x22
        mov     x2, #' '
        bl      fb_draw_glyph
        // Refresh the serial mirror too.
        mov     w0, #8
        bl      uart_putc
        mov     w0, #' '
        bl      uart_putc
        mov     w0, #8
        bl      uart_putc
cb_done:
        RESTORE_ALL

// ---------------------------------------------------------------
// Graphics display (320x200, 2 colours).
gfx_enable:
        PROLOG
        ldr     x0, =gfx_mode
        mov     x1, #1
        str     x1, [x0]
        bl      fb_redraw_gfx
        EPILOG

gfx_disable:
        PROLOG
        ldr     x0, =gfx_mode
        str     xzr, [x0]
        bl      fb_redraw_text
        EPILOG

// x0 = colour index.  With two colours, 0 is black and any other value white.
gfx_clear:
        SAVE_ALL
        cmp     w0, #0
        cset    w19, ne
        mov     w2, #0
        orr     w2, w2, w19
        orr     w2, w2, w19, lsl #8
        orr     w2, w2, w19, lsl #16
        orr     w2, w2, w19, lsl #24
        ldr     x3, =gfx_buf
        ldr     x4, =(GFX_W*GFX_H)/4
1:      cbz     x4, 2f
        str     w2, [x3], #4
        sub     x4, x4, #1
        b       1b
2:      ldr     x0, =gfx_mode
        ldr     x0, [x0]
        cbz     x0, 3f
        bl      fb_redraw_gfx
3:      RESTORE_ALL

// x0 = x, x1 = y, x2 = colour.  Returns x0 = 0, or -1 out of bounds.
gfx_plot:
        cmp     x0, #GFX_W
        b.hs    gp_fail
        cmp     x1, #GFX_H
        b.hs    gp_fail
        cmp     w2, #0
        cset    w3, ne
        mov     x4, #GFX_W
        mul     x5, x1, x4
        add     x5, x5, x0
        ldr     x6, =gfx_buf
        strb    w3, [x6, x5]
        ldr     x6, =gfx_mode
        ldr     x6, [x6]
        cbz     x6, gp_ok
        ldr     x6, =fb_base
        ldr     x6, [x6]
        cbz     x6, gp_ok
        ldr     x7, =fb_pitch
        ldr     x7, [x7]
        lsl     x8, x1, #1
        mul     x8, x8, x7
        lsl     x9, x0, #3
        add     x8, x8, x9
        add     x8, x8, x6
        cmp     w3, #0
        mov     w2, #0
        ldr     w10, =0x00FFFFFF
        csel    w2, w10, w2, ne
        str     w2, [x8]
        str     w2, [x8, #4]
        add     x8, x8, x7
        str     w2, [x8]
        str     w2, [x8, #4]
gp_ok:
        mov     x0, #0
        ret
gp_fail:
        mov     x0, #-1
        ret

// ---------------------------------------------------------------
// System timer (1 MHz) and power control.
.global platform_ticks, platform_reset, platform_shutdown
platform_ticks:
        ldr     x2, =SYSTEM_TIMER_BASE
        ldr     w0, [x2, #4]
        ret

platform_reset:
        ldr     x0, =WDOG_BASE
        ldr     w1, =0x5A00000A
        str     w1, [x0, #0x24]
        ldr     w1, =0x5A000020
        str     w1, [x0, #0x1C]
1:      b       1b

platform_shutdown:
        ldr     x0, =WDOG_BASE
        ldr     w2, [x0, #0x20]
        ldr     w3, =0xFFFFF000
        and     w2, w2, w3
        ldr     w3, =0x5A000555
        orr     w2, w2, w3
        str     w2, [x0, #0x20]
        ldr     w1, =0x5A00000A
        str     w1, [x0, #0x24]
        ldr     w1, =0x5A000020
        str     w1, [x0, #0x1C]
1:      b       1b

// ---------------------------------------------------------------
// Input event queue (ASCII and special KEY_* codes).
.global input_push
input_push:
        ldr     x1, =in_count
        ldr     x2, [x1]
        cmp     x2, #64
        b.hs    2f
        ldr     x3, =in_tail
        ldr     x12, [x3]
        ldr     x4, =in_buf
        strb    w0, [x4, x12]
        add     x12, x12, #1
        and     x12, x12, #63
        str     x12, [x3]
        add     x2, x2, #1
        str     x2, [x1]
2:      ret

.global platform_keyboard_poll
platform_keyboard_poll:
        PROLOG
        bl      usb_poll
        ldr     x19, =in_count
        ldr     x20, [x19]
        cbz     x20, pk_uart
        ldr     x21, =in_head
        ldr     x22, [x21]
        ldr     x23, =in_buf
        ldrb    w0, [x23, x22]
        add     x22, x22, #1
        and     x22, x22, #63
        str     x22, [x21]
        sub     x20, x20, #1
        str     x20, [x19]
        EPILOG
pk_uart:
        bl      uart_getc
        cmp     w0, #0
        b.lt    pk_none
        cmp     w0, #13
        b.eq    pk_cr
        cmp     w0, #10
        b.eq    pk_cr
        cmp     w0, #8
        b.eq    pk_del
        cmp     w0, #127
        b.eq    pk_del
        cmp     w0, #27
        b.eq    pk_stop
        cmp     w0, #9
        b.eq    pk_ok
        cmp     w0, #0x20
        b.lo    pk_none
        cmp     w0, #0x7F
        b.hs    pk_none
pk_ok:  EPILOG
pk_cr:  mov     w0, #13
        EPILOG
pk_del: mov     w0, #0x7f
        EPILOG
pk_stop:
        mov     w0, #0x82
        EPILOG
pk_none:
        mov     w0, #0xff
        EPILOG

// ---------------------------------------------------------------
.bss
.balign 8
.global fb_base, fb_pitch, fb_width, fb_height, gfx_mode, gfx_buf
fb_base:        .skip 8
fb_pitch:       .skip 8
fb_width:       .skip 8
fb_height:      .skip 8
gfx_mode:       .skip 8
con_x:          .skip 8
con_y:          .skip 8
in_head:        .skip 8
in_tail:        .skip 8
in_count:       .skip 8
in_buf:         .skip 64
text_cells:     .skip CON_COLS*CON_ROWS
.balign 8
gfx_buf:        .skip GFX_W*GFX_H

.section .rodata
.balign 8
.global font_data
.include "font.inc"
.ltorg
