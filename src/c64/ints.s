; OZone4 - Integer16, Class, Console and Error code.

.include "zero.inc"

.export handler_get_class, handler_string_create, handler_string_concatenate, handler_string_compare
.export handler_integer_create, handler_integer_add, handler_integer_subtract, handler_integer_multiply, handler_integer_divide, handler_integer_remainder
.export handler_integer_compare, handler_integer_to_string, handler_class_get_name, handler_class_to_string
.export handler_console_print, handler_console_print_line, handler_error_get_message, handler_error_to_string

.import string_class, integer16_class, console_class, error_class
.import string_argument, integer_argument, print_bytes, integer_this_value, integer_result
.import make_string, make_integer16, integer16_to_string, string_to_integer16, multiply_unsigned16, divide_modulo_unsigned16
.import span_get_this, allocate_bytes, object_new, set_span, memory_copy
.import class_object_of, message_clear, message_add_zero_terminated, message_add_memory, message_finish
.import argument_zero, call_instance
.import console_write
.import this_is_array, print_object
.import error_argument_missing, error_argument_type, error_index_range, error_overflow, error_divide_by_zero, error_out_of_memory

; ---------------------------------------------------------------
handler_get_class:
        ldy #OBJ_CLASS
        lda (zpThis),y
        sta zpC
        iny
        lda (zpThis),y
        sta zpC+1
        lda zpC
        ldx zpC+1
        jmp class_object_of

; class of the object in zpArg -> zpB
argument_class:
        ldy #OBJ_CLASS
        lda (zpArg),y
        sta zpB
        iny
        lda (zpArg),y
        sta zpB+1
        rts

; ---------------------------------------------------------------
; String.Create(value)
handler_string_create:
        jsr argument_zero
        bcc :+
        jmp error_argument_missing
:
        jsr argument_class
        lda zpB
        cmp #<string_class
        bne handler_string_create_integer
        lda zpB+1
        cmp #>string_class
        bne handler_string_create_integer
        jsr string_argument
        bcc :+
        rts
:
        jmp make_string
handler_string_create_integer:
        lda zpB
        cmp #<integer16_class
        bne handler_string_create_type
        lda zpB+1
        cmp #>integer16_class
        bne handler_string_create_type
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
        jmp integer16_to_string
handler_string_create_type:
        jmp error_argument_type
handler_string_create_done:
        rts

; ---------------------------------------------------------------
; String.Concat(text)
handler_string_concatenate:
        jsr string_argument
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
        bmi handler_string_concatenate_big
        lda zpD
        sta zpCount
        lda zpD+1
        sta zpCount+1
        jsr allocate_bytes
        bcs handler_string_concatenate_out_of_memory
        lda #<string_class
        ldx #>string_class
        jsr object_new
        bcs handler_string_concatenate_out_of_memory
        jsr set_span
        lda zpC
        sta zpPtr
        lda zpC+1
        sta zpPtr+1
        jsr span_get_this
        jsr memory_copy
        lda zpSave1
        sta zpA
        lda zpSave1+1
        sta zpA+1
        lda zpSave2
        sta zpCount
        lda zpSave2+1
        sta zpCount+1
        jmp memory_copy
handler_string_concatenate_big:
        jmp error_overflow
handler_string_concatenate_out_of_memory:
        jmp error_out_of_memory
handler_string_concatenate_done:
        rts

; ---------------------------------------------------------------
; String.Compare(text) -> -1, 0 or 1
handler_string_compare:
        jsr string_argument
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
        bcs handler_string_compare_loop
        lda zpSave2
        sta zpD
        lda zpSave2+1
        sta zpD+1
handler_string_compare_loop:
        lda zpD
        ora zpD+1
        beq handler_string_compare_prefix
        ldy #0
        lda (zpPtr),y
        cmp (zpC),y
        bcc handler_string_compare_less
        bne handler_string_compare_greater
        PTR_INC zpPtr
        PTR_INC zpC
        lda zpD
        bne :+
        dec zpD+1
:       dec zpD
        jmp handler_string_compare_loop
handler_string_compare_prefix:
        ; shorter text is smaller
        lda zpCount
        cmp zpSave2
        lda zpCount+1
        sbc zpSave2+1
        bcc handler_string_compare_less
        beq handler_string_compare_equal
handler_string_compare_greater:
        lda #1
        sta zpE
        lda #0
        sta zpE+1
        jmp handler_string_compare_store
handler_string_compare_less:
        lda #$ff
        sta zpE
        lda #$ff
        sta zpE+1
        jmp handler_string_compare_store
handler_string_compare_equal:
        lda #0
        sta zpE
        sta zpE+1
handler_string_compare_store:
        jmp integer_result
handler_string_compare_done:
        rts

; ---------------------------------------------------------------
; Integer16.Create(value)
handler_integer_create:
        jsr argument_zero
        bcc :+
        jmp error_argument_missing
:
        jsr argument_class
        lda zpB
        cmp #<integer16_class
        bne handler_integer_create_string
        lda zpB+1
        cmp #>integer16_class
        bne handler_integer_create_string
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
        jmp integer_result
handler_integer_create_string:
        lda zpB
        cmp #<string_class
        bne handler_integer_create_type
        lda zpB+1
        cmp #>string_class
        bne handler_integer_create_type
        jsr string_argument
        bcc :+
        rts
:
        jsr string_to_integer16
        bcs handler_integer_create_type
        jmp integer_result
handler_integer_create_type:
        jmp error_argument_type
handler_integer_create_done:
        rts

; ---------------------------------------------------------------
handler_integer_add:
        jsr integer_argument
        bcc :+
        rts
:
        jsr integer_this_value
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
        bne handler_integer_add_overflow
        jsr integer_result
handler_integer_add_done:
        rts
handler_integer_add_overflow:
        jmp error_overflow

handler_integer_subtract:
        jsr integer_argument
        bcc :+
        rts
:
        jsr integer_this_value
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
        bne handler_integer_subtract_overflow
        jsr integer_result
handler_integer_subtract_done:
        rts
handler_integer_subtract_overflow:
        jmp error_overflow

handler_integer_multiply:
        jsr integer_argument
        bcc :+
        rts
:
        jsr integer_this_value
        lda #0
        sta zpTmp
        lda zpE+1
        eor zpF+1
        bpl handler_integer_multiply_sign
        lda #1
        sta zpTmp
handler_integer_multiply_sign:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        lda zpF
        sta zpB
        lda zpF+1
        sta zpB+1
        jsr absolute_a
        jsr absolute_b
        jsr multiply_unsigned16
        lda zpD
        ora zpD+1
        bne handler_integer_multiply_overflow
        lda zpTmp
        bne handler_integer_multiply_negate
        lda zpC+1
        bmi handler_integer_multiply_overflow
        jmp handler_integer_multiply_make_result
handler_integer_multiply_negate:
        lda zpC+1
        cmp #$80
        bcc handler_integer_multiply_negate_again
        bne handler_integer_multiply_overflow
        lda zpC
        bne handler_integer_multiply_overflow
handler_integer_multiply_negate_again:
        sec
        lda #0
        sbc zpC
        sta zpC
        lda #0
        sbc zpC+1
        sta zpC+1
handler_integer_multiply_make_result:
        lda zpC
        sta zpE
        lda zpC+1
        sta zpE+1
        jsr integer_result
handler_integer_multiply_done:
        rts
handler_integer_multiply_overflow:
        jmp error_overflow

handler_integer_divide:
        jsr integer_argument
        bcc :+
        rts
:
        jsr integer_this_value
        lda zpF
        ora zpF+1
        beq handler_integer_divide_by_zero
        lda zpE+1
        cmp #$80
        bne handler_integer_divide_calculate
        lda zpE
        bne handler_integer_divide_calculate
        lda zpF+1
        cmp #$ff
        bne handler_integer_divide_calculate
        lda zpF
        cmp #$ff
        beq handler_integer_divide_overflow
handler_integer_divide_calculate:
        lda #0
        sta zpTmp
        lda zpE+1
        eor zpF+1
        bpl handler_integer_divide_sign
        lda #1
        sta zpTmp
handler_integer_divide_sign:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        lda zpF
        sta zpB
        lda zpF+1
        sta zpB+1
        jsr absolute_a
        jsr absolute_b
        jsr divide_modulo_unsigned16
        lda zpTmp
        beq handler_integer_divide_store
        sec
        lda #0
        sbc zpC
        sta zpC
        lda #0
        sbc zpC+1
        sta zpC+1
handler_integer_divide_store:
        lda zpC
        sta zpE
        lda zpC+1
        sta zpE+1
        jsr integer_result
handler_integer_divide_done:
        rts
handler_integer_divide_by_zero:
        jmp error_divide_by_zero
handler_integer_divide_overflow:
        jmp error_overflow

handler_integer_remainder:
        jsr integer_argument
        bcc :+
        rts
:
        jsr integer_this_value
        lda zpF
        ora zpF+1
        beq handler_integer_remainder_by_zero
        lda #0
        sta zpTmp
        lda zpE+1
        bmi handler_integer_remainder_negative_dividend
        jmp handler_integer_remainder_calculate
handler_integer_remainder_negative_dividend:
        lda #1
        sta zpTmp
handler_integer_remainder_calculate:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        lda zpF
        sta zpB
        lda zpF+1
        sta zpB+1
        jsr absolute_a
        jsr absolute_b
        jsr divide_modulo_unsigned16
        lda zpD
        sta zpE
        lda zpD+1
        sta zpE+1
        lda zpTmp
        beq handler_integer_remainder_store
        sec
        lda #0
        sbc zpE
        sta zpE
        lda #0
        sbc zpE+1
        sta zpE+1
handler_integer_remainder_store:
        jsr integer_result
handler_integer_remainder_done:
        rts
handler_integer_remainder_by_zero:
        jmp error_divide_by_zero

handler_integer_compare:
        jsr integer_argument
        bcc :+
        rts
:
        jsr integer_this_value
        lda zpE+1
        eor #$80
        sta zpC
        lda zpF+1
        eor #$80
        cmp zpC
        bcc handler_integer_compare_greater
        bne handler_integer_compare_less
        lda zpE
        cmp zpF
        bcc handler_integer_compare_less
        bne handler_integer_compare_greater
        lda #0
        sta zpE
        sta zpE+1
        jmp handler_integer_compare_store_negative_result
handler_integer_compare_less:
        lda #$ff
        sta zpE
        sta zpE+1
        jmp handler_integer_compare_store_negative_result
handler_integer_compare_greater:
        lda #1
        sta zpE
        lda #0
        sta zpE+1
handler_integer_compare_store_negative_result:
        jmp integer_result
handler_integer_compare_done:
        rts

handler_integer_to_string:
        jsr integer_this_value
        jmp integer16_to_string

; ---------------------------------------------------------------
absolute_a:
        lda zpA+1
        bpl absolute_a_done
        sec
        lda #0
        sbc zpA
        sta zpA
        lda #0
        sbc zpA+1
        sta zpA+1
absolute_a_done:
        rts

absolute_b:
        lda zpB+1
        bpl absolute_b_done
        sec
        lda #0
        sbc zpB
        sta zpB
        lda #0
        sbc zpB+1
        sta zpB+1
absolute_b_done:
        rts

; ---------------------------------------------------------------
handler_class_get_name:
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

handler_class_to_string:
        jmp handler_class_get_name

; ---------------------------------------------------------------
; Carry set when argument 0 is an array (already written to the console).
console_array_argument:
        jsr argument_zero
        bcs console_array_argument_no
        lda zpArg
        sta zpThis
        lda zpArg+1
        sta zpThis+1
        jsr this_is_array
        bcc console_array_argument_no
        jmp print_object
console_array_argument_no:
        clc
        rts

handler_console_print:
        jsr console_array_argument
        bcs handler_console_print_return
        jsr string_argument
        bcs handler_console_print_return
        jsr print_bytes
handler_console_print_return:
        jmp return_console

handler_console_print_line:
        jsr console_array_argument
        bcs handler_console_print_line_return
        jsr string_argument
        bcs handler_console_print_line_return
        jsr print_bytes
        lda #$0d
        jsr console_write
handler_console_print_line_return:
        jmp return_console

return_console:
        lda #<console_class
        ldx #>console_class
        jmp class_object_of

; ---------------------------------------------------------------
handler_error_get_message:
        jsr span_get_this
        jmp make_string

handler_error_to_string:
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
        jsr allocate_bytes
        bcc handler_error_to_string_have_memory
        jmp error_out_of_memory
handler_error_to_string_have_memory:
        lda #<string_class
        ldx #>string_class
        jsr object_new
        bcc handler_error_to_string_have_object
        jmp error_out_of_memory
handler_error_to_string_have_object:
        jsr set_span
        lda zpC
        sta zpPtr
        lda zpC+1
        sta zpPtr+1
        lda #<error_text_prefix
        sta zpA
        lda #>error_text_prefix
        sta zpA+1
        lda #7
        sta zpCount
        lda #0
        sta zpCount+1
        jsr memory_copy
        lda zpSave1
        sta zpA
        lda zpSave1+1
        sta zpA+1
        lda zpSave2
        sta zpCount
        lda zpSave2+1
        sta zpCount+1
        jmp memory_copy

error_text_prefix:      .byte "error: ", 0
