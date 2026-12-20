; OZone4 - heap, object cells, strings, integer conversion.

.include "zero.inc"

.export obj_new, alloc_bytes, set_span, mem_copy, str_len
.export make_string, make_string_z, make_int16, int16_result
.export int16_to_string, int16_to_decimal, str_to_int16
.export mul16u, divmod16u, span_get_this, span_get_res, is_error
.export classes_init, oom_obj

.import string_class, integer16_class, class_class, error_class, class_list

oom_obj:    .res 16
oom_text:   .byte "Out of memory", 0

classes_init:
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
ci_loop:
        ldy #0
        lda (zpPtr),y
        sta zpB
        iny
        lda (zpPtr),y
        sta zpB+1
        ora zpB
        beq prepare_oom
        lda #<class_class
        ldx #>class_class
        jsr obj_new
        bcs prepare_oom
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
        bcc ci_loop
        inc zpPtr+1
        jmp ci_loop

prepare_oom:
        lda #<oom_obj
        sta zpResult
        lda #>oom_obj
        sta zpResult+1
        ldy #OBJ_CLASS
        lda #<error_class
        sta (zpResult),y
        iny
        lda #>error_class
        sta (zpResult),y
        lda #<oom_text
        sta zpC
        lda #>oom_text
        sta zpC+1
        lda #13
        sta zpCount
        lda #0
        sta zpCount+1
        jmp set_span

; A/X = class pointer. Out: zpResult, carry set when the heap is full.
obj_new:
        sta zpClass
        stx zpClass+1
        lda zpHeapCell+1
        cmp #>CELLEND
        bcc on_ok
        bne on_fail
        lda zpHeapCell
        cmp #<CELLEND
        bcs on_fail
on_ok:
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
on_zero:
        sta (zpResult),y
        iny
        cpy #OBJ_SIZE
        bne on_zero
        clc
        rts
on_fail:
        lda #<oom_obj
        sta zpResult
        lda #>oom_obj
        sta zpResult+1
        sec
        rts

; zpCount bytes. Out: zpC = start, carry set when full.
alloc_bytes:
        lda zpHeapData
        clc
        adc zpCount
        sta zpG
        lda zpHeapData+1
        adc zpCount+1
        sta zpG+1
        lda zpG+1
        cmp #>DATAEND
        bcc ab_ok
        bne ab_fail
        lda zpG
        cmp #<DATAEND
        bcs ab_fail
ab_ok:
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
ab_fail:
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

mem_copy:
        lda zpCount
        ora zpCount+1
        beq mc_done
mc_loop:
        ldy #0
        lda (zpA),y
        sta (zpPtr),y
        PTR_INC zpA
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne mc_loop
mc_done:
        rts

str_len:
        ldy #0
sl_loop:
        lda (zpA),y
        beq sl_done
        iny
        bne sl_loop
sl_done:
        tya
        rts

; zpA = bytes, zpCount = length. Out: zpResult.
make_string:
        jsr alloc_bytes
        bcs ms_fail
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
        jsr mem_copy
        lda #<string_class
        ldx #>string_class
        jsr obj_new
        bcs ms_fail
        lda zpSave1
        sta zpC
        lda zpSave1+1
        sta zpC+1
        lda zpSave2
        sta zpCount
        lda zpSave2+1
        sta zpCount+1
        jmp set_span
ms_fail:
        sec
        rts

make_string_z:
        jsr str_len
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string

; zpA = value. Out: zpResult Integer16.
int16_result:
make_int16:
        lda zpA
        sta zpSave1
        lda zpA+1
        sta zpSave1+1
        lda #<integer16_class
        ldx #>integer16_class
        jsr obj_new
        bcs mi_fail
        lda #2
        sta zpCount
        lda #0
        sta zpCount+1
        jsr alloc_bytes
        bcs mi_fail
        ldy #0
        lda zpSave1
        sta (zpC),y
        iny
        lda zpSave1+1
        sta (zpC),y
        jmp set_span
mi_fail:
        sec
        rts

; zpE = value. Out: zpResult String.
int16_to_string:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        jsr int16_to_decimal
        jmp make_string

; zpA = value. Out: zpA = digits, zpCount = length.
int16_to_decimal:
        lda zpA
        sta zpC
        lda zpA+1
        sta zpC+1
        lda #0
        sta zpTmp
        lda zpC+1
        bpl itd_mag
        sec
        lda #0
        sbc zpC
        sta zpC
        lda #0
        sbc zpC+1
        sta zpC+1
        lda #1
        sta zpTmp
itd_mag:
        ldx #0
itd_loop:
        jsr div10
        clc
        adc #'0'
        sta DECBUF+1,x
        inx
        cpx #6
        bcs itd_rev
        lda zpC
        ora zpC+1
        bne itd_loop
itd_rev:
        stx zpSave2
        lda #1
        sta zpD
        stx zpF
itd_rloop:
        lda zpD
        cmp zpF
        bcs itd_rdone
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
        jmp itd_rloop
itd_rdone:
        ldx zpSave2
        lda zpTmp
        beq itd_pos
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
itd_pos:
        lda #<(DECBUF+1)
        sta zpA
        lda #>(DECBUF+1)
        sta zpA+1
        stx zpCount
        lda #0
        sta zpCount+1
        rts

div10:
        txa                     ; keep the caller's X
        pha
        lda #0
        sta zpD
        sta zpD+1
        sta zpF
        sta zpF+1
        ldx #16
d10_loop:
        asl zpF
        rol zpF+1
        asl zpC
        rol zpC+1
        rol zpD
        rol zpD+1
        lda zpD+1
        bne d10_sub
        lda zpD
        cmp #10
        bcc d10_next
d10_sub:
        lda zpD
        sec
        sbc #10
        sta zpD
        lda zpD+1
        sbc #0
        sta zpD+1
        inc zpF
d10_next:
        dex
        bne d10_loop
        lda zpF
        sta zpC
        lda zpF+1
        sta zpC+1
        pla
        tax
        lda zpD
        rts

; zpA = text, zpCount = length. Out: zpE = value, carry set on error.
str_to_int16:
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
        beq si_bad
        lda (zpSave1),y
        cmp #'-'
        bne si_loop
        lda #1
        sta zpTmp
        iny
si_loop:
        cpy zpSave2
        beq si_done
        lda (zpSave1),y
        cmp #'0'
        bcc si_bad
        cmp #'9'+1
        bcs si_bad
        sec
        sbc #'0'
        sta zpG
        inc zpF
        lda zpE+1
        cmp #$0c
        bcc si_mul
        bne si_bad
        lda zpE
        cmp #$cd
        bcs si_bad
si_mul:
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
        iny
        jmp si_loop
si_done:
        lda zpF
        beq si_bad
        lda zpTmp
        beq si_pos
        lda zpE+1
        cmp #$80
        bcc si_neg
        bne si_bad
        lda zpE
        bne si_bad
si_neg:
        sec
        lda #0
        sbc zpE
        sta zpE
        lda #0
        sbc zpE+1
        sta zpE+1
        clc
        rts
si_pos:
        lda zpE+1
        bmi si_bad
        clc
        rts
si_bad:
        sec
        rts

; zpA * zpB -> zpC (low word), zpD (high word).
mul16u:
        lda #0
        sta zpC
        sta zpC+1
        sta zpD
        sta zpD+1
        ldx #16
mu_loop:
        lsr zpA+1
        ror zpA
        bcc mu_skip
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
mu_skip:
        asl zpB
        rol zpB+1
        dex
        bne mu_loop
        rts

; zpA / zpB -> zpC quotient, zpD remainder.
divmod16u:
        lda #0
        sta zpC
        sta zpC+1
        sta zpD
        sta zpD+1
        ldx #16
dd_loop:
        asl zpC
        rol zpC+1
        asl zpA
        rol zpA+1
        rol zpD
        rol zpD+1
        lda zpD+1
        cmp zpB+1
        bcc dd_next
        bne dd_sub
        lda zpD
        cmp zpB
        bcc dd_next
dd_sub:
        lda zpD
        sec
        sbc zpB
        sta zpD
        lda zpD+1
        sbc zpB+1
        sta zpD+1
        inc zpC
dd_next:
        dex
        bne dd_loop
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
span_get_res:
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
        bne ie_no
        iny
        lda (zpResult),y
        cmp #>error_class
        bne ie_no
        sec
        rts
ie_no:
        clc
        rts
