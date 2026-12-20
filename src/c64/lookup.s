; OZone4 - class and method lookup, error objects and messages.

.include "zero.inc"

.export class_find, find_method, name_matches, class_obj_of, make_error
.export msgbuf, msgp, msg_clear, msg_add_z, msg_add_name, msg_add_chr, msg_finish
.export msg_add_mem
.export error_msg, error_oom, error_arg_missing, error_arg_type, error_syntax
.export error_too_deep, error_unknown_class, error_no_method, error_overflow
.export error_literal_overflow, error_div_zero, error_index_range

.import obj_new, set_span, str_len, oom_obj
.import class_list, error_class

msgbuf:     .res MSGSIZE
msgp:       .byte 0

; ---------------------------------------------------------------
; Compare zpName/zpNameLen with zpB/zpD.  Carry clear on a match.
name_matches:
        lda zpNameLen
        cmp zpD
        bne nm_no
        ldy #0
        cpy zpD
        beq nm_yes
nm_loop:
        lda (zpName),y
        cmp (zpB),y
        bne nm_no
        iny
        cpy zpD
        bne nm_loop
nm_yes:
        clc
        rts
nm_no:
        sec
        rts

; ---------------------------------------------------------------
; zpName/zpNameLen -> A/X class pointer, carry set when not found.
class_find:
        lda #<class_list
        sta zpPtr
        lda #>class_list
        sta zpPtr+1
cf_loop:
        ldy #0
        lda (zpPtr),y
        sta zpB
        iny
        lda (zpPtr),y
        sta zpB+1
        ora zpB
        beq cf_none
        ldy #CLS_NAMELEN
        lda (zpB),y
        sta zpD
        ldy #CLS_NAME
        lda (zpB),y
        sta zpC
        iny
        lda (zpB),y
        sta zpC+1
        lda zpB
        pha
        lda zpB+1
        pha
        lda zpC
        sta zpB
        lda zpC+1
        sta zpB+1
        jsr name_matches
        pla
        sta zpB+1
        pla
        sta zpB
        bcc cf_found
        lda zpPtr
        clc
        adc #2
        sta zpPtr
        bcc cf_loop
        inc zpPtr+1
        jmp cf_loop
cf_found:
        lda zpB
        ldx zpB+1
        clc
        rts
cf_none:
        sec
        rts

; ---------------------------------------------------------------
; A/X = class, zpMode = CLS_IMETH or CLS_SMETH, zpName/zpNameLen.
; Out: A/X = handler, carry set when not found.
find_method:
        sta zpB
        stx zpB+1
fm_class:
        ldy zpMode
        lda (zpB),y
        sta zpPtr
        iny
        lda (zpB),y
        sta zpPtr+1
        ora zpPtr
        beq fm_none             ; no method table of this kind
fm_entry:
        ldy #ME_NAME
        lda (zpPtr),y
        sta zpC
        iny
        lda (zpPtr),y
        ora zpC
        beq fm_parent
        ldy #ME_LEN
        lda (zpPtr),y
        sta zpD
        lda zpB
        pha
        lda zpB+1
        pha
        lda zpC
        sta zpB
        ldy #ME_NAME+1
        lda (zpPtr),y
        sta zpB+1
        jsr name_matches
        pla
        sta zpB+1
        pla
        sta zpB
        bcc fm_found
        lda zpPtr
        clc
        adc #ME_SIZE
        sta zpPtr
        bcc fm_entry
        inc zpPtr+1
        jmp fm_entry
fm_found:
        ldy #ME_FUNC
        lda (zpPtr),y
        sta zpE
        iny
        lda (zpPtr),y
        sta zpE+1
        lda zpE
        ldx zpE+1
        clc
        rts
fm_parent:
        ldy #CLS_PARENT
        lda (zpB),y
        sta zpC
        iny
        lda (zpB),y
        sta zpC+1
        ora zpC
        beq fm_none
        lda zpC
        sta zpB
        lda zpC+1
        sta zpB+1
        jmp fm_class
fm_none:
        sec
        rts

; ---------------------------------------------------------------
; A/X = class pointer.  Out: zpResult = the Class object.
class_obj_of:
        sta zpC
        stx zpC+1
        ldy #CLS_OBJ
        lda (zpC),y
        sta zpResult
        iny
        lda (zpC),y
        sta zpResult+1
        rts

; ---------------------------------------------------------------
; Build an Error object from the text in A/X.
make_error:
        sta zpA
        stx zpA+1
        jsr str_len
        sta zpCount
        lda #0
        sta zpCount+1
        lda zpA
        sta zpC
        lda zpA+1
        sta zpC+1
        lda #<error_class
        ldx #>error_class
        jsr obj_new
        bcs me_done
        jmp set_span
me_done:
        sec
        rts

; ---------------------------------------------------------------
msg_clear:
        lda #0
        sta msgp
        rts

msg_add_chr:
        ldx msgp
        sta msgbuf,x
        inc msgp
        rts

; zpA = bytes, zpD = length
msg_add_mem:
        ldy #0
mam_loop:
        cpy zpD
        beq mam_done
        lda (zpA),y
        ldx msgp
        sta msgbuf,x
        inc msgp
        iny
        jmp mam_loop
mam_done:
        rts

msg_add_z:
        sta zpA
        stx zpA+1
        jsr str_len
        sta zpD
        jmp msg_add_mem

msg_add_name:
        lda zpName
        sta zpA
        lda zpName+1
        sta zpA+1
        lda zpNameLen
        sta zpD
        jmp msg_add_mem

msg_finish:
        ldx msgp
        lda #0
        sta msgbuf,x
        lda #<msgbuf
        ldx #>msgbuf
        jmp make_error

; ---------------------------------------------------------------
error_msg:
        jmp make_error

error_oom:
        lda #<oom_obj
        sta zpResult
        lda #>oom_obj
        sta zpResult+1
        rts

error_arg_missing:
        lda #<et_arg_missing
        ldx #>et_arg_missing
        jmp make_error

error_arg_type:
        lda #<et_arg_type
        ldx #>et_arg_type
        jmp make_error

error_syntax:
        lda #<et_syntax
        ldx #>et_syntax
        jmp make_error

error_too_deep:
        lda #<et_deep
        ldx #>et_deep
        jmp make_error

error_div_zero:
        lda #<et_div_zero
        ldx #>et_div_zero
        jmp make_error

error_index_range:
        lda #<et_range
        ldx #>et_range
        jmp make_error

error_literal_overflow:
        lda #<et_lit_overflow
        ldx #>et_lit_overflow
        jmp make_error

; Unknown class "Name"
error_unknown_class:
        jsr msg_clear
        lda #<et_unknown
        ldx #>et_unknown
        jsr msg_add_z
        lda #'"'
        jsr msg_add_chr
        jsr msg_add_name
        lda #'"'
        jsr msg_add_chr
        jmp msg_finish

; ClassName has no function "Method"
error_no_method:
        jsr msg_clear
        ldy #CLS_NAME
        lda (zpB),y
        sta zpA
        iny
        lda (zpB),y
        sta zpA+1
        ldy #CLS_NAMELEN
        lda (zpB),y
        sta zpD
        jsr msg_add_mem
        lda #<et_nomethod
        ldx #>et_nomethod
        jsr msg_add_z
        lda #'"'
        jsr msg_add_chr
        jsr msg_add_name
        lda #'"'
        jsr msg_add_chr
        jmp msg_finish

; Integer16 overflow in Method
error_overflow:
        jsr msg_clear
        lda #<et_overflow
        ldx #>et_overflow
        jsr msg_add_z
        jsr msg_add_name
        jmp msg_finish

et_oom:             .byte "Out of memory", 0
et_arg_missing:     .byte "Argument expected", 0
et_arg_type:        .byte "Wrong argument type", 0
et_syntax:          .byte "Syntax error", 0
et_deep:            .byte "Expression too deep", 0
et_div_zero:        .byte "Divide by zero", 0
et_range:           .byte "Index out of range", 0
et_lit_overflow:    .byte "Integer16 overflow in literal", 0
et_unknown:         .byte "Unknown class ", 0
et_nomethod:        .byte " has no function ", 0
et_overflow:        .byte "Integer16 overflow in ", 0
