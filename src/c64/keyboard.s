; OZone4 - C64 keyboard.
; Scans the CIA1 matrix and turns the key into an ASCII event.

.include "zero.inc"

.export keyboard_init, kb_poll

CIA1_PA     = $dc00
CIA1_PB     = $dc01
CIA1_DDRA   = $dc02
CIA1_DDRB   = $dc03
CIA1_ICR    = $dc0d

; ---------------------------------------------------------------
keyboard_init:
        lda #$ff
        sta CIA1_DDRA           ; port A: output (columns)
        lda #$00
        sta CIA1_DDRB           ; port B: input (rows)
        lda #$7f
        sta CIA1_ICR            ; no CIA1 interrupts
        lda CIA1_ICR            ; clear flags
        jsr kb_scan             ; keys already down (for example Enter during
        sta zpHeld              ; System.Reset) must not give an event first
        rts

; ---------------------------------------------------------------
; One event per key press.  Returns A = character, KEY_UP or KEY_NONE.
kb_poll:
        jsr kb_scan
        cmp #KEY_NONE
        beq kb_release
        cmp zpHeld
        beq kb_none
        sta zpHeld
        cmp #KEY_UP
        bne kb_normal
        jsr kb_lshift_down      ; shift + up arrow moves forward
        bcc :+
        lda #KEY_UP_FWD
        rts
:       lda #KEY_UP
        rts
kb_normal:
        sta zpKey
        jsr kb_read_shift
        ldx zpKey
        lda zpShift
        beq kb_plain
        lda keymap_shift,x
        bne kb_have
kb_plain:
        lda keymap,x
kb_have:
        cmp #0
        beq kb_none             ; key has no ASCII meaning
        rts
kb_release:
        lda #KEY_NONE
        sta zpHeld
kb_none:
        lda #KEY_NONE
        rts

; ---------------------------------------------------------------
; Find a pressed key that gives an ASCII character.
; Rows are selected on port A; a pressed key reads as 0 on port B.
; Keys without a character (shift, cursor, function keys) are skipped,
; so a held shift key does not hide the other key.
; Out: A = key index (row*8+bit) or KEY_NONE.
kb_scan:
        ldx #0
        lda #$fe
        sta zpScan
ks_row:
        lda zpScan
        sta CIA1_PA
        lda CIA1_PB
        cmp #$ff
        beq ks_next
        ldy #0
ks_bit:
        lsr a
        bcc ks_low
ks_after:
        iny
        cpy #8
        bne ks_bit
ks_next:
        sec
        rol zpScan
        inx
        cpx #8
        bne ks_row
        lda #KEY_NONE
        rts
ks_low:
        pha                     ; keep the other port B bits
        tya
        pha                     ; keep the bit number
        txa
        asl
        asl
        asl
        sty zpTmp
        clc
        adc zpTmp
        sta zpTmp               ; key index
        cmp #7                  ; cursor down/up key
        beq ks_up
        cmp #54                 ; up arrow key
        beq ks_up
        tay
        lda keymap,y
        ora keymap_shift,y
        beq ks_skip             ; no ASCII character on this key
        pla                     ; drop the saved bit number
        pla                     ; drop the saved port B bits
        lda zpTmp
        rts
ks_skip:
        pla                     ; bit number
        tay
        pla                     ; port B bits
        jmp ks_after
ks_up:
        pla                     ; drop bit number
        pla                     ; drop port B bits
        lda #KEY_UP
        rts

; ---------------------------------------------------------------
; Carry set when the left shift key is down.
kb_lshift_down:
        lda #$fd                ; column 1
        sta CIA1_PA
        lda CIA1_PB
        and #$80                ; row 7: left shift
        beq kld_yes
        clc
        rts
kld_yes:
        sec
        rts

; Set zpShift to 1 when a shift key is down.
kb_read_shift:
        lda #$fd                ; column 1
        sta CIA1_PA
        lda CIA1_PB
        and #$80                ; row 7: left shift
        beq krs_yes
        lda #$bf                ; column 6
        sta CIA1_PA
        lda CIA1_PB
        and #$10                ; row 4: right shift
        beq krs_yes
        lda #0
        sta zpShift
        rts
krs_yes:
        lda #1
        sta zpShift
        rts

; ---------------------------------------------------------------
; Unshifted key map, indexed by column*8+row.  0 = ignore.
; Plain letters give lower case; Shift gives upper case.
keymap:
        .byte $7f, $0d, 0, 0, 0, 0, 0, 0                 ; col 0
        .byte '3', 'w', 'a', '4', 'z', 's', 'e', 0       ; col 1
        .byte '5', 'r', 'd', '6', 'c', 'f', 't', 'x'     ; col 2
        .byte '7', 'y', 'g', '8', 'b', 'h', 'u', 'v'     ; col 3
        .byte '9', 'i', 'j', '0', 'm', 'k', 'o', 'n'     ; col 4
        .byte '+', 'p', 'l', '-', '.', ':', '@', ','     ; col 5
        .byte 0,   '*', ';', 0,   0,   '=', 0,   '/'     ; col 6
        .byte '1', 0,   $09, '2', ' ', $09, 'q', 0       ; col 7  CTRL / C= (host Tab) = Tab

; Shifted key map.  0 means "use the unshifted map".
; Shifted letters are upper case; shifted digits give symbols.
keymap_shift:
        .byte 0,   0,   0,   0,   0,   0,   0,   0       ; col 0  DEL RETURN cursor F-keys
        .byte '#', 'W', 'A', '$', 'Z', 'S', 'E', 0       ; col 1
        .byte '%', 'R', 'D', '&', 'C', 'F', 'T', 'X'     ; col 2
        .byte $27, 'Y', 'G', '(', 'B', 'H', 'U', 'V'     ; col 3
        .byte ')', 'I', 'J', 0,   'M', 'K', 'O', 'N'     ; col 4
        .byte 0,   'P', 'L', 0,   '>', '[', 0,   '<'     ; col 5
        .byte 0,   0,   ']', 0,   0,   0,   0,   '?'     ; col 6
        .byte '!', 0,   0,   '"', 0,   0,   'Q', 0       ; col 7
