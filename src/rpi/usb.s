@ OZone4 - Raspberry Pi 1 BCM2835 DWC2 USB host driver.
@ Root-port enumeration, device reporting for System.GetDevices(),
@ HID boot keyboard input and hot-plug detection.

.syntax unified
.arm

.equ USB_BASE,      0x20980000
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
.equ UE_NET_DATA,   108
.equ UE_NET_IN_EP,  112
.equ UE_NET_IN_MPS, 116
.equ UE_NET_OUT_EP, 120
.equ UE_CONFIG,     124

.equ KEY_NONE,      0xff
.equ KEY_UP,        0x80
.equ KEY_UP_FWD,    0x81
.equ KEY_STOP,      0x82

.macro DSB
        mcr p15, 0, r0, c7, c10, 5
.endm

.macro GET_ENTRY reg
        ldr     \reg, =usb_enum_entry
        ldr     \reg, [\reg]
.endm

.section .text
.global usb_init, usb_poll
.global usb_entries, usb_device_count
.global usb_ctrl_msg, usb_parse_string, delay_ms, usb_cur_addr
.global usb_bulk_out, usb_bulk_in
.global usb_dummy_buf, usb_string_buf, usb_cfg_buf

@ ---------------------------------------------------------------
@ Wait r0 milliseconds using the 1 MHz system timer.
delay_ms:
        cmp     r0, #0
        beq     3f
        push    {r4, r5, lr}
        ldr     r4, =0x20003004
        ldr     r1, [r4]                @ start low
        mov     r2, #1000
        mul     r5, r0, r2              @ ticks to wait
1:      ldr     r2, [r4]
        sub     r2, r2, r1
        cmp     r2, r5
        blo     1b
        pop     {r4, r5, pc}
3:      bx      lr

@ ---------------------------------------------------------------
@ Initialise the DWC2 controller in host mode.
usb_init:
        push    {r4-r7, lr}
        bl      mailbox_power_on_usb
        mov     r0, #50
        bl      delay_ms
        ldr     r4, =USB_BASE

        @ Core soft reset.
        mov     r0, #1
        str     r0, [r4, #GRSTCTL]
1:      ldr     r0, [r4, #GRSTCTL]
        tst     r0, #1
        bne     1b
        @ Wait for AHB master idle.
        ldr     r1, =200000
2:      ldr     r0, [r4, #GRSTCTL]
        tst     r0, #0x80000000
        bne     3f
        subs    r1, r1, #1
        bne     2b
3:
        @ Force host mode, 8-bit UTMI PHY timing (USBTRDTIM = 9).
        ldr     r0, =0x20002400
        str     r0, [r4, #GUSBCFG]
        mov     r0, #0
        str     r0, [r4, #GOTGCTL]
        mov     r0, #0x30
        str     r0, [r4, #GAHBCFG]
        str     r0, [r4, #GINTMSK]      @ actually clear GINTMSK below
        mov     r0, #0
        str     r0, [r4, #GINTMSK]
        mvn     r0, #0
        str     r0, [r4, #GINTSTS]
        str     r0, [r4, #GOTGINT]
        str     r0, [r4, #GINTSTS]

        @ Flush all FIFOs.
        mov     r0, #0x10
        lsl     r0, r0, #6
        orr     r0, r0, #0x20           @ TXFNUM=0x10, TXFFLSH
        str     r0, [r4, #GRSTCTL]
4:      ldr     r0, [r4, #GRSTCTL]
        tst     r0, #0x20
        bne     4b
        mov     r0, #0x10               @ RXFFLSH
        str     r0, [r4, #GRSTCTL]
5:      ldr     r0, [r4, #GRSTCTL]
        tst     r0, #0x10
        bne     5b

        @ Dynamic FIFO sizes: RX 774, non-periodic TX 256, periodic TX 512.
        ldr     r0, =774
        str     r0, [r4, #GRXFSIZ]
        ldr     r0, =0x01000306         @ (256<<16) | 774
        str     r0, [r4, #GNPTXFSIZ]
        ldr     r0, =0x02000406         @ (512<<16) | (774+256)
        str     r0, [r4, #HPTXFSIZ]

        mov     r0, #0
        str     r0, [r4, #HCFG]
        ldr     r0, =59999
        str     r0, [r4, #HFIR]
        mov     r0, #0
        str     r0, [r4, #PCGCCTL]

        @ Power the root port.
        ldr     r0, =HPRT0_PWR
        str     r0, [r4, #HPRT0]
        mov     r0, #200
        bl      delay_ms

        @ Mark the controller ready and enumerate an attached device.
        ldr     r0, =usb_ready
        mov     r1, #1
        str     r1, [r0]
        bl      usb_try_enumerate
        pop     {r4-r7, pc}
.ltorg

@ Reset the root port and remember the device speed in usb_lsdev.
@ Returns r0 = 0 when a device is connected and enabled, -1 otherwise.
usb_port_reset:
        push    {r4-r6, lr}
        ldr     r4, =USB_BASE
        ldr     r0, [r4, #HPRT0]
        tst     r0, #HPRT0_PCSTS
        beq     upr_none
        @ Start reset.
        ldr     r0, =HPRT0_PWR|HPRT0_PRST
        str     r0, [r4, #HPRT0]
        mov     r0, #60
        bl      delay_ms
        ldr     r0, =HPRT0_PWR
        str     r0, [r4, #HPRT0]
        mov     r0, #120
        bl      delay_ms
        ldr     r0, [r4, #HPRT0]
        tst     r0, #HPRT0_PCSTS
        beq     upr_none
        @ Speed field: 0 = high, 1 = full, 2 = low.
        lsr     r1, r0, #17
        and     r1, r1, #3
        ldr     r2, =usb_speed
        str     r1, [r2]
        mov     r2, #0
        cmp     r1, #2
        moveq   r2, #1
        ldr     r3, =usb_lsdev
        str     r2, [r3]
        mov     r0, #0
        pop     {r4-r6, pc}
upr_none:
        mvn     r0, #0
        pop     {r4-r6, pc}
.ltorg

@ ---------------------------------------------------------------
@ Channel programming.  Global request block:
@   usb_x_devaddr, usb_x_ep, usb_x_dir, usb_x_type, usb_x_mps,
@   usb_x_ls, usb_x_buf, usb_x_len, usb_x_pid, usb_x_ch
.global usb_channel_program
usb_channel_program:
        push    {r4-r8, lr}
        ldr     r4, =usb_x_ch
        ldr     r4, [r4]
        lsl     r4, r4, #5              @ ch * 0x20
        ldr     r5, =USB_BASE+HC_BASE
        add     r4, r5, r4              @ channel register base
        @ Clear status and channel.
        mov     r0, #0
        str     r0, [r4, #HCCHAR]
        ldr     r0, =0x3FF
        str     r0, [r4, #HCINT]
        str     r0, [r4, #HCINTMSK]
        @ Transfer size and packet count.
        ldr     r5, =usb_x_len
        ldr     r6, [r5]                @ length
        ldr     r7, =usb_x_mps
        ldr     r7, [r7]                @ mps
        mov     r8, #1                  @ packet count for zero length
        cmp     r6, #0
        beq     2f
        mov     r8, #0
1:      add     r8, r8, #1
        subs    r0, r6, r7
        mov     r6, r0
        bgt     1b
        ldr     r6, [r5]
2:      ldr     r5, =usb_x_pid
        ldr     r5, [r5]
        orr     r5, r5, r6
        orr     r5, r5, r8, lsl #19
        str     r5, [r4, #HCTSIZ]
        ldr     r5, =usb_x_buf
        ldr     r5, [r5]
        orr     r5, r5, #0x40000000     @ USB DMA bus address offset
        str     r5, [r4, #HCDMA]
        @ Build HCCHAR.
        ldr     r5, =usb_x_mps
        ldr     r5, [r5]
        ldr     r0, =0x7FF
        and     r5, r5, r0              @ MPS
        ldr     r6, =usb_x_ep
        ldr     r6, [r6]
        and     r6, r6, #0x0F
        orr     r5, r5, r6, lsl #11
        ldr     r6, =usb_x_dir
        ldr     r6, [r6]
        and     r6, r6, #1
        orr     r5, r5, r6, lsl #15
        ldr     r6, =usb_x_ls
        ldr     r6, [r6]
        and     r6, r6, #1
        orr     r5, r5, r6, lsl #17
        ldr     r6, =usb_x_type
        ldr     r6, [r6]
        and     r6, r6, #3
        orr     r5, r5, r6, lsl #18
        ldr     r6, =usb_x_devaddr
        ldr     r6, [r6]
        and     r6, r6, #0x7F
        orr     r5, r5, r6, lsl #22
        orr     r5, r5, #0x80000000     @ CHENA
        DSB
        str     r5, [r4, #HCCHAR]
        pop     {r4-r8, pc}
.ltorg

@ Wait for the current channel to halt.  r0 = 0 success, -1 error/timeout.
usb_channel_wait:
        push    {r4-r6, lr}
        ldr     r4, =usb_x_ch
        ldr     r4, [r4]
        lsl     r4, r4, #5
        ldr     r5, =USB_BASE+HC_BASE
        add     r4, r5, r4
        ldr     r6, =2000000
1:      ldr     r0, [r4, #HCINT]
        tst     r0, #0x02               @ CHHLTD
        bne     2f
        subs    r6, r6, #1
        bne     1b
        @ Timeout: halt channel.
        ldr     r0, [r4, #HCCHAR]
        orr     r0, r0, #0x40000000
        str     r0, [r4, #HCCHAR]
        mvn     r0, #0
        pop     {r4-r6, pc}
2:      ldr     r0, [r4, #HCINT]
        ldr     r1, =0x00000F8C        @ error bits
        tst     r0, r1
        bne     3f
        tst     r0, #0x01               @ XFERCOMPL
        beq     3f
        mov     r0, #0
        b       4f
3:      mvn     r0, #0
4:      ldr     r1, =0x3FF
        str     r1, [r4, #HCINT]
        mov     r1, #0
        str     r1, [r4, #HCCHAR]
        pop     {r4-r6, pc}
.ltorg

@ Perform a complete blocking channel transfer, with a few retries.
usb_do_xfer:
        push    {r4, lr}
        mov     r4, #3
1:      bl      usb_channel_program
        bl      usb_channel_wait
        cmp     r0, #0
        beq     2f
        subs    r4, r4, #1
        bne     1b
2:      pop     {r4, pc}
.ltorg

@ ---------------------------------------------------------------
@ Control transfer.  r0 = setup packet, r1 = buffer, r2 = length,
@ r3 = 1 for IN data stage, 0 for OUT / no data.
usb_control_execute:
        push    {r4-r8, lr}
        mov     r4, r0                  @ setup
        mov     r5, r1                  @ buffer
        mov     r6, r2                  @ length
        mov     r7, r3                  @ dir_in

        @ SETUP packet.
        ldr     r0, =usb_x_ch
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =usb_x_devaddr
        ldr     r1, =usb_cur_addr
        ldr     r1, [r1]
        str     r1, [r0]
        ldr     r0, =usb_x_ep
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =usb_x_dir
        str     r1, [r0]
        ldr     r0, =usb_x_type
        str     r1, [r0]                @ control
        ldr     r0, =usb_x_ls
        ldr     r1, =usb_lsdev
        ldr     r1, [r1]
        str     r1, [r0]
        ldr     r0, =usb_x_mps
        ldr     r1, =usb_ep0_mps
        ldr     r1, [r1]
        str     r1, [r0]
        ldr     r0, =usb_x_buf
        str     r4, [r0]
        ldr     r0, =usb_x_len
        mov     r1, #8
        str     r1, [r0]
        ldr     r0, =usb_x_pid
        ldr     r1, =0x60000000         @ SETUP PID
        str     r1, [r0]
        bl      usb_do_xfer
        cmp     r0, #0
        bne     uce_fail

        @ Optional DATA stage.
        cmp     r6, #0
        beq     uce_status
        ldr     r0, =usb_x_buf
        str     r5, [r0]
        ldr     r0, =usb_x_len
        str     r6, [r0]
        ldr     r0, =usb_x_pid
        ldr     r1, =0x20000000         @ DATA1
        str     r1, [r0]
        ldr     r0, =usb_x_dir
        str     r7, [r0]
        ldr     r0, =usb_x_type
        mov     r1, #0
        str     r1, [r0]
        bl      usb_do_xfer
        cmp     r0, #0
        bne     uce_fail

uce_status:
        @ STATUS stage: opposite direction, zero length, DATA1.
        ldr     r0, =usb_x_buf
        ldr     r1, =usb_dummy_buf
        str     r1, [r0]
        ldr     r0, =usb_x_len
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =usb_x_pid
        ldr     r1, =0x20000000
        str     r1, [r0]
        ldr     r0, =usb_x_dir
        eor     r7, r7, #1
        str     r7, [r0]
        ldr     r0, =usb_x_type
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =usb_x_ep
        str     r1, [r0]
        bl      usb_do_xfer
        pop     {r4-r8, pc}
uce_fail:
        mvn     r0, #0
        pop     {r4-r8, pc}

@ Control request helper:
@ r0=bmRequestType, r1=bRequest, r2=wValue, r3=wIndex,
@ r4=wLength, r5=buffer, r6=dir_in.  Returns r0 = 0 or -1.
usb_ctrl_msg:
        push    {r4-r11, lr}
        mov     r8, r4                  @ wLength
        mov     r9, r5                  @ buffer
        mov     r10, r6                 @ dir_in
        mov     r4, r0                  @ bmRequestType
        mov     r5, r1                  @ bRequest
        mov     r6, r2                  @ wValue
        mov     r7, r3                  @ wIndex
        ldr     r11, =usb_setup
        strb    r4, [r11, #0]
        strb    r5, [r11, #1]
        strb    r6, [r11, #2]
        lsr     r0, r6, #8
        strb    r0, [r11, #3]
        strb    r7, [r11, #4]
        lsr     r0, r7, #8
        strb    r0, [r11, #5]
        strb    r8, [r11, #6]
        lsr     r0, r8, #8
        strb    r0, [r11, #7]
        mov     r0, r11
        mov     r1, r9
        mov     r2, r8
        mov     r3, r10
        bl      usb_control_execute
        pop     {r4-r11, pc}
.ltorg

@ ---------------------------------------------------------------
@ Convert a UTF-16LE USB string descriptor in usb_string_buf into ASCII
@ at r0 (max r1 bytes).  Returns r0 = length written.
usb_parse_string:
        push    {r4-r7, lr}
        mov     r4, r0                  @ destination
        mov     r5, r1                  @ capacity
        ldr     r6, =usb_string_buf
        ldrb    r7, [r6, #0]            @ bLength
        cmp     r7, #2
        bls     ups_empty
        sub     r7, r7, #2
        mov     r0, #0                  @ output length
        mov     r1, #2                  @ source offset
ups_loop:
        cmp     r1, r7
        bhi     ups_done
        ldrb    r2, [r6, r1]            @ low byte of UTF-16 code unit
        cmp     r2, #0x20
        blo     ups_skip
        cmp     r2, #0x7E
        bhi     ups_skip
        cmp     r0, r5
        bhs     ups_done
        strb    r2, [r4, r0]
        add     r0, r0, #1
ups_skip:
        add     r1, r1, #2
        b       ups_loop
ups_done:
        pop     {r4-r7, pc}
ups_empty:
        mov     r0, #0
        pop     {r4-r7, pc}
.ltorg

@ ---------------------------------------------------------------
@ Enumerate the root-port device.  Fills usb_entries[0] and sets up the
@ HID boot keyboard when the device has one.
usb_enumerate:
        push    {r4-r11, lr}
        GET_ENTRY r4
        @ Clear the target entry.
        mov     r0, #0
        mov     r1, #UE_SIZE/4
1:      str     r0, [r4], #4
        subs    r1, r1, #1
        bne     1b
        GET_ENTRY r4

        @ Initial state for address 0.
        ldr     r0, =usb_cur_addr
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =usb_ep0_mps
        mov     r1, #8
        str     r1, [r0]

        @ GET_DESCRIPTOR(Device, 0, 8 bytes) for bMaxPacketSize0.
        mov     r0, #0x80
        mov     r1, #6
        mov     r2, #0x0100
        mov     r3, #0
        mov     r4, #8
        ldr     r5, =usb_desc_buf
        mov     r6, #1
        bl      usb_ctrl_msg
        cmp     r0, #0
        bne     ue_fail
        ldr     r5, =usb_desc_buf
        ldrb    r0, [r5, #7]
        cmp     r0, #8
        blo     2f
        cmp     r0, #64
        bhi     2f
        ldr     r1, =usb_ep0_mps
        str     r0, [r1]
2:
        @ GET_DESCRIPTOR(Device, 0, 18 bytes) at address 0.
        mov     r0, #0x80
        mov     r1, #6
        mov     r2, #0x0100
        mov     r3, #0
        mov     r4, #18
        ldr     r5, =usb_desc_buf
        mov     r6, #1
        bl      usb_ctrl_msg
        cmp     r0, #0
        bne     ue_fail
        ldr     r5, =usb_desc_buf
        GET_ENTRY r4
        @ VID, PID, class, iProduct.
        ldrh    r0, [r5, #8]
        str     r0, [r4, #UE_VID]
        ldrh    r0, [r5, #10]
        str     r0, [r4, #UE_PID]
        @ Detect SMSC LAN95xx Ethernet (Pi 1 B built-in LAN9512/LAN9514,
        @ VID 0424, PID ec00, plus the other LAN95xx Ethernet functions).
        ldr     r0, =usb_enum_smsc_flag
        mov     r1, #0
        str     r1, [r0]
        ldrh    r2, [r5, #8]
        ldr     r3, =0x0424
        cmp     r2, r3
        bne     ue_smsc_done
        ldrh    r2, [r5, #10]
        ldr     r3, =0xec00
        cmp     r2, r3
        beq     ue_smsc_yes
        ldr     r3, =0x9500
        cmp     r2, r3
        beq     ue_smsc_yes
        ldr     r3, =0x9730
        cmp     r2, r3
        beq     ue_smsc_yes
        ldr     r3, =0x9900
        cmp     r2, r3
        beq     ue_smsc_yes
        ldr     r3, =0x9e00
        cmp     r2, r3
        bne     ue_smsc_done
ue_smsc_yes:
        mov     r1, #1
        str     r1, [r0]
ue_smsc_done:
        ldrb    r0, [r5, #4]
        str     r0, [r4, #UE_CLASS]
        ldrb    r11, [r5, #15]          @ iProduct
        @ Choose configuration descriptor 1 for QEMU usb-net
        @ (0525:a4a2 has RNDIS as config 0 and CDC ECM as config 1).
        mov     r0, #0
        ldr     r1, =usb_enum_cfg_index
        str     r0, [r1]
        ldrb    r2, [r5, #17]           @ bNumConfigurations
        cmp     r2, #2
        blo     ue_cfg_chosen
        ldrh    r2, [r5, #8]
        ldr     r3, =0x0525
        cmp     r2, r3
        bne     ue_cfg_chosen
        ldrh    r2, [r5, #10]
        ldr     r3, =0xa4a2
        cmp     r2, r3
        bne     ue_cfg_chosen
        mov     r0, #1
        str     r0, [r1]
ue_cfg_chosen:

        @ SET_ADDRESS(new address).
        ldr     r0, =usb_enum_new_addr
        ldr     r2, [r0]
        mov     r0, #0
        mov     r1, #5
        mov     r3, #0
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        cmp     r0, #0
        bne     ue_fail
        ldr     r0, =usb_cur_addr
        ldr     r1, =usb_enum_new_addr
        ldr     r1, [r1]
        str     r1, [r0]
        GET_ENTRY r4
        str     r1, [r4, #UE_ADDR]
        mov     r0, #5
        bl      delay_ms
        GET_ENTRY r4

        @ GET_DESCRIPTOR(Configuration, cfg_index, 9 bytes) to get wTotalLength.
        mov     r0, #0x80
        mov     r1, #6
        ldr     r2, =0x0200
        ldr     r3, =usb_enum_cfg_index
        ldr     r3, [r3]
        orr     r2, r2, r3
        mov     r3, #0
        mov     r4, #9
        ldr     r5, =usb_cfg_buf
        mov     r6, #1
        bl      usb_ctrl_msg
        cmp     r0, #0
        bne     ue_fail
        ldr     r5, =usb_cfg_buf
        ldrh    r0, [r5, #2]            @ wTotalLength
        cmp     r0, #9
        bhs     3f
        mov     r0, #9
3:      cmp     r0, #128
        bls     4f
        mov     r0, #128
4:      mov     r10, r0                 @ total length
        ldrb    r9, [r5, #5]            @ bConfigurationValue
        cmp     r9, #0
        bne     5f
        mov     r9, #1
5:
        @ GET_DESCRIPTOR(Configuration, cfg_index, wTotalLength).
        mov     r0, #0x80
        mov     r1, #6
        ldr     r2, =0x0200
        ldr     r3, =usb_enum_cfg_index
        ldr     r3, [r3]
        orr     r2, r2, r3
        mov     r3, #0
        mov     r4, r10
        ldr     r5, =usb_cfg_buf
        mov     r6, #1
        bl      usb_ctrl_msg
        cmp     r0, #0
        bne     ue_fail

        @ Parse interfaces and endpoints for a HID boot keyboard, hub
        @ and USB CDC ECM network adapter.
        GET_ENTRY r4
        str     r9, [r4, #UE_CONFIG]
        ldr     r5, =usb_cfg_buf
        mov     r0, #0                  @ current interface is keyboard?
        mov     r1, #0                  @ seen hub interface?
        mov     r2, #0                  @ seen HID interface?
        mov     r3, #0                  @ offset
        ldr     r6, =usb_enum_net_flag
        mov     r7, #0
        str     r7, [r6]
        ldr     r6, =usb_enum_data_active
        str     r7, [r6]
ue_parse_loop:
        cmp     r3, r10
        bhs     ue_parse_done
        add     r6, r5, r3
        ldrb    r7, [r6, #0]            @ bLength
        cmp     r7, #2
        blo     ue_parse_done
        add     r8, r3, r7
        cmp     r8, r10
        bhi     ue_parse_done
        ldrb    r8, [r6, #1]            @ bDescriptorType
        cmp     r8, #4                  @ interface
        bne     ue_check_endpoint
        ldrb    r8, [r6, #5]            @ bInterfaceClass
        mov     r0, #0
        ldr     r12, =usb_enum_data_active
        mov     r9, #0
        str     r9, [r12]
        cmp     r8, #2                  @ CDC communications
        bne     ue_iface_other
        ldrb    r12, [r6, #6]           @ bInterfaceSubClass
        cmp     r12, #6                 @ Ethernet Networking
        bne     ue_parse_next
        ldrb    r12, [r6, #2]           @ control interface number
        str     r12, [r4, #UE_IFACE]
        ldr     r12, =usb_enum_net_flag
        mov     r9, #1
        str     r9, [r12]
        b       ue_parse_next
ue_iface_other:
        cmp     r8, #10                 @ CDC data
        bne     ue_iface_not_data
        ldrb    r12, [r6, #3]           @ bAlternateSetting
        cmp     r12, #1
        bne     ue_parse_next
        ldrb    r12, [r6, #2]           @ data interface number
        str     r12, [r4, #UE_NET_DATA]
        ldr     r12, =usb_enum_data_active
        mov     r9, #1
        str     r9, [r12]
        ldr     r12, =usb_enum_net_flag
        str     r9, [r12]
        b       ue_parse_next
ue_iface_not_data:
        cmp     r8, #3                  @ HID
        bne     ue_iface_hub
        mov     r2, #1
        mov     r0, #1
        ldrb    r8, [r6, #6]            @ bInterfaceSubClass
        cmp     r8, #1
        beq     ue_iface_kbd
        ldrb    r8, [r6, #7]            @ bInterfaceProtocol
        cmp     r8, #1
        beq     ue_iface_kbd
        mov     r0, #0
ue_iface_kbd:
        ldrb    r8, [r6, #2]            @ bInterfaceNumber
        str     r8, [r4, #UE_IFACE]
        b       ue_parse_next
ue_iface_hub:
        cmp     r8, #9
        bne     ue_parse_next
        mov     r1, #1
        b       ue_parse_next
ue_check_endpoint:
        cmp     r8, #0x24               @ CDC functional descriptor
        bne     ue_check_ep_type
        ldrb    r12, [r6, #2]           @ bDescriptorSubType
        cmp     r12, #0x0F              @ Ethernet Networking
        bne     ue_parse_next
        ldrb    r12, [r6, #3]           @ iMACAddress
        str     r12, [r4, #UE_INTERVAL]
        b       ue_parse_next
ue_check_ep_type:
        cmp     r8, #5                  @ endpoint
        bne     ue_parse_next
        cmp     r0, #0                  @ keyboard interface?
        bne     ue_kbd_endpoint
        ldr     r12, =usb_enum_smsc_flag
        ldr     r12, [r12]
        cmp     r12, #0
        bne     ue_net_endpoint
        ldr     r12, =usb_enum_data_active
        ldr     r12, [r12]
        cmp     r12, #0
        beq     ue_parse_next
ue_net_endpoint:
        ldrb    r8, [r6, #2]            @ bEndpointAddress
        ldrb    r12, [r6, #3]
        and     r12, r12, #3
        cmp     r12, #2                 @ bulk
        bne     ue_parse_next
        ldrh    r12, [r6, #4]
        lsl     r12, r12, #21
        lsr     r12, r12, #21
        tst     r8, #0x80
        beq     ue_net_ep_out
        and     r8, r8, #0x0F
        str     r8, [r4, #UE_NET_IN_EP]
        str     r12, [r4, #UE_NET_IN_MPS]
        b       ue_parse_next
ue_net_ep_out:
        and     r8, r8, #0x0F
        str     r8, [r4, #UE_NET_OUT_EP]
        b       ue_parse_next
ue_kbd_endpoint:
        ldrb    r8, [r6, #2]            @ bEndpointAddress
        tst     r8, #0x80
        beq     ue_parse_next
        ldrb    r12, [r6, #3]
        and     r12, r12, #3
        cmp     r12, #3                  @ interrupt endpoint
        bne     ue_parse_next
        and     r8, r8, #0x0F
        str     r8, [r4, #UE_EP]
        ldrh    r8, [r6, #4]
        lsl     r8, r8, #21
        lsr     r8, r8, #21
        str     r8, [r4, #UE_MPS]
        ldrb    r8, [r6, #6]
        str     r8, [r4, #UE_INTERVAL]
ue_parse_next:
        add     r3, r3, r7
        b       ue_parse_loop
ue_parse_done:
        @ Device kind: 1 keyboard, 2 hub, 3 network, 0 other.
        ldr     r12, =usb_enum_net_flag
        ldr     r12, [r12]
        cmp     r12, #0
        bne     ue_kind_net
        ldr     r12, =usb_enum_smsc_flag
        ldr     r12, [r12]
        cmp     r12, #0
        bne     ue_kind_net
        ldr     r0, [r4, #UE_CLASS]
        cmp     r0, #9
        beq     ue_kind_hub
        cmp     r1, #0
        bne     ue_kind_hub
        ldr     r0, [r4, #UE_EP]
        cmp     r0, #0
        beq     ue_kind_done
        mov     r0, #1
        str     r0, [r4, #UE_KIND]
        b       ue_kind_done
ue_kind_hub:
        mov     r0, #2
        str     r0, [r4, #UE_KIND]
        b       ue_kind_done
ue_kind_net:
        mov     r0, #3
        str     r0, [r4, #UE_KIND]
ue_kind_done:
        mov     r1, r11                 @ return iProduct
        mov     r0, #0
        pop     {r4-r11, pc}
ue_fail:
        mvn     r0, #0
        mov     r1, #0
        pop     {r4-r11, pc}
.ltorg

@ ---------------------------------------------------------------
@ Configure the root hub (address 1), power and reset each port, and
@ enumerate a device found behind it into usb_entries[1] at address 2.
usb_hub_enumerate:
        push    {r4-r11, lr}
        @ SET_CONFIGURATION(bConfigurationValue) on the hub.
        ldr     r0, =usb_cur_addr
        mov     r1, #1
        str     r1, [r0]
        ldr     r4, =usb_entries
        ldr     r2, [r4, #124]
        mov     r0, #0
        mov     r1, #9
        mov     r3, #0
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        cmp     r0, #0
        bne     uhe_done

        @ GET_DESCRIPTOR(Hub) for bNbrPorts.
        mov     r0, #0xA0
        mov     r1, #6
        ldr     r2, =0x2900
        mov     r3, #0
        mov     r4, #9
        ldr     r5, =usb_desc_buf
        mov     r6, #1
        bl      usb_ctrl_msg
        cmp     r0, #0
        bne     uhe_done
        ldr     r5, =usb_desc_buf
        ldrb    r0, [r5, #2]            @ bNbrPorts
        cmp     r0, #0
        beq     uhe_done
        cmp     r0, #8
        bls     1f
        mov     r0, #8
1:      ldr     r1, =usb_hub_nports
        str     r0, [r1]
        ldr     r1, =usb_hub_port
        mov     r2, #1
        str     r2, [r1]
        @ First downstream entry is usb_entries[1] at address 2.
        ldr     r1, =usb_entries+UE_SIZE
        ldr     r2, =usb_enum_entry
        str     r1, [r2]
        ldr     r1, =usb_enum_new_addr
        mov     r2, #2
        str     r2, [r1]

uhe_port_loop:
        @ Hub control requests always go to address 1.
        ldr     r0, =usb_cur_addr
        mov     r1, #1
        str     r1, [r0]
        ldr     r6, =usb_hub_port
        ldr     r7, [r6]                @ port number
        ldr     r8, =usb_hub_nports
        ldr     r0, [r8]
        cmp     r7, r0
        bhi     uhe_done

        @ Power the port: SET_FEATURE(PORT_POWER = 8).
        mov     r0, #0x23
        mov     r1, #3
        mov     r2, #8
        mov     r3, r7
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        mov     r0, #20
        bl      delay_ms

        @ GET_STATUS port (4 bytes).
        mov     r0, #0xA3
        mov     r1, #0
        mov     r2, #0
        ldr     r3, =usb_hub_port
        ldr     r3, [r3]
        mov     r4, #4
        ldr     r5, =usb_port_status
        mov     r6, #1
        bl      usb_ctrl_msg
        cmp     r0, #0
        bne     uhe_next_port
        ldr     r5, =usb_port_status
        ldrh    r0, [r5, #0]            @ wPortStatus
        tst     r0, #1                  @ connected?
        beq     uhe_next_port

        @ Reset the port: SET_FEATURE(PORT_RESET = 4).
        mov     r0, #0x23
        mov     r1, #3
        mov     r2, #4
        ldr     r3, =usb_hub_port
        ldr     r3, [r3]
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        mov     r0, #60
        bl      delay_ms

        @ Clear C_PORT_RESET (feature 20).
        mov     r0, #0x23
        mov     r1, #1
        mov     r2, #20
        ldr     r3, =usb_hub_port
        ldr     r3, [r3]
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg

        @ Read status again for connection and speed.
        mov     r0, #0xA3
        mov     r1, #0
        mov     r2, #0
        ldr     r3, =usb_hub_port
        ldr     r3, [r3]
        mov     r4, #4
        ldr     r5, =usb_port_status
        mov     r6, #1
        bl      usb_ctrl_msg
        cmp     r0, #0
        bne     uhe_done
        ldr     r5, =usb_port_status
        ldrh    r0, [r5, #0]
        tst     r0, #1
        beq     uhe_next_port
        lsr     r1, r0, #9
        and     r1, r1, #1              @ low-speed bit
        ldr     r0, =usb_lsdev
        str     r1, [r0]

        @ Enumerate the downstream device into the next free entry.
        bl      usb_enumerate
        cmp     r0, #0
        bne     uhe_enum_fail
        mov     r11, r1                 @ iProduct

        @ Configure the downstream device if it is a HID keyboard.
        GET_ENTRY r4
        ldr     r0, [r4, #UE_KIND]
        cmp     r0, #1
        bne     uhe_mark
        ldr     r0, [r4, #UE_EP]
        cmp     r0, #0
        bne     uhe_kbd_config
        mov     r0, #0
        str     r0, [r4, #UE_KIND]
        b       uhe_mark

uhe_kbd_config:
        @ SET_CONFIGURATION(bConfigurationValue).
        ldr     r2, [r4, #124]
        mov     r0, #0
        mov     r1, #9
        mov     r3, #0
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        @ SET_PROTOCOL(boot).
        GET_ENTRY r4
        mov     r0, #0x21
        mov     r1, #0x0B
        mov     r2, #0
        ldr     r3, [r4, #UE_IFACE]
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        @ SET_IDLE(0).
        GET_ENTRY r4
        mov     r0, #0x21
        mov     r1, #0x0A
        mov     r2, #0
        ldr     r3, [r4, #UE_IFACE]
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        @ Copy keyboard settings.
        GET_ENTRY r4
        ldr     r0, =usb_kbd_addr
        ldr     r1, [r4, #UE_ADDR]
        str     r1, [r0]
        ldr     r0, [r4, #UE_EP]
        ldr     r1, =usb_kbd_ep
        str     r0, [r1]
        ldr     r0, [r4, #UE_MPS]
        ldr     r1, =usb_kbd_mps
        str     r0, [r1]
        ldr     r0, =usb_kbd_toggle
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =usb_kbd_busy
        str     r1, [r0]
        ldr     r0, =usb_kbd_active
        mov     r1, #1
        str     r1, [r0]

uhe_mark:
        GET_ENTRY r4
        mov     r0, #1
        str     r0, [r4, #UE_PRESENT]
        ldr     r0, =usb_device_count
        ldr     r1, [r0]
        add     r1, r1, #1
        str     r1, [r0]

        @ Fetch the product string for the downstream device.
        cmp     r11, #0
        beq     uhe_check_net
        mov     r0, #0x80
        mov     r1, #6
        orr     r2, r11, #0x0300
        ldr     r3, =0x0409
        mov     r4, #255
        ldr     r5, =usb_string_buf
        mov     r6, #1
        bl      usb_ctrl_msg
        cmp     r0, #0
        bne     uhe_check_net
        GET_ENTRY r4
        add     r0, r4, #UE_PROD_BUF
        mov     r1, #60
        bl      usb_parse_string
        GET_ENTRY r4
        str     r0, [r4, #UE_PROD_LEN]
uhe_check_net:
        GET_ENTRY r4
        ldr     r0, [r4, #UE_KIND]
        cmp     r0, #3
        bne     uhe_device_done
        mov     r0, r4
        bl      net_usb_attach
uhe_device_done:
        @ Advance to the next entry and USB address.
        ldr     r0, =usb_enum_entry
        ldr     r1, [r0]
        add     r1, r1, #UE_SIZE
        str     r1, [r0]
        ldr     r0, =usb_enum_new_addr
        ldr     r1, [r0]
        add     r1, r1, #1
        str     r1, [r0]
        b       uhe_next_port
uhe_enum_fail:
        ldr     r0, =usb_enum_entry
        ldr     r1, [r0]
        add     r1, r1, #UE_SIZE
        str     r1, [r0]
        ldr     r0, =usb_enum_new_addr
        ldr     r1, [r0]
        add     r1, r1, #1
        str     r1, [r0]
        b       uhe_next_port

uhe_next_port:
        ldr     r6, =usb_hub_port
        ldr     r0, [r6]
        add     r0, r0, #1
        str     r0, [r6]
        b       uhe_port_loop

uhe_done:
        pop     {r4-r11, pc}
.ltorg

@ ---------------------------------------------------------------
@ HID keyboard polling.  Channel 1 is used for interrupt-IN.
usb_kbd_start:
        push    {r4-r8, lr}
        ldr     r0, =usb_x_ch
        mov     r1, #1
        str     r1, [r0]
        ldr     r0, =usb_x_devaddr
        ldr     r1, =usb_kbd_addr
        ldr     r1, [r1]
        str     r1, [r0]
        ldr     r0, =usb_x_ep
        ldr     r1, =usb_kbd_ep
        ldr     r1, [r1]
        str     r1, [r0]
        ldr     r0, =usb_x_dir
        mov     r1, #1
        str     r1, [r0]
        ldr     r0, =usb_x_type
        mov     r1, #3                  @ interrupt
        str     r1, [r0]
        ldr     r0, =usb_x_ls
        ldr     r1, =usb_lsdev
        ldr     r1, [r1]
        str     r1, [r0]
        ldr     r0, =usb_x_mps
        ldr     r1, =usb_kbd_mps
        ldr     r1, [r1]
        str     r1, [r0]
        ldr     r0, =usb_x_buf
        ldr     r1, =usb_kbd_buf
        str     r1, [r0]
        ldr     r0, =usb_x_len
        mov     r1, #8
        str     r1, [r0]
        ldr     r0, =usb_x_pid
        ldr     r1, =usb_kbd_toggle
        ldr     r1, [r1]
        str     r1, [r0]
        bl      usb_channel_program
        pop     {r4-r8, pc}

usb_kbd_translate:
        @ r0 = usage, r1 = shift.  Returns r0 = ASCII or 0.
        sub     r0, r0, #4
        cmp     r0, #0x34
        bhi     ut_none
        cmp     r1, #0
        ldr     r2, =hid_unshifted
        beq     1f
        ldr     r2, =hid_shifted
1:      add     r2, r2, r0
        ldrb    r0, [r2]
        bx      lr
ut_none:
        mov     r0, #0
        bx      lr

@ Process one 8-byte HID boot report in usb_kbd_buf.
usb_process_report:
        push    {r4-r11, lr}
        ldr     r4, =usb_kbd_buf
        ldrb    r5, [r4, #0]            @ modifiers
        ldr     r6, =0x22               @ left shift | right shift
        and     r5, r5, r6
        mov     r7, #0                  @ new key index 2..7
urb_key_loop:
        add     r8, r4, r7
        ldrb    r9, [r8, #2]            @ usage
        cmp     r9, #0
        beq     urb_next
        @ Was this key down in the previous report?
        mov     r10, #0
        ldr     r11, =usb_kbd_prev
urb_prev_loop:
        ldrb    r0, [r11, r10]
        cmp     r0, r9
        beq     urb_next                @ already down
        add     r10, r10, #1
        cmp     r10, #6
        bne     urb_prev_loop
        @ New key press: translate.
        cmp     r9, #0x28
        beq     urb_enter
        cmp     r9, #0x29
        beq     urb_esc
        cmp     r9, #0x2A
        beq     urb_bsp
        cmp     r9, #0x2B
        beq     urb_tab
        cmp     r9, #0x2C
        beq     urb_space
        cmp     r9, #0x52
        beq     urb_up
        @ Letters, digits, punctuation.
        mov     r0, r9
        ldr     r1, =0
        cmp     r5, #0
        movne   r1, #1
        bl      usb_kbd_translate
        cmp     r0, #0
        beq     urb_next
        bl      input_push
        b       urb_next
urb_enter:
        mov     r0, #13
        bl      input_push
        b       urb_next
urb_esc:
        mov     r0, #KEY_STOP
        bl      input_push
        b       urb_next
urb_bsp:
        mov     r0, #0x7F
        bl      input_push
        b       urb_next
urb_tab:
        mov     r0, #9
        bl      input_push
        b       urb_next
urb_space:
        mov     r0, #' '
        bl      input_push
        b       urb_next
urb_up:
        mov     r0, #KEY_UP
        cmp     r5, #0
        movne   r0, #KEY_UP_FWD
        bl      input_push
urb_next:
        add     r7, r7, #1
        cmp     r7, #6
        bne     urb_key_loop
        @ Save the current key list as the previous list.
        ldr     r11, =usb_kbd_prev
        mov     r7, #0
urb_save:
        add     r8, r4, r7
        ldrb    r9, [r8, #2]
        strb    r9, [r11, r7]
        add     r7, r7, #1
        cmp     r7, #6
        bne     urb_save
        pop     {r4-r11, pc}

.global usb_poll
usb_poll:
        push    {r4-r8, lr}
        ldr     r4, =usb_ready
        ldr     r0, [r4]
        cmp     r0, #0
        beq     upoll_done
        ldr     r4, =usb_kbd_active
        ldr     r0, [r4]
        cmp     r0, #0
        bne     upoll_kbd
        @ No keyboard yet: watch for a device on the root port.
        ldr     r5, =USB_BASE
        ldr     r0, [r5, #HPRT0]
        tst     r0, #HPRT0_PCSTS
        beq     upoll_reset_attempt
        ldr     r6, =usb_enum_attempted
        ldr     r0, [r6]
        cmp     r0, #0
        bne     upoll_done
        mov     r0, #1
        str     r0, [r6]
        bl      usb_try_enumerate
        b       upoll_done
upoll_reset_attempt:
        ldr     r6, =usb_enum_attempted
        mov     r0, #0
        str     r0, [r6]
        ldr     r0, =usb_device_count
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =usb_entries
        str     r1, [r0, #UE_PRESENT]
        bl      net_usb_detach
        b       upoll_done
upoll_kbd:
        @ Check for disconnection.
        ldr     r5, =USB_BASE
        ldr     r0, [r5, #HPRT0]
        tst     r0, #HPRT0_PCSTS
        bne     upoll_kbd_present
        ldr     r0, =usb_kbd_active
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =usb_device_count
        str     r1, [r0]
        ldr     r0, =usb_entries
        str     r1, [r0, #UE_PRESENT]
        ldr     r0, =usb_enum_attempted
        str     r1, [r0]
        bl      net_usb_detach
        b       upoll_done
upoll_kbd_present:
        ldr     r6, =usb_kbd_busy
        ldr     r0, [r6]
        cmp     r0, #0
        bne     upoll_kbd_busy
        bl      usb_kbd_start
        mov     r0, #1
        str     r0, [r6]
        b       upoll_done
upoll_kbd_busy:
        @ Check if channel 1 has halted.
        ldr     r4, =USB_BASE+HC_BASE+HC_STRIDE
        ldr     r0, [r4, #HCINT]
        tst     r0, #0x02
        beq     upoll_done
        ldr     r0, [r4, #HCINT]
        ldr     r1, =0x00000F8C
        tst     r0, r1
        bne     upoll_kbd_fail
        tst     r0, #0x01
        beq     upoll_kbd_fail
        @ Success: process the report and toggle DATA0/DATA1.
        bl      usb_process_report
        ldr     r1, =usb_kbd_toggle
        ldr     r2, [r1]
        eor     r2, r2, #0x20000000
        str     r2, [r1]
upoll_kbd_fail:
        ldr     r1, =0x3FF
        str     r1, [r4, #HCINT]
        mov     r1, #0
        str     r1, [r4, #HCCHAR]
        str     r1, [r6]
upoll_done:
        pop     {r4-r8, pc}

@ Reset and enumerate an attached root-port device.
usb_try_enumerate:
        push    {r4-r11, lr}
        ldr     r4, =usb_enum_attempted
        mov     r0, #1
        str     r0, [r4]
        bl      usb_port_reset
        cmp     r0, #0
        bne     ute_done
        ldr     r0, =usb_entries
        ldr     r1, =usb_enum_entry
        str     r0, [r1]
        ldr     r0, =usb_enum_new_addr
        mov     r1, #1
        str     r1, [r0]
        bl      usb_enumerate
        cmp     r0, #0
        bne     ute_done
        mov     r11, r1                 @ iProduct
        @ Configure HID keyboard if one was found.
        ldr     r4, =usb_entries
        ldr     r0, [r4, #UE_KIND]
        cmp     r0, #1
        bne     ute_mark
        ldr     r0, [r4, #UE_EP]
        cmp     r0, #0
        bne     ute_mark
        mov     r0, #0
        str     r0, [r4, #UE_KIND]      @ no endpoint: not a usable keyboard
ute_mark:
        ldr     r0, =usb_device_count
        mov     r1, #1
        str     r1, [r0]
        ldr     r0, [r4, #UE_PRESENT]
        ldr     r2, =usb_entries
        mov     r0, #1
        str     r0, [r2, #UE_PRESENT]
        ldr     r0, [r4, #UE_KIND]
        cmp     r0, #1
        bne     ute_not_kbd
        @ SET_CONFIGURATION(bConfigurationValue).
        ldr     r2, [r4, #124]
        mov     r0, #0
        mov     r1, #9
        mov     r3, #0
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        @ SET_PROTOCOL(boot) and SET_IDLE(0) on the keyboard interface.
        ldr     r4, =usb_entries
        mov     r0, #0x21
        mov     r1, #0x0B
        mov     r2, #0
        ldr     r3, [r4, #UE_IFACE]
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        ldr     r4, =usb_entries
        mov     r0, #0x21
        mov     r1, #0x0A
        mov     r2, #0
        ldr     r3, [r4, #UE_IFACE]
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        @ Copy keyboard settings.
        ldr     r4, =usb_entries
        ldr     r0, =usb_kbd_addr
        mov     r1, #1
        str     r1, [r0]
        ldr     r0, [r4, #UE_EP]
        ldr     r1, =usb_kbd_ep
        str     r0, [r1]
        ldr     r0, [r4, #UE_MPS]
        ldr     r1, =usb_kbd_mps
        str     r0, [r1]
        ldr     r0, =usb_kbd_toggle
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =usb_kbd_busy
        str     r1, [r0]
        ldr     r0, =usb_kbd_active
        mov     r1, #1
        str     r1, [r0]
ute_not_kbd:
        @ Fetch the product string for the device list if available.
        ldr     r4, =usb_entries
        mov     r0, r11                 @ iProduct from device descriptor
        cmp     r0, #0
        beq     ute_maybe_hub
        mov     r11, r0
        mov     r0, #0x80
        mov     r1, #6
        orr     r2, r11, #0x0300
        ldr     r3, =0x0409              @ English (US) language id
        mov     r4, #255
        ldr     r5, =usb_string_buf
        mov     r6, #1
        bl      usb_ctrl_msg
        cmp     r0, #0
        bne     ute_maybe_hub
        ldr     r4, =usb_entries
        add     r0, r4, #UE_PROD_BUF
        mov     r1, #60
        bl      usb_parse_string
        ldr     r4, =usb_entries
        str     r0, [r4, #UE_PROD_LEN]
ute_maybe_hub:
        ldr     r4, =usb_entries
        ldr     r0, [r4, #UE_KIND]
        cmp     r0, #3
        bne     ute_check_hub
        mov     r0, r4
        bl      net_usb_attach
        b       ute_done
ute_check_hub:
        ldr     r0, [r4, #UE_KIND]
        cmp     r0, #2
        bne     ute_done
        bl      usb_hub_enumerate
ute_done:
        pop     {r4-r11, pc}
.ltorg

@ ---------------------------------------------------------------
@ Bulk transfer helpers for the USB network adapter.
@ usb_bulk_out: r0=devaddr, r1=ep, r2=mps, r3=toggle ptr, r4=buf, r5=len.
@ Returns r0=0 ok, -1 fail.  Updates *toggle on success.
.global usb_bulk_out
usb_bulk_out:
        push    {r4-r11, lr}
        mov     r7, r0
        mov     r6, r1
        mov     r9, r2
        mov     r8, r3
        mov     r11, r4
        mov     r10, r5
        ldr     r1, =usb_x_ch
        mov     r0, #3
        str     r0, [r1]
        ldr     r1, =usb_x_devaddr
        str     r7, [r1]
        ldr     r1, =usb_x_ep
        str     r6, [r1]
        ldr     r1, =usb_x_dir
        mov     r0, #0
        str     r0, [r1]
        ldr     r1, =usb_x_type
        mov     r0, #2                  @ bulk
        str     r0, [r1]
        ldr     r1, =usb_x_ls
        ldr     r0, =usb_lsdev
        ldr     r0, [r0]
        str     r0, [r1]
        ldr     r1, =usb_x_mps
        str     r9, [r1]
        ldr     r1, =usb_x_buf
        str     r11, [r1]
        ldr     r1, =usb_x_len
        str     r10, [r1]
        ldr     r1, =usb_x_pid
        ldr     r0, [r8]
        str     r0, [r1]
        bl      usb_bulk_run
        cmp     r0, #0
        bne     ubo_fail
        @ packets = ceil(len/mps), or 1 for zero length
        mov     r2, #0
        mov     r0, r10
1:      cmp     r0, #0
        beq     2f
        add     r2, r2, #1
        cmp     r0, r9
        subhi   r0, r0, r9
        movls   r0, #0
        b       1b
2:      cmp     r2, #0
        moveq   r2, #1
        tst     r2, #1
        beq     ubo_ok
        ldr     r0, [r8]
        eor     r0, r0, #0x20000000
        str     r0, [r8]
ubo_ok:
        mov     r0, #0
        pop     {r4-r11, pc}
ubo_fail:
        mvn     r0, #0
        pop     {r4-r11, pc}
.ltorg

@ usb_bulk_in: r0=devaddr, r1=ep, r2=mps, r3=toggle ptr, r4=buf, r5=maxlen.
@ Returns r0=bytes received (0 when no frame is waiting), or -1 on error.
.global usb_bulk_in
usb_bulk_in:
        push    {r4-r11, lr}
        mov     r7, r0
        mov     r6, r1
        mov     r9, r2
        mov     r8, r3
        mov     r11, r4
        mov     r10, r5
        ldr     r1, =usb_x_ch
        mov     r0, #2
        str     r0, [r1]
        ldr     r1, =usb_x_devaddr
        str     r7, [r1]
        ldr     r1, =usb_x_ep
        str     r6, [r1]
        ldr     r1, =usb_x_dir
        mov     r0, #1                  @ IN
        str     r0, [r1]
        ldr     r1, =usb_x_type
        mov     r0, #2                  @ bulk
        str     r0, [r1]
        ldr     r1, =usb_x_ls
        ldr     r0, =usb_lsdev
        ldr     r0, [r0]
        str     r0, [r1]
        ldr     r1, =usb_x_mps
        str     r9, [r1]
        ldr     r1, =usb_x_buf
        str     r11, [r1]
        ldr     r1, =usb_x_len
        str     r10, [r1]
        ldr     r1, =usb_x_pid
        ldr     r0, [r8]
        str     r0, [r1]
        bl      usb_bulk_run
        cmp     r0, #0
        bgt     ubi_none                 @ 1 = no data/timeout
        blt     ubi_fail
        @ read remaining transfer size from HCTSIZ on channel 2
        ldr     r0, =USB_BASE+HC_BASE+(2*HC_STRIDE)+HCTSIZ
        ldr     r1, [r0]
        ldr     r2, =0x7FFFF
        and     r1, r1, r2
        sub     r0, r10, r1              @ actual
        cmp     r0, #0
        movlt   r0, #0
        cmp     r0, r10
        movhi   r0, r10
        mov     r6, r0                   @ save actual
        @ update toggle: packets = ceil(actual/mps), or 1 for zero
        mov     r2, #0
        mov     r0, r6
1:      cmp     r0, #0
        beq     2f
        add     r2, r2, #1
        cmp     r0, r9
        subhi   r0, r0, r9
        movls   r0, #0
        b       1b
2:      cmp     r2, #0
        moveq   r2, #1
        tst     r2, #1
        beq     ubi_ok
        ldr     r0, [r8]
        eor     r0, r0, #0x20000000
        str     r0, [r8]
ubi_ok:
        mov     r0, r6
        pop     {r4-r11, pc}
ubi_none:
        mov     r0, #0
        pop     {r4-r11, pc}
ubi_fail:
        mvn     r0, #0
        pop     {r4-r11, pc}
.ltorg

@ Run the currently programmed channel with a short timeout.
@ Returns 0 = complete, 1 = no data/timeout, -1 = error.
usb_bulk_run:
        push    {r4-r8, lr}
        ldr     r4, =usb_x_ch
        ldr     r4, [r4]
        lsl     r4, r4, #5
        ldr     r5, =USB_BASE+HC_BASE
        add     r4, r5, r4
        bl      usb_channel_program
        ldr     r6, =300000
1:      ldr     r0, [r4, #HCINT]
        tst     r0, #0x02               @ CHHLTD
        bne     2f
        subs    r6, r6, #1
        bne     1b
        @ Timeout: halt channel and return 'no data'.
        ldr     r0, [r4, #HCCHAR]
        orr     r0, r0, #0x40000000
        str     r0, [r4, #HCCHAR]
        ldr     r6, =100000
11:     ldr     r0, [r4, #HCINT]
        tst     r0, #0x02
        bne     12f
        subs    r6, r6, #1
        bne     11b
12:     ldr     r0, =0x3FF
        str     r0, [r4, #HCINT]
        mov     r0, #0
        str     r0, [r4, #HCCHAR]
        mov     r0, #1
        pop     {r4-r8, pc}
2:      ldr     r0, [r4, #HCINT]
        ldr     r1, =0x00000F8C
        tst     r0, r1
        bne     3f
        tst     r0, #0x01               @ XFERCOMPL
        bne     4f
        mov     r0, #1                  @ NAK or other non-fatal halt
        b       5f
3:      mvn     r0, #0
        b       5f
4:      mov     r0, #0
5:      ldr     r1, =0x3FF
        str     r1, [r4, #HCINT]
        mov     r1, #0
        str     r1, [r4, #HCCHAR]
        pop     {r4-r8, pc}
.ltorg

@ ---------------------------------------------------------------
.section .bss
.balign 4
.global usb_entries, usb_device_count
usb_entries:        .skip UE_SIZE*10
usb_device_count:   .skip 4
usb_enum_entry:     .skip 4
usb_enum_new_addr:  .skip 4
usb_enum_cfg_index: .skip 4
usb_enum_net_flag:  .skip 4
usb_enum_smsc_flag: .skip 4
usb_enum_data_active: .skip 4
usb_hub_nports:     .skip 4
usb_hub_port:       .skip 4
usb_port_status:    .skip 8
usb_ready:          .skip 4
usb_enum_attempted: .skip 4
usb_cur_addr:       .skip 4
usb_ep0_mps:        .skip 4
usb_lsdev:          .skip 4
usb_speed:          .skip 4
usb_kbd_active:     .skip 4
usb_kbd_busy:       .skip 4
usb_kbd_addr:       .skip 4
usb_kbd_ep:         .skip 4
usb_kbd_mps:        .skip 4
usb_kbd_toggle:     .skip 4
usb_x_devaddr:      .skip 4
usb_x_ep:           .skip 4
usb_x_dir:          .skip 4
usb_x_type:         .skip 4
usb_x_mps:          .skip 4
usb_x_ls:           .skip 4
usb_x_buf:          .skip 4
usb_x_len:          .skip 4
usb_x_pid:          .skip 4
usb_x_ch:           .skip 4
.balign 16
usb_setup:          .skip 8
usb_dummy_buf:      .skip 16
usb_kbd_buf:        .skip 16
usb_kbd_prev:       .skip 8
.balign 16
usb_desc_buf:       .skip 64
usb_cfg_buf:        .skip 160
usb_string_buf:     .skip 256

.section .rodata
.balign 4
@ USB HID usage 0x04..0x38 (53 entries), unshifted and shifted.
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
