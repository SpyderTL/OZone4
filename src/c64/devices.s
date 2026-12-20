; OZone4 - device classes and code (extra segment at $E000).

.include "zero.inc"

.export array_class, objectarray_class, method_class
.export handler_class_get_methods, handler_method_to_string
.export this_is_array, print_object

.import make_string, make_integer16, integer16_to_string, integer16_to_decimal, string_to_integer16, memory_copy
.import bytearray_class
.import span_get_this, span_get_result, set_span, allocate_bytes, object_new
.import error_argument_missing, error_argument_type, error_index_range, error_overflow
.import error_divide_by_zero, error_out_of_memory, message_clear, message_add_zero_terminated, message_add_memory, message_finish, error_message
.import argument_zero, argument_at, object_to_string, call_instance, call_static
.import string_argument, integer_argument, integer_result, print_bytes
.import console_write
.import class_object_of, start
.import handler_class_get_name, handler_class_to_string
.import handler_console_print, handler_console_print_line
.import handler_error_get_message, handler_error_to_string
.import string_class, integer16_class, class_class, console_class, error_class, system_class
.import text_to_string
.import array_instance_methods

.segment "EXTRA"

; class structures
array_class:
        .word text_array
        .byte 5, 0
        .word 0
        .word array_instance_methods
        .word 0
        .word 0
        .word 0
        .word 0

objectarray_class:
        .word text_object_array
        .byte 11, 0
        .word array_class
        .word array_instance_methods
        .word 0
        .word 0
        .word 0
        .word 0

method_class:
        .word text_method
        .byte 6, 0
        .word 0
        .word method_instance_methods
        .word 0
        .word 0
        .word 0
        .word 0


; method table
method_instance_methods:
        .word text_to_string
        .byte 8
        .word handler_method_to_string
        .word 0


text_object_array: .byte "ObjectArray"
text_array = text_object_array + 6
text_method:     .byte "Method"

; ---------------------------------------------------------------
; Class.GetMethods: array of Method objects, one per instance method.
handler_class_get_methods:
        jsr span_get_this       ; zpA = class structure
        ldy #CLS_IMETH
        lda (zpA),y
        sta zpPtr               ; table start
        sta zpB
        iny
        lda (zpA),y
        sta zpPtr+1
        sta zpB+1
        lda #0
        sta zpD                ; method count
        lda zpB
        ora zpB+1
        beq get_methods_counted
get_methods_count:
        ldy #ME_NAME
        lda (zpB),y
        iny
        ora (zpB),y
        beq get_methods_counted
        inc zpD
        lda zpB
        clc
        adc #ME_SIZE
        sta zpB
        bcc get_methods_count
        inc zpB+1
        jmp get_methods_count
get_methods_counted:
        lda zpD
        asl
        sta zpCount
        lda #0
        sta zpCount+1
        jsr allocate_bytes
        bcc :+
        jmp error_out_of_memory
:
        lda zpC
        sta zpSave1
        lda zpC+1
        sta zpSave1+1
        lda #<objectarray_class
        ldx #>objectarray_class
        jsr object_new
        bcc :+
        jmp error_out_of_memory
:
        jsr set_span
        lda zpResult
        sta zpSave2
        lda zpResult+1
        sta zpSave2+1
        lda zpPtr
        sta zpB
        lda zpPtr+1
        sta zpB+1
        lda zpSave1
        sta zpG
        lda zpSave1+1
        sta zpG+1
get_methods_fill:
        lda zpD
        beq get_methods_done
        lda zpB
        sta zpC
        lda zpB+1
        sta zpC+1
        lda #ME_SIZE
        sta zpCount
        lda #0
        sta zpCount+1
        lda #<method_class
        ldx #>method_class
        jsr object_new
        bcc :+
        jmp error_out_of_memory
:
        jsr set_span
        ldy #0
        lda zpResult
        sta (zpG),y
        iny
        lda zpResult+1
        sta (zpG),y
        lda zpG
        clc
        adc #2
        sta zpG
        bcc :+
        inc zpG+1
:
        lda zpB
        clc
        adc #ME_SIZE
        sta zpB
        bcc :+
        inc zpB+1
:
        dec zpD
        jmp get_methods_fill
get_methods_done:
        lda zpSave2
        sta zpResult
        lda zpSave2+1
        sta zpResult+1
        rts

; Method.ToString: the method name.
handler_method_to_string:
        jsr span_get_this       ; zpA = method table entry
        ldy #ME_NAME
        lda (zpA),y
        sta zpC
        iny
        lda (zpA),y
        sta zpC+1
        ldy #ME_LEN
        lda (zpA),y
        sta zpCount
        lda #0
        sta zpCount+1
        lda zpC
        sta zpA
        lda zpC+1
        sta zpA+1
        jmp make_string


; ---------------------------------------------------------------
; A/X = class pointer.  Carry set when the class is Array or a child.
this_is_array:
        ldy #OBJ_CLASS
        lda (zpThis),y
        sta zpC
        iny
        lda (zpThis),y
        sta zpC+1
this_is_array_loop:
        lda zpC
        cmp #<array_class
        bne this_is_array_next
        lda zpC+1
        cmp #>array_class
        bne this_is_array_next
        sec
        rts
this_is_array_next:
        ldy #CLS_PARENT
        lda (zpC),y
        sta zpB
        iny
        lda (zpC),y
        sta zpB+1
        ora zpB
        beq this_is_array_no
        lda zpB
        sta zpC
        lda zpB+1
        sta zpC+1
        jmp this_is_array_loop
this_is_array_no:
        clc
        rts

; ---------------------------------------------------------------
; zpThis = object pointer.  Write the value to the console.
; Carry set when the value was an array (a CR follows each element).
print_object:
        jsr this_is_array
        bcc print_object_scalar
        ldy #OBJ_CLASS
        lda (zpThis),y
        cmp #<bytearray_class
        bne print_object_array
        iny
        lda (zpThis),y
        cmp #>bytearray_class
        bne print_object_array
        jsr span_get_this
        lda zpA
        sta zpArrPtr
        lda zpA+1
        sta zpArrPtr+1
        lda #0
        sta zpArrLen
print_object_bytes_loop:
        ldy #0
        lda (zpArrPtr),y
        sta zpA
        lda #0
        sta zpA+1
        jsr integer16_to_decimal
        jsr print_bytes
        lda #$0d
        jsr console_write
        inc zpArrPtr
        bne :+
        inc zpArrPtr+1
:
        inc zpArrLen
        bne print_object_bytes_loop
        sec
        rts
print_object_scalar:
        jsr object_to_string
        jsr span_get_result
        jsr print_bytes
        clc
        rts
print_object_array:
        jsr span_get_this
        lda zpA
        sta zpArrPtr
        lda zpA+1
        sta zpArrPtr+1
        lsr zpCount+1
        ror zpCount
        lda zpCount
        sta zpArrLen
print_object_loop:
        lda zpArrLen
        beq print_object_done
        ldy #0
        lda (zpArrPtr),y
        sta zpThis
        iny
        lda (zpArrPtr),y
        sta zpThis+1
        jsr object_to_string
        jsr span_get_result
        jsr print_bytes
        lda #$0d
        jsr console_write
        lda zpArrPtr
        clc
        adc #2
        sta zpArrPtr
        bcc :+
        inc zpArrPtr+1
:
        dec zpArrLen
        jmp print_object_loop
print_object_done:
        sec
        rts


