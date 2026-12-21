; OZone4 - C64 16K cartridge boot.
; The KERNAL finds "CBM80" at $8004 and jumps through $8000.
; This stub decompresses the operating system image to RAM.

.setcpu "6502"

PAYLOAD     = $4000

; tables are stored uncompressed at the beginning of the ROM
tblptr      = $c0
dsrc        = $c2
drem        = $c4
ddst        = $c6
dmatch      = $c8
dlen        = $ca
doff        = $cc
dctok       = $ce

.segment "CART"

        .word cartridge_boot         ; $8000: cold start vector
        .word cartridge_warm         ; $8002: warm start vector
        .byte $c3, $c2, $cd, $38, $30   ; $8004: "CBM80" in PETSCII

cartridge_boot:
        sei
        lda #<pack_table
        sta tblptr
        lda #>pack_table
        sta tblptr+1
        ldx #5
seg_loop:
        ldy #0
        lda (tblptr),y
        sta ddst
        iny
        lda (tblptr),y
        sta ddst+1
        iny
        lda (tblptr),y
        sta dsrc
        iny
        lda (tblptr),y
        sta dsrc+1
        iny
        lda (tblptr),y
        sta drem
        iny
        lda (tblptr),y
        sta drem+1
        txa
        pha
        jsr decompress
        pla
        tax
        lda tblptr
        clc
        adc #6
        sta tblptr
        bcc :+
        inc tblptr+1
:
        dex
        bne seg_loop
        jmp PAYLOAD

; Read one compressed byte from (dsrc) and decrement drem.
dc_get:
        ldy #0
        lda (dsrc),y
        inc dsrc
        bne :+
        inc dsrc+1
:
        ldx drem
        bne :+
        dec drem+1
:
        dec drem
        rts

decompress:
next_seq:
        jsr dc_get
        sta dctok
        lsr a
        lsr a
        lsr a
        lsr a
        sta dlen
        lda #0
        sta dlen+1
        lda dctok
        lsr a
        lsr a
        lsr a
        lsr a
        cmp #15
        bne lit_copy_check
lit_ext_loop:
        jsr dc_get
        pha
        clc
        adc dlen
        sta dlen
        bcc :+
        inc dlen+1
:
        pla
        cmp #255
        beq lit_ext_loop
lit_copy_check:
        lda dlen
        ora dlen+1
        beq lit_done
lit_copy_loop:
        jsr dc_get
        ldy #0
        sta (ddst),y
        inc ddst
        bne :+
        inc ddst+1
:
        lda dlen
        bne :+
        dec dlen+1
:
        dec dlen
        lda dlen
        ora dlen+1
        bne lit_copy_loop
lit_done:
        lda drem
        ora drem+1
        beq decompress_done
        jsr dc_get
        sta doff
        jsr dc_get
        sta doff+1
        lda dctok
        and #$0f
        clc
        adc #4
        sta dlen
        lda #0
        sta dlen+1
        lda dctok
        and #$0f
        cmp #15
        bne match_start
match_ext_loop:
        jsr dc_get
        pha
        clc
        adc dlen
        sta dlen
        bcc :+
        inc dlen+1
:
        pla
        cmp #255
        beq match_ext_loop
match_start:
        sec
        lda ddst
        sbc doff
        sta dmatch
        lda ddst+1
        sbc doff+1
        sta dmatch+1
match_loop:
        ldy #0
        lda (dmatch),y
        sta (ddst),y
        inc dmatch
        bne :+
        inc dmatch+1
:
        inc ddst
        bne :+
        inc ddst+1
:
        lda dlen
        bne :+
        dec dlen+1
:
        dec dlen
        lda dlen
        ora dlen+1
        bne match_loop
        jmp next_seq
decompress_done:
        rts

cartridge_warm:
        rti

.include "build/pack.inc"
