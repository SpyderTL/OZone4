// OZone4 - rpi4-xr18 standalone Raspberry Pi 4 AArch64 kernel.
// Graphics: 1280x720x32 framebuffer.  Network: GENET Ethernet with DHCP.
// Sends X-AIR OSC discovery and /meters/4 subscriptions to 192.168.0.2
// every 8 seconds, stores the 100 meter values and draws them as bar graphs.

.arch armv8-a
.include "defs.inc"

.equ UART0_BASE,        0xFE201000
.equ GPIO_BASE,         0xFE200000
.equ MBOX_BASE,         0xFE00B880
.equ SYS_TIMER_BASE,    0xFE003000

.equ FB_W,              1280
.equ FB_H,              720
.equ FB_VIRT_H,         (FB_H * 2)

.equ BAR_LEFT,          30
.equ BAR_TOP,           20
.equ BAR_W,             10
.equ BAR_PITCH,         12
.equ PLOT_H,            680
.equ PLOT_BOTTOM,       700

.equ OSC_PORT,          10024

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
        bl      screen_init
        bl      log_boot
        bl      genet_init
        bl      log_genet

        // DHCP: retry until an address is obtained.
dhcp_retry:
        bl      dhcp_acquire
        cbnz    x0, dhcp_failed
        bl      log_dhcp_ok
        b       boot_ready
dhcp_failed:
        bl      log_dhcp_fail
        mov     x0, #500
        bl      delay_ms
        b       dhcp_retry

boot_ready:
        bl      platform_ticks
        ldr     x1, =next_osc_time
        str     w0, [x1]
        ldr     x1, =next_frame_time
        mov     w2, #16667
        add     w0, w0, w2
        str     w0, [x1]
        b       main_loop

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

uart_putc:
        ldr     x1, =UART0_BASE
1:      ldr     w2, [x1, #0x18]
        tst     w2, #0x20
        b.ne    1b
        str     w0, [x1, #0x00]
        ret

// x0 = zero-terminated ASCII string.
log_str:
        SAVE_ALL
        mov     x19, x0
1:      ldrb    w0, [x19], #1
        cbz     w0, 2f
        bl      uart_putc
        b       1b
2:      RESTORE_ALL

// x0 = 32-bit value, prints 8 hex digits.
log_hex32:
        SAVE_ALL
        mov     w19, w0
        mov     w20, #32
1:      sub     w20, w20, #4
        lsr     w0, w19, w20
        and     w0, w0, #0xF
        ldr     x1, =hex_digits
        ldrb    w0, [x1, x0]
        bl      uart_putc
        cbnz    w20, 1b
        RESTORE_ALL

log_boot:
        PROLOG
        ldr     x0, =str_boot
        bl      log_str
        EPILOG

log_genet:
        PROLOG
        ldr     x0, =str_genet
        bl      log_str
        ldr     x0, =genet_present
        ldr     w0, [x0]
        bl      log_hex32
        ldr     x0, =str_crlf
        bl      log_str
        EPILOG

log_dhcp_ok:
        PROLOG
        ldr     x0, =str_dhcp_ok
        bl      log_str
        ldr     x2, =net_ip
        ldrb    w0, [x2, #0]
        lsl     w0, w0, #24
        ldrb    w3, [x2, #1]
        lsl     w3, w3, #16
        orr     w0, w0, w3
        ldrb    w3, [x2, #2]
        lsl     w3, w3, #8
        orr     w0, w0, w3
        ldrb    w3, [x2, #3]
        orr     w0, w0, w3
        bl      log_hex32
        ldr     x0, =str_crlf
        bl      log_str
        EPILOG

log_dhcp_fail:
        PROLOG
        ldr     x0, =str_dhcp_fail
        bl      log_str
        EPILOG

// ---------------------------------------------------------------
// Mailbox property call.  x0 = buffer, x1 = channel -> x0 = response.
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

.section .data
.balign 16
fb_msg:
        .word   140
        .word   0
        .word   0x00048003, 8, 0, FB_W, FB_H
        .word   0x00048004, 8, 0, FB_W, FB_VIRT_H
        .word   0x00048009, 8, 0, 0, 0
        .word   0x00048005, 4, 0, 32
        .word   0x00048006, 4, 0, 1
        .word   0x00040001, 8, 0, 4096, 0
        .word   0x00040008, 4, 0, 0
        .word   0

.balign 16
fb_offset_msg:
        .word   32
        .word   0
        .word   0x00048009, 8, 0, 0, 0
        .word   0

.balign 16
fb_vsync_msg:
        .word   32
        .word   0
        .word   0x0004800E, 4, 0, 0
        .word   0

.section .text
fb_init:
        SAVE_ALL
        ldr     x0, =fb_msg
        mov     x1, #8
        bl      mailbox_call
        ldr     x19, =fb_msg
        ldr     w20, [x19, #112]
        ldr     w21, [x19, #132]
        ldr     x1, =0x3FFFFFFF
        and     x20, x20, x1
        ldr     x0, =fb_base
        str     x20, [x0]
        cbnz    x21, 1f
        ldr     x21, =(FB_W*4)
1:      ldr     x0, =fb_pitch
        str     x21, [x0]
        ldr     w20, [x19, #20]
        cbnz    w20, 2f
        ldr     w20, =FB_W
2:      ldr     x0, =fb_width
        str     w20, [x0]
        ldr     w20, [x19, #24]
        cbnz    w20, 3f
        ldr     w20, =FB_H
3:      ldr     x0, =fb_height
        str     w20, [x0]
        RESTORE_ALL

// Set the visible vertical offset in pixels.  w0 = offset.
fb_set_offset:
        PROLOG
        ldr     x19, =fb_offset_msg
        mov     w1, #0
        str     w1, [x19, #20]
        str     w0, [x19, #24]
        mov     x0, x19
        mov     x1, #8
        bl      mailbox_call
        EPILOG

// Wait for the next vertical blank.  Firmware answers when the frame ends.
fb_wait_vsync:
        PROLOG
        ldr     x0, =fb_vsync_msg
        mov     x1, #8
        bl      mailbox_call
        EPILOG

// Show the buffer just drawn in fb_draw_y, then select the other buffer.
fb_flip:
        PROLOG
        bl      fb_wait_vsync
        ldr     x0, =fb_draw_y
        ldr     w19, [x0]
        mov     w0, w19
        bl      fb_set_offset
        cmp     w19, #0
        b.ne    fbf_was_back
        mov     w20, #FB_H
        b       fbf_set
fbf_was_back:
        mov     w20, #0
fbf_set:
        ldr     x0, =fb_draw_y
        str     w20, [x0]
        EPILOG

// Fill rectangle.  x0=x, x1=y, x2=width, x3=height, w4=colour.
fb_fill_rect:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, x2
        mov     x22, x3
        mov     w23, w4
        ldr     x0, =fb_base
        ldr     x0, [x0]
        cbz     x0, ffr_done
        ldr     x1, =fb_pitch
        ldr     x1, [x1]
        ldr     x3, =fb_draw_y
        ldr     w3, [x3]
        add     x20, x20, x3
        mul     x2, x20, x1
        add     x2, x2, x0
        lsl     x3, x19, #2
        add     x2, x2, x3
ffr_row:
        cbz     x22, ffr_done
        mov     x4, x2
        mov     x5, x21
ffr_col:
        cbz     x5, ffr_next
        str     w23, [x4], #4
        sub     x5, x5, #1
        b       ffr_col
ffr_next:
        add     x2, x2, x1
        sub     x22, x22, #1
        b       ffr_row
ffr_done:
        RESTORE_ALL

// Clear both screen buffers and reset meter values.
screen_init:
        PROLOG
        ldr     x0, =fb_draw_y
        str     wzr, [x0]
        bl      screen_clear
        mov     w0, #FB_H
        ldr     x1, =fb_draw_y
        str     w0, [x1]
        bl      screen_clear
        ldr     x0, =meter_values
        mov     x1, #200
        bl      net_zero
        EPILOG

screen_clear:
        ldr     x0, =fb_width
        ldr     w0, [x0]
        mov     x2, x0
        ldr     x0, =fb_height
        ldr     w0, [x0]
        mov     x3, x0
        mov     x0, #0
        mov     x1, #0
        ldr     w4, =0x00201810
        b       fb_fill_rect

// Redraw bars for any changed meter value.
render_frame:
        SAVE_ALL
        mov     x19, #0
rf_loop:
        cmp     x19, #100
        b.hs    rf_done
        ldr     x0, =meter_values
        lsl     x1, x19, #1
        ldrsh   w20, [x0, x1]
        // height = (raw + 25600) * 680 / 25600, floor -100 dB, top 0 dB.
        mov     x21, #0
        mov     w23, #25600
        add     w22, w20, w23
        cmp     w22, #0
        b.le    rf_h_ready
        cmp     w22, w23
        b.ge    rf_h_max
        mov     w24, #PLOT_H
        mul     w22, w22, w24
        mov     w24, #25600
        udiv    w21, w22, w24
        b       rf_h_ready
rf_h_max:
        mov     x21, #PLOT_H
rf_h_ready:
        mov     x23, #BAR_PITCH
        mul     x23, x19, x23
        add     x23, x23, #BAR_LEFT
        // Clear the full bar.
        mov     x0, x23
        mov     x1, #BAR_TOP
        mov     x2, #BAR_W
        mov     x3, #PLOT_H
        ldr     w4, =0x00201810
        bl      fb_fill_rect
        cbz     x21, rf_next
        // y0 = PLOT_BOTTOM - height
        mov     x24, #PLOT_BOTTOM
        sub     x24, x24, x21
        // Red top region: rows 20..88.
        cmp     x24, #88
        b.hs    rf_no_red
        mov     x0, x23
        mov     x1, x24
        mov     x2, #BAR_W
        mov     x3, #88
        sub     x3, x3, x24
        ldr     w4, =0x002030FF
        bl      fb_fill_rect
rf_no_red:
        // Yellow region: rows 88..190.
        mov     x25, x24
        cmp     x25, #88
        b.hs    1f
        mov     x25, #88
1:      cmp     x25, #190
        b.hs    rf_no_yellow
        mov     x0, x23
        mov     x1, x25
        mov     x2, #BAR_W
        mov     x3, #190
        sub     x3, x3, x25
        ldr     w4, =0x0020D0FF
        bl      fb_fill_rect
rf_no_yellow:
        // Green region: rows 190..700.
        mov     x25, x24
        cmp     x25, #190
        b.hs    2f
        mov     x25, #190
2:      cmp     x25, #PLOT_BOTTOM
        b.hs    rf_next
        mov     x0, x23
        mov     x1, x25
        mov     x2, #BAR_W
        mov     x3, #PLOT_BOTTOM
        sub     x3, x3, x25
        ldr     w4, =0x0040D020
        bl      fb_fill_rect
rf_next:
        add     x19, x19, #1
        b       rf_loop
rf_done:
        RESTORE_ALL

// ---------------------------------------------------------------
// Timers.
platform_ticks:
        ldr     x1, =SYS_TIMER_BASE
        ldr     w0, [x1, #4]
        ret

// Wait x0 milliseconds.
.global delay_ms
delay_ms:
        PROLOG
        cbz     x0, dm_done
        mov     x19, x0
        mov     x2, #1000
        mul     x19, x19, x2
        ldr     x1, =SYS_TIMER_BASE
        ldr     w20, [x1, #4]
dm_loop:
        ldr     x1, =SYS_TIMER_BASE
        ldr     w0, [x1, #4]
        sub     w0, w0, w20
        uxtw    x0, w0
        cmp     x0, x19
        b.lo    dm_loop
dm_done:
        EPILOG

// ---------------------------------------------------------------
// Network helpers.
// x0 = dest ptr, x1 = src ptr, copy 4 bytes.
net_copy4:
        mov     x2, #0
1:      ldrb    w3, [x1, x2]
        strb    w3, [x0, x2]
        add     x2, x2, #1
        cmp     x2, #4
        b.ne    1b
        ret

// x0 = ptr, w1 = value.  Store 16-bit big-endian.
net_store_be16:
        lsr     w2, w1, #8
        strb    w2, [x0]
        strb    w1, [x0, #1]
        ret

// x0 = ptr, w1 = value.  Store 32-bit big-endian.
net_store_be32:
        lsr     w2, w1, #24
        strb    w2, [x0]
        lsr     w2, w1, #16
        strb    w2, [x0, #1]
        lsr     w2, w1, #8
        strb    w2, [x0, #2]
        strb    w1, [x0, #3]
        ret

// x0 = ptr -> w0 = 16-bit big-endian value.
net_load_be16:
        ldrb    w1, [x0]
        ldrb    w2, [x0, #1]
        lsl     w1, w1, #8
        orr     w0, w1, w2
        ret

// x0 = ptr -> w0 = 32-bit big-endian value.
net_load_be32:
        ldrb    w1, [x0]
        ldrb    w2, [x0, #1]
        ldrb    w3, [x0, #2]
        ldrb    w4, [x0, #3]
        lsl     w1, w1, #24
        lsl     w2, w2, #16
        lsl     w3, w3, #8
        orr     w0, w1, w2
        orr     w0, w0, w3
        orr     w0, w0, w4
        ret

// Zero x1 bytes at x0.
net_zero:
        mov     x2, #0
1:      cmp     x2, x1
        b.hs    2f
        strb    wzr, [x0, x2]
        add     x2, x2, #1
        b       1b
2:      ret

// x0 = frame ptr.  IP header checksum over 20 bytes at +14 -> +24/+25.
net_ip_checksum:
        mov     x1, #14
        mov     x2, #10
        mov     w3, #0
1:      ldrb    w4, [x0, x1]
        lsl     w4, w4, #8
        add     x5, x1, #1
        ldrb    w6, [x0, x5]
        orr     w4, w4, w6
        add     w3, w3, w4
        add     x1, x1, #2
        subs    x2, x2, #1
        b.ne    1b
        lsr     w4, w3, #16
        and     w5, w3, #0xFFFF
        add     w3, w4, w5
        lsr     w4, w3, #16
        add     w3, w3, w4
        and     w3, w3, #0xFFFF
        mvn     w3, w3
        and     w3, w3, #0xFFFF
        lsr     w4, w3, #8
        strb    w4, [x0, #24]
        strb    w3, [x0, #25]
        ret

// ---------------------------------------------------------------
// DHCP client.
// Build DISCOVER (x0=1) or REQUEST (x0=3) in net_frame_tx; x1=1 for request.
dhcp_build:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        ldr     x21, =net_frame_tx
        mov     x0, x21
        mov     x1, #352
        bl      net_zero
        ldr     x22, =genet_mac
        mov     x0, #0xFF
        mov     x1, #0
1:      strb    w0, [x21, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    1b
        mov     x1, #0
2:      ldrb    w2, [x22, x1]
        add     x3, x21, #6
        strb    w2, [x3, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    2b
        mov     x0, #0x08
        strb    w0, [x21, #12]
        strb    wzr, [x21, #13]
        mov     x0, #0x45
        strb    w0, [x21, #14]
        mov     x0, #0x01
        strb    w0, [x21, #16]
        mov     x0, #0x48
        strb    w0, [x21, #17]
        mov     x0, #64
        strb    w0, [x21, #22]
        mov     x0, #17
        strb    w0, [x21, #23]
        mov     x0, #0xFF
        mov     x1, #30
3:      strb    w0, [x21, x1]
        add     x1, x1, #1
        cmp     x1, #34
        b.ne    3b
        mov     x0, #0x44
        strb    w0, [x21, #35]
        mov     x0, #0x43
        strb    w0, [x21, #37]
        mov     x0, #0x01
        strb    w0, [x21, #38]
        mov     x0, #0x34
        strb    w0, [x21, #39]
        mov     x0, #1
        strb    w0, [x21, #42]
        strb    w0, [x21, #43]
        mov     x0, #6
        strb    w0, [x21, #44]
        ldr     x0, =net_dhcp_xid
        ldr     w1, [x0]
        add     x0, x21, #46
        bl      net_store_be32
        mov     x0, #0x80
        strb    w0, [x21, #52]
        mov     x1, #0
4:      ldrb    w2, [x22, x1]
        add     x3, x21, #70
        strb    w2, [x3, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    4b
        mov     x0, #0x63
        strb    w0, [x21, #278]
        mov     x0, #0x82
        strb    w0, [x21, #279]
        mov     x0, #0x53
        strb    w0, [x21, #280]
        mov     x0, #0x63
        strb    w0, [x21, #281]
        add     x23, x21, #282
        mov     x0, #53
        strb    w0, [x23]
        mov     x0, #1
        strb    w0, [x23, #1]
        strb    w19, [x23, #2]
        add     x23, x23, #3
        cbz     x20, dhcp_opt_55
        mov     x0, #50
        strb    w0, [x23]
        mov     x0, #4
        strb    w0, [x23, #1]
        ldr     x0, =net_dhcp_offer
        add     x1, x23, #2
        mov     x2, #0
5:      ldrb    w3, [x0, x2]
        strb    w3, [x1, x2]
        add     x2, x2, #1
        cmp     x2, #4
        b.ne    5b
        add     x23, x23, #6
        mov     x0, #54
        strb    w0, [x23]
        mov     x0, #4
        strb    w0, [x23, #1]
        ldr     x0, =net_dhcp_server
        add     x1, x23, #2
        mov     x2, #0
6:      ldrb    w3, [x0, x2]
        strb    w3, [x1, x2]
        add     x2, x2, #1
        cmp     x2, #4
        b.ne    6b
        add     x23, x23, #6
dhcp_opt_55:
        mov     x0, #55
        strb    w0, [x23]
        mov     x0, #3
        strb    w0, [x23, #1]
        mov     x0, #1
        strb    w0, [x23, #2]
        mov     x0, #3
        strb    w0, [x23, #3]
        mov     x0, #6
        strb    w0, [x23, #4]
        mov     x0, #0xFF
        strb    w0, [x23, #5]
        ldr     x0, =net_frame_tx
        bl      net_ip_checksum
        mov     x0, #342
        RESTORE_ALL

// x0 = frame ptr, x1 = len -> w0 = DHCP message type or 0.
dhcp_parse_reply:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        cmp     x20, #282
        b.lo    dpr_bad
        ldrb    w0, [x19, #12]
        cmp     w0, #0x08
        b.ne    dpr_bad
        ldrb    w0, [x19, #13]
        cbnz    w0, dpr_bad
        ldrb    w0, [x19, #23]
        cmp     w0, #17
        b.ne    dpr_bad
        ldrb    w0, [x19, #14]
        and     w0, w0, #0x0F
        lsl     w0, w0, #2
        add     x21, x19, #14
        add     x21, x21, x0
        add     x22, x21, #8
        mov     x0, x21
        bl      net_load_be16
        cmp     w0, #67
        b.ne    dpr_bad
        add     x0, x21, #2
        bl      net_load_be16
        cmp     w0, #68
        b.ne    dpr_bad
        ldrb    w0, [x22]
        cmp     w0, #2
        b.ne    dpr_bad
        add     x0, x22, #4
        bl      net_load_be32
        ldr     x1, =net_dhcp_xid
        ldr     w1, [x1]
        cmp     w0, w1
        b.ne    dpr_bad
        add     x23, x22, #236
        ldrb    w0, [x23]
        cmp     w0, #0x63
        b.ne    dpr_bad
        ldrb    w0, [x23, #1]
        cmp     w0, #0x82
        b.ne    dpr_bad
        ldrb    w0, [x23, #2]
        cmp     w0, #0x53
        b.ne    dpr_bad
        ldrb    w0, [x23, #3]
        cmp     w0, #0x63
        b.ne    dpr_bad
        ldr     x0, =net_dhcp_mask
        mov     x1, #12
        bl      net_zero
        ldr     x0, =net_dhcp_offer
        add     x1, x22, #16
        bl      net_copy4
        add     x23, x22, #240
        add     x24, x19, x20
        mov     x25, #0
dhcp_opt_loop:
        cmp     x23, x24
        b.hs    dhcp_opt_done
        ldrb    w0, [x23]
        cbz     w0, dhcp_opt_zero
        cmp     w0, #255
        b.eq    dhcp_opt_done
        add     x1, x23, #1
        cmp     x1, x24
        b.hs    dhcp_opt_done
        ldrb    w2, [x1]
        add     x3, x23, #2
        add     x4, x3, x2
        cmp     x4, x24
        b.hi    dhcp_opt_done
        cmp     w0, #53
        b.eq    dhcp_c_53
        cmp     w0, #54
        b.eq    dhcp_c_54
        cmp     w0, #1
        b.eq    dhcp_c_1
        cmp     w0, #3
        b.eq    dhcp_c_3
        cmp     w0, #6
        b.eq    dhcp_c_6
        b       dhcp_opt_adv
dhcp_c_53:
        cmp     w2, #1
        b.lo    dhcp_opt_adv
        ldrb    w25, [x3]
        b       dhcp_opt_adv
dhcp_c_54:
        cmp     w2, #4
        b.lo    dhcp_opt_adv
        ldr     x5, =net_dhcp_server
        mov     x0, x5
        mov     x1, x3
        bl      net_copy4
        b       dhcp_opt_adv
dhcp_c_1:
        cmp     w2, #4
        b.lo    dhcp_opt_adv
        ldr     x5, =net_dhcp_mask
        mov     x0, x5
        mov     x1, x3
        bl      net_copy4
        b       dhcp_opt_adv
dhcp_c_3:
        cmp     w2, #4
        b.lo    dhcp_opt_adv
        ldr     x5, =net_dhcp_router
        mov     x0, x5
        mov     x1, x3
        bl      net_copy4
        b       dhcp_opt_adv
dhcp_c_6:
        cmp     w2, #4
        b.lo    dhcp_opt_adv
        ldr     x5, =net_dhcp_dns
        mov     x0, x5
        mov     x1, x3
        bl      net_copy4
dhcp_opt_adv:
        ldrb    w2, [x23, #1]
        add     x23, x23, #2
        add     x23, x23, x2
        b       dhcp_opt_loop
dhcp_opt_zero:
        add     x23, x23, #1
        b       dhcp_opt_loop
dhcp_opt_done:
        cbz     w25, dpr_bad
        mov     w0, w25
        RESTORE_ALL
dpr_bad:
        mov     w0, #0
        RESTORE_ALL

// Run DHCP DISCOVER/REQUEST.  Returns 0 on success, -1 on failure.
dhcp_acquire:
        SAVE_ALL
        ldr     x0, =net_dhcp_xid
        ldr     w1, [x0]
        add     w1, w1, #1
        str     w1, [x0]
        mov     x0, #1
        mov     x1, #0
        bl      dhcp_build
        mov     x1, x0
        ldr     x0, =net_frame_tx
        bl      net_tx_logged
        cbnz    x0, dha_fail
        bl      platform_ticks
        ldr     x1, =2000000
        add     w19, w0, w1
dha_offer_poll:
        ldr     x0, =net_frame_rx
        mov     x1, #1600
        bl      net_rx_logged
        cmp     x0, #0
        b.le    dha_offer_tick
        mov     x1, x0
        ldr     x0, =net_frame_rx
        bl      dhcp_parse_reply
        cmp     w0, #2
        b.eq    dha_got_offer
        cmp     w0, #6
        b.eq    dha_fail
dha_offer_tick:
        bl      platform_ticks
        subs    w0, w0, w19
        b.lo    dha_offer_poll
        b       dha_fail
dha_got_offer:
        mov     x0, #3
        mov     x1, #1
        bl      dhcp_build
        mov     x1, x0
        ldr     x0, =net_frame_tx
        bl      net_tx_logged
        cbnz    x0, dha_fail
        bl      platform_ticks
        ldr     x1, =2000000
        add     w19, w0, w1
dha_ack_poll:
        ldr     x0, =net_frame_rx
        mov     x1, #1600
        bl      net_rx_logged
        cmp     x0, #0
        b.le    dha_ack_tick
        mov     x1, x0
        ldr     x0, =net_frame_rx
        bl      dhcp_parse_reply
        cmp     w0, #5
        b.eq    dha_ack
        cmp     w0, #6
        b.eq    dha_fail
dha_ack_tick:
        bl      platform_ticks
        subs    w0, w0, w19
        b.lo    dha_ack_poll
        b       dha_fail
dha_ack:
        ldr     x0, =net_ip
        ldr     x1, =net_dhcp_offer
        bl      net_copy4
        ldr     x0, =net_mask
        ldr     x1, =net_dhcp_mask
        bl      net_copy4
        ldr     x0, =net_gateway
        ldr     x1, =net_dhcp_router
        bl      net_copy4
        ldr     x0, =net_dns
        ldr     x1, =net_dhcp_dns
        bl      net_copy4
        mov     x0, #0
        RESTORE_ALL
dha_fail:
        mov     x0, #-1
        RESTORE_ALL

// Log a packet summary on the serial port.  x0 = frame ptr, x1 = len,
// w2 = 0 TX / 1 RX.
packet_log:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        cbnz    w2, pl_rx
        ldr     x0, =str_pkt_tx
        b       pl_dir
pl_rx:
        ldr     x0, =str_pkt_rx
pl_dir:
        bl      log_str
        cmp     x20, #42
        b.lo    pl_generic
        ldrb    w0, [x19, #12]
        cmp     w0, #0x08
        b.ne    pl_generic
        ldrb    w0, [x19, #13]
        cbnz    w0, pl_generic
        ldrb    w0, [x19, #23]
        cmp     w0, #17
        b.ne    pl_generic
        ldrb    w0, [x19, #14]
        and     w0, w0, #0x0F
        lsl     w0, w0, #2
        add     x21, x19, #14
        add     x21, x21, x0
        sub     x1, x21, x19
        add     x1, x1, #8
        cmp     x1, x20
        b.hi    pl_generic
        ldrb    w0, [x21, #2]
        cbnz    w0, pl_not_dhcp_dst
        ldrb    w0, [x21, #3]
        cmp     w0, #67
        b.eq    pl_dhcp
pl_not_dhcp_dst:
        ldrb    w0, [x21, #0]
        cbnz    w0, pl_check_osc
        ldrb    w0, [x21, #1]
        cmp     w0, #67
        b.eq    pl_dhcp
pl_check_osc:
        add     x22, x21, #8
        sub     x23, x20, x1
        cmp     x23, #8
        b.lo    pl_generic
        ldrb    w0, [x22, #0]
        cmp     w0, #'/'
        b.ne    pl_generic
        ldrb    w0, [x22, #1]
        cmp     w0, #'x'
        b.eq    pl_osc_xinfo
        cmp     w0, #'m'
        b.ne    pl_osc
        ldrb    w0, [x22, #2]
        cmp     w0, #'e'
        b.ne    pl_osc
        ldrb    w0, [x22, #3]
        cmp     w0, #'t'
        b.ne    pl_osc
        ldrb    w0, [x22, #4]
        cmp     w0, #'e'
        b.ne    pl_osc
        ldrb    w0, [x22, #5]
        cmp     w0, #'r'
        b.ne    pl_osc
        ldrb    w0, [x22, #6]
        cmp     w0, #'s'
        b.ne    pl_osc
        cmp     x23, #9
        b.lo    pl_osc_meters
        ldrb    w0, [x22, #7]
        cmp     w0, #'/'
        b.ne    pl_osc_meters
        ldrb    w0, [x22, #8]
        cmp     w0, #'4'
        b.eq    pl_osc_meters4
pl_osc_meters:
        ldr     x0, =str_osc_meters
        b       pl_print
pl_osc_meters4:
        ldr     x0, =str_osc_meters4
        b       pl_print
pl_osc_xinfo:
        ldr     x0, =str_osc_xinfo
        b       pl_print
pl_osc:
        ldr     x0, =str_osc
        b       pl_print
pl_dhcp:
        ldr     x0, =str_dhcp
        b       pl_print
pl_generic:
        ldr     x0, =str_pkt
pl_print:
        bl      log_str
        ldr     x0, =str_crlf
        bl      log_str
        RESTORE_ALL

// Send a frame and log it.  x0 = frame ptr, x1 = len -> x0 = status.
net_tx_logged:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        bl      genet_tx
        mov     x21, x0
        mov     x0, x19
        mov     x1, x20
        mov     w2, #0
        bl      packet_log
        mov     x0, x21
        RESTORE_ALL

// Receive a frame and log it.  x0 = buffer ptr, x1 = max len -> x0 = length.
net_rx_logged:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        bl      genet_rx
        mov     x21, x0
        cmp     x21, #0
        b.le    nrl_done
        mov     x0, x19
        mov     x1, x21
        mov     w2, #1
        bl      packet_log
nrl_done:
        mov     x0, x21
        RESTORE_ALL

// ---------------------------------------------------------------
// Build and send one UDP/OSC packet.
// x0 = payload ptr, x1 = payload len, x2 = dest IP ptr, x3 = dest MAC ptr.
osc_send:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, x2
        mov     x22, x3
        ldr     x23, =net_frame_tx
        mov     x0, x23
        mov     x1, #1600
        bl      net_zero
        // Ethernet destination.
        mov     x1, #0
1:      ldrb    w2, [x22, x1]
        strb    w2, [x23, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    1b
        // Ethernet source.
        ldr     x22, =genet_mac
        mov     x1, #0
2:      ldrb    w2, [x22, x1]
        add     x3, x23, #6
        strb    w2, [x3, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    2b
        mov     x0, #0x08
        strb    w0, [x23, #12]
        strb    wzr, [x23, #13]
        // IP header.
        mov     x0, #0x45
        strb    w0, [x23, #14]
        ldr     x0, =osc_ip_id
        ldrh    w1, [x0]
        add     w1, w1, #1
        strh    w1, [x0]
        add     x0, x23, #18
        bl      net_store_be16
        add     w1, w20, #28
        add     x0, x23, #16
        bl      net_store_be16
        mov     x0, #64
        strb    w0, [x23, #22]
        mov     x0, #17
        strb    w0, [x23, #23]
        ldr     x22, =net_ip
        add     x3, x23, #26
        mov     x1, #0
3:      ldrb    w2, [x22, x1]
        strb    w2, [x3, x1]
        add     x1, x1, #1
        cmp     x1, #4
        b.ne    3b
        add     x3, x23, #30
        mov     x1, #0
4:      ldrb    w2, [x21, x1]
        strb    w2, [x3, x1]
        add     x1, x1, #1
        cmp     x1, #4
        b.ne    4b
        ldr     x0, =net_frame_tx
        bl      net_ip_checksum
        // UDP header: source and destination port 10024.
        mov     w1, #OSC_PORT
        add     x0, x23, #34
        bl      net_store_be16
        mov     w1, #OSC_PORT
        add     x0, x23, #36
        bl      net_store_be16
        add     w1, w20, #8
        add     x0, x23, #38
        bl      net_store_be16
        // Payload at offset 42.
        add     x3, x23, #42
        mov     x1, #0
5:      cmp     x1, x20
        b.hs    6f
        ldrb    w2, [x19, x1]
        strb    w2, [x3, x1]
        add     x1, x1, #1
        b       5b
6:      add     x20, x20, #42
        cmp     x20, #60
        b.hs    7f
        mov     x20, #60
7:      ldr     x0, =net_frame_tx
        mov     x1, x20
        bl      net_tx_logged
        RESTORE_ALL

// Send /xinfo and /meters/4 requests to the fixed mixer address.
send_osc_cycle:
        PROLOG
        ldr     x0, =mixer_found
        ldr     w0, [x0]
        cbnz    w0, soc_meters
        ldr     x0, =msg_xinfo
        mov     x1, #8
        ldr     x2, =mixer_fixed_ip
        ldr     x3, =bcast_mac
        bl      osc_send
soc_meters:
        ldr     x0, =msg_meters
        mov     x1, #24
        ldr     x2, =mixer_fixed_ip
        ldr     x3, =bcast_mac
        ldr     x4, =mixer_found
        ldr     w4, [x4]
        cbz     w4, soc_send
        ldr     x3, =mixer_mac
soc_send:
        bl      osc_send
        EPILOG

// ---------------------------------------------------------------
// Receive and parse one Ethernet frame.
// x0 = frame ptr, x1 = frame len.
handle_packet:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        cmp     x20, #42
        b.lo    hp_done
        ldrb    w0, [x19, #12]
        cmp     w0, #0x08
        b.ne    hp_done
        ldrb    w0, [x19, #13]
        cbnz    w0, hp_done
        ldrb    w0, [x19, #23]
        cmp     w0, #17
        b.ne    hp_done
        ldrb    w0, [x19, #14]
        and     w0, w0, #0x0F
        lsl     w0, w0, #2
        add     x21, x19, #14
        add     x21, x21, x0              // UDP header
        add     x0, x21, #8
        add     x1, x19, x20
        cmp     x0, x1
        b.hi    hp_done
        mov     x0, x21
        bl      net_load_be16
        mov     w2, #OSC_PORT
        cmp     w0, w2
        b.ne    hp_done
        add     x0, x21, #2
        bl      net_load_be16
        mov     w2, #OSC_PORT
        cmp     w0, w2
        b.ne    hp_done
        add     x0, x21, #4
        bl      net_load_be16
        cmp     w0, #8
        b.lo    hp_done
        sub     w22, w0, #8               // payload length
        add     x23, x21, #8              // payload pointer
        add     x0, x23, x22
        add     x1, x19, x20
        cmp     x0, x1
        b.hi    hp_done

        // /xinfo reply?
        cmp     x22, #8
        b.lo    hp_check_meters
        ldrb    w0, [x23, #0]
        cmp     w0, #'/'
        b.ne    hp_check_meters
        ldrb    w0, [x23, #1]
        cmp     w0, #'x'
        b.ne    hp_check_meters
        ldrb    w0, [x23, #2]
        cmp     w0, #'i'
        b.ne    hp_check_meters
        ldrb    w0, [x23, #3]
        cmp     w0, #'n'
        b.ne    hp_check_meters
        ldrb    w0, [x23, #4]
        cmp     w0, #'f'
        b.ne    hp_check_meters
        ldrb    w0, [x23, #5]
        cmp     w0, #'o'
        b.ne    hp_check_meters
        // Save mixer IP and MAC.
        ldr     x0, =mixer_ip
        add     x1, x19, #26
        bl      net_copy4
        ldr     x0, =mixer_mac
        add     x1, x19, #6
        mov     x2, #0
1:      ldrb    w3, [x1, x2]
        strb    w3, [x0, x2]
        add     x2, x2, #1
        cmp     x2, #6
        b.ne    1b
        ldr     x0, =mixer_found
        mov     w1, #1
        str     w1, [x0]
        ldr     x0, =str_xinfo
        bl      log_str
        ldr     x0, =str_crlf
        bl      log_str
        b       hp_done

hp_check_meters:
        // /meters/4 reply?  Address is 12 bytes with padding, then ",b".
        cmp     x22, #24
        b.lo    hp_done
        ldrb    w0, [x23, #0]
        cmp     w0, #'/'
        b.ne    hp_done
        ldrb    w0, [x23, #1]
        cmp     w0, #'m'
        b.ne    hp_done
        ldrb    w0, [x23, #7]
        cmp     w0, #'/'
        b.ne    hp_done
        ldrb    w0, [x23, #8]
        cmp     w0, #'4'
        b.ne    hp_done
        ldrb    w0, [x23, #12]
        cmp     w0, #','
        b.ne    hp_done
        ldrb    w0, [x23, #13]
        cmp     w0, #'b'
        b.ne    hp_done
        // Blob: big-endian size at +16, data at +20.
        add     x0, x23, #16
        bl      net_load_be32
        cmp     w0, #8
        b.lo    hp_done
        add     x24, x23, #20             // blob data
        // Count is little-endian uint32 at blob+0.
        ldrb    w0, [x24, #0]
        ldrb    w1, [x24, #1]
        lsl     w1, w1, #8
        orr     w0, w0, w1
        ldrb    w1, [x24, #2]
        lsl     w1, w1, #16
        orr     w0, w0, w1
        ldrb    w1, [x24, #3]
        lsl     w1, w1, #24
        orr     w0, w0, w1
        cbz     w0, hp_done
        // Clamp to 100 values and to available bytes.
        mov     w25, w0
        cmp     w25, #100
        b.ls    1f
        mov     w25, #100
1:      // available values from payload length
        sub     w2, w22, #24
        lsr     w2, w2, #1
        cmp     w25, w2
        b.ls    2f
        mov     w25, w2
2:              cmp     w25, #0
        b.eq    hp_done
        add     x24, x24, #4              // skip the count word
        ldr     x26, =meter_values

        mov     x27, #0
3:      mov     x5, x27
        add     x5, x24, x5, lsl #1
        ldrb    w0, [x5]
        ldrb    w1, [x5, #1]
        lsl     w1, w1, #8
        orr     w0, w0, w1
        strh    w0, [x26, x27, lsl #1]
        add     x27, x27, #1
        cmp     x27, x25
        b.ne    3b
        // Zero any remaining values.
4:      cmp     x27, #100
        b.hs    5f
        strh    wzr, [x26, x27, lsl #1]
        add     x27, x27, #1
        b       4b
5:      ldr     x0, =meter_seen
        ldr     w1, [x0]
        cbnz    w1, hp_done
        mov     w1, #1
        str     w1, [x0]
        ldr     x0, =str_meters
        bl      log_str
        mov     w0, w25
        bl      log_hex32
        ldr     x0, =str_crlf
        bl      log_str
hp_done:
        RESTORE_ALL

// Poll up to 8 frames from the Ethernet controller.
poll_rx:
        PROLOG
        mov     x19, #8
pr_loop:
        ldr     x0, =net_frame_rx
        mov     x1, #1600
        bl      net_rx_logged
        cmp     x0, #0
        b.le    pr_done
        mov     x1, x0
        ldr     x0, =net_frame_rx
        bl      handle_packet
        sub     x19, x19, #1
        cbnz    x19, pr_loop
pr_done:
        EPILOG

// ---------------------------------------------------------------
// Main loop: poll network, send OSC every 8 s, redraw at about 60 Hz.
main_loop:
ml_loop:
        bl      poll_rx
        bl      platform_ticks
        mov     x19, x0                  // current tick

        // OSC cycle every 8 seconds.
        ldr     x0, =next_osc_time
        ldr     w20, [x0]
        cmp     w19, w20
        b.lo    ml_no_osc
        bl      send_osc_cycle
        ldr     w20, =8000000
        add     w20, w19, w20
        ldr     x0, =next_osc_time
        str     w20, [x0]
ml_no_osc:
        // Screen refresh about 60 times per second.
        ldr     x0, =next_frame_time
        ldr     w20, [x0]
        cmp     w19, w20
        b.lo    ml_loop
        bl      render_frame
        bl      fb_flip
        ldr     x0, =next_frame_time
        ldr     w20, [x0]
        mov     w21, #16667
        add     w20, w20, w21
        cmp     w20, w19
        b.hs    1f
        mov     w20, w21
        add     w20, w19, w20
1:      str     w20, [x0]
        b       ml_loop

// ---------------------------------------------------------------
.section .rodata
.balign 8
hex_digits:     .ascii "0123456789ABCDEF"
str_boot:       .asciz "rpi4-xr18 boot\n"
str_genet:      .asciz "genet present: "
str_dhcp_ok:    .asciz "dhcp ip: "
str_dhcp_fail:  .asciz "dhcp failed, retry\n"
str_crlf:       .asciz "\n"
str_xinfo:      .asciz "xinfo reply"
str_meters:     .asciz "meters values: "
str_pkt_tx:     .asciz "tx "
str_pkt_rx:     .asciz "rx "
str_pkt:        .asciz "packet"
str_dhcp:       .asciz "dhcp"
str_osc:        .asciz "osc"
str_osc_xinfo:  .asciz "osc /xinfo"
str_osc_meters: .asciz "osc /meters"
str_osc_meters4:.asciz "osc /meters/4"

.balign 8
msg_xinfo:
        .byte '/', 'x', 'i', 'n', 'f', 'o', 0, 0
msg_meters:
        .byte '/', 'm', 'e', 't', 'e', 'r', 's', 0
        .byte ',', 's', 0, 0
        .byte '/', 'm', 'e', 't', 'e', 'r', 's', '/', '4', 0, 0, 0

mixer_fixed_ip: .byte 192, 168, 0, 2
bcast_ip:       .byte 255, 255, 255, 255
bcast_mac:      .byte 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF

// ---------------------------------------------------------------
.section .bss
.balign 8
fb_base:        .skip 8
fb_pitch:       .skip 8
fb_width:       .skip 4
fb_height:      .skip 4
fb_draw_y:      .skip 4
next_osc_time:  .skip 4
next_frame_time:.skip 4
osc_ip_id:      .skip 4
net_dhcp_xid:   .skip 4
net_ip:         .skip 4
net_mask:       .skip 4
net_gateway:    .skip 4
net_dns:        .skip 4
net_dhcp_offer: .skip 4
net_dhcp_server:.skip 4
net_dhcp_mask:  .skip 4
net_dhcp_router:.skip 4
net_dhcp_dns:   .skip 4
mixer_ip:       .skip 4
mixer_mac:      .skip 8
mixer_found:    .skip 4
meter_seen:     .skip 4
.balign 8
meter_values:   .skip 200
.balign 64
net_frame_tx:   .skip 1600
net_frame_rx:   .skip 1600
