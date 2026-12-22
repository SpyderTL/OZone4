// OZone4 - Raspberry Pi 4 BCM2711 DWC2 USB host driver.
// Root-port enumeration, hub support, USB HID keyboard input and hot-plug.

.arch armv8-a
.include "defs.inc"

.equ USB_BASE,      0xFE980000
.equ SYS_TIMER_LO,  0xFE003004
.equ GOTGCTL,       0x000
.equ GOTGINT,       0x004
.equ GAHBCFG,       0x008
.equ GUSBCFG,       0x00C
.equ GRSTCTL,       0x010
.equ GINTSTS,       0x014
.equ GINTMSK,       0x018
.equ GRXFSIZ,       0x024
.equ GNPTXFSIZ,     0x028
.equ HCFG,          0x040
.equ HFIR,          0x044
.equ HPRT0,         0x440
.equ HPTXFSIZ,      0x100
.equ PCGCCTL,       0xE00
.equ HC_BASE,       0x500
.equ HC_STRIDE,     0x20
.equ HCCHAR,        0x00
.equ HCINT,         0x08
.equ HCINTMSK,      0x0C
.equ HCTSIZ,        0x10
.equ HCDMA,         0x14

.equ HPRT0_PCSTS,   0x00000001
.equ HPRT0_PENA,    0x00000004
.equ HPRT0_PRST,    0x00000100
.equ HPRT0_PWR,     0x00001000

.equ UE_SIZE,       128
.equ UE_PRESENT,    0
.equ UE_KIND,       4
.equ UE_ADDR,       8
.equ UE_SPEED,      12
.equ UE_VID,        16
.equ UE_PID,        20
.equ UE_CLASS,      24
.equ UE_IFACE,      28
.equ UE_EP,         32
.equ UE_MPS,        36
.equ UE_INTERVAL,   40
.equ UE_PROD_LEN,   44
.equ UE_PROD_BUF,   48

.text
.global usb_init, usb_poll, delay_ms
.global usb_entries, usb_device_count
.global usb_ctrl_msg
.global usb_net_active, usb_net_addr, usb_net_ctrl_iface, usb_net_data_iface
.global usb_net_in_ep, usb_net_out_ep, usb_net_in_mps, usb_net_out_mps
.global usb_net_mac, usb_net_promisc
.global usb_net_configure, usb_net_set_filter, usb_net_tx, usb_net_rx

// Wait x0 milliseconds using the 1 MHz system timer.
delay_ms:
        cmp     x0, #0
        b.eq    3f
        stp     x29, x30, [sp, #-48]!
        stp     x19, x20, [sp, #16]
        str     x21, [sp, #32]
        ldr     x19, =SYS_TIMER_LO
        ldr     w20, [x19]                // start
        mov     x2, #1000
        mul     x21, x0, x2               // ticks to wait
1:      ldr     w1, [x19]
        sub     w1, w1, w20
        cmp     w1, w21
        b.lo    1b
        ldr     x21, [sp, #32]
        ldp     x19, x20, [sp, #16]
        ldp     x29, x30, [sp], #48
3:      ret

// ---------------------------------------------------------------
// Initialise the DWC2 controller in host mode.
usb_init:
        SAVE_ALL
        bl      mailbox_power_on_usb
        mov     x0, #50
        bl      delay_ms
        ldr     x19, =USB_BASE

        // Core soft reset.
        mov     w0, #1
        str     w0, [x19, #GRSTCTL]
1:      ldr     w0, [x19, #GRSTCTL]
        tst     w0, #1
        b.ne    1b
        // Wait for AHB master idle.
        ldr     x20, =200000
2:      ldr     w0, [x19, #GRSTCTL]
        tst     w0, #0x80000000
        b.ne    3f
        subs    x20, x20, #1
        b.ne    2b
3:
        // Force host mode, 8-bit UTMI timing.
        ldr     w0, =0x20002400
        str     w0, [x19, #GUSBCFG]
        str     wzr, [x19, #GOTGCTL]
        mov     w0, #0x30
        str     w0, [x19, #GAHBCFG]
        str     wzr, [x19, #GINTMSK]
        mov     w0, #-1
        str     w0, [x19, #GINTSTS]
        str     w0, [x19, #GOTGINT]
        str     w0, [x19, #GINTSTS]

        // Flush all FIFOs.
        ldr     w0, =0x420
        str     w0, [x19, #GRSTCTL]
4:      ldr     w0, [x19, #GRSTCTL]
        tst     w0, #0x20
        b.ne    4b
        mov     w0, #0x10
        str     w0, [x19, #GRSTCTL]
5:      ldr     w0, [x19, #GRSTCTL]
        tst     w0, #0x10
        b.ne    5b

        // Dynamic FIFO sizes: RX 774, non-periodic TX 256, periodic TX 512.
        ldr     w0, =774
        str     w0, [x19, #GRXFSIZ]
        ldr     w0, =0x01000306
        str     w0, [x19, #GNPTXFSIZ]
        ldr     w0, =0x02000406
        str     w0, [x19, #HPTXFSIZ]

        str     wzr, [x19, #HCFG]
        ldr     w0, =59999
        str     w0, [x19, #HFIR]
        str     wzr, [x19, #PCGCCTL]

        // Power the root port.
        ldr     w0, =HPRT0_PWR
        str     w0, [x19, #HPRT0]
        mov     x0, #200
        bl      delay_ms

        ldr     x0, =usb_ready
        mov     x1, #1
        str     x1, [x0]
        bl      usb_try_enumerate
        RESTORE_ALL

// Reset the root port and remember the device speed in usb_lsdev.
// Returns x0 = 0 when a device is connected and enabled, -1 otherwise.
usb_port_reset:
        SAVE_ALL
        ldr     x19, =USB_BASE
        ldr     w0, [x19, #HPRT0]
        tst     w0, #HPRT0_PCSTS
        b.eq    upr_none
        ldr     w0, =(HPRT0_PWR|HPRT0_PRST)
        str     w0, [x19, #HPRT0]
        mov     x0, #60
        bl      delay_ms
        ldr     w0, =HPRT0_PWR
        str     w0, [x19, #HPRT0]
        mov     x0, #120
        bl      delay_ms
        ldr     w0, [x19, #HPRT0]
        tst     w0, #HPRT0_PCSTS
        b.eq    upr_none
        lsr     w1, w0, #17
        and     w1, w1, #3
        ldr     x2, =usb_speed
        str     w1, [x2]
        mov     x3, #0
        cmp     w1, #2
        cset    x3, eq
        ldr     x2, =usb_lsdev
        str     x3, [x2]
        mov     x0, #0
        RESTORE_ALL
upr_none:
        mov     x0, #-1
        RESTORE_ALL

// ---------------------------------------------------------------
// Channel programming.
usb_channel_program:
        SAVE_ALL
        ldr     x19, =usb_x_ch
        ldr     x19, [x19]
        lsl     x19, x19, #5
        ldr     x0, =USB_BASE+HC_BASE
        add     x19, x0, x19              // channel register base
        str     wzr, [x19, #HCCHAR]
        ldr     w0, =0x3FF
        str     w0, [x19, #HCINT]
        str     w0, [x19, #HCINTMSK]
        // Transfer size and packet count.
        ldr     x0, =usb_x_len
        ldr     x20, [x0]                 // length
        ldr     x0, =usb_x_mps
        ldr     x21, [x0]                 // mps
        mov     x22, #1
        cbz     x20, 2f
        mov     x22, #0
1:      add     x22, x22, #1
        subs    x0, x20, x21
        mov     x20, x0
        b.gt    1b
        ldr     x0, =usb_x_len
        ldr     x20, [x0]
2:      ldr     x0, =usb_x_pid
        ldr     w5, [x0]
        orr     w5, w5, w20
        lsl     w22, w22, #19
        orr     w5, w5, w22
        str     w5, [x19, #HCTSIZ]
        ldr     x0, =usb_x_buf
        ldr     x0, [x0]
        orr     x0, x0, #0x40000000
        str     w0, [x19, #HCDMA]
        // Build HCCHAR.
        ldr     x0, =usb_x_mps
        ldr     w5, [x0]
        ldr     w0, =0x7FF
        and     w5, w5, w0
        ldr     x0, =usb_x_ep
        ldr     w6, [x0]
        and     w6, w6, #0x0F
        orr     w5, w5, w6, lsl #11
        ldr     x0, =usb_x_dir
        ldr     w6, [x0]
        and     w6, w6, #1
        orr     w5, w5, w6, lsl #15
        ldr     x0, =usb_x_ls
        ldr     w6, [x0]
        and     w6, w6, #1
        orr     w5, w5, w6, lsl #17
        ldr     x0, =usb_x_type
        ldr     w6, [x0]
        and     w6, w6, #3
        orr     w5, w5, w6, lsl #18
        ldr     x0, =usb_x_devaddr
        ldr     w6, [x0]
        and     w6, w6, #0x7F
        orr     w5, w5, w6, lsl #22
        orr     w5, w5, #0x80000000
        dsb     sy
        str     w5, [x19, #HCCHAR]
        RESTORE_ALL

// Wait for the current channel to halt.  x0 = 0 success, -1 error/timeout.
usb_channel_wait:
        SAVE_ALL
        ldr     x19, =usb_x_ch
        ldr     x19, [x19]
        lsl     x19, x19, #5
        ldr     x0, =USB_BASE+HC_BASE
        add     x19, x0, x19
        ldr     x20, =2000000
1:      ldr     w0, [x19, #HCINT]
        tst     w0, #0x02
        b.ne    2f
        subs    x20, x20, #1
        b.ne    1b
        ldr     w0, [x19, #HCCHAR]
        orr     w0, w0, #0x40000000
        str     w0, [x19, #HCCHAR]
        mov     x0, #-1
        RESTORE_ALL
2:      ldr     w0, [x19, #HCINT]
        ldr     w1, =0x00000F8C
        tst     w0, w1
        b.ne    3f
        tst     w0, #0x01
        beq     3f
        mov     x0, #0
        b       4f
3:      mov     x0, #-1
4:      ldr     w1, =0x3FF
        str     w1, [x19, #HCINT]
        str     wzr, [x19, #HCCHAR]
        RESTORE_ALL

usb_do_xfer:
        SAVE_ALL
        mov     x19, #3
1:      bl      usb_channel_program
        bl      usb_channel_wait
        cbnz    x0, 11f
        b       2f
11:     subs    x19, x19, #1
        b.ne    1b
2:      RESTORE_ALL

// ---------------------------------------------------------------
// Control transfer.  x0 = setup, x1 = buffer, x2 = length, x3 = dir_in.
usb_control_execute:
        SAVE_ALL
        mov     x19, x0                   // setup
        mov     x20, x1                   // buffer
        mov     x21, x2                   // length
        mov     x22, x3                   // dir_in

        // SETUP packet.
        ldr     x0, =usb_x_ch
        str     xzr, [x0]
        ldr     x0, =usb_x_devaddr
        ldr     x1, =usb_cur_addr
        ldr     x1, [x1]
        str     x1, [x0]
        ldr     x0, =usb_x_ep
        str     xzr, [x0]
        ldr     x0, =usb_x_dir
        str     xzr, [x0]
        ldr     x0, =usb_x_type
        str     xzr, [x0]
        ldr     x0, =usb_x_ls
        ldr     x1, =usb_lsdev
        ldr     x1, [x1]
        str     x1, [x0]
        ldr     x0, =usb_x_mps
        ldr     x1, =usb_ep0_mps
        ldr     x1, [x1]
        str     x1, [x0]
        ldr     x0, =usb_x_buf
        str     x19, [x0]
        ldr     x0, =usb_x_len
        mov     x1, #8
        str     x1, [x0]
        ldr     x0, =usb_x_pid
        ldr     x1, =0x60000000
        str     x1, [x0]
        bl      usb_do_xfer
        cbnz    x0, uce_fail

        // Optional DATA stage.
        cbz     x21, uce_status
        ldr     x0, =usb_x_buf
        str     x20, [x0]
        ldr     x0, =usb_x_len
        str     x21, [x0]
        ldr     x0, =usb_x_pid
        ldr     x1, =0x20000000
        str     x1, [x0]
        ldr     x0, =usb_x_dir
        str     x22, [x0]
        ldr     x0, =usb_x_type
        str     xzr, [x0]
        bl      usb_do_xfer
        cbnz    x0, uce_fail

uce_status:
        // STATUS stage: opposite direction, zero length, DATA1.
        ldr     x0, =usb_x_buf
        ldr     x1, =usb_dummy_buf
        str     x1, [x0]
        ldr     x0, =usb_x_len
        str     xzr, [x0]
        ldr     x0, =usb_x_pid
        ldr     x1, =0x20000000
        str     x1, [x0]
        ldr     x0, =usb_x_dir
        eor     x22, x22, #1
        str     x22, [x0]
        ldr     x0, =usb_x_type
        str     xzr, [x0]
        ldr     x0, =usb_x_ep
        str     xzr, [x0]
        bl      usb_do_xfer
        RESTORE_ALL
uce_fail:
        mov     x0, #-1
        RESTORE_ALL

// Control request helper:
// x0=bmRequestType, x1=bRequest, x2=wValue, x3=wIndex,
// x4=wLength, x5=buffer, x6=dir_in.  Returns x0 = 0 or -1.
usb_ctrl_msg:
        SAVE_ALL
        mov     x19, x4                   // wLength
        mov     x20, x5                   // buffer
        mov     x21, x6                   // dir_in
        mov     x22, x0
        mov     x23, x1
        mov     x24, x2
        mov     x25, x3
        ldr     x26, =usb_setup
        strb    w22, [x26, #0]
        strb    w23, [x26, #1]
        strb    w24, [x26, #2]
        lsr     w0, w24, #8
        strb    w0, [x26, #3]
        strb    w25, [x26, #4]
        lsr     w0, w25, #8
        strb    w0, [x26, #5]
        strb    w19, [x26, #6]
        lsr     w0, w19, #8
        strb    w0, [x26, #7]
        mov     x0, x26
        mov     x1, x20
        mov     x2, x19
        mov     x3, x21
        bl      usb_control_execute
        RESTORE_ALL

// Convert UTF-16LE USB string descriptor into ASCII.
// x0 = destination, x1 = capacity.  Returns x0 = length written.
usb_parse_string:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        ldr     x21, =usb_string_buf
        ldrb    w22, [x21, #0]            // bLength
        cmp     w22, #2
        b.ls    ups_empty
        sub     x22, x22, #2              // last usable offset
        mov     x23, #2                   // source offset
        mov     x24, #0                   // output length
ups_loop:
        cmp     x23, x22
        b.hi    ups_done
        ldrb    w2, [x21, x23]
        cmp     w2, #0x20
        b.lo    ups_skip
        cmp     w2, #0x7E
        b.hi    ups_skip
        cmp     x24, x20
        b.hs    ups_done
        strb    w2, [x19, x24]
        add     x24, x24, #1
ups_skip:
        add     x23, x23, #2
        b       ups_loop
ups_done:
        mov     x0, x24
        RESTORE_ALL
ups_empty:
        mov     x0, #0
        RESTORE_ALL

// ---------------------------------------------------------------
// Enumerate the device at usb_enum_entry.  Fills that entry and sets up
// HID keyboard fields if a boot keyboard is found.
usb_enumerate:
        SAVE_ALL
        sub     sp, sp, #128
        ldr     x0, =usb_enum_entry
        ldr     x19, [x0]                 // entry ptr
        str     x19, [sp, #0]
        // Clear target entry (128 bytes).
        mov     x1, #16
        mov     x2, #0
1:      str     x2, [x19], #8
        subs    x1, x1, #1
        b.ne    1b
        ldr     x19, [sp, #0]
        str     xzr, [sp, #96]            // network in ep
        str     xzr, [sp, #104]           // network out ep
        str     xzr, [sp, #112]           // network in mps
        str     xzr, [sp, #120]           // network out mps

        ldr     x0, =usb_cur_addr
        str     xzr, [x0]
        ldr     x0, =usb_ep0_mps
        mov     x1, #8
        str     x1, [x0]

        // GET_DESCRIPTOR(Device, 8 bytes).
        mov     x0, #0x80
        mov     x1, #6
        ldr     x2, =0x0100
        mov     x3, #0
        mov     x4, #8
        ldr     x5, =usb_desc_buf
        mov     x6, #1
        bl      usb_ctrl_msg
        cbnz    x0, ue_fail
        ldr     x5, =usb_desc_buf
        ldrb    w0, [x5, #7]
        cmp     w0, #8
        b.lo    2f
        cmp     w0, #64
        b.hi    2f
        ldr     x1, =usb_ep0_mps
        str     x0, [x1]
2:
        // GET_DESCRIPTOR(Device, 18 bytes).
        mov     x0, #0x80
        mov     x1, #6
        ldr     x2, =0x0100
        mov     x3, #0
        mov     x4, #18
        ldr     x5, =usb_desc_buf
        mov     x6, #1
        bl      usb_ctrl_msg
        cbnz    x0, ue_fail
        ldr     x5, =usb_desc_buf
        ldr     x19, [sp, #0]
        ldrh    w0, [x5, #8]
        str     w0, [x19, #UE_VID]
        ldrh    w0, [x5, #10]
        str     w0, [x19, #UE_PID]
        ldrb    w0, [x5, #4]
        str     w0, [x19, #UE_CLASS]
        ldrb    w0, [x5, #15]             // iProduct
        str     x0, [sp, #8]
        ldrb    w0, [x5, #17]             // bNumConfigurations
        str     x0, [sp, #64]
        ldrb    w0, [x5, #4]              // bDeviceClass
        str     x0, [sp, #72]

        // SET_ADDRESS(new address).
        ldr     x0, =usb_enum_new_addr
        ldr     x2, [x0]
        mov     x0, #0
        mov     x1, #5
        mov     x3, #0
        mov     x4, #0
        ldr     x5, =usb_dummy_buf
        mov     x6, #0
        bl      usb_ctrl_msg
        cbnz    x0, ue_fail
        ldr     x0, =usb_cur_addr
        ldr     x1, =usb_enum_new_addr
        ldr     x1, [x1]
        str     x1, [x0]
        ldr     x19, [sp, #0]
        str     w1, [x19, #UE_ADDR]
        mov     x0, #5
        bl      delay_ms

        // Choose configuration descriptor index: QEMU usb-net exposes
        // RNDIS first and CDC ECM second.  For multi-config CDC devices
        // use the second configuration descriptor.
        mov     x9, #0
        ldr     x0, [sp, #64]
        cmp     x0, #2
        b.lo    51f
        ldr     x0, [sp, #72]
        cmp     x0, #2
        b.ne    51f
        mov     x9, #1
51:     str     x9, [sp, #64]
        // GET_DESCRIPTOR(Configuration, 9 bytes).
        mov     x0, #0x80
        mov     x1, #6
        ldr     x2, =0x0200
        ldr     x9, [sp, #64]
        orr     x2, x2, x9
        mov     x3, #0
        mov     x4, #9
        ldr     x5, =usb_cfg_buf
        mov     x6, #1
        bl      usb_ctrl_msg
        cbnz    x0, ue_fail
        ldr     x5, =usb_cfg_buf
        ldrh    w0, [x5, #2]              // wTotalLength
        cmp     x0, #9
        b.hs    3f
        mov     x0, #9
3:      cmp     x0, #128
        b.ls    4f
        mov     x0, #128
4:      str     x0, [sp, #24]             // total length
        ldrb    w9, [x5, #5]              // bConfigurationValue
        cbnz    w9, 5f
        mov     w9, #1
5:      str     x9, [sp, #16]

        // GET_DESCRIPTOR(Configuration, wTotalLength).
        mov     x0, #0x80
        mov     x1, #6
        ldr     x2, =0x0200
        ldr     x9, [sp, #64]
        orr     x2, x2, x9
        mov     x3, #0
        ldr     x4, [sp, #24]
        ldr     x5, =usb_cfg_buf
        mov     x6, #1
        bl      usb_ctrl_msg
        cbnz    x0, ue_fail

        ldr     x19, [sp, #0]
        ldr     x0, [sp, #16]
        str     w0, [x19, #124]           // save bConfigurationValue
        ldr     x20, =usb_cfg_buf
        mov     x21, #0                   // offset
        str     xzr, [sp, #32]            // seen hub interface
        str     xzr, [sp, #40]            // seen HID interface
        str     xzr, [sp, #48]            // current interface is keyboard
        str     xzr, [sp, #56]            // current interface is net data
        str     xzr, [sp, #72]            // network control iface + 1
        str     xzr, [sp, #80]            // network data iface + 1
        str     xzr, [sp, #88]            // iMACAddress string index
ue_parse_loop:
        ldr     x22, [sp, #24]
        cmp     x21, x22
        b.hs    ue_parse_done
        add     x22, x20, x21
        ldrb    w23, [x22, #0]            // bLength
        cmp     w23, #2
        b.lo    ue_parse_done
        add     x24, x21, x23
        ldr     x25, [sp, #24]
        cmp     x24, x25
        b.hi    ue_parse_done
        ldrb    w25, [x22, #1]            // bDescriptorType
        cmp     w25, #4
        b.ne    ue_check_cs
        // Interface descriptor.
        ldrb    w26, [x22, #5]            // bInterfaceClass
        ldrb    w27, [x22, #3]            // bAlternateSetting
        str     xzr, [sp, #48]
        str     xzr, [sp, #56]
        cmp     w26, #3
        b.ne    ue_iface_not_hid
        mov     x0, #1
        str     x0, [sp, #40]
        ldrb    w0, [x22, #6]             // subclass
        cmp     w0, #1
        b.eq    ue_iface_kbd
        ldrb    w0, [x22, #7]             // protocol
        cmp     w0, #1
        b.ne    ue_parse_next
ue_iface_kbd:
        mov     x0, #1
        str     x0, [sp, #48]
        ldr     x19, [sp, #0]
        ldrb    w0, [x22, #2]             // bInterfaceNumber
        str     w0, [x19, #UE_IFACE]
        b       ue_parse_next
ue_iface_not_hid:
        cmp     w26, #9
        b.ne    ue_iface_not_hub
        mov     x0, #1
        str     x0, [sp, #32]
        b       ue_parse_next
ue_iface_not_hub:
        cmp     w26, #2                   // CDC communication interface
        b.ne    ue_iface_not_cdc
        ldrb    w0, [x22, #6]             // subclass
        cmp     w0, #6                    // Ethernet Networking
        b.ne    ue_parse_next
        ldrb    w0, [x22, #2]
        add     w0, w0, #1
        str     x0, [sp, #72]
        b       ue_parse_next
ue_iface_not_cdc:
        cmp     w26, #10                  // CDC data interface
        b.ne    ue_parse_next
        cmp     w27, #1                   // alternate setting 1
        b.ne    ue_parse_next
        ldrb    w0, [x22, #2]
        add     w0, w0, #1
        str     x0, [sp, #80]
        mov     x0, #1
        str     x0, [sp, #56]
        b       ue_parse_next
ue_check_cs:
        cmp     w25, #0x24                // CS_INTERFACE
        b.ne    ue_check_endpoint
        cmp     w23, #4
        b.lo    ue_parse_next
        ldrb    w0, [x22, #2]             // subtype
        cmp     w0, #0x0F                 // Ethernet Networking
        b.ne    ue_parse_next
        ldrb    w0, [x22, #3]             // iMACAddress
        str     x0, [sp, #88]
        b       ue_parse_next
ue_check_endpoint:
        cmp     w25, #5                   // endpoint
        b.ne    ue_parse_next
        ldr     x0, [sp, #48]
        cbnz    x0, ue_kbd_ep
        ldr     x0, [sp, #56]
        cbnz    x0, ue_net_ep
        b       ue_parse_next
ue_kbd_ep:
        ldrb    w26, [x22, #2]            // bEndpointAddress
        tst     w26, #0x80
        beq     ue_parse_next
        ldrb    w27, [x22, #3]
        and     w27, w27, #3
        cmp     w27, #3                   // interrupt
        b.ne    ue_parse_next
        and     w26, w26, #0x0F
        ldr     x19, [sp, #0]
        str     w26, [x19, #UE_EP]
        ldrb    w26, [x22, #4]
        ldrb    w27, [x22, #5]
        orr     w26, w26, w27, lsl #8
        ldr     w27, =0x7FF
        and     w26, w26, w27
        str     w26, [x19, #UE_MPS]
        ldrb    w26, [x22, #6]
        str     w26, [x19, #UE_INTERVAL]
        b       ue_parse_next
ue_net_ep:
        ldrb    w27, [x22, #3]
        and     w27, w27, #3
        cmp     w27, #2                   // bulk
        b.ne    ue_parse_next
        ldrb    w26, [x22, #2]
        and     w27, w26, #0x0F
        ldrb    w0, [x22, #4]
        ldrb    w1, [x22, #5]
        lsl     w1, w1, #8
        orr     w1, w1, w0                // wMaxPacketSize
        ldr     w2, =0x7FF
        and     w1, w1, w2
        tst     w26, #0x80
        b.eq    ue_net_out
        str     w27, [sp, #96]
        str     w1, [sp, #112]
        b       ue_parse_next
ue_net_out:
        str     w27, [sp, #104]
        str     w1, [sp, #120]
ue_parse_next:
        mov     x21, x24
        b       ue_parse_loop
ue_parse_done:
        ldr     x19, [sp, #0]
        ldr     x1, [sp, #96]
        cbz     x1, ue_not_net
        ldr     x1, [sp, #104]
        cbz     x1, ue_not_net
        ldr     x0, =usb_net_ctrl_iface
        ldr     x1, [sp, #72]
        sub     x1, x1, #1
        str     w1, [x0]
        ldr     x0, =usb_net_data_iface
        ldr     x1, [sp, #80]
        sub     x1, x1, #1
        str     w1, [x0]
        ldr     x0, =usb_net_mac_str_idx
        ldr     x1, [sp, #88]
        str     w1, [x0]
        ldr     x0, =usb_net_in_ep
        ldr     x1, [sp, #96]
        str     w1, [x0]
        ldr     x0, =usb_net_out_ep
        ldr     x1, [sp, #104]
        str     w1, [x0]
        ldr     x0, =usb_net_in_mps
        ldr     x1, [sp, #112]
        str     w1, [x0]
        ldr     x0, =usb_net_out_mps
        ldr     x1, [sp, #120]
        str     w1, [x0]
        mov     w0, #3
        str     w0, [x19, #UE_KIND]
        b       ue_kind_done
ue_not_net:
        ldr     w0, [x19, #UE_CLASS]
        cmp     w0, #9
        b.eq    ue_kind_hub
        ldr     x1, [sp, #32]
        cbnz    x1, ue_kind_hub
        ldr     w0, [x19, #UE_EP]
        cbz     w0, ue_kind_done
        mov     w0, #1
        str     w0, [x19, #UE_KIND]
        b       ue_kind_done
ue_kind_hub:
        mov     w0, #2
        str     w0, [x19, #UE_KIND]
ue_kind_done:
        ldr     x1, [sp, #8]              // iProduct
        mov     x0, #0
        add     sp, sp, #128
        RESTORE_ALL
ue_fail:
        mov     x0, #-1
        mov     x1, #0
        add     sp, sp, #128
        RESTORE_ALL

// ---------------------------------------------------------------
// Configure the root hub at address 1, then enumerate a device behind it
// into usb_entries[1] at address 2.
usb_hub_enumerate:
        SAVE_ALL
        // Hub control requests always go to address 1.
        ldr     x0, =usb_cur_addr
        mov     x1, #1
        str     x1, [x0]
        // SET_CONFIGURATION on the hub.
        mov     x1, #1
        str     x1, [x0]
        ldr     x4, =usb_entries
        ldr     w2, [x4, #124]
        mov     x0, #0
        mov     x1, #9
        mov     x3, #0
        mov     x4, #0
        ldr     x5, =usb_dummy_buf
        mov     x6, #0
        bl      usb_ctrl_msg
        cbnz    x0, uhe_done

        // GET_DESCRIPTOR(Hub) for bNbrPorts.
        mov     x0, #0xA0
        mov     x1, #6
        ldr     x2, =0x2900
        mov     x3, #0
        mov     x4, #9
        ldr     x5, =usb_desc_buf
        mov     x6, #1
        bl      usb_ctrl_msg
        cbnz    x0, uhe_done
        ldr     x5, =usb_desc_buf
        ldrb    w0, [x5, #2]
        cbz     w0, uhe_done
        cmp     w0, #8
        b.ls    1f
        mov     w0, #8
1:      ldr     x1, =usb_hub_nports
        str     x0, [x1]
        ldr     x1, =usb_hub_port
        mov     x2, #1
        str     x2, [x1]
        // First downstream entry is usb_entries[1] at address 2.
        ldr     x1, =usb_entries+UE_SIZE
        ldr     x2, =usb_enum_entry
        str     x1, [x2]
        ldr     x1, =usb_enum_new_addr
        mov     x2, #2
        str     x2, [x1]

uhe_port_loop:
        // Hub control requests always go to address 1.
        ldr     x0, =usb_cur_addr
        mov     x1, #1
        str     x1, [x0]
        ldr     x19, =usb_hub_port
        ldr     x20, [x19]                // port number
        ldr     x21, =usb_hub_nports
        ldr     x0, [x21]
        cmp     x20, x0
        b.hi    uhe_done

        // Power the port: SET_FEATURE(PORT_POWER = 8).
        mov     x0, #0x23
        mov     x1, #3
        mov     x2, #8
        mov     x3, x20
        mov     x4, #0
        ldr     x5, =usb_dummy_buf
        mov     x6, #0
        bl      usb_ctrl_msg
        mov     x0, #20
        bl      delay_ms

        // GET_STATUS port.
        mov     x0, #0xA3
        mov     x1, #0
        mov     x2, #0
        ldr     x19, =usb_hub_port
        ldr     x3, [x19]
        mov     x4, #4
        ldr     x5, =usb_port_status
        mov     x6, #1
        bl      usb_ctrl_msg
        cbnz    x0, uhe_next_port
        ldr     x5, =usb_port_status
        ldrh    w0, [x5]
        tst     w0, #1
        beq     uhe_next_port

        // Reset the port: SET_FEATURE(PORT_RESET = 4).
        mov     x0, #0x23
        mov     x1, #3
        mov     x2, #4
        ldr     x19, =usb_hub_port
        ldr     x3, [x19]
        mov     x4, #0
        ldr     x5, =usb_dummy_buf
        mov     x6, #0
        bl      usb_ctrl_msg
        mov     x0, #60
        bl      delay_ms

        // Clear C_PORT_RESET (feature 20).
        mov     x0, #0x23
        mov     x1, #1
        mov     x2, #20
        ldr     x19, =usb_hub_port
        ldr     x3, [x19]
        mov     x4, #0
        ldr     x5, =usb_dummy_buf
        mov     x6, #0
        bl      usb_ctrl_msg

        // Read status again.
        mov     x0, #0xA3
        mov     x1, #0
        mov     x2, #0
        ldr     x19, =usb_hub_port
        ldr     x3, [x19]
        mov     x4, #4
        ldr     x5, =usb_port_status
        mov     x6, #1
        bl      usb_ctrl_msg
        cbnz    x0, uhe_next_port
        ldr     x5, =usb_port_status
        ldrh    w0, [x5]
        tst     w0, #1
        beq     uhe_next_port
        lsr     w1, w0, #9
        and     w1, w1, #1
        ldr     x0, =usb_lsdev
        str     x1, [x0]

        // Stop when all four entry slots are used.
        ldr     x0, =usb_enum_entry
        ldr     x0, [x0]
        ldr     x1, =usb_entries+UE_SIZE*4
        cmp     x0, x1
        b.hs    uhe_next_port
        bl      usb_enumerate
        cbnz    x0, uhe_enum_fail
        mov     x22, x1                   // iProduct
        ldr     x0, =usb_enum_entry
        ldr     x19, [x0]
        ldr     w0, [x19, #UE_KIND]
        cmp     w0, #1
        b.eq    uhe_kbd_go
        cmp     w0, #3
        b.ne    uhe_mark
        bl      usb_net_configure
        b       uhe_mark
uhe_kbd_go:
        ldr     w0, [x19, #UE_EP]
        cbnz    w0, uhe_kbd_config
        str     wzr, [x19, #UE_KIND]
        b       uhe_mark

uhe_kbd_config:
        ldr     w2, [x19, #124]
        mov     x0, #0
        mov     x1, #9
        mov     x3, #0
        mov     x4, #0
        ldr     x5, =usb_dummy_buf
        mov     x6, #0
        bl      usb_ctrl_msg
        // SET_PROTOCOL(boot).
        ldr     x0, =usb_enum_entry
        ldr     x19, [x0]
        mov     x0, #0x21
        mov     x1, #0x0B
        mov     x2, #0
        ldr     w3, [x19, #UE_IFACE]
        mov     x4, #0
        ldr     x5, =usb_dummy_buf
        mov     x6, #0
        bl      usb_ctrl_msg
        // SET_IDLE(0).
        ldr     x0, =usb_enum_entry
        ldr     x19, [x0]
        mov     x0, #0x21
        mov     x1, #0x0A
        mov     x2, #0
        ldr     w3, [x19, #UE_IFACE]
        mov     x4, #0
        ldr     x5, =usb_dummy_buf
        mov     x6, #0
        bl      usb_ctrl_msg
        // Copy keyboard settings.
        ldr     x0, =usb_enum_entry
        ldr     x19, [x0]
        ldr     x0, =usb_kbd_addr
        ldr     w1, [x19, #UE_ADDR]
        str     x1, [x0]
        ldr     w0, [x19, #UE_EP]
        ldr     x1, =usb_kbd_ep
        str     x0, [x1]
        ldr     w0, [x19, #UE_MPS]
        ldr     x1, =usb_kbd_mps
        str     x0, [x1]
        ldr     x0, =usb_kbd_toggle
        str     xzr, [x0]
        ldr     x0, =usb_kbd_busy
        str     xzr, [x0]
        ldr     x0, =usb_kbd_active
        mov     x1, #1
        str     x1, [x0]

uhe_mark:
        ldr     x0, =usb_enum_entry
        ldr     x19, [x0]
        mov     w0, #1
        str     w0, [x19, #UE_PRESENT]
        ldr     x0, =usb_device_count
        ldr     x1, [x0]
        add     x1, x1, #1
        str     x1, [x0]

        // Fetch the product string.
        cbz     x22, uhe_device_done
        mov     x0, #0x80
        mov     x1, #6
        orr     x2, x22, #0x0300
        ldr     x3, =0x0409
        mov     x4, #255
        ldr     x5, =usb_string_buf
        mov     x6, #1
        bl      usb_ctrl_msg
        cbnz    x0, uhe_device_done
        ldr     x0, =usb_enum_entry
        ldr     x19, [x0]
        add     x0, x19, #UE_PROD_BUF
        mov     x1, #60
        bl      usb_parse_string
        ldr     x1, =usb_enum_entry
        ldr     x19, [x1]
        str     w0, [x19, #UE_PROD_LEN]
uhe_device_done:
        // Advance to the next entry and USB address.
        ldr     x0, =usb_enum_entry
        ldr     x1, [x0]
        add     x1, x1, #UE_SIZE
        str     x1, [x0]
        ldr     x0, =usb_enum_new_addr
        ldr     x1, [x0]
        add     x1, x1, #1
        str     x1, [x0]
        b       uhe_next_port
uhe_enum_fail:
        ldr     x0, =usb_enum_entry
        ldr     x1, [x0]
        add     x1, x1, #UE_SIZE
        str     x1, [x0]
        ldr     x0, =usb_enum_new_addr
        ldr     x1, [x0]
        add     x1, x1, #1
        str     x1, [x0]
        b       uhe_next_port

uhe_next_port:
        ldr     x19, =usb_hub_port
        ldr     x0, [x19]
        add     x0, x0, #1
        str     x0, [x19]
        b       uhe_port_loop

uhe_done:
        RESTORE_ALL

// ---------------------------------------------------------------
// HID keyboard polling.  Channel 1 is used for interrupt-IN.
usb_kbd_start:
        SAVE_ALL
        ldr     x0, =usb_x_ch
        mov     x1, #1
        str     x1, [x0]
        ldr     x0, =usb_x_devaddr
        ldr     x1, =usb_kbd_addr
        ldr     x1, [x1]
        str     x1, [x0]
        ldr     x0, =usb_x_ep
        ldr     x1, =usb_kbd_ep
        ldr     x1, [x1]
        str     x1, [x0]
        ldr     x0, =usb_x_dir
        mov     x1, #1
        str     x1, [x0]
        ldr     x0, =usb_x_type
        mov     x1, #3
        str     x1, [x0]
        ldr     x0, =usb_x_ls
        ldr     x1, =usb_lsdev
        ldr     x1, [x1]
        str     x1, [x0]
        ldr     x0, =usb_x_mps
        ldr     x1, =usb_kbd_mps
        ldr     x1, [x1]
        str     x1, [x0]
        ldr     x0, =usb_x_buf
        ldr     x1, =usb_kbd_buf
        str     x1, [x0]
        ldr     x0, =usb_x_len
        mov     x1, #8
        str     x1, [x0]
        ldr     x0, =usb_x_pid
        ldr     x1, =usb_kbd_toggle
        ldr     x1, [x1]
        str     x1, [x0]
        bl      usb_channel_program
        RESTORE_ALL

// x0 = usage, x1 = shift.  Returns x0 = ASCII or 0.
usb_kbd_translate:
        sub     x0, x0, #4
        cmp     x0, #0x34
        b.hi    ut_none
        cbz     x1, 1f
        ldr     x2, =hid_shifted
        b       2f
1:      ldr     x2, =hid_unshifted
2:      add     x2, x2, x0
        ldrb    w0, [x2]
        ret
ut_none:
        mov     x0, #0
        ret

// Process one 8-byte HID boot report in usb_kbd_buf.
usb_process_report:
        SAVE_ALL
        ldr     x19, =usb_kbd_buf
        ldrb    w20, [x19, #0]            // modifiers
        mov     w1, #0x22
        tst     w20, w1
        cset    w20, ne
        mov     x21, #0                   // new key index
urb_key_loop:
        add     x22, x19, x21
        ldrb    w23, [x22, #2]            // usage
        cbz     w23, urb_next
        // Was this key down in the previous report?
        ldr     x24, =usb_kbd_prev
        mov     x25, #0
urb_prev_loop:
        ldrb    w0, [x24, x25]
        cmp     w0, w23
        b.eq    urb_next
        add     x25, x25, #1
        cmp     x25, #6
        b.ne    urb_prev_loop
        // New key press: translate.
        cmp     w23, #0x28
        b.eq    urb_enter
        cmp     w23, #0x29
        b.eq    urb_esc
        cmp     w23, #0x2A
        b.eq    urb_bsp
        cmp     w23, #0x2B
        b.eq    urb_tab
        cmp     w23, #0x2C
        b.eq    urb_space
        cmp     w23, #0x52
        b.eq    urb_up
        mov     x0, x23
        mov     x1, #0
        cbnz    w20, 1f
        b       2f
1:      mov     x1, #1
2:      bl      usb_kbd_translate
        cbz     w0, urb_next
        bl      input_push
        b       urb_next
urb_enter:
        mov     w0, #13
        bl      input_push
        b       urb_next
urb_esc:
        mov     w0, #KEY_STOP
        bl      input_push
        b       urb_next
urb_bsp:
        mov     w0, #0x7F
        bl      input_push
        b       urb_next
urb_tab:
        mov     w0, #9
        bl      input_push
        b       urb_next
urb_space:
        mov     w0, #' '
        bl      input_push
        b       urb_next
urb_up:
        mov     w0, #KEY_UP
        cbz     w20, 3f
        mov     w0, #KEY_UP_FWD
3:      bl      input_push
urb_next:
        add     x21, x21, #1
        cmp     x21, #6
        b.ne    urb_key_loop
        // Save current key list as previous list.
        ldr     x24, =usb_kbd_prev
        mov     x21, #0
urb_save:
        add     x22, x19, x21
        ldrb    w23, [x22, #2]
        strb    w23, [x24, x21]
        add     x21, x21, #1
        cmp     x21, #6
        b.ne    urb_save
        RESTORE_ALL

.global usb_poll
usb_poll:
        SAVE_ALL
        ldr     x19, =usb_ready
        ldr     x0, [x19]
        cbz     x0, upoll_done

        ldr     x19, =usb_kbd_active
        ldr     x0, [x19]
        cbnz    x0, upoll_kbd
        // No keyboard yet: watch for a device on the root port.
        ldr     x20, =USB_BASE
        ldr     w0, [x20, #HPRT0]
        tst     w0, #HPRT0_PCSTS
        b.eq    upoll_reset_attempt
        ldr     x21, =usb_enum_attempted
        ldr     x0, [x21]
        cbnz    x0, upoll_done
        mov     x0, #1
        str     x0, [x21]
        bl      usb_try_enumerate
        b       upoll_done
upoll_reset_attempt:
        ldr     x21, =usb_enum_attempted
        str     xzr, [x21]
        ldr     x21, =usb_device_count
        str     xzr, [x21]
        ldr     x21, =usb_entries
        str     wzr, [x21, #UE_PRESENT]
        ldr     x21, =usb_net_active
        str     wzr, [x21]
        b       upoll_done
upoll_kbd:
        // Check for disconnection.
        ldr     x20, =USB_BASE
        ldr     w0, [x20, #HPRT0]
        tst     w0, #HPRT0_PCSTS
        b.ne    upoll_kbd_present
        ldr     x21, =usb_kbd_active
        str     xzr, [x21]
        ldr     x21, =usb_device_count
        str     xzr, [x21]
        ldr     x21, =usb_entries
        str     wzr, [x21, #UE_PRESENT]
        ldr     x21, =usb_enum_attempted
        str     xzr, [x21]
        ldr     x21, =usb_net_active
        str     wzr, [x21]
        b       upoll_done
upoll_kbd_present:
        ldr     x19, =usb_kbd_busy
        ldr     x0, [x19]
        cbnz    x0, upoll_kbd_busy
        bl      usb_kbd_start
        mov     x0, #1
        str     x0, [x19]
        b       upoll_done
upoll_kbd_busy:
        // Check if channel 1 has halted.
        ldr     x22, =USB_BASE+HC_BASE+HC_STRIDE
        ldr     w0, [x22, #HCINT]
        tst     w0, #0x02
        beq     upoll_done
        ldr     w0, [x22, #HCINT]
        ldr     w1, =0x00000F8C
        tst     w0, w1
        b.ne    upoll_kbd_fail
        tst     w0, #0x01
        beq     upoll_kbd_fail
        // Success: process the report and toggle DATA0/DATA1.
        bl      usb_process_report
        ldr     x21, =usb_kbd_toggle
        ldr     x1, [x21]
        ldr     x2, =0x20000000
        eor     x1, x1, x2
        str     x1, [x21]
upoll_kbd_fail:
        ldr     w1, =0x3FF
        str     w1, [x22, #HCINT]
        str     wzr, [x22, #HCCHAR]
        ldr     x21, =usb_kbd_busy
        str     xzr, [x21]
upoll_done:
        RESTORE_ALL

// Reset and enumerate an attached root-port device.
usb_try_enumerate:
        SAVE_ALL
        ldr     x19, =usb_enum_attempted
        mov     x0, #1
        str     x0, [x19]
        bl      usb_port_reset
        cbnz    x0, ute_done
        ldr     x0, =usb_entries
        ldr     x1, =usb_enum_entry
        str     x0, [x1]
        ldr     x0, =usb_enum_new_addr
        mov     x1, #1
        str     x1, [x0]
        bl      usb_enumerate
        cbnz    x0, ute_done
        mov     x20, x1                   // iProduct
        // Configure HID keyboard if one was found.
        ldr     x19, =usb_entries
        ldr     w0, [x19, #UE_KIND]
        cmp     w0, #1
        b.ne    ute_mark
        ldr     w0, [x19, #UE_EP]
        cbnz    w0, ute_mark
        str     wzr, [x19, #UE_KIND]
ute_mark:
        ldr     x0, =usb_device_count
        mov     x1, #1
        str     x1, [x0]
        ldr     x19, =usb_entries
        mov     w0, #1
        str     w0, [x19, #UE_PRESENT]
        ldr     w0, [x19, #UE_KIND]
        cmp     w0, #1
        b.eq    ute_kbd_cfg
        cmp     w0, #3
        b.ne    ute_not_kbd
        bl      usb_net_configure
        b       ute_not_kbd
ute_kbd_cfg:
        // SET_CONFIGURATION(bConfigurationValue).
        ldr     w2, [x19, #124]
        mov     x0, #0
        mov     x1, #9
        mov     x3, #0
        mov     x4, #0
        ldr     x5, =usb_dummy_buf
        mov     x6, #0
        bl      usb_ctrl_msg
        // SET_PROTOCOL(boot) and SET_IDLE(0).
        ldr     x19, =usb_entries
        mov     x0, #0x21
        mov     x1, #0x0B
        mov     x2, #0
        ldr     w3, [x19, #UE_IFACE]
        mov     x4, #0
        ldr     x5, =usb_dummy_buf
        mov     x6, #0
        bl      usb_ctrl_msg
        ldr     x19, =usb_entries
        mov     x0, #0x21
        mov     x1, #0x0A
        mov     x2, #0
        ldr     w3, [x19, #UE_IFACE]
        mov     x4, #0
        ldr     x5, =usb_dummy_buf
        mov     x6, #0
        bl      usb_ctrl_msg
        // Copy keyboard settings.
        ldr     x19, =usb_entries
        ldr     x0, =usb_kbd_addr
        mov     x1, #1
        str     x1, [x0]
        ldr     w0, [x19, #UE_EP]
        ldr     x1, =usb_kbd_ep
        str     x0, [x1]
        ldr     w0, [x19, #UE_MPS]
        ldr     x1, =usb_kbd_mps
        str     x0, [x1]
        ldr     x0, =usb_kbd_toggle
        str     xzr, [x0]
        ldr     x0, =usb_kbd_busy
        str     xzr, [x0]
        ldr     x0, =usb_kbd_active
        mov     x1, #1
        str     x1, [x0]
ute_not_kbd:
        // Fetch product string for the device list if available.
        cbz     x20, ute_maybe_hub
        mov     x0, #0x80
        mov     x1, #6
        orr     x2, x20, #0x0300
        ldr     x3, =0x0409
        mov     x4, #255
        ldr     x5, =usb_string_buf
        mov     x6, #1
        bl      usb_ctrl_msg
        cbnz    x0, ute_maybe_hub
        ldr     x19, =usb_entries
        add     x0, x19, #UE_PROD_BUF
        mov     x1, #60
        bl      usb_parse_string
        ldr     x19, =usb_entries
        str     w0, [x19, #UE_PROD_LEN]
ute_maybe_hub:
        ldr     x19, =usb_entries
        ldr     w0, [x19, #UE_KIND]
        cmp     w0, #2
        b.ne    ute_done
        bl      usb_hub_enumerate
ute_done:
        RESTORE_ALL

// ---------------------------------------------------------------
// USB CDC ECM network adapter support.
// Configure the enumerated CDC ECM device: SET_CONFIGURATION,
// SET_INTERFACE(data,1), packet filter and MAC address from the
// Ethernet Networking functional descriptor string.
usb_net_configure:
        SAVE_ALL
        ldr     x19, =usb_net_active
        str     wzr, [x19]
        // SET_CONFIGURATION(bConfigurationValue).
        ldr     x0, =usb_enum_entry
        ldr     x0, [x0]
        ldr     w2, [x0, #124]
        mov     x0, #0
        mov     x1, #9
        mov     x3, #0
        mov     x4, #0
        ldr     x5, =usb_dummy_buf
        mov     x6, #0
        bl      usb_ctrl_msg
        cbnz    x0, unc_fail
        // SET_INTERFACE(data_iface, alternate setting 1).
        ldr     x0, =usb_net_data_iface
        ldr     w3, [x0]
        mov     x0, #0x01
        mov     x1, #0x0B
        mov     x2, #1
        mov     x4, #0
        ldr     x5, =usb_dummy_buf
        mov     x6, #0
        bl      usb_ctrl_msg
        cbnz    x0, unc_fail
        // Enable unicast and broadcast packets.
        mov     x0, #0x000C
        bl      usb_net_set_filter
        // Fallback MAC.
        ldr     x20, =usb_net_mac
        mov     w0, #2
        strb    w0, [x20]
        strb    wzr, [x20, #1]
        strb    wzr, [x20, #2]
        strb    wzr, [x20, #3]
        strb    wzr, [x20, #4]
        mov     w0, #1
        strb    w0, [x20, #5]
        // Fetch MAC string descriptor if available.
        ldr     x0, =usb_net_mac_str_idx
        ldr     w20, [x0]
        cbz     w20, unc_set_active
        mov     x0, #0x80
        mov     x1, #6
        orr     x2, x20, #0x0300
        ldr     x3, =0x0409
        mov     x4, #255
        ldr     x5, =usb_string_buf
        mov     x6, #1
        bl      usb_ctrl_msg
        cbnz    x0, unc_set_active
        ldr     x0, =usb_net_mac_str
        mov     x1, #60
        bl      usb_parse_string
        cbz     x0, unc_set_active
        mov     x1, x0
        ldr     x0, =usb_net_mac_str
        bl      usb_net_parse_mac
unc_set_active:
        ldr     x0, =usb_cur_addr
        ldr     w1, [x0]
        ldr     x0, =usb_net_addr
        str     w1, [x0]
        ldr     x0, =usb_net_toggle_in
        str     wzr, [x0]
        ldr     x0, =usb_net_toggle_out
        str     wzr, [x0]
        ldr     x0, =usb_net_promisc
        str     wzr, [x0]
        mov     w0, #1
        str     w0, [x19]
        mov     x0, #0
        RESTORE_ALL
unc_fail:
        mov     x0, #-1
        RESTORE_ALL

// x0 = ASCII string ptr, x1 = len.  Parse 12 hex digits into usb_net_mac.
usb_net_parse_mac:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, #0                  // index
        mov     x22, #0                  // bytes written
        mov     w23, #0                  // current byte
        mov     x24, #0                  // nibble count
unpm_loop:
        cmp     x21, x20
        b.hs    unpm_done
        ldrb    w0, [x19, x21]
        add     x21, x21, #1
        cmp     w0, #'0'
        b.lo    unpm_loop
        cmp     w0, #'9'
        b.le    unpm_dec
        orr     w1, w0, #0x20
        cmp     w1, #'a'
        b.lo    unpm_loop
        cmp     w1, #'f'
        b.hi    unpm_loop
        sub     w0, w1, #87
        b       unpm_digit
unpm_dec:
        sub     w0, w0, #'0'
unpm_digit:
        lsl     w23, w23, #4
        orr     w23, w23, w0
        add     x24, x24, #1
        cmp     x24, #2
        b.ne    unpm_loop
        mov     x24, #0
        cmp     x22, #6
        b.hs    unpm_loop
        ldr     x1, =usb_net_mac
        strb    w23, [x1, x22]
        add     x22, x22, #1
        mov     w23, #0
        b       unpm_loop
unpm_done:
        cmp     x22, #6
        b.eq    unpm_ok
        ldr     x1, =usb_net_mac
        mov     w0, #2
        strb    w0, [x1]
        strb    wzr, [x1, #1]
        strb    wzr, [x1, #2]
        strb    wzr, [x1, #3]
        strb    wzr, [x1, #4]
        mov     w0, #1
        strb    w0, [x1, #5]
unpm_ok:
        RESTORE_ALL

// x0 = packet filter value.  Returns 0/-1.
usb_net_set_filter:
        SAVE_ALL
        mov     x20, x0
        ldr     x0, =usb_net_ctrl_iface
        ldr     w3, [x0]
        mov     x0, #0x21
        mov     x1, #0x43
        mov     x2, x20
        mov     x4, #0
        ldr     x5, =usb_dummy_buf
        mov     x6, #0
        bl      usb_ctrl_msg
        RESTORE_ALL

// One bulk transfer.  x0=channel, x1=ep, x2=dir_in, x3=mps, x4=buf,
// x5=len, x6=PID bits.  Returns actual bytes or -1.
usb_net_xfer:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x2
        mov     x21, x3
        mov     x23, x5
        mov     x24, x6
        ldr     x7, =usb_x_ch
        str     x0, [x7]
        ldr     x7, =usb_x_devaddr
        ldr     x8, =usb_net_addr
        ldr     w8, [x8]
        str     x8, [x7]
        ldr     x7, =usb_x_ep
        str     x1, [x7]
        ldr     x7, =usb_x_dir
        str     x2, [x7]
        ldr     x7, =usb_x_type
        mov     x8, #2                   // bulk
        str     x8, [x7]
        ldr     x7, =usb_x_ls
        ldr     x8, =usb_lsdev
        ldr     x8, [x8]
        str     x8, [x7]
        ldr     x7, =usb_x_mps
        str     x3, [x7]
        ldr     x7, =usb_x_buf
        str     x4, [x7]
        ldr     x7, =usb_x_len
        str     x5, [x7]
        ldr     x7, =usb_x_pid
        str     x6, [x7]
        bl      usb_channel_program
        ldr     x9, =USB_BASE+HC_BASE
        lsl     x10, x19, #5
        add     x9, x9, x10
        ldr     x10, =3000000
1:      ldr     w11, [x9, #HCINT]
        tst     w11, #0x02               // CHHLTD
        b.ne    2f
        subs    x10, x10, #1
        b.ne    1b
unabort:
        // Abort (NAK or timeout): halt channel, clear status.
        ldr     w11, [x9, #HCCHAR]
        orr     w11, w11, #0x40000000
        str     w11, [x9, #HCCHAR]
        ldr     x10, =10000
11:     ldr     w11, [x9, #HCINT]
        tst     w11, #0x02
        b.ne    12f
        subs    x10, x10, #1
        b.ne    11b
12:     ldr     w11, =0x3FF
        str     w11, [x9, #HCINT]
        str     wzr, [x9, #HCCHAR]
        mov     x0, #-1
        RESTORE_ALL
2:      ldr     w11, [x9, #HCINT]
        ldr     w12, =0x00000F8C
        tst     w11, w12
        b.ne    3f
        tst     w11, #0x01
        beq     3f
        ldr     w11, [x9, #HCTSIZ]
        ldr     w12, =0x7FFFF
        and     w11, w11, w12
        sub     x0, x23, x11
        b       4f
3:      mov     x0, #-1
4:      ldr     w11, =0x3FF
        str     w11, [x9, #HCINT]
        str     wzr, [x9, #HCCHAR]
        RESTORE_ALL

// x0 = frame ptr, x1 = len.  Returns 0 success, -1 failure.
usb_net_tx:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        ldr     x0, =usb_net_active
        ldr     w0, [x0]
        cbz     w0, untx_fail
        cbz     x20, untx_fail
        cmp     x20, #1518
        b.hi    untx_fail
        ldr     x0, =usb_net_out_ep
        ldr     x21, [x0]
        ldr     x0, =usb_net_out_mps
        ldr     x22, [x0]
        ldr     x0, =usb_net_toggle_out
        ldr     x23, [x0]
        mov     x0, #3
        mov     x1, x21
        mov     x2, #0
        mov     x3, x22
        mov     x4, x19
        mov     x5, x20
        lsl     x6, x23, #29
        bl      usb_net_xfer
        cmp     x0, #0
        b.lt    untx_fail
        // packets = ceil(len / mps); toggle if odd.
        add     x0, x20, x22
        sub     x0, x0, #1
        udiv    x24, x0, x22
        and     x24, x24, #1
        eor     x23, x23, x24
        ldr     x0, =usb_net_toggle_out
        str     x23, [x0]
        // If length is a multiple of mps, send a zero-length packet.
        udiv    x24, x20, x22
        mul     x24, x24, x22
        sub     x24, x20, x24
        cbnz    x24, untx_ok
        mov     x0, #3
        mov     x1, x21
        mov     x2, #0
        mov     x3, x22
        ldr     x4, =usb_dummy_buf
        mov     x5, #0
        lsl     x6, x23, #29
        bl      usb_net_xfer
        ldr     x0, =usb_net_toggle_out
        ldr     x1, [x0]
        eor     x1, x1, #1
        str     x1, [x0]
untx_ok:
        mov     x0, #0
        RESTORE_ALL
untx_fail:
        mov     x0, #-1
        RESTORE_ALL

// x0 = buffer ptr, x1 = max len.  Returns frame length, 0 for empty,
// -1 when no frame is waiting.
usb_net_rx:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        ldr     x0, =usb_net_active
        ldr     w0, [x0]
        cbz     w0, unr_none
        ldr     x0, =usb_net_in_ep
        ldr     x21, [x0]
        ldr     x0, =usb_net_in_mps
        ldr     x22, [x0]
        ldr     x0, =usb_net_toggle_in
        ldr     x23, [x0]
        mov     x0, #2
        mov     x1, x21
        mov     x2, #1
        mov     x3, x22
        mov     x4, x19
        mov     x5, x20
        lsl     x6, x23, #29
        bl      usb_net_xfer
        cmp     x0, #0
        b.lt    unr_none
        mov     x24, x0
        // Bulk IN ends with a short packet, or a zero-length packet when
        // the data length is a multiple of mps.  Packets = floor(len/mps)+1.
        udiv    x25, x24, x22
        add     x25, x25, #1
        and     x25, x25, #1
        eor     x23, x23, x25
        ldr     x0, =usb_net_toggle_in
        str     x23, [x0]
        mov     x0, x24
        RESTORE_ALL
unr_none:
        mov     x0, #-1
        RESTORE_ALL

// ---------------------------------------------------------------
.bss
.balign 8
.global usb_entries, usb_device_count
usb_entries:        .skip UE_SIZE*4
usb_device_count:   .skip 8
usb_enum_entry:     .skip 8
usb_enum_new_addr:  .skip 8
usb_hub_nports:     .skip 8
usb_hub_port:       .skip 8
usb_port_status:    .skip 16
usb_ready:          .skip 8
usb_enum_attempted: .skip 8
usb_cur_addr:       .skip 8
usb_ep0_mps:        .skip 8
usb_lsdev:          .skip 8
usb_speed:          .skip 8
usb_kbd_active:     .skip 8
usb_kbd_busy:       .skip 8
usb_kbd_addr:       .skip 8
usb_kbd_ep:         .skip 8
usb_kbd_mps:        .skip 8
usb_kbd_toggle:     .skip 8
usb_x_devaddr:      .skip 8
usb_x_ep:           .skip 8
usb_x_dir:          .skip 8
usb_x_type:         .skip 8
usb_x_mps:          .skip 8
usb_x_ls:           .skip 8
usb_x_buf:          .skip 8
usb_x_len:          .skip 8
usb_x_pid:          .skip 8
usb_x_ch:           .skip 8
.balign 16
usb_setup:          .skip 16
usb_dummy_buf:      .skip 16
usb_kbd_buf:        .skip 16
usb_kbd_prev:       .skip 16
usb_desc_buf:       .skip 64
usb_cfg_buf:        .skip 160
usb_string_buf:     .skip 256
usb_net_active:     .skip 8
usb_net_addr:       .skip 8
usb_net_ctrl_iface: .skip 8
usb_net_data_iface: .skip 8
usb_net_in_ep:      .skip 8
usb_net_out_ep:     .skip 8
usb_net_in_mps:     .skip 8
usb_net_out_mps:    .skip 8
usb_net_mac_str_idx: .skip 8
usb_net_toggle_in:  .skip 8
usb_net_toggle_out: .skip 8
usb_net_promisc:    .skip 8
usb_net_mac:        .skip 8
usb_net_mac_str:    .skip 64


.section .rodata
.balign 8
// USB HID usage 0x04..0x38 (53 entries), unshifted and shifted.
hid_unshifted:
        .byte 'a','b','c','d','e','f','g','h','i','j','k','l','m'
        .byte 'n','o','p','q','r','s','t','u','v','w','x','y','z'
        .byte '1','2','3','4','5','6','7','8','9','0'
        .byte 0,0,0,0,' '
        .byte '-','=','[',']','\\',0,'@','\'','`',',','.','/'
hid_shifted:
        .byte 'A','B','C','D','E','F','G','H','I','J','K','L','M'
        .byte 'N','O','P','Q','R','S','T','U','V','W','X','Y','Z'
        .byte '!','@','#','$','%','^','&','*','(',')'
        .byte 0,0,0,0,' '
        .byte '_','+','{','}','|',0,':','"','~','<','>','?'
.ltorg
