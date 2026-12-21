; OZone4 - line editor and read/evaluate/print loop.

.include "zero.inc"

.export shell_run, shell_loop

.import console_write, evaluate_line, object_to_string, keyboard_poll, class_list
.import string_class, integer16_class
.import print_object, disable_graphics

shell_run:
        jsr new_prompt

shell_loop:
        jsr keyboard_get
        cmp #KEY_NONE
        beq shell_loop
        cmp #$0d
        bne :+
        jmp do_enter
:
        cmp #$7f
        bne :+
        jmp do_delete
:
        cmp #KEY_UP
        bne :+
        jmp do_up
:
        cmp #KEY_UP_FWD
        bne :+
        jmp do_down
:
        cmp #KEY_STOP
        bne :+
        jsr disable_graphics
        jmp shell_loop
:
        cmp #$09
        bne :+
        jmp do_tab
:
        cmp #$20
        bcc shell_loop
        sta zpTmp
        lda #0
        sta zpHistSel          ; editing leaves the history
        sta zpTabLen           ; and restarts auto-complete
        sta zpmLen
        lda zpLineLen
        cmp #LINEMAX
        bcs shell_loop
        tay
        lda zpTmp
        sta LINEBUF,y
        iny
        lda #0
        sta LINEBUF,y          ; zero byte after the line
        inc zpLineLen
        lda zpTmp
        jsr console_write
        jmp shell_loop

do_up:
        lda #0
        sta zpTabLen
        sta zpmLen
        lda zpHistSel
        cmp zpHistCount
        bcs shell_loop          ; no older line
        inc zpHistSel
        jsr history_show
        jmp shell_loop

do_down:
        lda #0
        sta zpTabLen
        sta zpmLen
        lda zpHistSel
        bne :+
        jmp shell_loop          ; not browsing history
:
        dec zpHistSel
        bne :+
        jmp history_clear          ; back at the end: clear the line
:
        jsr history_show
        jmp shell_loop

; Tab on a blank line: list the class names, then a new prompt.
do_tab:
        lda zpLineLen
        beq do_tab_empty
        jmp tab_method_check
do_tab_empty:
        lda #$0d
        jsr console_write
        lda #<class_list
        sta zpPtr
        lda #>class_list
        sta zpPtr+1
        lda #0
        sta zpSave2            ; 0 = first name on the line
tab_empty_loop:
        ldy #0
        lda (zpPtr),y
        sta zpC
        iny
        lda (zpPtr),y
        sta zpC+1
        ora zpC
        beq tab_empty_done
        lda zpSave2
        beq tab_empty_no_name
        lda #' '
        jsr console_write
tab_empty_no_name:
        lda #1
        sta zpSave2
        ldy #CLS_NAME
        lda (zpC),y
        sta zpA
        iny
        lda (zpC),y
        sta zpA+1
        ldy #CLS_NAMELEN
        lda (zpC),y
        sta zpSave1
tab_empty_name:
        ldy #0
        lda (zpA),y
        jsr console_write
        PTR_INC zpA
        dec zpSave1
        bne tab_empty_name
        PTR_INC zpPtr
        PTR_INC zpPtr
        jmp tab_empty_loop
tab_empty_done:
        lda #$0d
        jsr console_write
        jmp new_prompt

; Line that ends in a class name and ".": list its static methods and redraw.
tab_method_check:
        lda zpLineLen
        cmp #2
        bcc method_check_not_found
        ldy zpLineLen
        dey
        lda LINEBUF,y
        cmp #'.'
        bne method_check_not_found
        lda zpLineLen
        sec
        sbc #1
        sta zpSave1            ; length of the class name before the dot
        lda #<class_list
        sta zpPtr
        lda #>class_list
        sta zpPtr+1
method_check_class_loop:
        ldy #0
        lda (zpPtr),y
        sta zpB
        iny
        lda (zpPtr),y
        sta zpB+1
        ora zpB
        beq method_check_not_found
        ldy #CLS_NAMELEN
        lda (zpB),y
        cmp zpSave1
        bne method_check_next
        ldy #CLS_NAME
        lda (zpB),y
        sta zpC
        iny
        lda (zpB),y
        sta zpC+1
        ldx #0
method_check_compare:
        cpx zpSave1
        beq method_check_found
        lda LINEBUF,x
        jsr fold_character
        sta zpA
        ldy #0
        lda (zpC),y
        jsr fold_character
        cmp zpA
        bne method_check_next
        PTR_INC zpC
        inx
        jmp method_check_compare
method_check_next:
        PTR_INC zpPtr
        PTR_INC zpPtr
        jmp method_check_class_loop
method_check_found:
        jmp tab_methods
method_check_not_found:
        jmp tab_method_completion_check

; Move to a new line, list the static methods of class zpB, then redraw
; the command line below the list.
tab_methods:
        lda #$0d
        jsr console_write
        ldy #CLS_SMETH
        lda (zpB),y
        sta zpPtr
        iny
        lda (zpB),y
        sta zpPtr+1
        ora zpPtr
        beq method_list_redraw
        lda #0
        sta zpSave1            ; 0 = first method on the line
method_list_loop:
        ldy #ME_NAME
        lda (zpPtr),y
        sta zpC
        iny
        lda (zpPtr),y
        ora zpC
        beq method_list_redraw
        lda zpSave1
        beq method_list_no_name
        lda #' '
        jsr console_write
method_list_no_name:
        lda #1
        sta zpSave1
        ldy #ME_NAME
        lda (zpPtr),y
        sta zpA
        iny
        lda (zpPtr),y
        sta zpA+1
        ldy #ME_LEN
        lda (zpPtr),y
        sta zpSave2
method_list_name:
        ldy #0
        lda (zpA),y
        jsr console_write
        PTR_INC zpA
        dec zpSave2
        bne method_list_name
        lda zpPtr
        clc
        adc #ME_SIZE
        sta zpPtr
        bcc method_list_loop
        inc zpPtr+1
        jmp method_list_loop
method_list_redraw:
        lda #$0d
        jsr console_write
        lda zpY
        sta zpLineRow
        lda #'>'
        jsr console_write
        lda #0
        sta zpSave2
method_list_print:
        ldx zpSave2
        cpx zpLineLen
        beq method_list_done
        lda LINEBUF,x
        jsr console_write
        inc zpSave2
        jmp method_list_print
method_list_done:
        jmp shell_loop

; Partial method name after a '.': complete it from the method names of
; the receiver and cycle through the matches.  Case is not significant.
tab_method_completion_check:
        lda zpmLen
        beq :+
        jmp method_scan_start
:
        ; fresh: find the dot
        ldx #0
method_find_dot:
        cpx zpLineLen
        bne :+
        jmp method_find_fallback
:       lda LINEBUF,x
        cmp #'.'
        beq method_find_have_dot
        inx
        jmp method_find_dot
method_find_have_dot:
        stx zpmDot
        lda zpLineLen
        sec
        sbc zpmDot
        sec
        sbc #1
        bne :+
        jmp method_find_fallback        ; nothing typed after the dot
:       sta zpmLen
        ; the prefix must be made of name characters
        ldy zpmDot
        ldx zpmLen
method_find_check_prefix:
        iny
        lda LINEBUF,y
        jsr name_character
        bcs :+
        jmp method_find_fallback
:       dex
        bne method_find_check_prefix
        ; is the receiver a class name?
        lda #<class_list
        sta zpPtr
        lda #>class_list
        sta zpPtr+1
        lda #0
        sta zpSave2            ; class index
method_find_class_loop:
        ldy #0
        lda (zpPtr),y
        sta zpB
        iny
        lda (zpPtr),y
        sta zpB+1
        ora zpB
        beq method_find_not_class
        ldy #CLS_NAMELEN
        lda (zpB),y
        cmp zpmDot
        beq method_find_class_compare
        jmp method_find_class_next
method_find_class_compare:
        ldy #CLS_NAME
        lda (zpB),y
        sta zpA
        iny
        lda (zpB),y
        sta zpA+1
        ldx #0
method_find_class_compare_loop:
        cpx zpmDot
        beq method_find_class_found
        lda LINEBUF,x
        jsr fold_character
        sta zpD
        ldy #0
        lda (zpA),y
        jsr fold_character
        cmp zpD
        bne method_find_class_different
        PTR_INC zpA
        inx
        jmp method_find_class_compare_loop
method_find_class_different:
        jmp method_find_class_next
method_find_class_next:
        PTR_INC zpPtr
        PTR_INC zpPtr
        inc zpSave2
        jmp method_find_class_loop
method_find_class_found:
        lda #1
        sta zpmMode
        lda zpSave2
        sta zpmPos
        lda #0
        sta zpmOff
        jmp method_scan_start
method_find_not_class:
        ; string literal: "...."
        lda LINEBUF
        cmp #'"'
        bne method_find_number
        ldy zpmDot
        dey
        lda LINEBUF,y
        cmp #'"'
        beq method_find_string
        jmp method_find_number
method_find_string:
        lda #<string_class
        ldx #>string_class
        jmp method_find_index
method_find_number:
        lda LINEBUF
        cmp #'-'
        beq method_find_integer
        sec
        sbc #'0'
        bcc method_find_unknown
        cmp #10
        bcs method_find_unknown
method_find_integer:
        lda #<integer16_class
        ldx #>integer16_class
        jmp method_find_index
method_find_unknown:
        lda #3
        sta zpmMode
        lda #0
        sta zpmPos
        sta zpmOff
        jmp method_scan_start
; Find the class at pointer A/X in class_list: index returned, mode 2 set.
method_find_index:
        sta zpA
        stx zpA+1
        lda #<class_list
        sta zpPtr
        lda #>class_list
        sta zpPtr+1
        ldx #0
method_find_index_loop:
        ldy #0
        lda (zpPtr),y
        cmp zpA
        bne method_find_index_next
        iny
        lda (zpPtr),y
        cmp zpA+1
        beq method_find_index_found
method_find_index_next:
        PTR_INC zpPtr
        PTR_INC zpPtr
        inx
        jmp method_find_index_loop
method_find_index_found:
        lda #2
        sta zpmMode
        stx zpmPos
        lda #0
        sta zpmOff
        jmp method_scan_start
method_find_fallback:
        jmp do_tab_text

; Scan method tables from state zpmPos/zpmOff for a name that starts with
; the zpmLen prefix; on a match, put the full method name in the line.
method_scan_start:
        jsr tab_count
        sta zpCount            ; number of classes
        lda #128
        sta zpD                ; steps left
method_scan_try:
        lda zpD
        bne :+
        jmp method_scan_fail
:       dec zpD
        lda zpmPos
        asl a
        clc
        adc #<class_list
        sta zpPtr
        lda #>class_list
        adc #0
        sta zpPtr+1
        ldy #0
        lda (zpPtr),y
        sta zpB
        iny
        lda (zpPtr),y
        sta zpB+1
        lda zpmMode
        cmp #1
        bne :+
        ldy #CLS_SMETH
        jmp method_scan_get_table
:       ldy #CLS_IMETH
method_scan_get_table:
        ; table pointer for the class
        lda (zpB),y
        sta zpPtr
        iny
        lda (zpB),y
        sta zpPtr+1
        lda zpPtr
        ora zpPtr+1
        bne :+
        jmp method_scan_advance
:       lda zpPtr
        clc
        adc zpmOff
        sta zpPtr
        lda zpPtr+1
        adc #0
        sta zpPtr+1
        ldy #ME_NAME
        lda (zpPtr),y
        sta zpC
        iny
        lda (zpPtr),y
        ora zpC
        bne :+
        jmp method_scan_end_table
:       jsr method_match
        bcc :+
        jmp method_scan_found
:       lda zpmOff
        clc
        adc #ME_SIZE
        sta zpmOff
        jmp method_scan_try
method_scan_end_table:
        lda zpmMode
        cmp #3
        beq :+
        lda zpmOff
        bne :+
        jmp method_scan_fail
:       lda zpmMode
        cmp #3
        beq :+
        lda #0
        sta zpmOff             ; wrap within the one table
        jmp method_scan_try
:       ; end of a table in the all-classes scan: go to the next class
        inc zpmPos
        lda zpmPos
        cmp zpCount
        bcc :+
        lda #0
        sta zpmPos
:       lda #0
        sta zpmOff
        jmp method_scan_try
method_scan_advance:
        lda zpmMode
        cmp #3
        beq :+
        jmp method_scan_fail
:       inc zpmPos
        lda zpmPos
        cmp zpCount
        bcc :+
        lda #0
        sta zpmPos
:       lda #0
        sta zpmOff
        jmp method_scan_try
method_scan_found:
        lda zpLineLen
        sta zpSave1            ; old length, for the redraw
        lda zpmOff
        clc
        adc #ME_SIZE
        sta zpmOff             ; next Tab continues after this match
        ldy #ME_NAME
        lda (zpPtr),y
        sta zpA
        iny
        lda (zpPtr),y
        sta zpA+1
        ldy #ME_LEN
        lda (zpPtr),y
        sta zpC                ; name length
        lda zpmDot
        clc
        adc #1
        adc zpC
        sta zpLineLen
        ldx zpmDot
        inx
        ldy #0
method_scan_copy:
        lda zpC
        beq method_scan_copy_done
        lda (zpA),y
        sta LINEBUF,x
        PTR_INC zpA
        inx
        dec zpC
        jmp method_scan_copy
method_scan_copy_done:
        lda #0
        sta LINEBUF,x
        jsr draw_line
        jmp shell_loop
method_scan_fail:
        jmp shell_loop

; Carry set when A can be part of a name (letter or digit).
name_character:
        cmp #'0'
        bcc name_character_no
        cmp #'9'+1
        bcc name_character_yes
        cmp #'A'
        bcc name_character_no
        cmp #'Z'+1
        bcc name_character_yes
        cmp #'a'
        bcc name_character_no
        cmp #'z'+1
        bcc name_character_yes
name_character_no:
        clc
        rts
name_character_yes:
        sec
        rts

; Carry set when the method at zpPtr starts with the zpmLen prefix at
; LINEBUF + zpmDot + 1 (case is not significant).
method_match:
        ldy #ME_LEN
        lda (zpPtr),y
        cmp zpmLen
        bcs :+
        clc
        rts
:       ldy #ME_NAME
        lda (zpPtr),y
        sta zpA
        iny
        lda (zpPtr),y
        sta zpA+1
        lda #<LINEBUF
        clc
        adc zpmDot
        adc #1
        sta zpE
        lda #>LINEBUF
        adc #0
        sta zpE+1
        ldy #0
        ldx zpmLen
method_match_loop:
        lda (zpE),y
        jsr fold_character
        sta zpB
        lda (zpA),y
        jsr fold_character
        cmp zpB
        bne :+
        iny
        dex
        bne method_match_loop
        sec
        rts
:       clc
        rts

; Non-empty line: complete the class name, cycling through the matches.
do_tab_text:
        jsr tab_count
        sta zpC                ; number of classes
        lda zpTabLen
        bne tab_text_start
        lda zpLineLen
        sta zpTabLen           ; the prefix is what the user typed
        lda zpC
        sec
        sbc #1
        sta zpTabPos           ; so the first candidate is index 0
tab_text_start:
        lda zpC
        sta zpD                ; candidates left
tab_text_loop:
        lda zpTabPos
        clc
        adc #1
        cmp zpC
        bcc :+
        lda #0
:       sta zpTabPos
        jsr tab_text_match
        bcs tab_text_found
        dec zpD
        bne tab_text_loop
        jmp shell_loop         ; no match: keep the line
tab_text_found:
        jmp tab_complete

; A = number of classes in class_list.
tab_count:
        lda #<class_list
        sta zpPtr
        lda #>class_list
        sta zpPtr+1
        ldx #0
tab_count_loop:
        ldy #0
        lda (zpPtr),y
        sta zpB
        iny
        lda (zpPtr),y
        ora zpB
        beq tab_count_done
        inx
        PTR_INC zpPtr
        PTR_INC zpPtr
        jmp tab_count_loop
tab_count_done:
        txa
        rts

; Carry set when the class at zpTabPos starts with the zpTabLen prefix.
tab_text_match:
        lda zpTabPos
        asl a
        clc
        adc #<class_list
        sta zpPtr
        lda #>class_list
        adc #0
        sta zpPtr+1
        ldy #0
        lda (zpPtr),y
        sta zpB
        iny
        lda (zpPtr),y
        sta zpB+1
        ldy #CLS_NAMELEN
        lda (zpB),y
        cmp zpTabLen
        bcc tab_text_match_no
        ldy #CLS_NAME
        lda (zpB),y
        sta zpPtr
        iny
        lda (zpB),y
        sta zpPtr+1
        ldx #0
tab_text_match_loop:
        cpx zpTabLen
        beq tab_text_match_yes
        lda LINEBUF,x
        jsr fold_character
        sta zpA
        ldy #0
        lda (zpPtr),y
        jsr fold_character
        cmp zpA
        bne tab_text_match_no
        PTR_INC zpPtr
        inx
        jmp tab_text_match_loop
tab_text_match_yes:
        sec
        rts
tab_text_match_no:
        clc
        rts

; Change a lower case letter in A to upper case.
fold_character:
        cmp #'a'
        bcc fold_character_done
        cmp #'z'+1
        bcs fold_character_done
        and #$df
fold_character_done:
        rts

; Put the full name of the class at zpTabPos in the line and redraw it.
tab_complete:
        lda zpLineLen
        sta zpSave1            ; old length for erasing
        lda zpTabPos
        asl a
        clc
        adc #<class_list
        sta zpPtr
        lda #>class_list
        adc #0
        sta zpPtr+1
        ldy #0
        lda (zpPtr),y
        sta zpB
        iny
        lda (zpPtr),y
        sta zpB+1
        ldy #CLS_NAME
        lda (zpB),y
        sta zpPtr
        iny
        lda (zpB),y
        sta zpPtr+1
        ldy #CLS_NAMELEN
        lda (zpB),y
        sta zpLineLen
        ldx #0
tab_complete_copy:
        cpx zpLineLen
        beq tab_complete_done
        ldy #0
        lda (zpPtr),y
        sta LINEBUF,x
        PTR_INC zpPtr
        inx
        jmp tab_complete_copy
tab_complete_done:
        lda #0
        sta LINEBUF,x
        jsr draw_line
        jmp shell_loop

; Redraw the prompt line: blank 1 + zpSave1 cells, then ">" and the line.
draw_line:
        lda zpLineRow
        sta zpY
        lda #0
        sta zpX
        lda zpSave1
        clc
        adc #1
        sta zpSave1
draw_line_blank:
        lda #' '
        jsr console_write
        dec zpSave1
        bne draw_line_blank
        lda zpLineRow
        sta zpY
        lda #0
        sta zpX
        lda #'>'
        jsr console_write
        lda #0
        sta zpSave2
draw_line_print:
        ldx zpSave2
        cpx zpLineLen
        beq draw_line_done
        lda LINEBUF,x
        jsr console_write
        inc zpSave2
        jmp draw_line_print
draw_line_done:
        rts

do_enter:
        lda #$0d
        jsr console_write
        jsr history_add
        lda zpHeapCell
        sta shell_heap_cell_mark
        lda zpHeapCell+1
        sta shell_heap_cell_mark+1
        lda zpHeapData
        sta shell_heap_data_mark
        lda zpHeapData+1
        sta shell_heap_data_mark+1
        jsr evaluate_line
        lda zpResult
        sta zpThis
        lda zpResult+1
        sta zpThis+1
        jsr print_object
        bcs do_enter_print_done
        lda #$0d
        jsr console_write
do_enter_print_done:
        lda shell_heap_cell_mark
        sta zpHeapCell
        lda shell_heap_cell_mark+1
        sta zpHeapCell+1
        lda shell_heap_data_mark
        sta zpHeapData
        lda shell_heap_data_mark+1
        sta zpHeapData+1
        jmp new_prompt

do_delete:
        lda zpLineLen
        bne :+
        jmp shell_loop
:
        lda #0
        sta zpHistSel
        sta zpTabLen
        sta zpmLen
        dec zpLineLen
        ldy zpLineLen
        lda #0
        sta LINEBUF,y          ; zero byte after the shorter line
        lda zpX
        bne do_delete_have_x
        lda #39
        sta zpX
        dec zpY
        jmp do_delete_write
do_delete_have_x:
        dec zpX
do_delete_write:
        lda #' '
        jsr console_write
        lda zpX
        bne do_delete_rewind
        lda #39
        sta zpX
        dec zpY
        jmp shell_loop
do_delete_rewind:
        dec zpX
        jmp shell_loop

new_prompt:
        lda #0
        sta zpLineLen
        sta zpHistSel
        sta zpTabLen
        sta zpmLen
        tay
        sta LINEBUF,y          ; empty line
        lda #'>'
        jsr console_write
        lda zpY
        sta zpLineRow          ; row of the current prompt line
        jmp shell_loop

; ---------------------------------------------------------------
; Command history.  Entries live at HISTBUF: length byte, then text.

; A = slot (0..7).  Out: zpPtr = HISTBUF + slot*128.
history_slot_pointer:
        lsr a                   ; carry = slot bit 0, A = slot / 2
        sta zpPtr+1
        lda #0
        sta zpPtr
        bcc history_slot_even
        lda #$80
        sta zpPtr
history_slot_even:
        lda zpPtr+1
        clc
        adc #>HISTBUF
        sta zpPtr+1
        rts

; Add the current line to the history.  Skip empty lines and repeats.
history_add:
        lda zpLineLen
        bne :+
        jmp history_add_done
:
        lda zpHistCount
        beq history_add_store
        sec
        sbc #1
        jsr history_slot_pointer
        ldy #0
        lda (zpPtr),y
        cmp zpLineLen
        beq :+
        jmp history_add_full
:
        PTR_INC zpPtr
        ldy #0
history_add_compare:
        cpy zpLineLen
        bne :+
        jmp history_add_done             ; same as the newest entry
:
        lda LINEBUF,y
        cmp (zpPtr),y
        beq :+
        jmp history_add_full
:
        iny
        bne history_add_compare
history_add_full:
        lda zpHistCount
        cmp #HISTSLOTS
        bcc history_add_store
        ; full: move slots 1..7 down by one slot (7 * 128 = 896 bytes)
        lda #<HISTBUF
        sta zpPtr
        lda #>HISTBUF
        sta zpPtr+1
        lda #<(HISTBUF+128)
        sta zpC
        lda #>(HISTBUF+128)
        sta zpC+1
        lda #$80                ; 896 = $0380
        sta zpCount
        lda #$03
        sta zpCount+1
history_add_shift:
        ldy #0
        lda (zpC),y
        sta (zpPtr),y
        PTR_INC zpPtr
        PTR_INC zpC
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne history_add_shift
        lda #HISTSLOTS-1
        sta zpHistCount
history_add_store:
        lda zpHistCount
        jsr history_slot_pointer
        ldy #0
        lda zpLineLen
        sta (zpPtr),y
        PTR_INC zpPtr
        ldx #0
history_add_store_line:
        cpx zpLineLen
        beq history_add_store_line_done
        lda LINEBUF,x
        sta (zpPtr),y
        PTR_INC zpPtr
        inx
        jmp history_add_store_line
history_add_store_line_done:
        inc zpHistCount
history_add_done:
        lda #0
        sta zpHistSel
        rts

; Show the history entry selected by zpHistSel on a new prompt line.
history_show:
        lda zpLineLen
        sta zpSave1            ; old length, for erasing
        lda zpHistCount
        sec
        sbc zpHistSel
        jsr history_slot_pointer
        ldy #0
        lda (zpPtr),y
        sta zpLineLen
        PTR_INC zpPtr
        ldx #0
history_show_fill:
        cpx zpLineLen
        beq history_show_filled
        lda (zpPtr),y
        sta LINEBUF,x
        PTR_INC zpPtr
        inx
        jmp history_show_fill
history_show_filled:
        lda #0
        sta LINEBUF,x
history_show_redraw:
        lda zpSave1
        jsr set_line_row
        ; blank the old prompt line and any rows it wraps to
        lda zpLineRow
        sta zpY
        lda #0
        sta zpX
        lda zpSave1
        clc
        adc #1
        sta zpSave1
history_show_erase:
        lda #' '
        jsr console_write
        dec zpSave1
        bne history_show_erase
        ; draw the prompt and the recalled line again
        lda zpLineRow
        sta zpY
        lda #0
        sta zpX
        lda #'>'
        jsr console_write
        lda #0
        sta zpSave2
history_show_print:
        ldx zpSave2
        cpx zpLineLen
        beq history_show_done
        lda LINEBUF,x
        jsr console_write
        inc zpSave2
        jmp history_show_print
history_show_done:
        lda zpLineLen
        jmp set_line_row

; A = line length.  Set zpLineRow to the row where the prompt starts.
set_line_row:
        ldx #0
        cmp #39
        bcc set_line_row_done
        inx
        cmp #79
        bcc set_line_row_done
        inx
        cmp #119
        bcc set_line_row_done
        inx
set_line_row_done:
        txa
        sta zpTmp
        lda zpY
        sec
        sbc zpTmp
        sta zpLineRow
        rts

; Blank the prompt line and show an empty prompt there.
history_clear:
        lda zpLineLen
        sta zpSave1
        lda #0
        sta zpLineLen
        sta LINEBUF
        jmp history_show_redraw

; Input character; with DEBUG_INPUT a fixed script is used for testing.
keyboard_get:
.ifdef DEBUG_INPUT
        ldx debug_position
        lda debug_text,x
        beq keyboard_get_real
        inc debug_position
        rts
keyboard_get_real:
.endif
        jmp keyboard_poll

.ifdef DEBUG_INPUT
debug_position:  .byte 0
debug_text: .byte "2.Add(3)", $0d, $22, "HELLO", $22, ".Reverse()", $0d, 0
.endif

.segment "BSS"
shell_heap_cell_mark: .res 2
shell_heap_data_mark: .res 2
.segment "CODE"
