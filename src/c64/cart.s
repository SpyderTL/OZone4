; OZone4 - C64 16K cartridge boot.
; The KERNAL finds "CBM80" at $8004 and jumps through $8000.
; This stub copies the operating system image and code segments to RAM.

.setcpu "6502"

PAYLOAD     = $4000
EXTRA       = $c000
EXTRA2      = $1400
LOW         = $0c00
BLOCK       = $0200

src         = $fb
dst         = $fd
cnt         = $f7

.segment "CART"

        .word cartridge_boot         ; $8000: cold start vector
        .word cartridge_warm         ; $8002: warm start vector
        .byte $c3, $c2, $cd, $38, $30   ; $8004: "CBM80" in PETSCII

cartridge_boot:
        sei
        ldx #0
copy_next:
        lda copy_table,x
        sta src
        lda copy_table+1,x
        sta src+1
        lda copy_table+2,x
        sta dst
        lda copy_table+3,x
        sta dst+1
        lda copy_table+4,x
        sta cnt
        lda copy_table+5,x
        sta cnt+1
        jsr copy
        txa
        clc
        adc #6
        tax
        cpx #30
        bne copy_next
        jmp PAYLOAD

copy:
        ldy #0
        lda (src),y
        sta (dst),y
        inc src
        bne :+
        inc src+1
:       inc dst
        bne :+
        inc dst+1
:       lda cnt
        bne :+
        dec cnt+1
:       dec cnt
        lda cnt
        ora cnt+1
        bne copy
        rts

cartridge_warm:
        rti

copy_table:
        .word payload_start, PAYLOAD, payload_end-payload_start
        .word extra_start, EXTRA, extra_end-extra_start
        .word extra2_start, EXTRA2, extra2_end-extra2_start
        .word low_start, LOW, low_end-low_start
        .word block_start, BLOCK, block_end-block_start

payload_start:
        .incbin "build/payload.bin"
payload_end:
extra_start:
        .incbin "build/extra.bin"
extra_end:
extra2_start:
        .incbin "build/extra2.bin"
extra2_end:
low_start:
        .incbin "build/low.bin"
low_end:
block_start:
        .incbin "build/block.bin"
block_end:
