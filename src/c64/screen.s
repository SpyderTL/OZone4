; OZone4 - C64 console output.
; ASCII goes to screen memory, VIC-II screen codes via a table.
; The software cursor is zpX/zpY.  The screen code uses its own zero page,
; so callers of console_write keep their registers and zpA/zpCount.

.include "zero.inc"

.export screen_initialize, screen_clear, console_write

SCREEN      = $0400
COLOR       = $d800
COLOFF      = COLOR - SCREEN
LINEWIDTH   = 40
LINES       = 25

; ---------------------------------------------------------------
screen_initialize:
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
screen_clear_page:
        ldy #0
screen_clear_loop:
        lda #$20                ; space screen code
        sta (zpScreen),y
        lda #1                  ; white
        sta (zpScreen2),y
        iny
        bne screen_clear_loop
        inc zpScreen+1
        inc zpScreen2+1
        dex
        bne screen_clear_page
        rts

; ---------------------------------------------------------------
; Write one ASCII character.  A = ASCII.
console_write:
        cmp #$0d
        beq console_carriage_return
        cmp #$20
        bcc console_write_done
        cmp #$7f
        bcs console_write_done
        pha
        lda zpX
        cmp #LINEWIDTH
        bcc console_write_room
        jsr console_carriage_return
console_write_room:
        pla
        jsr put_character
        inc zpX
        lda zpX
        cmp #LINEWIDTH
        bcc console_write_done
        jmp console_carriage_return
console_write_done:
        rts

; ---------------------------------------------------------------
; Carriage return: start of next line, scroll when full.
console_carriage_return:
        lda #0
        sta zpX
        inc zpY
        lda zpY
        cmp #LINES
        bcc console_carriage_return_done
        jsr scroll_up
        lda #LINES-1
        sta zpY
console_carriage_return_done:
        rts

; ---------------------------------------------------------------
; Put one ASCII character at the cursor.  A = ASCII.
put_character:
        sec
        sbc #$20
        tax
        lda screen_code,x
        sta zpxChar
        ldx zpY
        lda row_low,x
        clc
        adc zpX
        sta zpScreen
        lda row_high,x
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
screen_code:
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
scroll_up_screen:
        sta (zpScreen),y
        iny
        cpy #LINEWIDTH
        bne scroll_up_screen
        lda #<(COLOR+(LINES-1)*LINEWIDTH)
        sta zpScreen
        lda #>(COLOR+(LINES-1)*LINEWIDTH)
        sta zpScreen+1
        ldy #0
        lda #1
scroll_up_color:
        sta (zpScreen),y
        iny
        cpy #LINEWIDTH
        bne scroll_up_color
        rts

; ---------------------------------------------------------------
; Copy 960 bytes (24 rows) from (zpScreen) down to (zpScreen2).
copy_960:
        ldx #3
copy_960_page:
        ldy #0
copy_960_loop:
        lda (zpScreen),y
        sta (zpScreen2),y
        iny
        bne copy_960_loop
        inc zpScreen+1
        inc zpScreen2+1
        dex
        bne copy_960_page
        ldy #0
copy_960_rest:
        lda (zpScreen),y
        sta (zpScreen2),y
        iny
        cpy #192
        bne copy_960_rest
        rts

; ---------------------------------------------------------------
row_low:
        .repeat LINES, i
        .byte <(i*LINEWIDTH)
        .endrepeat
row_high:
        .repeat LINES, i
        .byte >(i*LINEWIDTH)
        .endrepeat
