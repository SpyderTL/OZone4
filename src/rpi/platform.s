@ OZone4 - Raspberry Pi 1 (BCM2835, ARM1176 ARMv6) platform layer.
@ Boot, exception vectors, UART, system timer, mailbox framebuffer,
@ embedded 8x8 font console and the 320x200 2-colour graphics display.

.syntax unified
.arm

.equ UART0_BASE,        0x20201000
.equ GPIO_BASE,         0x20200000
.equ MBOX_BASE,         0x2000B880
.equ SYSTEM_TIMER_BASE, 0x20003000
.equ WDOG_BASE,         0x20100000

.equ CON_COLS,          240
.equ CON_ROWS,          135
.equ SCROLL_COUNT,      (CON_ROWS-1)*CON_COLS
.equ FB_DEFAULT_W,      1920
.equ FB_DEFAULT_H,      1080
.equ GFX_W,             320
.equ GFX_H,             200

.macro DSB
        mcr p15, 0, r0, c7, c10, 5
.endm

@ ---------------------------------------------------------------
@ Entry point.  The first 8 words are also the low exception vector
@ table, which startup copies to address 0.
.section .text.start, "ax"
.global _start
_start:
        b       start
        b       hang_handler    @ undefined instruction
        b       svc_return      @ supervisor call
        b       hang_handler    @ prefetch abort
        b       hang_handler    @ data abort
        b       hang_handler    @ reserved
        b       hang_handler    @ irq
        b       hang_handler    @ fiq

svc_return:
        movs    pc, lr
hang_handler:
        b       hang_handler

start:
        cpsid   if
        @ Install our own low exception vectors at address 0.
        ldr     r0, =low_vectors
        mov     r1, #0
        mov     r2, #16
1:      ldr     r3, [r0], #4
        str     r3, [r1], #4
        subs    r2, r2, #1
        bne     1b

        @ Supervisor stack near the top of the first 64MB of SDRAM.
        ldr     r0, =0xD3
        msr     cpsr_c, r0
        ldr     sp, =0x04000000

        @ Zero BSS.
        ldr     r0, =__bss_start
        ldr     r1, =__bss_end
        mov     r2, #0
2:      cmp     r0, r1
        bhs     3f
        str     r2, [r0], #4
        b       2b
3:
        bl      uart_init
        bl      fb_init
        bl      usb_init
        bl      core_init
        bl      shell_run
4:      b       4b

@ ---------------------------------------------------------------
@ UART0 (PL011) at 115200 8N1.
uart_init:
        ldr     r0, =GPIO_BASE
        ldr     r1, [r0, #4]            @ GPFSEL1
        bic     r1, r1, #0x3F000        @ clear FSEL14 and FSEL15
        orr     r1, r1, #0x24000        @ both ALT0 (UART0 TXD/RXD)
        str     r1, [r0, #4]

        ldr     r0, =UART0_BASE
        mov     r1, #0
        str     r1, [r0, #0x30]         @ CR = disable
        ldr     r1, =0x7FF
        str     r1, [r0, #0x44]         @ ICR clear all
        mov     r1, #26
        str     r1, [r0, #0x24]         @ IBRD 26 (48MHz / 115200)
        mov     r1, #3
        str     r1, [r0, #0x28]         @ FBRD 3
        mov     r1, #0x70
        str     r1, [r0, #0x2C]         @ LCRH: 8 bits, no parity, 1 stop
        ldr     r1, =0x301
        str     r1, [r0, #0x30]         @ CR: UARTEN | TXE | RXE
        bx      lr

.global uart_putc
uart_putc:
        ldr     r1, =UART0_BASE
1:      ldr     r2, [r1, #0x18]         @ FR
        tst     r2, #0x20               @ TXFF
        bne     1b
        str     r0, [r1, #0x00]         @ DR
        bx      lr

.global uart_getc
uart_getc:
        ldr     r1, =UART0_BASE
        ldr     r2, [r1, #0x18]
        tst     r2, #0x10               @ RXFE
        bne     1f
        ldr     r0, [r1, #0x00]
        and     r0, r0, #0xFF
        bx      lr
1:      mvn     r0, #0
        bx      lr

@ ---------------------------------------------------------------
@ Mailbox property call.  r0 = property buffer (16-byte aligned),
@ r1 = channel.  Returns r0 = mailbox response value.
.global mailbox_call
mailbox_call:
        push    {r4-r7, lr}
        mov     r4, r0
        mov     r7, r1
        ldr     r5, =MBOX_BASE
        DSB
1:      ldr     r0, [r5, #0x18]         @ STATUS
        tst     r0, #0x80000000         @ full
        bne     1b
        and     r1, r4, #0xFFFFFFF0
        orr     r1, r1, r7
        str     r1, [r5, #0x20]         @ WRITE
        DSB
2:      ldr     r0, [r5, #0x18]
        tst     r0, #0x40000000         @ empty
        bne     2b
        ldr     r0, [r5, #0x00]         @ READ
        DSB
        pop     {r4-r7, pc}

@ Ask the GPU firmware to power on the USB power domain (id 3).
.global mailbox_power_on_usb
mailbox_power_on_usb:
        push    {r4, lr}
        ldr     r4, =usb_power_msg
        mov     r1, #8
        bl      mailbox_call
        pop     {r4, pc}

@ ---------------------------------------------------------------
@ Framebuffer mailbox allocation.
.section .data
.balign 16
fb_msg:
        .word   140                     @ 35 words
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
.balign 16
power_off_msg:
        .word   32
        .word   0
        .word   0x00028001, 8, 0, 0, 0
        .word   0

.section .text
.global fb_init, fb_redraw_text, fb_redraw_gfx
.global console_clear, console_write, console_backspace
.global gfx_enable, gfx_disable, gfx_clear, gfx_plot
.global platform_ticks, platform_reset, platform_shutdown
.global input_push, platform_keyboard_poll, usb_poll
.global fb_base, fb_pitch, fb_width, fb_height, gfx_mode, gfx_buf

fb_init:
        push    {r4-r7, lr}
        ldr     r0, =fb_msg
        mov     r1, #8
        bl      mailbox_call
        ldr     r4, =fb_msg
        ldr     r5, [r4, #112]          @ tag 0x40001 response: base (index 28)
        ldr     r6, [r4, #116]          @ size (index 29)
        ldr     r7, [r4, #132]          @ pitch (index 33)
        bic     r5, r5, #0xC0000000
        ldr     r0, =fb_base
        str     r5, [r0]
        cmp     r5, #0
        bne     1f
        ldr     r7, =FB_DEFAULT_W*4     @ fallback pitch for drawing tests
1:      cmp     r7, #0
        bne     2f
        ldr     r7, =FB_DEFAULT_W*4
2:      ldr     r0, =fb_pitch
        str     r7, [r0]
        ldr     r5, [r4, #20]           @ actual width (index 5)
        cmp     r5, #0
        bne     3f
        ldr     r5, =FB_DEFAULT_W
3:      ldr     r0, =fb_width
        str     r5, [r0]
        ldr     r5, [r4, #24]           @ actual height (index 6)
        cmp     r5, #0
        bne     4f
        ldr     r5, =FB_DEFAULT_H
4:      ldr     r0, =fb_height
        str     r5, [r0]
        @ Clear console state and screen.
        bl      console_clear
        pop     {r4-r7, pc}

@ Fill the whole framebuffer black.
fb_clear_black:
        push    {r4-r6, lr}
        ldr     r4, =fb_base
        ldr     r4, [r4]
        cmp     r4, #0
        beq     2f
        ldr     r5, =fb_pitch
        ldr     r5, [r5]
        ldr     r6, =fb_height
        ldr     r6, [r6]
        mul     r6, r5, r6
        lsr     r6, r6, #2
        mov     r1, #0
1:      str     r1, [r4], #4
        subs    r6, r6, #1
        bne     1b
2:      pop     {r4-r6, pc}

@ Draw one 8x8 glyph.  r0 = cell x, r1 = cell y, r2 = ASCII character.
fb_draw_glyph:
        push    {r4-r11, lr}
        ldr     r3, =fb_base
        ldr     r3, [r3]
        cmp     r3, #0
        beq     glyph_done
        ldr     r4, =gfx_mode
        ldr     r4, [r4]
        cmp     r4, #0
        bne     glyph_done
        mov     r4, r0
        mov     r5, r1
        lsl     r4, r4, #3              @ px
        lsl     r5, r5, #3              @ py
        ldr     r0, =((CON_COLS-1)*8)
        cmp     r4, r0
        bhi     glyph_done
        ldr     r0, =((CON_ROWS-1)*8)
        cmp     r5, r0
        bhi     glyph_done
        and     r2, r2, #0x7F
        lsl     r6, r2, #3
        ldr     r7, =font_data
        add     r6, r7, r6              @ glyph bytes
        ldr     r8, =fb_pitch
        ldr     r8, [r8]
        @ row pointer = base + py*pitch + px*4
        mul     r9, r5, r8
        add     r9, r3, r9
        lsl     r10, r4, #2
        add     r9, r9, r10
        mov     r10, #0                 @ row index
glyph_row:
        ldrb    r11, [r6, r10]
        mov     r12, #0                 @ bit/column index
        ldr     lr, =0x00FFFFFF
glyph_col:
        mov     r0, #1
        mov     r1, r12
        lsl     r0, r0, r1
        tst     r11, r0
        moveq   r2, #0
        movne   r2, lr
        str     r2, [r9], #4
        add     r12, r12, #1
        cmp     r12, #8
        bne     glyph_col
        add     r9, r9, r8
        sub     r9, r9, #32
        add     r10, r10, #1
        cmp     r10, #8
        bne     glyph_row
glyph_done:
        pop     {r4-r11, pc}

@ Redraw all text cells to the framebuffer.
fb_redraw_text:
        push    {r4-r9, lr}
        bl      fb_clear_black
        ldr     r4, =con_y
        mov     r5, #0                  @ row
redraw_row:
        mov     r6, #0                  @ col
redraw_col:
        mov     r0, #CON_COLS
        mul     r7, r5, r0
        add     r7, r7, r6
        ldr     r8, =text_cells
        ldrb    r2, [r8, r7]
        cmp     r2, #' '
        beq     1f
        mov     r0, r6
        mov     r1, r5
        bl      fb_draw_glyph
1:      add     r6, r6, #1
        cmp     r6, #CON_COLS
        bne     redraw_col
        add     r5, r5, #1
        cmp     r5, #CON_ROWS
        bne     redraw_row
        pop     {r4-r9, pc}

@ Redraw the 320x200 2-colour graphics buffer at 2x scale.
fb_redraw_gfx:
        push    {r4-r11, lr}
        bl      fb_clear_black
        ldr     r4, =fb_base
        ldr     r4, [r4]
        cmp     r4, #0
        beq     redraw_gfx_done
        ldr     r5, =fb_pitch
        ldr     r5, [r5]
        ldr     r6, =gfx_buf
        mov     r7, #0                  @ y
rg_y:
        mov     r8, #0                  @ x
rg_x:
        ldrb    r9, [r6]
        add     r6, r6, #1
        cmp     r9, #0
        beq     rg_next
        @ pixel (x,y) -> fb offset y*2*pitch + x*2*4
        lsl     r10, r7, #1
        mul     r10, r10, r5
        lsl     r11, r8, #1
        lsl     r11, r11, #2
        add     r10, r10, r11
        add     r10, r4, r10
        ldr     r12, =0x00FFFFFF
        str     r12, [r10]
        str     r12, [r10, #4]
        add     r10, r10, r5
        str     r12, [r10]
        str     r12, [r10, #4]
rg_next:
        add     r8, r8, #1
        cmp     r8, #GFX_W
        bne     rg_x
        add     r7, r7, #1
        cmp     r7, #GFX_H
        bne     rg_y
redraw_gfx_done:
        pop     {r4-r11, pc}

@ ---------------------------------------------------------------
@ Console.
console_clear:
        push    {r4-r6, lr}
        ldr     r0, =con_x
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =con_y
        str     r1, [r0]
        ldr     r0, =text_cells
        ldr     r2, =CON_COLS*CON_ROWS
        mov     r3, #' '
1:      strb    r3, [r0], #1
        subs    r2, r2, #1
        bne     1b
        ldr     r0, =gfx_mode
        ldr     r0, [r0]
        cmp     r0, #0
        bne     2f
        bl      fb_clear_black
2:      pop     {r4-r6, pc}

@ Advance to the next line and scroll the text buffer when needed.
console_newline:
        push    {r4-r11, lr}
        ldr     r0, =con_x
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =con_y
        ldr     r1, [r0]
        add     r1, r1, #1
        str     r1, [r0]
        cmp     r1, #CON_ROWS
        bne     cnew_done
        @ scroll rows 1..59 to 0..58
        ldr     r2, =text_cells
        mov     r3, r2
        add     r4, r2, #CON_COLS
        ldr     r5, =SCROLL_COUNT
1:      ldrb    r6, [r4], #1
        strb    r6, [r3], #1
        subs    r5, r5, #1
        bne     1b
        mov     r5, #CON_COLS
        mov     r6, #' '
2:      strb    r6, [r3], #1
        subs    r5, r5, #1
        bne     2b
        mov     r1, #CON_ROWS-1
        ldr     r0, =con_y
        str     r1, [r0]
        ldr     r0, =gfx_mode
        ldr     r0, [r0]
        cmp     r0, #0
        bne     cnew_done
        bl      fb_redraw_text
cnew_done:
        pop     {r4-r11, pc}

.global console_write
console_write:
        push    {r4-r10, lr}
        mov     r4, r0
        @ Mirror to UART0.
        cmp     r4, #13
        bne     1f
        mov     r0, #13
        bl      uart_putc
        mov     r0, #10
        bl      uart_putc
        b       2f
1:      mov     r0, r4
        bl      uart_putc
2:      cmp     r4, #13
        beq     cw_newline
        cmp     r4, #0x20
        blo     cw_done
        cmp     r4, #0x7E
        bhi     cw_done
        ldr     r5, =con_x
        ldr     r6, =con_y
        ldr     r7, [r5]
        cmp     r7, #CON_COLS
        blo     cw_room
        bl      console_newline
        ldr     r7, [r5]
cw_room:
        @ store character in the text cell buffer
        ldr     r8, [r6]
        mov     r0, #CON_COLS
        mul     r9, r8, r0
        add     r9, r9, r7
        ldr     r10, =text_cells
        strb    r4, [r10, r9]
        mov     r0, r7
        mov     r1, r8
        mov     r2, r4
        bl      fb_draw_glyph
        add     r7, r7, #1
        str     r7, [r5]
        cmp     r7, #CON_COLS
        bne     cw_done
cw_newline:
        bl      console_newline
cw_done:
        pop     {r4-r10, pc}

@ Erase the character left of the cursor and leave the cursor there.
.global console_backspace
console_backspace:
        push    {r4-r9, lr}
        ldr     r4, =con_x
        ldr     r5, =con_y
        ldr     r6, [r4]
        cmp     r6, #0
        bne     1f
        ldr     r7, [r5]
        cmp     r7, #0
        beq     cb_done
        sub     r7, r7, #1
        str     r7, [r5]
        mov     r6, #CON_COLS-1
        str     r6, [r4]
        b       2f
1:      sub     r6, r6, #1
        str     r6, [r4]
2:              ldr     r7, [r5]
        mov     r0, #CON_COLS
        mul     r8, r7, r0
        add     r8, r8, r6
        ldr     r9, =text_cells
        mov     r0, #' '
        strb    r0, [r9, r8]
        mov     r0, r6
        mov     r1, r7
        mov     r2, #' '
        bl      fb_draw_glyph
        @ Refresh the serial mirror too.
        mov     r0, #8
        bl      uart_putc
        mov     r0, #' '
        bl      uart_putc
        mov     r0, #8
        bl      uart_putc
cb_done:
        pop     {r4-r9, pc}

@ ---------------------------------------------------------------
@ Graphics display (320x200, 2 colours).
.global gfx_enable
gfx_enable:
        push    {r4, lr}
        ldr     r0, =gfx_mode
        mov     r1, #1
        str     r1, [r0]
        bl      fb_redraw_gfx
        pop     {r4, pc}

.global gfx_disable
gfx_disable:
        push    {r4, lr}
        ldr     r0, =gfx_mode
        mov     r1, #0
        str     r1, [r0]
        bl      fb_redraw_text
        pop     {r4, pc}

.global gfx_clear
@ r0 = colour index.  With two colours, 0 is black and any other value white.
gfx_clear:
        push    {r4-r6, lr}
        cmp     r0, #0
        moveq   r1, #0
        movne   r1, #1
        mov     r2, #0
        orr     r2, r2, r1
        orr     r2, r2, r1, lsl #8
        orr     r2, r2, r1, lsl #16
        orr     r2, r2, r1, lsl #24
        ldr     r3, =gfx_buf
        mov     r4, #(GFX_W*GFX_H)/4
1:      str     r2, [r3], #4
        subs    r4, r4, #1
        bne     1b
        ldr     r0, =gfx_mode
        ldr     r0, [r0]
        cmp     r0, #0
        beq     2f
        bl      fb_redraw_gfx
2:      pop     {r4-r6, pc}

.global gfx_plot
@ r0 = x, r1 = y, r2 = colour.  Returns r0 = 0, or -1 when out of bounds.
gfx_plot:
        push    {r4-r7, lr}
        cmp     r0, #GFX_W
        bhs     gp_fail
        cmp     r1, #GFX_H
        bhs     gp_fail
        cmp     r2, #0
        moveq   r3, #0
        movne   r3, #1
        mov     r4, #GFX_W
        mul     r5, r1, r4
        add     r5, r5, r0
        ldr     r6, =gfx_buf
        strb    r3, [r6, r5]
        ldr     r6, =gfx_mode
        ldr     r6, [r6]
        cmp     r6, #0
        beq     gp_ok
        ldr     r6, =fb_base
        ldr     r6, [r6]
        cmp     r6, #0
        beq     gp_ok
        ldr     r7, =fb_pitch
        ldr     r7, [r7]
        lsl     r4, r1, #1
        mul     r4, r4, r7
        lsl     r5, r0, #1
        lsl     r5, r5, #2
        add     r4, r4, r5
        add     r4, r4, r6
        cmp     r3, #0
        moveq   r2, #0
        movne   r2, #0x00FFFFFF
        str     r2, [r4]
        str     r2, [r4, #4]
        add     r4, r4, r7
        str     r2, [r4]
        str     r2, [r4, #4]
gp_ok:
        mov     r0, #0
        pop     {r4-r7, pc}
gp_fail:
        mvn     r0, #0
        pop     {r4-r7, pc}

@ ---------------------------------------------------------------
@ System timer (1 MHz) and power control.
.global platform_ticks
platform_ticks:
        ldr     r2, =SYSTEM_TIMER_BASE
        ldr     r0, [r2, #4]            @ CL0 low
        ldr     r1, [r2, #8]            @ CL0 high
        bx      lr

.global platform_reset
platform_reset:
        ldr     r0, =WDOG_BASE
        ldr     r1, =0x5A00000A
        str     r1, [r0, #0x24]         @ PM_WDOG: password | 10 ticks
        ldr     r1, =0x5A000020
        str     r1, [r0, #0x1C]         @ PM_RSTC: full reset
1:      b       1b

.global platform_shutdown
platform_shutdown:
        ldr     r0, =WDOG_BASE
        ldr     r2, [r0, #0x20]         @ PM_RSTS
        ldr     r3, =0xFFFFF000
        and     r2, r2, r3
        ldr     r3, =0x5A000555         @ poweroff partition 63
        orr     r2, r2, r3
        str     r2, [r0, #0x20]
        ldr     r1, =0x5A00000A
        str     r1, [r0, #0x24]         @ PM_WDOG: password | 10 ticks
        ldr     r1, =0x5A000020
        str     r1, [r0, #0x1C]         @ PM_RSTC: full reset
1:      b       1b

@ ---------------------------------------------------------------
@ Input event queue (ASCII and special KEY_* codes).
.global input_push
input_push:
        ldr     r1, =in_count
        ldr     r2, [r1]
        cmp     r2, #64
        bhs     2f
        ldr     r3, =in_tail
        ldr     r12, [r3]
        ldr     r3, =in_buf
        strb    r0, [r3, r12]
        add     r12, r12, #1
        and     r12, r12, #63
        ldr     r3, =in_tail
        str     r12, [r3]
        add     r2, r2, #1
        str     r2, [r1]
2:      bx      lr

.global platform_keyboard_poll
platform_keyboard_poll:
        push    {r4-r6, lr}
        bl      usb_poll
        ldr     r4, =in_count
        ldr     r5, [r4]
        cmp     r5, #0
        beq     pk_none
        ldr     r6, =in_head
        ldr     r0, [r6]
        ldr     r1, =in_buf
        ldrb    r2, [r1, r0]
        add     r0, r0, #1
        and     r0, r0, #63
        str     r0, [r6]
        sub     r5, r5, #1
        str     r5, [r4]
        mov     r0, r2
        pop     {r4-r6, pc}
pk_none:
        @ Fallback input from UART0, for serial consoles and emulators.
        bl      uart_getc
        cmp     r0, #0
        blt     pk_empty
        cmp     r0, #13
        beq     pk_cr
        cmp     r0, #10
        beq     pk_cr
        cmp     r0, #8
        beq     pk_del
        cmp     r0, #127
        beq     pk_del
        cmp     r0, #27
        beq     pk_stop
        cmp     r0, #0x20
        blo     pk_none
        cmp     r0, #0x7F
        bhs     pk_none
        pop     {r4-r6, pc}
pk_cr:  mov     r0, #13
        pop     {r4-r6, pc}
pk_del: mov     r0, #0x7f
        pop     {r4-r6, pc}
pk_stop:
        mov     r0, #0x82
        pop     {r4-r6, pc}
pk_empty:
        mov     r0, #0xff
        pop     {r4-r6, pc}

@ ---------------------------------------------------------------
.section .bss
.balign 4
.global fb_base, fb_pitch, fb_width, fb_height, gfx_mode, gfx_buf
fb_base:        .skip 4
fb_pitch:       .skip 4
fb_width:       .skip 4
fb_height:      .skip 4
gfx_mode:       .skip 4
con_x:          .skip 4
con_y:          .skip 4
in_head:        .skip 4
in_tail:        .skip 4
in_count:       .skip 4
in_buf:         .skip 64
text_cells:     .skip CON_COLS*CON_ROWS
.balign 4
gfx_buf:        .skip GFX_W*GFX_H

@ Low exception vectors copied to address 0.  Each entry is
@ "ldr pc, [pc, #24]", which loads the absolute handler address from
@ the table at offsets 0x20..0x3c.
.section .rodata
.balign 4
low_vectors:
        .word   0xE59FF018, 0xE59FF018, 0xE59FF018, 0xE59FF018
        .word   0xE59FF018, 0xE59FF018, 0xE59FF018, 0xE59FF018
        .word   start, hang_handler, svc_return, hang_handler
        .word   hang_handler, hang_handler, hang_handler, hang_handler

@ Embedded 8x8 ASCII font, generated from the public-domain font8x8_basic.
.balign 4
.global font_data
.include "font.inc"
