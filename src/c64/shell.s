; OZone4 - line editor and read/evaluate/print loop.

.include "zero.inc"

.export shell_run, shell_loop

.import console_write, eval_line, obj_tostring, kb_poll, class_list
.import string_class, integer16_class

shell_run:
        jsr new_prompt

shell_loop:
        jsr kb_get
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
        jsr hist_show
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
        jmp hist_clear          ; back at the end: clear the line
:
        jsr hist_show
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
te_loop:
        ldy #0
        lda (zpPtr),y
        sta zpC
        iny
        lda (zpPtr),y
        sta zpC+1
        ora zpC
        beq te_done
        lda zpSave2
        beq te_noname
        lda #' '
        jsr console_write
te_noname:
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
te_name:
        ldy #0
        lda (zpA),y
        jsr console_write
        PTR_INC zpA
        dec zpSave1
        bne te_name
        PTR_INC zpPtr
        PTR_INC zpPtr
        jmp te_loop
te_done:
        lda #$0d
        jsr console_write
        jmp new_prompt

; Line that ends in a class name and ".": list its static methods and redraw.
tab_method_check:
        lda zpLineLen
        cmp #2
        bcc tmc_no
        ldy zpLineLen
        dey
        lda LINEBUF,y
        cmp #'.'
        bne tmc_no
        lda zpLineLen
        sec
        sbc #1
        sta zpSave1            ; length of the class name before the dot
        lda #<class_list
        sta zpPtr
        lda #>class_list
        sta zpPtr+1
tmc_cls:
        ldy #0
        lda (zpPtr),y
        sta zpB
        iny
        lda (zpPtr),y
        sta zpB+1
        ora zpB
        beq tmc_no
        ldy #CLS_NAMELEN
        lda (zpB),y
        cmp zpSave1
        bne tmc_next
        ldy #CLS_NAME
        lda (zpB),y
        sta zpC
        iny
        lda (zpB),y
        sta zpC+1
        ldx #0
tmc_cmp:
        cpx zpSave1
        beq tmc_found
        lda LINEBUF,x
        jsr fold_char
        sta zpA
        ldy #0
        lda (zpC),y
        jsr fold_char
        cmp zpA
        bne tmc_next
        PTR_INC zpC
        inx
        jmp tmc_cmp
tmc_next:
        PTR_INC zpPtr
        PTR_INC zpPtr
        jmp tmc_cls
tmc_found:
        jmp tab_methods
tmc_no:
        jmp tab_meth_check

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
        beq tmth_redraw
        lda #0
        sta zpSave1            ; 0 = first method on the line
tmth_loop:
        ldy #ME_NAME
        lda (zpPtr),y
        sta zpC
        iny
        lda (zpPtr),y
        ora zpC
        beq tmth_redraw
        lda zpSave1
        beq tmth_noname
        lda #' '
        jsr console_write
tmth_noname:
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
tmth_name:
        ldy #0
        lda (zpA),y
        jsr console_write
        PTR_INC zpA
        dec zpSave2
        bne tmth_name
        lda zpPtr
        clc
        adc #ME_SIZE
        sta zpPtr
        bcc tmth_loop
        inc zpPtr+1
        jmp tmth_loop
tmth_redraw:
        lda #$0d
        jsr console_write
        lda zpY
        sta zpLineRow
        lda #'>'
        jsr console_write
        lda #0
        sta zpSave2
tmth_print:
        ldx zpSave2
        cpx zpLineLen
        beq tmth_done
        lda LINEBUF,x
        jsr console_write
        inc zpSave2
        jmp tmth_print
tmth_done:
        jmp shell_loop

; Partial method name after a '.': complete it from the method names of
; the receiver and cycle through the matches.  Case is not significant.
tab_meth_check:
        lda zpmLen
        beq :+
        jmp tmc2_scan_start
:
        ; fresh: find the dot
        ldx #0
mf_dot:
        cpx zpLineLen
        bne :+
        jmp mf_fallback
:       lda LINEBUF,x
        cmp #'.'
        beq mf_have
        inx
        jmp mf_dot
mf_have:
        stx zpmDot
        lda zpLineLen
        sec
        sbc zpmDot
        sec
        sbc #1
        bne :+
        jmp mf_fallback        ; nothing typed after the dot
:       sta zpmLen
        ; the prefix must be made of name characters
        ldy zpmDot
        ldx zpmLen
mf_chk:
        iny
        lda LINEBUF,y
        jsr mc_name_char
        bcs :+
        jmp mf_fallback
:       dex
        bne mf_chk
        ; is the receiver a class name?
        lda #<class_list
        sta zpPtr
        lda #>class_list
        sta zpPtr+1
        lda #0
        sta zpSave2            ; class index
mf_cls:
        ldy #0
        lda (zpPtr),y
        sta zpB
        iny
        lda (zpPtr),y
        sta zpB+1
        ora zpB
        beq mf_notclass
        ldy #CLS_NAMELEN
        lda (zpB),y
        cmp zpmDot
        beq mf_clscmp
        jmp mf_clsnext
mf_clscmp:
        ldy #CLS_NAME
        lda (zpB),y
        sta zpA
        iny
        lda (zpB),y
        sta zpA+1
        ldx #0
mf_cloop:
        cpx zpmDot
        beq mf_classfound
        lda LINEBUF,x
        jsr fold_char
        sta zpD
        ldy #0
        lda (zpA),y
        jsr fold_char
        cmp zpD
        bne mf_clsdiff
        PTR_INC zpA
        inx
        jmp mf_cloop
mf_clsdiff:
        jmp mf_clsnext
mf_clsnext:
        PTR_INC zpPtr
        PTR_INC zpPtr
        inc zpSave2
        jmp mf_cls
mf_classfound:
        lda #1
        sta zpmMode
        lda zpSave2
        sta zpmPos
        lda #0
        sta zpmOff
        jmp tmc2_scan_start
mf_notclass:
        ; string literal: "...."
        lda LINEBUF
        cmp #'"'
        bne mf_num
        ldy zpmDot
        dey
        lda LINEBUF,y
        cmp #'"'
        beq mf_string
        jmp mf_num
mf_string:
        lda #<string_class
        ldx #>string_class
        jmp mf_idx
mf_num:
        lda LINEBUF
        cmp #'-'
        beq mf_integer
        sec
        sbc #'0'
        bcc mf_unknown
        cmp #10
        bcs mf_unknown
mf_integer:
        lda #<integer16_class
        ldx #>integer16_class
        jmp mf_idx
mf_unknown:
        lda #3
        sta zpmMode
        lda #0
        sta zpmPos
        sta zpmOff
        jmp tmc2_scan_start
; Find the class at pointer A/X in class_list: index returned, mode 2 set.
mf_idx:
        sta zpA
        stx zpA+1
        lda #<class_list
        sta zpPtr
        lda #>class_list
        sta zpPtr+1
        ldx #0
mf_idxloop:
        ldy #0
        lda (zpPtr),y
        cmp zpA
        bne mf_idxnext
        iny
        lda (zpPtr),y
        cmp zpA+1
        beq mf_idxfound
mf_idxnext:
        PTR_INC zpPtr
        PTR_INC zpPtr
        inx
        jmp mf_idxloop
mf_idxfound:
        lda #2
        sta zpmMode
        stx zpmPos
        lda #0
        sta zpmOff
        jmp tmc2_scan_start
mf_fallback:
        jmp do_tab_text

; Scan method tables from state zpmPos/zpmOff for a name that starts with
; the zpmLen prefix; on a match, put the full method name in the line.
tmc2_scan_start:
        jsr tab_count
        sta zpCount            ; number of classes
        lda #128
        sta zpD                ; steps left
tmc2_try:
        lda zpD
        bne :+
        jmp tmc2_fail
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
        jmp tmc2_gettab
:       ldy #CLS_IMETH
tmc2_gettab:
        ; table pointer for the class
        lda (zpB),y
        sta zpPtr
        iny
        lda (zpB),y
        sta zpPtr+1
        lda zpPtr
        ora zpPtr+1
        bne :+
        jmp tmc2_advance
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
        jmp tmc2_endtable
:       jsr meth_match
        bcc :+
        jmp tmc2_found
:       lda zpmOff
        clc
        adc #ME_SIZE
        sta zpmOff
        jmp tmc2_try
tmc2_endtable:
        lda zpmMode
        cmp #3
        beq :+
        lda zpmOff
        bne :+
        jmp tmc2_fail
:       lda zpmMode
        cmp #3
        beq :+
        lda #0
        sta zpmOff             ; wrap within the one table
        jmp tmc2_try
:       ; end of a table in the all-classes scan: go to the next class
        inc zpmPos
        lda zpmPos
        cmp zpCount
        bcc :+
        lda #0
        sta zpmPos
:       lda #0
        sta zpmOff
        jmp tmc2_try
tmc2_advance:
        lda zpmMode
        cmp #3
        beq :+
        jmp tmc2_fail
:       inc zpmPos
        lda zpmPos
        cmp zpCount
        bcc :+
        lda #0
        sta zpmPos
:       lda #0
        sta zpmOff
        jmp tmc2_try
tmc2_found:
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
tmc2_cp:
        lda zpC
        beq tmc2_cpdone
        lda (zpA),y
        sta LINEBUF,x
        PTR_INC zpA
        inx
        dec zpC
        jmp tmc2_cp
tmc2_cpdone:
        lda #0
        sta LINEBUF,x
        jsr draw_line
        jmp shell_loop
tmc2_fail:
        jmp shell_loop

; Carry set when A can be part of a name (letter or digit).
mc_name_char:
        cmp #'0'
        bcc mnc_no
        cmp #'9'+1
        bcc mnc_yes
        cmp #'A'
        bcc mnc_no
        cmp #'Z'+1
        bcc mnc_yes
        cmp #'a'
        bcc mnc_no
        cmp #'z'+1
        bcc mnc_yes
mnc_no:
        clc
        rts
mnc_yes:
        sec
        rts

; Carry set when the method at zpPtr starts with the zpmLen prefix at
; LINEBUF + zpmDot + 1 (case is not significant).
meth_match:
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
mm_loop:
        lda (zpE),y
        jsr fold_char
        sta zpB
        lda (zpA),y
        jsr fold_char
        cmp zpB
        bne :+
        iny
        dex
        bne mm_loop
        sec
        rts
:       clc
        rts

; Non-empty line: complete the class name, cycling through the matches.
do_tab_text:
        jsr tab_count
        sta zpC                ; number of classes
        lda zpTabLen
        bne tt_start
        lda zpLineLen
        sta zpTabLen           ; the prefix is what the user typed
        lda zpC
        sec
        sbc #1
        sta zpTabPos           ; so the first candidate is index 0
tt_start:
        lda zpC
        sta zpD                ; candidates left
tt_loop:
        lda zpTabPos
        clc
        adc #1
        cmp zpC
        bcc :+
        lda #0
:       sta zpTabPos
        jsr tt_match
        bcs tt_found
        dec zpD
        bne tt_loop
        jmp shell_loop         ; no match: keep the line
tt_found:
        jmp tab_complete

; A = number of classes in class_list.
tab_count:
        lda #<class_list
        sta zpPtr
        lda #>class_list
        sta zpPtr+1
        ldx #0
tc_loop:
        ldy #0
        lda (zpPtr),y
        sta zpB
        iny
        lda (zpPtr),y
        ora zpB
        beq tc_done
        inx
        PTR_INC zpPtr
        PTR_INC zpPtr
        jmp tc_loop
tc_done:
        txa
        rts

; Carry set when the class at zpTabPos starts with the zpTabLen prefix.
tt_match:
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
        bcc tm_no
        ldy #CLS_NAME
        lda (zpB),y
        sta zpPtr
        iny
        lda (zpB),y
        sta zpPtr+1
        ldx #0
tm_loop:
        cpx zpTabLen
        beq tm_yes
        lda LINEBUF,x
        jsr fold_char
        sta zpA
        ldy #0
        lda (zpPtr),y
        jsr fold_char
        cmp zpA
        bne tm_no
        PTR_INC zpPtr
        inx
        jmp tm_loop
tm_yes:
        sec
        rts
tm_no:
        clc
        rts

; Change a lower case letter in A to upper case.
fold_char:
        cmp #'a'
        bcc fc_done
        cmp #'z'+1
        bcs fc_done
        and #$df
fc_done:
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
tf_copy:
        cpx zpLineLen
        beq tf_done
        ldy #0
        lda (zpPtr),y
        sta LINEBUF,x
        PTR_INC zpPtr
        inx
        jmp tf_copy
tf_done:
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
dl_blank:
        lda #' '
        jsr console_write
        dec zpSave1
        bne dl_blank
        lda zpLineRow
        sta zpY
        lda #0
        sta zpX
        lda #'>'
        jsr console_write
        lda #0
        sta zpSave2
dl_print:
        ldx zpSave2
        cpx zpLineLen
        beq dl_done
        lda LINEBUF,x
        jsr console_write
        inc zpSave2
        jmp dl_print
dl_done:
        rts

do_enter:
        lda #$0d
        jsr console_write
        jsr hist_add
        jsr eval_line
        lda zpResult
        sta zpThis
        lda zpResult+1
        sta zpThis+1
        jsr obj_tostring
        jsr print_result
        lda #$0d
        jsr console_write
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
        bne :+
        jmp shell_loop
:
        dec zpX
        lda #' '
        jsr console_write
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

; Write the result object as text.
print_result:
        ldy #OBJ_START
        lda (zpResult),y
        sta zpA
        iny
        lda (zpResult),y
        sta zpA+1
        ldy #OBJ_LEN
        lda (zpResult),y
        sta zpCount
        iny
        lda (zpResult),y
        sta zpCount+1
pl_loop:
        lda zpCount
        ora zpCount+1
        beq pl_done
        ldy #0
        lda (zpA),y
        jsr console_write
        PTR_INC zpA
        COUNT_DEC
        jmp pl_loop
pl_done:
        rts

; ---------------------------------------------------------------
; Command history.  Entries live at HISTBUF: length byte, then text.

; A = slot (0..7).  Out: zpPtr = HISTBUF + slot*128.
hist_slotptr:
        lsr a                   ; carry = slot bit 0, A = slot / 2
        sta zpPtr+1
        lda #0
        sta zpPtr
        bcc hs_even
        lda #$80
        sta zpPtr
hs_even:
        lda zpPtr+1
        clc
        adc #>HISTBUF
        sta zpPtr+1
        rts

; Add the current line to the history.  Skip empty lines and repeats.
hist_add:
        lda zpLineLen
        bne :+
        jmp ha_done
:
        lda zpHistCount
        beq ha_store
        sec
        sbc #1
        jsr hist_slotptr
        ldy #0
        lda (zpPtr),y
        cmp zpLineLen
        beq :+
        jmp ha_full
:
        PTR_INC zpPtr
        ldy #0
ha_cmp:
        cpy zpLineLen
        bne :+
        jmp ha_done             ; same as the newest entry
:
        lda LINEBUF,y
        cmp (zpPtr),y
        beq :+
        jmp ha_full
:
        iny
        bne ha_cmp
ha_full:
        lda zpHistCount
        cmp #HISTSLOTS
        bcc ha_store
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
ha_shift:
        ldy #0
        lda (zpC),y
        sta (zpPtr),y
        PTR_INC zpPtr
        PTR_INC zpC
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne ha_shift
        lda #HISTSLOTS-1
        sta zpHistCount
ha_store:
        lda zpHistCount
        jsr hist_slotptr
        ldy #0
        lda zpLineLen
        sta (zpPtr),y
        PTR_INC zpPtr
        ldx #0
ha_st:
        cpx zpLineLen
        beq ha_st_done
        lda LINEBUF,x
        sta (zpPtr),y
        PTR_INC zpPtr
        inx
        jmp ha_st
ha_st_done:
        inc zpHistCount
ha_done:
        lda #0
        sta zpHistSel
        rts

; Show the history entry selected by zpHistSel on a new prompt line.
hist_show:
        lda zpLineLen
        sta zpSave1            ; old length, for erasing
        lda zpHistCount
        sec
        sbc zpHistSel
        jsr hist_slotptr
        ldy #0
        lda (zpPtr),y
        sta zpLineLen
        PTR_INC zpPtr
        ldx #0
hs_fill:
        cpx zpLineLen
        beq hs_filled
        lda (zpPtr),y
        sta LINEBUF,x
        PTR_INC zpPtr
        inx
        jmp hs_fill
hs_filled:
        lda #0
        sta LINEBUF,x
        ; blank the prompt and the old line on the current row
        lda zpLineRow
        sta zpY
        lda #0
        sta zpX
        lda zpSave1
        clc
        adc #1
        sta zpSave1
hs_erase:
        lda #' '
        jsr console_write
        dec zpSave1
        bne hs_erase
        ; draw the prompt and the recalled line again
        lda zpLineRow
        sta zpY
        lda #0
        sta zpX
        lda #'>'
        jsr console_write
        lda #0
        sta zpSave2
hs_print:
        ldx zpSave2
        cpx zpLineLen
        beq hs_done
        lda LINEBUF,x
        jsr console_write
        inc zpSave2
        jmp hs_print
hs_done:
        rts

; Blank the prompt line and show an empty prompt there.
hist_clear:
        lda zpLineLen
        clc
        adc #1
        sta zpSave1
        lda zpLineRow
        sta zpY
        lda #0
        sta zpX
hc_blank:
        lda #' '
        jsr console_write
        dec zpSave1
        bne hc_blank
        lda zpLineRow
        sta zpY
        lda #0
        sta zpX
        lda #'>'
        jsr console_write
        lda #0
        sta zpLineLen
        sta LINEBUF
        jmp shell_loop

; Input character; with DEBUG_INPUT a fixed script is used for testing.
kb_get:
.ifdef DEBUG_INPUT
        ldx dbgpos
        lda dbgtext,x
        beq kb_real
        inc dbgpos
        rts
kb_real:
.endif
        jmp kb_poll

.ifdef DEBUG_INPUT
dbgpos:  .byte 0
dbgtext: .byte "2.Add(3)", $0d, $22, "HELLO", $22, ".Reverse()", $0d, 0
.endif
