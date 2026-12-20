; OZone4 - C64 console output.
; ASCII goes to screen memory, VIC-II screen codes via a table.
; The software cursor is zpX/zpY.  The screen code uses its own zero page,
; so callers of console_write keep their registers and zpA/zpCount.

.include "zero.inc"

.export screen_init, screen_clear, console_write

SCREEN      = $0400
COLOR       = $d800
COLOFF      = COLOR - SCREEN
LINEWIDTH   = 40
LINES       = 25

; ---------------------------------------------------------------
screen_init:
        lda #0
        sta $d020               ; border black
        sta $d021               ; background black
        sta $d015               ; sprites off
        sta zpX
        sta zpY
        jmp screen_clear

; ---------------------------------------------------------------
screen_clear:
        lda #<SCREEN
        sta zpScreen
        lda #>SCREEN
        sta zpScreen+1
        lda #<COLOR
        sta zpScreen2
        lda #>COLOR
        sta zpScreen2+1
        ldx #4                  ; 4 pages covers the 1000 byte screen
sc_page:
        ldy #0
sc_loop:
        lda #$20                ; space screen code
        sta (zpScreen),y
        lda #1                  ; white
        sta (zpScreen2),y
        iny
        bne sc_loop
        inc zpScreen+1
        inc zpScreen2+1
        dex
        bne sc_page
        rts

; ---------------------------------------------------------------
; Write one ASCII character.  A = ASCII.
console_write:
        cmp #$0d
        beq console_cr
        cmp #$20
        bcc cw_done
        cmp #$7f
        bcs cw_done
        pha
        lda zpX
        cmp #LINEWIDTH
        bcc cw_room
        jsr console_cr
cw_room:
        pla
        jsr put_char
        inc zpX
        lda zpX
        cmp #LINEWIDTH
        bcc cw_done
        jmp console_cr
cw_done:
        rts

; ---------------------------------------------------------------
; Carriage return: start of next line, scroll when full.
console_cr:
        lda #0
        sta zpX
        inc zpY
        lda zpY
        cmp #LINES
        bcc cr_done
        jsr scroll_up
        lda #LINES-1
        sta zpY
cr_done:
        rts

; ---------------------------------------------------------------
; Put one ASCII character at the cursor.  A = ASCII.
put_char:
        sec
        sbc #$20
        tax
        lda screencode,x
        sta zpxChar
        ldx zpY
        lda rowlo,x
        clc
        adc zpX
        sta zpScreen
        lda rowhi,x
        adc #0
        sta zpScreen+1
        lda zpScreen
        clc
        adc #<SCREEN
        sta zpScreen
        lda zpScreen+1
        adc #>SCREEN
        sta zpScreen+1
        ldy #0
        lda zpxChar
        sta (zpScreen),y
        lda zpScreen
        clc
        adc #<COLOFF
        sta zpScreen
        lda zpScreen+1
        adc #>COLOFF
        sta zpScreen+1
        lda #1
        sta (zpScreen),y
        rts

; ---------------------------------------------------------------
; ASCII ($20-$7f) to VIC-II screen code for the lowercase character set
; at $1800: $01-$1a are a-z and $41-$5a are A-Z.
screencode:
        .repeat 32, i
        .byte $20+i             ; space, digits, punctuation
        .endrepeat
        .byte $00               ; @
        .repeat 26, i
        .byte $41+i             ; A-Z
        .endrepeat
        .byte $5b, $5c, $5d, $5e, $5f   ; [ £ ] up left
        .byte $00               ; ` (no glyph)
        .repeat 26, i
        .byte $01+i             ; a-z
        .endrepeat
        .byte $1b, $1c, $1d, $1e, $1f   ; { | } ~ rubout

; ---------------------------------------------------------------
; Move all lines up one row and clear the last row.
scroll_up:
        lda #<(SCREEN+LINEWIDTH)
        sta zpScreen
        lda #>(SCREEN+LINEWIDTH)
        sta zpScreen+1
        lda #<SCREEN
        sta zpScreen2
        lda #>SCREEN
        sta zpScreen2+1
        jsr copy_960
        lda #<(COLOR+LINEWIDTH)
        sta zpScreen
        lda #>(COLOR+LINEWIDTH)
        sta zpScreen+1
        lda #<COLOR
        sta zpScreen2
        lda #>COLOR
        sta zpScreen2+1
        jsr copy_960
        lda #<(SCREEN+(LINES-1)*LINEWIDTH)
        sta zpScreen
        lda #>(SCREEN+(LINES-1)*LINEWIDTH)
        sta zpScreen+1
        ldy #0
        lda #$20
su_scr:
        sta (zpScreen),y
        iny
        cpy #LINEWIDTH
        bne su_scr
        lda #<(COLOR+(LINES-1)*LINEWIDTH)
        sta zpScreen
        lda #>(COLOR+(LINES-1)*LINEWIDTH)
        sta zpScreen+1
        ldy #0
        lda #1
su_col:
        sta (zpScreen),y
        iny
        cpy #LINEWIDTH
        bne su_col
        rts

; ---------------------------------------------------------------
; Copy 960 bytes (24 rows) from (zpScreen) down to (zpScreen2).
copy_960:
        ldx #3
c9_page:
        ldy #0
c9_loop:
        lda (zpScreen),y
        sta (zpScreen2),y
        iny
        bne c9_loop
        inc zpScreen+1
        inc zpScreen2+1
        dex
        bne c9_page
        ldy #0
c9_rest:
        lda (zpScreen),y
        sta (zpScreen2),y
        iny
        cpy #192
        bne c9_rest
        rts

; ---------------------------------------------------------------
rowlo:
        .repeat LINES, i
        .byte <(i*LINEWIDTH)
        .endrepeat
rowhi:
        .repeat LINES, i
        .byte >(i*LINEWIDTH)
        .endrepeat
