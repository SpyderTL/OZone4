; OZone4 - C64 keyboard.
; Scans the whole CIA1 matrix into a current-state buffer, compares each
; key with the previous state and queues a key down event for every new key.

.include "zero.inc"

.export keyboard_initialize, keyboard_poll

CIA1_PA     = $dc00
CIA1_PB     = $dc01
CIA1_DDRA   = $dc02
CIA1_DDRB   = $dc03
CIA1_ICR    = $dc0d

; ---------------------------------------------------------------
keyboard_initialize:
        lda #$ff
        sta CIA1_DDRA           ; port A: output (columns)
        lda #0
        sta CIA1_DDRB           ; port B: input (rows)
        lda #$7f
        sta CIA1_ICR            ; no CIA1 interrupts
        lda CIA1_ICR            ; clear flags

        ; keys already down (for example Enter during System.Reset)
        ; must not give an event first: scan, then use as previous
        jsr keyboard_scan_matrix
        ldx #7
keyboard_initialize_copy:
        lda keyboard_current_matrix,x
        sta keyboard_previous_matrix,x
        dex
        bpl keyboard_initialize_copy

        lda #0
        sta keyboard_queue_head
        sta keyboard_queue_tail
        sta keyboard_queue_count
        rts

; ---------------------------------------------------------------
; One event per key press.  Returns A = character, KEY_UP, KEY_UP_FWD
; or KEY_NONE.  Several keys pressed together give one event each.
keyboard_poll:
        jsr keyboard_scan_matrix
        jsr keyboard_compare_matrix
        lda keyboard_queue_count
        beq keyboard_no_event
        ldy keyboard_queue_head
        ldx keyboard_queue,y
        iny
        tya
        and #$3f
        sta keyboard_queue_head
        dec keyboard_queue_count
        txa
        rts
keyboard_no_event:
        lda #KEY_NONE
        rts

; ---------------------------------------------------------------
; Scan all 8 columns and store the pressed keys in keyboard_current_matrix.
; A set bit means that key is down.
keyboard_scan_matrix:
        ldx #0
        lda #$fe
        sta zpScan
keyboard_scan_column:
        lda zpScan
        sta CIA1_PA
        lda CIA1_PB
        eor #$ff
        sta keyboard_current_matrix,x
        sec
        rol zpScan
        inx
        cpx #8
        bne keyboard_scan_column
        rts

; ---------------------------------------------------------------
; Compare the current matrix with the previous matrix and queue a key down
; event for each key that is down now and was up before.  Then save the
; current matrix as the previous matrix.
keyboard_compare_matrix:
        lda #0
        sta zpShift
        lda keyboard_current_matrix+1
        and #$80                ; left shift
        bne keyboard_compare_shift
        lda keyboard_current_matrix+6
        and #$10                ; right shift
        beq keyboard_compare_shift_done
keyboard_compare_shift:
        lda #1
        sta zpShift
keyboard_compare_shift_done:
        ldy #0                  ; column
keyboard_compare_column:
        lda keyboard_current_matrix,y
        eor keyboard_previous_matrix,y
        and keyboard_current_matrix,y    ; newly pressed bits
        sta zpSave1
        beq keyboard_compare_next
        ldx #0                  ; row bit
keyboard_compare_bit:
        lsr zpSave1
        bcc keyboard_compare_bit_next
        tya
        pha                     ; keep column
        txa
        pha                     ; keep row
        tya
        asl
        asl
        asl
        sta zpTmp
        txa
        clc
        adc zpTmp               ; key index = column*8 + row
        jsr keyboard_event_for_key
        beq keyboard_compare_no_event
        jsr keyboard_enqueue_event
keyboard_compare_no_event:
        pla
        tax
        pla
        tay
keyboard_compare_bit_next:
        inx
        cpx #8
        bne keyboard_compare_bit
keyboard_compare_next:
        lda keyboard_current_matrix,y
        sta keyboard_previous_matrix,y
        iny
        cpy #8
        bne keyboard_compare_column
        rts

; ---------------------------------------------------------------
; A = key index.  Out: A = event character, 0 if the key has no meaning.
keyboard_event_for_key:
        cmp #63                 ; Run/Stop key (Escape on PC)
        beq keyboard_event_stop
        cmp #7                  ; cursor down/up key
        beq keyboard_event_up
        cmp #54                 ; up arrow key
        beq keyboard_event_up
        tay
        lda zpShift
        beq keyboard_event_plain
        lda keyboard_shifted_map,y
        bne keyboard_event_return
keyboard_event_plain:
        lda keyboard_unshifted_map,y
keyboard_event_return:
        rts
keyboard_event_stop:
        lda #KEY_STOP
        rts
keyboard_event_up:
        lda zpShift             ; either shift key: cursor up, go back
        bne keyboard_event_up_shifted
        lda #KEY_UP_FWD         ; cursor down: go forward
        rts
keyboard_event_up_shifted:
        lda #KEY_UP
        rts

; ---------------------------------------------------------------
; Queue A as one key down event.  A full queue drops the event.
keyboard_enqueue_event:
        ldx keyboard_queue_count
        cpx #64
        bcs keyboard_enqueue_full
        ldy keyboard_queue_tail
        sta keyboard_queue,y
        iny
        tya
        and #$3f
        sta keyboard_queue_tail
        inc keyboard_queue_count
keyboard_enqueue_full:
        rts

; ---------------------------------------------------------------
; Keyboard state buffers.  keyboard_previous_matrix is the state at the last
; scan, keyboard_current_matrix is the state of the scan just done, and
; keyboard_queue holds events.
.segment "BSS"
keyboard_previous_matrix:    .res 8
keyboard_current_matrix:     .res 8
keyboard_queue:              .res 64
keyboard_queue_head:         .byte 0
keyboard_queue_tail:         .byte 0
keyboard_queue_count:        .byte 0
.segment "CODE"

; ---------------------------------------------------------------
; Unshifted key map, indexed by column*8+row.  0 = ignore.
; Plain letters give lower case; Shift gives upper case.
keyboard_unshifted_map:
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
keyboard_shifted_map:
        .byte 0,   0,   0,   0,   0,   0,   0,   0       ; col 0  DEL RETURN cursor F-keys
        .byte '#', 'W', 'A', '$', 'Z', 'S', 'E', 0       ; col 1
        .byte '%', 'R', 'D', '&', 'C', 'F', 'T', 'X'     ; col 2
        .byte $27, 'Y', 'G', '(', 'B', 'H', 'U', 'V'     ; col 3
        .byte ')', 'I', 'J', 0,   'M', 'K', 'O', 'N'     ; col 4
        .byte 0,   'P', 'L', 0,   '>', '[', 0,   '<'     ; col 5
        .byte 0,   0,   ']', 0,   0,   0,   0,   '?'     ; col 6
        .byte '!', 0,   0,   '"', 0,   0,   'Q', 0       ; col 7
