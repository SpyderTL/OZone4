; OZone4 - Integer16, Class, Console and Error code.

.include "zero.inc"

.export h_getclass, h_string_create, h_string_concat, h_string_compare
.export h_int_create, h_int_add, h_int_sub, h_int_mul, h_int_div, h_int_rem
.export h_int_compare, h_int_tostring, h_class_getname, h_class_tostring
.export h_console_print, h_console_printline, h_error_getmessage, h_error_tostring

.import string_class, integer16_class, console_class, error_class
.import str_arg, int_arg, print_bytes, int_this_value, int_result
.import make_string, make_int16, int16_to_string, str_to_int16, mul16u, divmod16u
.import span_get_this, alloc_bytes, obj_new, set_span, mem_copy
.import class_obj_of, msg_clear, msg_add_z, msg_add_mem, msg_finish
.import arg0, call_instance
.import console_write
.import this_is_array, print_object
.import error_arg_missing, error_arg_type, error_index_range, error_overflow, error_div_zero, error_oom

; ---------------------------------------------------------------
h_getclass:
        ldy #OBJ_CLASS
        lda (zpThis),y
        sta zpC
        iny
        lda (zpThis),y
        sta zpC+1
        lda zpC
        ldx zpC+1
        jmp class_obj_of

; class of the object in zpArg -> zpB
arg_class:
        ldy #OBJ_CLASS
        lda (zpArg),y
        sta zpB
        iny
        lda (zpArg),y
        sta zpB+1
        rts

; ---------------------------------------------------------------
; String.Create(value)
h_string_create:
        jsr arg0
        bcc :+
        jmp error_arg_missing
:
        jsr arg_class
        lda zpB
        cmp #<string_class
        bne hsc_int
        lda zpB+1
        cmp #>string_class
        bne hsc_int
        jsr str_arg
        bcc :+
        rts
:
        jmp make_string
hsc_int:
        lda zpB
        cmp #<integer16_class
        bne hsc_type
        lda zpB+1
        cmp #>integer16_class
        bne hsc_type
        ldy #OBJ_START
        lda (zpArg),y
        sta zpPtr
        iny
        lda (zpArg),y
        sta zpPtr+1
        ldy #0
        lda (zpPtr),y
        sta zpE
        iny
        lda (zpPtr),y
        sta zpE+1
        jmp int16_to_string
hsc_type:
        jmp error_arg_type
hsc_done:
        rts

; ---------------------------------------------------------------
; String.Concat(text)
h_string_concat:
        jsr str_arg
        bcc :+
        rts
:
        lda zpA
        sta zpSave1
        lda zpA+1
        sta zpSave1+1
        lda zpCount
        sta zpSave2
        lda zpCount+1
        sta zpSave2+1
        jsr span_get_this
        lda zpCount
        clc
        adc zpSave2
        sta zpD
        lda zpCount+1
        adc zpSave2+1
        sta zpD+1
        bmi hc_big
        lda zpD
        sta zpCount
        lda zpD+1
        sta zpCount+1
        jsr alloc_bytes
        bcs hc_oom
        lda #<string_class
        ldx #>string_class
        jsr obj_new
        bcs hc_oom
        jsr set_span
        lda zpC
        sta zpPtr
        lda zpC+1
        sta zpPtr+1
        jsr span_get_this
        jsr mem_copy
        lda zpSave1
        sta zpA
        lda zpSave1+1
        sta zpA+1
        lda zpSave2
        sta zpCount
        lda zpSave2+1
        sta zpCount+1
        jmp mem_copy
hc_big:
        jmp error_overflow
hc_oom:
        jmp error_oom
hc_done:
        rts

; ---------------------------------------------------------------
; String.Compare(text) -> -1, 0 or 1
h_string_compare:
        jsr str_arg
        bcc :+
        rts
:
        lda zpA
        sta zpSave1
        lda zpA+1
        sta zpSave1+1
        lda zpCount
        sta zpSave2
        lda zpCount+1
        sta zpSave2+1
        jsr span_get_this
        lda zpA
        sta zpPtr
        lda zpA+1
        sta zpPtr+1
        lda zpSave1
        sta zpC
        lda zpSave1+1
        sta zpC+1
        ; counter = min of the two lengths
        lda zpCount
        sta zpD
        lda zpCount+1
        sta zpD+1
        lda zpSave2
        cmp zpD
        lda zpSave2+1
        sbc zpD+1
        bcs hcmp_loop
        lda zpSave2
        sta zpD
        lda zpSave2+1
        sta zpD+1
hcmp_loop:
        lda zpD
        ora zpD+1
        beq hcmp_prefix
        ldy #0
        lda (zpPtr),y
        cmp (zpC),y
        bcc hcmp_less
        bne hcmp_greater
        PTR_INC zpPtr
        PTR_INC zpC
        lda zpD
        bne :+
        dec zpD+1
:       dec zpD
        jmp hcmp_loop
hcmp_prefix:
        ; shorter text is smaller
        lda zpCount
        cmp zpSave2
        lda zpCount+1
        sbc zpSave2+1
        bcc hcmp_less
        beq hcmp_equal
hcmp_greater:
        lda #1
        sta zpE
        lda #0
        sta zpE+1
        jmp hcmp_store
hcmp_less:
        lda #$ff
        sta zpE
        lda #$ff
        sta zpE+1
        jmp hcmp_store
hcmp_equal:
        lda #0
        sta zpE
        sta zpE+1
hcmp_store:
        jmp int_result
hcmp_done:
        rts

; ---------------------------------------------------------------
; Integer16.Create(value)
h_int_create:
        jsr arg0
        bcc :+
        jmp error_arg_missing
:
        jsr arg_class
        lda zpB
        cmp #<integer16_class
        bne hic_str
        lda zpB+1
        cmp #>integer16_class
        bne hic_str
        ldy #OBJ_START
        lda (zpArg),y
        sta zpPtr
        iny
        lda (zpArg),y
        sta zpPtr+1
        ldy #0
        lda (zpPtr),y
        sta zpE
        iny
        lda (zpPtr),y
        sta zpE+1
        jmp int_result
hic_str:
        lda zpB
        cmp #<string_class
        bne hic_type
        lda zpB+1
        cmp #>string_class
        bne hic_type
        jsr str_arg
        bcc :+
        rts
:
        jsr str_to_int16
        bcs hic_type
        jmp int_result
hic_type:
        jmp error_arg_type
hic_done:
        rts

; ---------------------------------------------------------------
h_int_add:
        jsr int_arg
        bcc :+
        rts
:
        jsr int_this_value
        lda zpF
        sta zpSave1
        lda zpF+1
        sta zpSave1+1
        lda zpE
        sta zpSave2
        lda zpE+1
        sta zpSave2+1
        clc
        lda zpE
        adc zpF
        sta zpE
        lda zpE+1
        adc zpF+1
        sta zpE+1
        lda zpSave2+1
        eor zpE+1
        sta zpC
        lda zpSave1+1
        eor zpE+1
        and zpC
        and #$80
        bne ha_over
        jsr int_result
ha_done:
        rts
ha_over:
        jmp error_overflow

h_int_sub:
        jsr int_arg
        bcc :+
        rts
:
        jsr int_this_value
        lda zpF
        sta zpSave1
        lda zpF+1
        sta zpSave1+1
        lda zpE
        sta zpSave2
        lda zpE+1
        sta zpSave2+1
        sec
        lda zpE
        sbc zpF
        sta zpE
        lda zpE+1
        sbc zpF+1
        sta zpE+1
        lda zpSave2+1
        eor zpSave1+1
        sta zpC
        lda zpSave2+1
        eor zpE+1
        and zpC
        and #$80
        bne hs_over
        jsr int_result
hs_done:
        rts
hs_over:
        jmp error_overflow

h_int_mul:
        jsr int_arg
        bcc :+
        rts
:
        jsr int_this_value
        lda #0
        sta zpTmp
        lda zpE+1
        eor zpF+1
        bpl hm_sign
        lda #1
        sta zpTmp
hm_sign:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        lda zpF
        sta zpB
        lda zpF+1
        sta zpB+1
        jsr abs_a
        jsr abs_b
        jsr mul16u
        lda zpD
        ora zpD+1
        bne hm_over
        lda zpTmp
        bne hm_neg
        lda zpC+1
        bmi hm_over
        jmp hm_make
hm_neg:
        lda zpC+1
        cmp #$80
        bcc hm_neg2
        bne hm_over
        lda zpC
        bne hm_over
hm_neg2:
        sec
        lda #0
        sbc zpC
        sta zpC
        lda #0
        sbc zpC+1
        sta zpC+1
hm_make:
        lda zpC
        sta zpE
        lda zpC+1
        sta zpE+1
        jsr int_result
hm_done:
        rts
hm_over:
        jmp error_overflow

h_int_div:
        jsr int_arg
        bcc :+
        rts
:
        jsr int_this_value
        lda zpF
        ora zpF+1
        beq hd_zero
        lda zpE+1
        cmp #$80
        bne hd_calc
        lda zpE
        bne hd_calc
        lda zpF+1
        cmp #$ff
        bne hd_calc
        lda zpF
        cmp #$ff
        beq hd_over
hd_calc:
        lda #0
        sta zpTmp
        lda zpE+1
        eor zpF+1
        bpl hd_sign
        lda #1
        sta zpTmp
hd_sign:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        lda zpF
        sta zpB
        lda zpF+1
        sta zpB+1
        jsr abs_a
        jsr abs_b
        jsr divmod16u
        lda zpTmp
        beq hd_store
        sec
        lda #0
        sbc zpC
        sta zpC
        lda #0
        sbc zpC+1
        sta zpC+1
hd_store:
        lda zpC
        sta zpE
        lda zpC+1
        sta zpE+1
        jsr int_result
hd_done:
        rts
hd_zero:
        jmp error_div_zero
hd_over:
        jmp error_overflow

h_int_rem:
        jsr int_arg
        bcc :+
        rts
:
        jsr int_this_value
        lda zpF
        ora zpF+1
        beq hr_zero
        lda #0
        sta zpTmp
        lda zpE+1
        bmi hr_negdividend
        jmp hr_calc
hr_negdividend:
        lda #1
        sta zpTmp
hr_calc:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        lda zpF
        sta zpB
        lda zpF+1
        sta zpB+1
        jsr abs_a
        jsr abs_b
        jsr divmod16u
        lda zpD
        sta zpE
        lda zpD+1
        sta zpE+1
        lda zpTmp
        beq hr_store
        sec
        lda #0
        sbc zpE
        sta zpE
        lda #0
        sbc zpE+1
        sta zpE+1
hr_store:
        jsr int_result
hr_done:
        rts
hr_zero:
        jmp error_div_zero

h_int_compare:
        jsr int_arg
        bcc :+
        rts
:
        jsr int_this_value
        lda zpE+1
        eor #$80
        sta zpC
        lda zpF+1
        eor #$80
        cmp zpC
        bcc hc_greater
        bne hc_less
        lda zpE
        cmp zpF
        bcc hc_less
        bne hc_greater
        lda #0
        sta zpE
        sta zpE+1
        jmp hc_nstore
hc_less:
        lda #$ff
        sta zpE
        sta zpE+1
        jmp hc_nstore
hc_greater:
        lda #1
        sta zpE
        lda #0
        sta zpE+1
hc_nstore:
        jmp int_result
hc_ndone:
        rts

h_int_tostring:
        jsr int_this_value
        jmp int16_to_string

; ---------------------------------------------------------------
abs_a:
        lda zpA+1
        bpl aa_done
        sec
        lda #0
        sbc zpA
        sta zpA
        lda #0
        sbc zpA+1
        sta zpA+1
aa_done:
        rts

abs_b:
        lda zpB+1
        bpl ab_done
        sec
        lda #0
        sbc zpB
        sta zpB
        lda #0
        sbc zpB+1
        sta zpB+1
ab_done:
        rts

; ---------------------------------------------------------------
h_class_getname:
        jsr span_get_this
        lda zpA
        sta zpPtr
        lda zpA+1
        sta zpPtr+1
        ldy #CLS_NAME
        lda (zpPtr),y
        sta zpA
        iny
        lda (zpPtr),y
        sta zpA+1
        ldy #CLS_NAMELEN
        lda (zpPtr),y
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string

h_class_tostring:
        jmp h_class_getname

; ---------------------------------------------------------------
; Carry set when argument 0 is an array (already written to the console).
console_array_arg:
        jsr arg0
        bcs ca_no
        lda zpArg
        sta zpThis
        lda zpArg+1
        sta zpThis+1
        jsr this_is_array
        bcc ca_no
        jmp print_object
ca_no:
        clc
        rts

h_console_print:
        jsr console_array_arg
        bcs hcp_ret
        jsr str_arg
        bcs hcp_ret
        jsr print_bytes
hcp_ret:
        jmp return_console

h_console_printline:
        jsr console_array_arg
        bcs hcpl_ret
        jsr str_arg
        bcs hcpl_ret
        jsr print_bytes
        lda #$0d
        jsr console_write
hcpl_ret:
        jmp return_console

return_console:
        lda #<console_class
        ldx #>console_class
        jmp class_obj_of

; ---------------------------------------------------------------
h_error_getmessage:
        jsr span_get_this
        jmp make_string

h_error_tostring:
        jsr span_get_this
        lda zpA
        sta zpSave1
        lda zpA+1
        sta zpSave1+1
        lda zpCount
        sta zpSave2
        lda zpCount+1
        sta zpSave2+1
        lda zpSave2
        clc
        adc #7
        sta zpCount
        lda zpSave2+1
        adc #0
        sta zpCount+1
        jsr alloc_bytes
        bcc her_have
        jmp error_oom
her_have:
        lda #<string_class
        ldx #>string_class
        jsr obj_new
        bcc her_obj
        jmp error_oom
her_obj:
        jsr set_span
        lda zpC
        sta zpPtr
        lda zpC+1
        sta zpPtr+1
        lda #<et_prefix
        sta zpA
        lda #>et_prefix
        sta zpA+1
        lda #7
        sta zpCount
        lda #0
        sta zpCount+1
        jsr mem_copy
        lda zpSave1
        sta zpA
        lda zpSave1+1
        sta zpA+1
        lda zpSave2
        sta zpCount
        lda zpSave2+1
        sta zpCount+1
        jmp mem_copy

et_prefix:      .byte "error: ", 0
