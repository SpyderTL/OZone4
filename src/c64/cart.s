; OZone4 - C64 16K cartridge boot.
; The KERNAL finds "CBM80" at $8004 and jumps through $8000.
; This stub copies the operating system image and device code to RAM.

.setcpu "6502"

PAYLOAD     = $4000
EXTRA       = $c000
EXTRA2      = $1400

src         = $fb
dst         = $fd
cnt         = $f7

.segment "CART"

        .word cartridge_boot         ; $8000: cold start vector
        .word cartridge_warm         ; $8002: warm start vector
        .byte $c3, $c2, $cd, $38, $30   ; $8004: "CBM80" in PETSCII

cartridge_boot:
        sei
        cld
        ldx #$ff
        txs
        lda #0
        sta $d015               ; sprites off while copying
        sta $d020               ; black border

        ; copy the padded RAM image from cartridge ROM to $4000
        lda #<payload_start
        sta src
        lda #>payload_start
        sta src+1
        lda #<PAYLOAD
        sta dst
        lda #>PAYLOAD
        sta dst+1
        lda #$00                ; 8192 bytes
        sta cnt
        lda #$20
        sta cnt+1
        jsr copy

        ; copy the device code from the cartridge bank to $c000
        lda #<extra_start
        sta src
        lda #>extra_start
        sta src+1
        lda #<EXTRA
        sta dst
        lda #>EXTRA
        sta dst+1
        lda #$00                ; 4096 bytes
        sta cnt
        lda #$10
        sta cnt+1
        jsr copy

        ; copy the second part of the device code to $1400
        lda #<extra2_start
        sta src
        lda #>extra2_start
        sta src+1
        lda #<EXTRA2
        sta dst
        lda #>EXTRA2
        sta dst+1
        lda #$00                ; 3072 bytes
        sta cnt
        lda #$0c
        sta cnt+1
        jsr copy

        jmp PAYLOAD

copy:
        lda cnt
        ora cnt+1
        beq copy_done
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
        jmp copy
copy_done:
        rts

cartridge_warm:
        rti

.segment "CARTDATA"
payload_start:
        .incbin "build/payload.bin"
payload_end:

.segment "CARTEXTRA"
extra_start:
        .incbin "build/extra.bin"
extra2_start:
        .incbin "build/extra2.bin"
        .res $1f20 - * + extra_start, $ff
