; OZone4 - C64 16K cartridge boot.
; The KERNAL finds "CBM80" at $8004 and jumps through $8000.
; This stub copies the operating system image to RAM and starts it.

.setcpu "6502"

PAYLOAD     = $4000

src         = $fb
dst         = $fd
cnt         = $f7

.segment "CART"

        .word cart_boot         ; $8000: cold start vector
        .word cart_warm         ; $8002: warm start vector
        .byte $c3, $c2, $cd, $38, $30   ; $8004: "CBM80" in PETSCII

cart_boot:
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
copy_loop:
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
        jmp copy_loop
copy_done:
        jmp PAYLOAD

cart_warm:
        rti

.segment "CARTDATA"
payload_start:
        .incbin "build/payload.bin"
payload_end:
