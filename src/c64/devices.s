; OZone4 - device classes and code (extra segment at $E000).

.include "zero.inc"

.export array_class, objectarray_class, method_class
.export h_class_getmethods, h_method_tostring
.export this_is_array, print_object

.import make_string, make_int16, int16_to_string, str_to_int16, mem_copy
.import span_get_this, span_get_res, set_span, alloc_bytes, obj_new
.import error_arg_missing, error_arg_type, error_index_range, error_overflow
.import error_div_zero, error_oom, msg_clear, msg_add_z, msg_add_mem, msg_finish, error_msg
.import arg0, arg_at, obj_tostring, call_instance, call_static
.import str_arg, int_arg, int_result, print_bytes
.import console_write
.import class_obj_of, start
.import h_class_getname, h_class_tostring
.import h_console_print, h_console_printline
.import h_error_getmessage, h_error_tostring
.import string_class, integer16_class, class_class, console_class, error_class, system_class

.segment "EXTRA"

; class structures
array_class:
        .word txt_array
        .byte 5, 0
        .word 0
        .word 0
        .word 0
        .word 0
        .word 0
        .word 0

objectarray_class:
        .word txt_objectarray
        .byte 11, 0
        .word array_class
        .word 0
        .word 0
        .word 0
        .word 0
        .word 0

method_class:
        .word txt_method
        .byte 6, 0
        .word 0
        .word method_im
        .word 0
        .word 0
        .word 0
        .word 0


; method table
method_im:
        .word txt_tostring
        .byte 8
        .word h_method_tostring
        .word 0


txt_tostring:   .byte "ToString"
txt_array:      .byte "Array"
txt_objectarray: .byte "ObjectArray"
txt_method:     .byte "Method"

; ---------------------------------------------------------------
; Class.GetMethods: array of Method objects, one per instance method.
h_class_getmethods:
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
        beq gm_counted
gm_count:
        ldy #ME_NAME
        lda (zpB),y
        iny
        ora (zpB),y
        beq gm_counted
        inc zpD
        lda zpB
        clc
        adc #ME_SIZE
        sta zpB
        bcc gm_count
        inc zpB+1
        jmp gm_count
gm_counted:
        lda zpD
        asl
        sta zpCount
        lda #0
        sta zpCount+1
        jsr alloc_bytes
        bcc :+
        jmp error_oom
:
        lda zpC
        sta zpSave1
        lda zpC+1
        sta zpSave1+1
        lda #<objectarray_class
        ldx #>objectarray_class
        jsr obj_new
        bcc :+
        jmp error_oom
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
gm_fill:
        lda zpD
        beq gm_done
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
        jsr obj_new
        bcc :+
        jmp error_oom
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
        jmp gm_fill
gm_done:
        lda zpSave2
        sta zpResult
        lda zpSave2+1
        sta zpResult+1
        rts

; Method.ToString: the method name.
h_method_tostring:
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
cia_loop:
        lda zpC
        cmp #<array_class
        bne cia_next
        lda zpC+1
        cmp #>array_class
        bne cia_next
        sec
        rts
cia_next:
        ldy #CLS_PARENT
        lda (zpC),y
        sta zpB
        iny
        lda (zpC),y
        sta zpB+1
        ora zpB
        beq cia_no
        lda zpB
        sta zpC
        lda zpB+1
        sta zpC+1
        jmp cia_loop
cia_no:
        clc
        rts

; ---------------------------------------------------------------
; zpThis = object pointer.  Write the value to the console.
; Carry set when the value was an array (a CR follows each element).
print_object:
        jsr this_is_array
        bcs po_array
        jsr obj_tostring
        jsr span_get_res
        jsr print_bytes
        clc
        rts
po_array:
        jsr span_get_this
        lda zpA
        sta zpArrPtr
        lda zpA+1
        sta zpArrPtr+1
        lsr zpCount+1
        ror zpCount
        lda zpCount
        sta zpArrLen
po_loop:
        lda zpArrLen
        beq po_done
        ldy #0
        lda (zpArrPtr),y
        sta zpThis
        iny
        lda (zpArrPtr),y
        sta zpThis+1
        jsr obj_tostring
        jsr span_get_res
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
        jmp po_loop
po_done:
        sec
        rts


