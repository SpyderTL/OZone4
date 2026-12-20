; OZone4 - heap, object cells, strings, integer conversion.

.include "zero.inc"

.export object_new, allocate_bytes, set_span, memory_copy, string_length
.export make_string, make_string_zero_terminated, make_integer16, integer16_result
.export integer16_to_string, integer16_to_decimal, string_to_integer16
.export multiply_unsigned16, divide_modulo_unsigned16, span_get_this, span_get_result, is_error
.export classes_initialize, out_of_memory_object

.import string_class, integer16_class, class_class, error_class, class_list

.segment "BSS"
out_of_memory_object:    .res 16
.segment "CODE"
out_of_memory_text:   .byte "Out of memory", 0

classes_initialize:
        lda #<CELLBASE
        sta zpHeapCell
        lda #>CELLBASE
        sta zpHeapCell+1
        lda #<DATABASE
        sta zpHeapData
        lda #>DATABASE
        sta zpHeapData+1
        lda #<class_list
        sta zpPtr
        lda #>class_list
        sta zpPtr+1
classes_initialize_loop:
        ldy #0
        lda (zpPtr),y
        sta zpB
        iny
        lda (zpPtr),y
        sta zpB+1
        ora zpB
        beq prepare_out_of_memory
        lda #<class_class
        ldx #>class_class
        jsr object_new
        bcs prepare_out_of_memory
        lda zpB
        sta zpC
        lda zpB+1
        sta zpC+1
        lda #CLS_LEN
        sta zpCount
        lda #0
        sta zpCount+1
        jsr set_span
        ldy #CLS_OBJ
        lda zpResult
        sta (zpB),y
        iny
        lda zpResult+1
        sta (zpB),y
        lda zpPtr
        clc
        adc #2
        sta zpPtr
        bcc classes_initialize_loop
        inc zpPtr+1
        jmp classes_initialize_loop

prepare_out_of_memory:
        lda #<out_of_memory_object
        sta zpResult
        lda #>out_of_memory_object
        sta zpResult+1
        ldy #OBJ_CLASS
        lda #<error_class
        sta (zpResult),y
        iny
        lda #>error_class
        sta (zpResult),y
        lda #<out_of_memory_text
        sta zpC
        lda #>out_of_memory_text
        sta zpC+1
        lda #13
        sta zpCount
        lda #0
        sta zpCount+1
        jmp set_span

; A/X = class pointer. Out: zpResult, carry set when the heap is full.
object_new:
        sta zpClass
        stx zpClass+1
        lda zpHeapCell+1
        cmp #>CELLEND
        bcc object_new_ok
        bne object_new_fail
        lda zpHeapCell
        cmp #<CELLEND
        bcs object_new_fail
object_new_ok:
        lda zpHeapCell
        sta zpResult
        lda zpHeapCell+1
        sta zpResult+1
        lda zpHeapCell
        clc
        adc #OBJ_SIZE
        sta zpHeapCell
        bcc :+
        inc zpHeapCell+1
:
        ldy #0
        lda zpClass
        sta (zpResult),y
        iny
        lda zpClass+1
        sta (zpResult),y
        lda #0
        ldy #2
object_new_clear:
        sta (zpResult),y
        iny
        cpy #OBJ_SIZE
        bne object_new_clear
        clc
        rts
object_new_fail:
        lda #<out_of_memory_object
        sta zpResult
        lda #>out_of_memory_object
        sta zpResult+1
        sec
        rts

; zpCount bytes. Out: zpC = start, carry set when full.
allocate_bytes:
        lda zpHeapData
        clc
        adc zpCount
        sta zpG
        lda zpHeapData+1
        adc zpCount+1
        sta zpG+1
        lda zpG+1
        cmp #>DATAEND
        bcc allocate_bytes_ok
        bne allocate_bytes_fail
        lda zpG
        cmp #<DATAEND
        bcs allocate_bytes_fail
allocate_bytes_ok:
        lda zpHeapData
        sta zpC
        lda zpHeapData+1
        sta zpC+1
        lda zpG
        sta zpHeapData
        lda zpG+1
        sta zpHeapData+1
        clc
        rts
allocate_bytes_fail:
        sec
        rts

set_span:
        ldy #OBJ_START
        lda zpC
        sta (zpResult),y
        iny
        lda zpC+1
        sta (zpResult),y
        ldy #OBJ_LEN
        lda zpCount
        sta (zpResult),y
        iny
        lda zpCount+1
        sta (zpResult),y
        rts

memory_copy:
        lda zpCount
        ora zpCount+1
        beq memory_copy_done
memory_copy_loop:
        ldy #0
        lda (zpA),y
        sta (zpPtr),y
        PTR_INC zpA
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne memory_copy_loop
memory_copy_done:
        rts

string_length:
        ldy #0
string_length_loop:
        lda (zpA),y
        beq string_length_done
        iny
        bne string_length_loop
string_length_done:
        tya
        rts

; zpA = bytes, zpCount = length. Out: zpResult.
make_string:
        jsr allocate_bytes
        bcs make_string_fail
        lda zpC
        sta zpSave1
        lda zpC+1
        sta zpSave1+1
        lda zpCount
        sta zpSave2
        lda zpCount+1
        sta zpSave2+1
        lda zpSave1
        sta zpPtr
        lda zpSave1+1
        sta zpPtr+1
        jsr memory_copy
        lda #<string_class
        ldx #>string_class
        jsr object_new
        bcs make_string_fail
        lda zpSave1
        sta zpC
        lda zpSave1+1
        sta zpC+1
        lda zpSave2
        sta zpCount
        lda zpSave2+1
        sta zpCount+1
        jmp set_span
make_string_fail:
        sec
        rts

make_string_zero_terminated:
        jsr string_length
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string

; zpA = value. Out: zpResult Integer16.
integer16_result:
make_integer16:
        lda zpA
        sta zpSave1
        lda zpA+1
        sta zpSave1+1
        lda #<integer16_class
        ldx #>integer16_class
        jsr object_new
        bcs make_integer16_fail
        lda #2
        sta zpCount
        lda #0
        sta zpCount+1
        jsr allocate_bytes
        bcs make_integer16_fail
        ldy #0
        lda zpSave1
        sta (zpC),y
        iny
        lda zpSave1+1
        sta (zpC),y
        jmp set_span
make_integer16_fail:
        sec
        rts

; zpE = value. Out: zpResult String.
integer16_to_string:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        jsr integer16_to_decimal
        jmp make_string

; zpA = value. Out: zpA = digits, zpCount = length.
integer16_to_decimal:
        lda zpA
        sta zpC
        lda zpA+1
        sta zpC+1
        lda #0
        sta zpTmp
        lda zpC+1
        bpl integer16_to_decimal_magnitude
        sec
        lda #0
        sbc zpC
        sta zpC
        lda #0
        sbc zpC+1
        sta zpC+1
        lda #1
        sta zpTmp
integer16_to_decimal_magnitude:
        ldx #0
integer16_to_decimal_loop:
        jsr divide_by_ten
        clc
        adc #'0'
        sta DECBUF+1,x
        inx
        cpx #6
        bcs integer16_to_decimal_reverse
        lda zpC
        ora zpC+1
        bne integer16_to_decimal_loop
integer16_to_decimal_reverse:
        stx zpSave2
        lda #1
        sta zpD
        stx zpF
integer16_to_decimal_reverse_loop:
        lda zpD
        cmp zpF
        bcs integer16_to_decimal_reverse_done
        ldy zpD
        ldx zpF
        lda DECBUF,y
        sta zpG
        lda DECBUF,x
        sta DECBUF,y
        lda zpG
        sta DECBUF,x
        inc zpD
        dec zpF
        jmp integer16_to_decimal_reverse_loop
integer16_to_decimal_reverse_done:
        ldx zpSave2
        lda zpTmp
        beq integer16_to_decimal_positive
        lda #'-'
        sta DECBUF
        lda #<DECBUF
        sta zpA
        lda #>DECBUF
        sta zpA+1
        inx
        stx zpCount
        lda #0
        sta zpCount+1
        rts
integer16_to_decimal_positive:
        lda #<(DECBUF+1)
        sta zpA
        lda #>(DECBUF+1)
        sta zpA+1
        stx zpCount
        lda #0
        sta zpCount+1
        rts

divide_by_ten:
        txa                     ; keep the caller's X
        pha
        lda #0
        sta zpD
        sta zpD+1
        sta zpF
        sta zpF+1
        ldx #16
divide_by_ten_loop:
        asl zpF
        rol zpF+1
        asl zpC
        rol zpC+1
        rol zpD
        rol zpD+1
        lda zpD+1
        bne divide_by_ten_subtract
        lda zpD
        cmp #10
        bcc divide_by_ten_next
divide_by_ten_subtract:
        lda zpD
        sec
        sbc #10
        sta zpD
        lda zpD+1
        sbc #0
        sta zpD+1
        inc zpF
divide_by_ten_next:
        dex
        bne divide_by_ten_loop
        lda zpF
        sta zpC
        lda zpF+1
        sta zpC+1
        pla
        tax
        lda zpD
        rts

; zpA = text, zpCount = length. Out: zpE = value, carry set on error.
string_to_integer16:
        lda zpA
        sta zpSave1
        lda zpA+1
        sta zpSave1+1
        lda zpCount
        sta zpSave2
        lda #0
        sta zpE
        sta zpE+1
        sta zpTmp
        sta zpF
        ldy #0
        cpy zpSave2
        beq string_to_integer16_bad
        lda (zpSave1),y
        cmp #'-'
        bne string_to_integer16_loop
        lda #1
        sta zpTmp
        iny
string_to_integer16_loop:
        cpy zpSave2
        beq string_to_integer16_done
        lda (zpSave1),y
        cmp #'0'
        bcc string_to_integer16_bad
        cmp #'9'+1
        bcs string_to_integer16_bad
        sec
        sbc #'0'
        sta zpG
        inc zpF
        lda zpE+1
        cmp #$0c
        bcc string_to_integer16_multiply
        bne string_to_integer16_bad
        lda zpE
        cmp #$cd
        bcs string_to_integer16_bad
string_to_integer16_multiply:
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
        iny
        jmp string_to_integer16_loop
string_to_integer16_done:
        lda zpF
        beq string_to_integer16_bad
        lda zpTmp
        beq string_to_integer16_positive
        lda zpE+1
        cmp #$80
        bcc string_to_integer16_negate
        bne string_to_integer16_bad
        lda zpE
        bne string_to_integer16_bad
string_to_integer16_negate:
        sec
        lda #0
        sbc zpE
        sta zpE
        lda #0
        sbc zpE+1
        sta zpE+1
        clc
        rts
string_to_integer16_positive:
        lda zpE+1
        bmi string_to_integer16_bad
        clc
        rts
string_to_integer16_bad:
        sec
        rts

; zpA * zpB -> zpC (low word), zpD (high word).
multiply_unsigned16:
        lda #0
        sta zpC
        sta zpC+1
        sta zpD
        sta zpD+1
        ldx #16
multiply_unsigned16_loop:
        lsr zpA+1
        ror zpA
        bcc multiply_unsigned16_skip
        clc
        lda zpC
        adc zpB
        sta zpC
        lda zpC+1
        adc zpB+1
        sta zpC+1
        lda zpD
        adc #0
        sta zpD
        lda zpD+1
        adc #0
        sta zpD+1
multiply_unsigned16_skip:
        asl zpB
        rol zpB+1
        dex
        bne multiply_unsigned16_loop
        rts

; zpA / zpB -> zpC quotient, zpD remainder.
divide_modulo_unsigned16:
        lda #0
        sta zpC
        sta zpC+1
        sta zpD
        sta zpD+1
        ldx #16
divide_modulo_unsigned16_loop:
        asl zpC
        rol zpC+1
        asl zpA
        rol zpA+1
        rol zpD
        rol zpD+1
        lda zpD+1
        cmp zpB+1
        bcc divide_modulo_unsigned16_next
        bne divide_modulo_unsigned16_subtract
        lda zpD
        cmp zpB
        bcc divide_modulo_unsigned16_next
divide_modulo_unsigned16_subtract:
        lda zpD
        sec
        sbc zpB
        sta zpD
        lda zpD+1
        sbc zpB+1
        sta zpD+1
        inc zpC
divide_modulo_unsigned16_next:
        dex
        bne divide_modulo_unsigned16_loop
        rts

; receiver span into zpA/zpCount
span_get_this:
        ldy #OBJ_START
        lda (zpThis),y
        sta zpA
        iny
        lda (zpThis),y
        sta zpA+1
        ldy #OBJ_LEN
        lda (zpThis),y
        sta zpCount
        iny
        lda (zpThis),y
        sta zpCount+1
        rts

; result span into zpA/zpCount
span_get_result:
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
        rts

; carry set when zpResult is an Error object
is_error:
        ldy #OBJ_CLASS
        lda (zpResult),y
        cmp #<error_class
        bne is_error_no
        iny
        lda (zpResult),y
        cmp #>error_class
        bne is_error_no
        sec
        rts
is_error_no:
        clc
        rts
