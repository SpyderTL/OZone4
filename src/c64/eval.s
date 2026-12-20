; OZone4 - parser and evaluator for one shell line.

.include "zero.inc"

.export eval_line, eval_chain, arg0, arg_at, obj_tostring, call_instance
.export call_static, skipspaces, peek, pos_inc, parse_name

.import make_string, make_int16, is_error, mul16u
.import class_find, find_method, class_obj_of
.import error_syntax, error_too_deep, error_unknown_class, error_no_method
.import error_literal_overflow

; ---------------------------------------------------------------
eval_line:
        lda #<LINEBUF
        sta zpPos
        lda #>LINEBUF
        sta zpPos+1
        lda #0
        sta zpDepth
        jsr skipspaces
        jsr peek
        cmp #0
        beq el_empty
        jmp eval_chain
el_empty:
        jmp error_syntax

; ---------------------------------------------------------------
; One chain: start value, then ".Name(args)" calls.
eval_chain:
        jsr eval_start
        jsr is_error
        bcs ec_end
ec_loop:
        jsr skipspaces
        jsr peek
        beq ec_end
        cmp #','
        beq ec_end
        cmp #')'
        beq ec_end
        cmp #'.'
        bne ec_syntax
        jsr pos_inc
        jsr skipspaces
        jsr parse_name
        bcc ec_syntax
        lda zpResult
        pha
        lda zpResult+1
        pha
        jsr parse_args
        bcs ec_popfail
        pla
        sta zpThis+1
        pla
        sta zpThis
        jsr call_instance
        jsr is_error
        bcs ec_end
        jmp ec_loop
ec_popfail:
        pla
        pla
        rts
ec_syntax:
        jmp error_syntax
ec_end:
        rts

; ---------------------------------------------------------------
eval_start:
        jsr peek
        cmp #'"'
        beq es_string
        cmp #'-'
        beq es_number
        cmp #'0'
        bcc es_name
        cmp #'9'+1
        bcc es_number
es_name:
        jsr parse_name
        bcc es_syntax
        jsr class_find
        bcs es_unknown
        sta zpB
        stx zpB+1
        jsr skipspaces
        jsr peek
        cmp #'.'
        bne es_syntax
        jsr pos_inc
        jsr skipspaces
        jsr parse_name
        bcc es_syntax
        lda zpB
        pha
        lda zpB+1
        pha
        jsr parse_args
        pla
        sta zpB+1
        pla
        sta zpB
        bcs es_end
        jmp call_static
es_string:
        jmp parse_string_literal
es_number:
        jmp parse_number
es_syntax:
        jmp error_syntax
es_unknown:
        jmp error_unknown_class
es_end:
        rts

; ---------------------------------------------------------------
; "text" -> String object in zpResult
parse_string_literal:
        jsr pos_inc
        lda zpPos
        sta zpSave1
        lda zpPos+1
        sta zpSave1+1
        lda #0
        sta zpCount
        sta zpCount+1
ps_loop:
        jsr peek
        cmp #'"'
        beq ps_close
        cmp #0
        beq ps_syntax
        inc zpCount
        bne :+
        inc zpCount+1
:
        jsr pos_inc
        jmp ps_loop
ps_close:
        lda zpSave1
        sta zpA
        lda zpSave1+1
        sta zpA+1
        jsr pos_inc
        jmp make_string
ps_syntax:
        jmp error_syntax

; ---------------------------------------------------------------
; Decimal integer -> Integer16 object in zpResult
parse_number:
        lda #0
        sta zpE
        sta zpE+1
        sta zpTmp
        lda #0
        sta zpF
        jsr peek
        cmp #'-'
        bne pnum_loop
        lda #1
        sta zpTmp
        jsr pos_inc
pnum_loop:
        jsr peek
        cmp #'0'
        bcc pnum_done
        cmp #'9'+1
        bcs pnum_done
        sec
        sbc #'0'
        sta zpG
        inc zpF
        lda zpE+1
        cmp #$0c
        bcc pn_mul
        bne pn_over
        lda zpE
        cmp #$cd
        bcs pn_over
pn_mul:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        lda #10
        sta zpB
        lda #0
        sta zpB+1
        jsr mul16u
        lda zpC
        clc
        adc zpG
        sta zpE
        lda zpC+1
        adc #0
        sta zpE+1
        jsr pos_inc
        jmp pnum_loop
pnum_done:
        lda zpF
        beq pn_syntax
        lda zpTmp
        beq pn_positive
        lda zpE+1
        cmp #$80
        bcc pn_negate
        bne pn_over
        lda zpE
        bne pn_over
pn_negate:
        sec
        lda #0
        sbc zpE
        sta zpE
        lda #0
        sbc zpE+1
        sta zpE+1
        jmp pn_make
pn_positive:
        lda zpE+1
        bmi pn_over
pn_make:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        jmp make_int16
pn_syntax:
        jmp error_syntax
pn_over:
        jmp error_literal_overflow

; ---------------------------------------------------------------
; Optional "(args)" for the call in zpName.  Fills the frame of zpDepth.
; Out: carry set when an argument evaluation failed (zpResult holds the error).
parse_args:
        ldy zpDepth
        lda #0
        sta argCounts,y
        jsr skipspaces
        jsr peek
        cmp #'('
        beq pa_open
        clc
        rts
pa_open:
        jsr pos_inc
        lda zpName
        pha
        lda zpName+1
        pha
        lda zpNameLen
        pha
pa_loop:
        jsr skipspaces
        jsr peek
        cmp #')'
        beq pa_close
        lda zpDepth
        cmp #3
        bcs pa_deep
        inc zpDepth
        jsr eval_chain
        dec zpDepth
        jsr is_error
        bcs pa_fail
        jsr arg_slot
        lda zpResult
        sta (zpPtr),y
        iny
        lda zpResult+1
        sta (zpPtr),y
        ldy zpDepth
        lda argCounts,y
        clc
        adc #1
        sta argCounts,y
        jsr skipspaces
        jsr peek
        cmp #','
        beq pa_comma
        cmp #')'
        beq pa_close
        jmp error_syntax
pa_comma:
        jsr pos_inc
        jmp pa_loop
pa_close:
        pla
        sta zpNameLen
        pla
        sta zpName+1
        pla
        sta zpName
        jsr pos_inc
        clc
        rts
pa_deep:
        jsr error_too_deep
pa_fail:
        pla
        pla
        pla
        sec
        rts

; ---------------------------------------------------------------
; zpPtr/Y = address of the next free argument slot.
arg_slot:
        ldy zpDepth
        lda argCounts,y
        asl
        sta zpTmp
        lda zpDepth
        asl
        asl
        asl
        clc
        adc #<zpArgv
        sta zpPtr
        lda #>zpArgv
        adc #0
        sta zpPtr+1
        ldy zpTmp
        rts

; X = argument number.  Out: zpArg, carry set when missing.
arg_at:
        stx zpTmp
        ldy zpDepth
        lda argCounts,y
        cmp zpTmp
        bcc aa_missing
        beq aa_missing
        lda zpDepth
        asl
        asl
        asl
        clc
        adc #<zpArgv
        sta zpPtr
        lda #>zpArgv
        adc #0
        sta zpPtr+1
        lda zpTmp
        asl
        tay
        lda (zpPtr),y
        sta zpArg
        iny
        lda (zpPtr),y
        sta zpArg+1
        clc
        rts
aa_missing:
        sec
        rts

arg0:
        ldx #0
        jmp arg_at

; ---------------------------------------------------------------
call_instance:
        ldy #OBJ_CLASS
        lda (zpThis),y
        sta zpB
        iny
        lda (zpThis),y
        sta zpB+1
        lda #CLS_IMETH
        sta zpMode
        lda zpB
        ldx zpB+1
        jsr find_method
        bcc ci_found
        jmp error_no_method
ci_found:
        jmp call_handler

call_static:
        lda #CLS_SMETH
        sta zpMode
        lda zpB
        ldx zpB+1
        jsr find_method
        bcc cs_found
        jmp error_no_method
cs_found:
        jmp call_handler

call_handler:
        sta zpJsr
        stx zpJsr+1
        jmp (zpJsr)

; ---------------------------------------------------------------
; Call ToString on the object in zpThis.  Out: zpResult.
obj_tostring:
        lda #<txt_tostring
        sta zpName
        lda #>txt_tostring
        sta zpName+1
        lda #8
        sta zpNameLen
        jmp call_instance

txt_tostring:
        .byte "ToString"

; ---------------------------------------------------------------
skipspaces:
        jsr peek
        cmp #' '
        bne ss_done
        jsr pos_inc
        jmp skipspaces
ss_done:
        rts

peek:
        ldy #0
        lda (zpPos),y
        rts

pos_inc:
        inc zpPos
        bne pi_done
        inc zpPos+1
pi_done:
        rts

; A = character.  Carry set when it can be part of a name.
name_char:
        cmp #'0'
        bcc nc_no
        cmp #'9'+1
        bcc nc_yes
        cmp #'A'
        bcc nc_no
        cmp #'Z'+1
        bcc nc_yes
        cmp #'a'
        bcc nc_no
        cmp #'z'+1
        bcc nc_yes
nc_no:
        clc
        rts
nc_yes:
        sec
        rts

; Read a name into zpName/zpNameLen.  Carry set when a name was read.
parse_name:
        lda zpPos
        sta zpName
        lda zpPos+1
        sta zpName+1
        lda #0
        sta zpNameLen
pn_loop:
        jsr peek
        jsr name_char
        bcc pn_done
        inc zpNameLen
        jsr pos_inc
        jmp pn_loop
pn_done:
        lda zpNameLen
        cmp #1
        bcs pn_ok
        clc
        rts
pn_ok:
        sec
        rts
