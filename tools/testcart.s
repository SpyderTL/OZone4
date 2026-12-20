; Minimal autostart test: white border, then stop.
.setcpu "6502"
.segment "CART"
        jmp start
        jmp start
        .byte $c3, $c2, $cd, $38, $30
start:
        lda #1
        sta $d020
        jmp start
        .res 100, $ea
.segment "CARTDATA"
        .res 8192, $ea
