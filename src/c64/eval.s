; OZone4 - parser and evaluator for one shell line.

.include "zero.inc"

.export evaluate_line, evaluate_chain, argument_zero, argument_at, object_to_string, call_instance
.export call_static, skip_spaces, peek, position_increment, parse_name

.import make_string, make_integer16, is_error, multiply_unsigned16
.import class_find, find_method, class_object_of
.import error_syntax, error_too_deep, error_unknown_class, error_no_method
.import error_literal_overflow
.import null_object

; ---------------------------------------------------------------
evaluate_line:
        lda #<LINEBUF
        sta zpPos
        lda #>LINEBUF
        sta zpPos+1
        lda #0
        sta zpDepth
        jsr skip_spaces
        jsr peek
        cmp #0
        beq evaluate_line_empty
        jmp evaluate_chain
evaluate_line_empty:
        jmp error_syntax

; ---------------------------------------------------------------
; One chain: start value, then ".Name(args)" calls.
evaluate_chain:
        jsr evaluate_start
        jsr is_error
        bcs evaluate_chain_end
evaluate_chain_loop:
        jsr skip_spaces
        jsr peek
        beq evaluate_chain_end
        cmp #','
        beq evaluate_chain_end
        cmp #')'
        beq evaluate_chain_end
        cmp #'.'
        bne evaluate_chain_syntax
        jsr position_increment
        jsr skip_spaces
        jsr parse_name
        bcc evaluate_chain_syntax
        lda zpResult
        pha
        lda zpResult+1
        pha
        jsr parse_arguments
        bcs evaluate_chain_restore_failed
        pla
        sta zpThis+1
        pla
        sta zpThis
        jsr call_instance
        jsr is_error
        bcs evaluate_chain_end
        jmp evaluate_chain_loop
evaluate_chain_restore_failed:
        pla
        pla
        rts
evaluate_chain_syntax:
        jmp error_syntax
evaluate_chain_end:
        rts

; ---------------------------------------------------------------
evaluate_start:
        jsr peek
        cmp #'"'
        beq evaluate_start_string
        cmp #'-'
        beq evaluate_start_number
        cmp #'n'
        beq evaluate_start_null
        cmp #'0'
        bcc evaluate_start_name
        cmp #'9'+1
        bcc evaluate_start_number
evaluate_start_name:
        jsr parse_name
        bcc evaluate_start_syntax
        jsr class_find
        bcs evaluate_start_unknown
        sta zpB
        stx zpB+1
        jsr skip_spaces
        jsr peek
        cmp #'.'
        bne evaluate_start_syntax
        jsr position_increment
        jsr skip_spaces
        jsr parse_name
        bcc evaluate_start_syntax
        lda zpB
        pha
        lda zpB+1
        pha
        jsr parse_arguments
        pla
        sta zpB+1
        pla
        sta zpB
        bcs evaluate_start_end
        jmp call_static
evaluate_start_null:
        jsr parse_name
        bcc evaluate_start_syntax
        lda zpNameLen
        cmp #4
        bne evaluate_start_null_bad
        ldy #0
        lda (zpName),y
        cmp #'n'
        bne evaluate_start_null_bad
        iny
        lda (zpName),y
        cmp #'u'
        bne evaluate_start_null_bad
        iny
        lda (zpName),y
        cmp #'l'
        bne evaluate_start_null_bad
        iny
        lda (zpName),y
        cmp #'l'
        bne evaluate_start_null_bad
        lda #<null_object
        ldx #>null_object
        sta zpResult
        stx zpResult+1
        rts
evaluate_start_null_bad:
        jmp error_unknown_class
evaluate_start_string:
        jmp parse_string_literal
evaluate_start_number:
        jmp parse_number
evaluate_start_syntax:
        jmp error_syntax
evaluate_start_unknown:
        jmp error_unknown_class
evaluate_start_end:
        rts

; ---------------------------------------------------------------
; "text" -> String object in zpResult
parse_string_literal:
        jsr position_increment
        lda zpPos
        sta zpSave1
        lda zpPos+1
        sta zpSave1+1
        lda #0
        sta zpCount
        sta zpCount+1
parse_string_literal_loop:
        jsr peek
        cmp #'"'
        beq parse_string_literal_close
        cmp #0
        beq parse_string_literal_syntax
        inc zpCount
        bne :+
        inc zpCount+1
:
        jsr position_increment
        jmp parse_string_literal_loop
parse_string_literal_close:
        lda zpSave1
        sta zpA
        lda zpSave1+1
        sta zpA+1
        jsr position_increment
        jmp make_string
parse_string_literal_syntax:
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
        bne parse_number_loop
        lda #1
        sta zpTmp
        jsr position_increment
parse_number_loop:
        jsr peek
        cmp #'0'
        bcc parse_number_done
        cmp #'9'+1
        bcs parse_number_done
        sec
        sbc #'0'
        sta zpG
        inc zpF
        lda zpE+1
        cmp #$0c
        bcc parse_number_multiply
        bne parse_number_overflow
        lda zpE
        cmp #$cd
        bcs parse_number_overflow
parse_number_multiply:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        lda #10
        sta zpB
        lda #0
        sta zpB+1
        jsr multiply_unsigned16
        lda zpC
        clc
        adc zpG
        sta zpE
        lda zpC+1
        adc #0
        sta zpE+1
        jsr position_increment
        jmp parse_number_loop
parse_number_done:
        lda zpF
        beq parse_number_syntax
        lda zpTmp
        beq parse_number_positive
        lda zpE+1
        cmp #$80
        bcc parse_number_negate
        bne parse_number_overflow
        lda zpE
        bne parse_number_overflow
parse_number_negate:
        sec
        lda #0
        sbc zpE
        sta zpE
        lda #0
        sbc zpE+1
        sta zpE+1
        jmp parse_number_make
parse_number_positive:
        lda zpE+1
        bmi parse_number_overflow
parse_number_make:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        jmp make_integer16
parse_number_syntax:
        jmp error_syntax
parse_number_overflow:
        jmp error_literal_overflow

; ---------------------------------------------------------------
; Optional "(args)" for the call in zpName.  Fills the frame of zpDepth.
; Out: carry set when an argument evaluation failed (zpResult holds the error).
parse_arguments:
        ldy zpDepth
        lda #0
        sta argCounts,y
        jsr skip_spaces
        jsr peek
        cmp #'('
        beq parse_arguments_open
        clc
        rts
parse_arguments_open:
        jsr position_increment
        lda zpName
        pha
        lda zpName+1
        pha
        lda zpNameLen
        pha
parse_arguments_loop:
        jsr skip_spaces
        jsr peek
        cmp #')'
        beq parse_arguments_close
        lda zpDepth
        cmp #3
        bcs parse_arguments_too_deep
        inc zpDepth
        jsr evaluate_chain
        dec zpDepth
        jsr is_error
        bcs parse_arguments_fail
        jsr argument_slot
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
        jsr skip_spaces
        jsr peek
        cmp #','
        beq parse_arguments_comma
        cmp #')'
        beq parse_arguments_close
        jmp error_syntax
parse_arguments_comma:
        jsr position_increment
        jmp parse_arguments_loop
parse_arguments_close:
        pla
        sta zpNameLen
        pla
        sta zpName+1
        pla
        sta zpName
        jsr position_increment
        clc
        rts
parse_arguments_too_deep:
        jsr error_too_deep
parse_arguments_fail:
        pla
        pla
        pla
        sec
        rts

; ---------------------------------------------------------------
; zpPtr/Y = address of the next free argument slot.
argument_slot:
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
argument_at:
        stx zpTmp
        ldy zpDepth
        lda argCounts,y
        cmp zpTmp
        bcc argument_at_missing
        beq argument_at_missing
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
argument_at_missing:
        sec
        rts

argument_zero:
        ldx #0
        jmp argument_at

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
        bcc call_instance_found
        jmp error_no_method
call_instance_found:
        jmp call_handler

call_static:
        lda #CLS_SMETH
        sta zpMode
        lda zpB
        ldx zpB+1
        jsr find_method
        bcc call_static_found
        jmp error_no_method
call_static_found:
        jmp call_handler

call_handler:
        sta zpJsr
        stx zpJsr+1
        jmp (zpJsr)

; ---------------------------------------------------------------
; Call ToString on the object in zpThis.  Out: zpResult.
object_to_string:
        lda #<text_to_string
        sta zpName
        lda #>text_to_string
        sta zpName+1
        lda #8
        sta zpNameLen
        jmp call_instance

text_to_string:
        .byte "ToString"

; ---------------------------------------------------------------
skip_spaces:
        jsr peek
        cmp #' '
        bne skip_spaces_done
        jsr position_increment
        jmp skip_spaces
skip_spaces_done:
        rts

peek:
        ldy #0
        lda (zpPos),y
        rts

position_increment:
        inc zpPos
        bne position_increment_done
        inc zpPos+1
position_increment_done:
        rts

; A = character.  Carry set when it can be part of a name.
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

; Read a name into zpName/zpNameLen.  Carry set when a name was read.
parse_name:
        lda zpPos
        sta zpName
        lda zpPos+1
        sta zpName+1
        lda #0
        sta zpNameLen
parse_name_loop:
        jsr peek
        jsr name_character
        bcc parse_name_done
        inc zpNameLen
        jsr position_increment
        jmp parse_name_loop
parse_name_done:
        lda zpNameLen
        cmp #1
        bcs parse_name_ok
        clc
        rts
parse_name_ok:
        sec
        rts
