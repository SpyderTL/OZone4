// OZone4 - Raspberry Pi 4 BCM2838/Broadcom GENET Ethernet driver.
// Polled DMA driver for the onboard Gigabit Ethernet controller
// (BCM2711 peripherals, QEMU raspi4b bcm2838-genet model).

.arch armv8-a
.include "defs.inc"

.equ GENET_BASE,        0xFD580000

// System / interrupt / buffer registers.
.equ SYS_REV_CTRL,      0x000
.equ INTRL0_CLEAR,      0x208
.equ INTRL0_MASK_SET,   0x210
.equ INTRL1_CLEAR,      0x248
.equ INTRL1_MASK_SET,   0x250
.equ RBUF_CTRL,         0x300
.equ TBUF_CTRL,         0x600

// UMAC registers (UMAC block starts at 0x800).
.equ UMAC_CMD,          0x808
.equ UMAC_MAC0,         0x80C
.equ UMAC_MAC1,         0x810
.equ UMAC_MAX_FRAME,    0x814
.equ UMAC_MDIO_CMD,     0xE14

// DMA blocks.
.equ RDMA_DESC_BASE,    0x2000
.equ RDMA_RING_BASE,    0x2C00
.equ RDMA_RING_CFG,     0x3040
.equ RDMA_CTRL,         0x3044
.equ TDMA_DESC_BASE,    0x4000
.equ TDMA_RING_BASE,    0x4C00
.equ TDMA_RING_CFG,     0x5040
.equ TDMA_CTRL,         0x5044

// Ring register offsets.
.equ RING_WRITE_PTR,    0x00
.equ RING_WRITE_PTR_HI, 0x04
.equ RING_PROD_INDEX,   0x08
.equ RING_CONS_INDEX,   0x0C
.equ RING_BUF_SIZE,     0x10
.equ RING_START_ADDR,   0x14
.equ RING_START_HI,     0x18
.equ RING_END_ADDR,     0x1C
.equ RING_END_HI,       0x20
.equ TRING_READ_PTR,    0x00
.equ TRING_READ_HI,     0x04
.equ TRING_CONS_INDEX,  0x08
.equ TRING_PROD_INDEX,  0x0C

.equ GENET_RING,        16
.equ GENET_RDX_RING,    (RDMA_RING_BASE + GENET_RING * 0x40)
.equ GENET_TX_RING,     (TDMA_RING_BASE + GENET_RING * 0x40)
.equ GENET_RING_BIT,    (1 << GENET_RING)

.equ GENET_NDESC,       8
.equ GENET_BUFSZ,       2048
.equ GENET_RX_RING_END, ((GENET_NDESC - 1) * 3)
.equ GENET_TX_RING_END, (GENET_NDESC * 3 - 1)
.equ GENET_RX_HDR,      66          // 64-byte status block + 2-byte pad

.equ TX_OWN,            0x00008000
.equ TX_SOP,            0x00002000
.equ TX_EOP,            0x00004000
.equ UMAC_SW_RESET,     0x00002000
.equ UMAC_PROMISC,      0x00000010
// TX_EN | RX_EN | speed=1000 | PAD_EN | TX_ADDR_INS
.equ UMAC_CMD_CFG,      0x0000022B

.text
.global genet_init, genet_tx, genet_rx, genet_set_promisc
.global genet_mac, genet_present

// Detect and initialize the GENET controller.  Safe to call once.
genet_init:
        SAVE_ALL
        ldr     x19, =GENET_BASE

        // Detect the controller: revision register must be valid.
        ldr     w0, [x19, #SYS_REV_CTRL]
        cbz     w0, gi_absent
        cmp     w0, #-1
        b.eq    gi_absent

        // Soft reset the UMAC and wait for the reset bit to clear.
        ldr     w0, =UMAC_SW_RESET
        str     w0, [x19, #UMAC_CMD]
        ldr     x20, =1000
gi_reset_wait:
        ldr     w0, [x19, #UMAC_CMD]
        tst     w0, #UMAC_SW_RESET
        b.eq    gi_reset_done
        mov     x0, #1
        bl      delay_ms
        subs    x20, x20, #1
        b.ne    gi_reset_wait
gi_reset_done:

        // Clear and mask controller interrupts (polling driver).
        mov     w0, #-1
        str     w0, [x19, #INTRL0_CLEAR]
        str     w0, [x19, #INTRL0_MASK_SET]
        str     w0, [x19, #INTRL1_CLEAR]
        str     w0, [x19, #INTRL1_MASK_SET]

        // Maximum Ethernet frame length.
        mov     w0, #1518
        str     w0, [x19, #UMAC_MAX_FRAME]

        // Read the MAC address programmed by QEMU/firmware.
        ldr     w0, [x19, #UMAC_MAC0]
        lsr     w1, w0, #24
        ldr     x2, =genet_mac
        strb    w1, [x2, #0]
        lsr     w1, w0, #16
        and     w1, w1, #0xFF
        strb    w1, [x2, #1]
        lsr     w1, w0, #8
        and     w1, w1, #0xFF
        strb    w1, [x2, #2]
        and     w1, w0, #0xFF
        strb    w1, [x2, #3]
        ldr     w0, [x19, #UMAC_MAC1]
        lsr     w1, w0, #8
        and     w1, w1, #0xFF
        strb    w1, [x2, #4]
        and     w1, w0, #0xFF
        strb    w1, [x2, #5]

        // Validate the MAC; use a local default if it is empty or broadcast.
        mov     x3, #0
        mov     w4, #0
gi_mac_check:
        ldrb    w5, [x2, x3]
        orr     w4, w4, w5
        add     x3, x3, #1
        cmp     x3, #6
        b.ne    gi_mac_check
        mov     x3, #0
        mov     w6, #0xFF
gi_mac_allff:
        ldrb    w5, [x2, x3]
        cmp     w5, w6
        b.ne    gi_mac_ok
        add     x3, x3, #1
        cmp     x3, #6
        b.ne    gi_mac_allff
        mov     w4, #0
gi_mac_ok:
        cbnz    w4, gi_mac_done
        ldr     x3, =genet_default_mac
        mov     x4, #0
gi_mac_copy:
        ldrb    w5, [x3, x4]
        strb    w5, [x2, x4]
        add     x4, x4, #1
        cmp     x4, #6
        b.ne    gi_mac_copy
gi_mac_done:

        // Program RX descriptor addresses (internal descriptor RAM).
        ldr     x21, =genet_rx_bufs
        mov     x22, #0
gi_rx_desc:
        lsl     x23, x22, #3              // i * 12 = i*8 + i*4
        add     x23, x23, x22, lsl #2
        add     x23, x23, #RDMA_DESC_BASE
        add     x23, x19, x23
        mov     x24, x22
        lsl     x24, x24, #11
        add     x24, x21, x24
        str     w24, [x23, #4]            // address_lo
        str     wzr, [x23, #8]            // address_hi
        add     x22, x22, #1
        cmp     x22, #GENET_NDESC
        b.ne    gi_rx_desc

        // Program TX descriptor addresses.
        ldr     x21, =genet_tx_bufs
        mov     x22, #0
gi_tx_desc:
        lsl     x23, x22, #3
        add     x23, x23, x22, lsl #2
        add     x23, x23, #TDMA_DESC_BASE
        add     x23, x19, x23
        mov     x24, x22
        lsl     x24, x24, #11
        add     x24, x21, x24
        str     w24, [x23, #4]
        str     wzr, [x23, #8]
        add     x22, x22, #1
        cmp     x22, #GENET_NDESC
        b.ne    gi_tx_desc

        // Configure RX ring 16.
        ldr     x20, =GENET_RDX_RING
        add     x20, x19, x20
        str     wzr, [x20, #RING_WRITE_PTR]
        str     wzr, [x20, #RING_WRITE_PTR_HI]
        str     wzr, [x20, #RING_PROD_INDEX]
        str     wzr, [x20, #RING_CONS_INDEX]
        mov     w0, #GENET_BUFSZ
        str     w0, [x20, #RING_BUF_SIZE]
        str     wzr, [x20, #RING_START_ADDR]
        str     wzr, [x20, #RING_START_HI]
        mov     w0, #GENET_RX_RING_END
        str     w0, [x20, #RING_END_ADDR]
        str     wzr, [x20, #RING_END_HI]

        // Configure TX ring 16.
        ldr     x21, =GENET_TX_RING
        add     x21, x19, x21
        str     wzr, [x21, #TRING_READ_PTR]
        str     wzr, [x21, #TRING_READ_HI]
        str     wzr, [x21, #TRING_CONS_INDEX]
        str     wzr, [x21, #TRING_PROD_INDEX]
        mov     w0, #GENET_BUFSZ
        str     w0, [x21, #RING_BUF_SIZE]
        str     wzr, [x21, #RING_START_ADDR]
        str     wzr, [x21, #RING_START_HI]
        mov     w0, #GENET_TX_RING_END
        str     w0, [x21, #RING_END_ADDR]
        str     wzr, [x21, #RING_END_HI]

        // Restart PHY auto-negotiation (PHY address 1, BMCR register).
        mov     w0, #0x1340                // 1Gbps, full duplex, autoneg restart
        ldr     w1, =0x44000000            // PHY 1, reg 0, WR, START_BUSY
        orr     w0, w0, w1
        str     w0, [x19, #UMAC_MDIO_CMD]
        mov     x0, #20
        bl      delay_ms

        // Enable the packet buffers.
        mov     w0, #1
        str     w0, [x19, #RBUF_CTRL]
        str     w0, [x19, #TBUF_CTRL]

        // Enable DMA for ring 16 (DMA enable + ring buffer enable).
        ldr     w0, =GENET_RING_BIT
        str     w0, [x19, #RDMA_RING_CFG]
        ldr     w1, =TDMA_RING_CFG
        add     x1, x19, x1
        str     w0, [x1]
        ldr     w0, =((GENET_RING_BIT << 1) | 1)
        str     w0, [x19, #RDMA_CTRL]
        ldr     w1, =TDMA_CTRL
        add     x1, x19, x1
        str     w0, [x1]

        // Enable MAC TX and RX.
        ldr     w0, =UMAC_CMD_CFG
        str     w0, [x19, #UMAC_CMD]

        // Reset the software ring counters.
        ldr     x0, =genet_tx_slot
        str     xzr, [x0]
        ldr     x0, =genet_tx_prod
        str     wzr, [x0]
        ldr     x0, =genet_rx_cons
        str     wzr, [x0]

        ldr     x0, =genet_present
        mov     w1, #1
        str     w1, [x0]
        RESTORE_ALL
gi_absent:
        ldr     x0, =genet_present
        str     wzr, [x0]
        RESTORE_ALL

// x0 = frame ptr, x1 = len.  Returns 0 on success, -1 on failure.
genet_tx:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        ldr     x0, =genet_present
        ldr     w0, [x0]
        cbz     w0, gtx_fail
        cbz     x20, gtx_fail
        cmp     x20, #1518
        b.hi    gtx_fail

        ldr     x0, =genet_tx_slot
        ldr     x21, [x0]                 // descriptor slot 0..7
        ldr     x0, =genet_tx_bufs
        mov     x22, x21
        lsl     x22, x22, #11
        add     x22, x0, x22              // buffer base for this slot

        // Clear the 64-byte TX status block.
        stp     xzr, xzr, [x22, #0]
        stp     xzr, xzr, [x22, #16]
        stp     xzr, xzr, [x22, #32]
        stp     xzr, xzr, [x22, #48]

        // Copy the Ethernet frame after the status block.
        add     x23, x22, #64
        mov     x24, #0
gtx_copy:
        ldrb    w25, [x19, x24]
        strb    w25, [x23, x24]
        add     x24, x24, #1
        cmp     x24, x20
        b.ne    gtx_copy

        // Descriptor length includes the 64-byte status block and frame.
        add     x24, x20, #64
        lsl     w24, w24, #16
        orr     w24, w24, #TX_OWN
        orr     w24, w24, #TX_SOP
        orr     w24, w24, #TX_EOP
        ldr     x0, =GENET_BASE
        lsl     x25, x21, #3
        add     x25, x25, x21, lsl #2
        add     x25, x25, #TDMA_DESC_BASE
        add     x25, x0, x25
        str     w24, [x25, #0]

        // Advance the producer index and kick the TX DMA ring.
        ldr     x0, =genet_tx_prod
        ldr     w26, [x0]
        add     w26, w26, #1
        and     w26, w26, #0xFFFF
        str     w26, [x0]
        ldr     x0, =GENET_BASE
        ldr     w1, =GENET_TX_RING
        add     x1, x0, x1
        str     w26, [x1, #TRING_PROD_INDEX]
        dsb     sy
        // Wait for TX completion.
        ldr     x27, =100000
gtx_wait:
        ldr     w0, [x1, #TRING_CONS_INDEX]
        and     w0, w0, #0xFFFF
        cmp     w0, w26
        b.eq    gtx_done
        subs    x27, x27, #1
        b.ne    gtx_wait
        b       gtx_fail
gtx_done:
        ldr     x0, =genet_tx_slot
        add     x21, x21, #1
        and     x21, x21, #(GENET_NDESC - 1)
        str     x21, [x0]
        mov     x0, #0
        RESTORE_ALL
gtx_fail:
        mov     x0, #-1
        RESTORE_ALL

// x0 = buffer ptr, x1 = max len.  Returns frame len, 0 for empty,
// -1 when no frame is waiting.
genet_rx:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        ldr     x0, =genet_present
        ldr     w0, [x0]
        cbz     w0, grx_none

        ldr     x21, =GENET_BASE
        ldr     w22, [x21, #(GENET_RDX_RING + RING_PROD_INDEX)]
        and     w22, w22, #0xFFFF
        ldr     x0, =genet_rx_cons
        ldr     w23, [x0]
        cmp     w22, w23
        b.eq    grx_none

        // Frame lives in the next descriptor slot: status + pad + frame.
        and     x24, x23, #(GENET_NDESC - 1)
        ldr     x0, =genet_rx_bufs
        mov     x25, x24
        lsl     x25, x25, #11
        add     x25, x0, x25
        ldr     w26, [x25]                // status/length word (LE)
        lsr     w27, w26, #16
        and     w27, w27, #0xFFF          // buflength
        cmp     w27, #GENET_RX_HDR
        b.hi    grx_has_frame
        mov     x27, #0
        b       grx_advance
grx_has_frame:
        sub     x27, x27, #GENET_RX_HDR   // frame length
        cmp     x27, x20
        b.ls    grx_len_ok
        mov     x27, x20
grx_len_ok:
        add     x25, x25, #GENET_RX_HDR
        mov     x2, #0
grx_copy:
        cmp     x2, x27
        b.hs    grx_advance
        ldrb    w3, [x25, x2]
        strb    w3, [x19, x2]
        add     x2, x2, #1
        b       grx_copy

grx_advance:
        // Retire the descriptor and return it to the RX ring.
        add     w23, w23, #1
        and     w23, w23, #0xFFFF
        ldr     x0, =genet_rx_cons
        str     w23, [x0]
        str     w23, [x21, #(GENET_RDX_RING + RING_CONS_INDEX)]
        mov     x0, x27
        RESTORE_ALL
grx_none:
        mov     x0, #-1
        RESTORE_ALL

// x0 = 1 to enable promiscuous mode, 0 to disable.
genet_set_promisc:
        SAVE_ALL
        ldr     x1, =genet_present
        ldr     w1, [x1]
        cbz     w1, gsp_done
        ldr     x19, =GENET_BASE
        ldr     w2, [x19, #UMAC_CMD]
        cbz     w0, gsp_off
        orr     w2, w2, #UMAC_PROMISC
        b       gsp_write
gsp_off:
        bic     w2, w2, #UMAC_PROMISC
gsp_write:
        str     w2, [x19, #UMAC_CMD]
gsp_done:
        RESTORE_ALL

.section .rodata
.balign 8
genet_default_mac:      .byte 0x52, 0x54, 0x00, 0x12, 0x34, 0x56

.bss
.balign 8
genet_present:          .skip 8
genet_tx_slot:          .skip 8
genet_tx_prod:          .skip 4
genet_rx_cons:          .skip 4
genet_mac:              .skip 8
.balign 64
genet_rx_bufs:          .skip GENET_NDESC * GENET_BUFSZ
genet_tx_bufs:          .skip GENET_NDESC * GENET_BUFSZ
