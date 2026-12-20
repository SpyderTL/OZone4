; OZone4 - class tables and String code.

.include "zero.inc"

.export string_class, integer16_class, class_class, console_class, error_class, system_class
.export class_list, str_arg, int_arg, int_this_value, int_result, print_bytes
.export h_string_upper, h_string_lower, h_string_reverse, h_string_length
.export h_string_get, h_string_tostring

.import make_string, make_int16, int16_to_string, str_to_int16, mem_copy
.import span_get_this, span_get_res, set_span, alloc_bytes, obj_new
.import error_arg_missing, error_arg_type, error_index_range, error_overflow
.import error_div_zero, error_oom, msg_clear, msg_add_z, msg_add_mem, msg_finish, error_msg
.import start
.import arg0, obj_tostring
.import console_write

.import h_getclass, h_string_create, h_string_concat, h_string_compare
.import h_int_create, h_int_add, h_int_sub, h_int_mul, h_int_div, h_int_rem
.import h_int_compare, h_int_tostring
.import h_class_getname, h_class_tostring
.import h_console_print, h_console_printline
.import h_error_getmessage, h_error_tostring

; ---------------------------------------------------------------
; class structures
string_class:
        .word txt_string
        .byte 6, 0
        .word 0
        .word string_im
        .word string_sm
        .word 0
        .word 0
        .word 0

integer16_class:
        .word txt_integer16
        .byte 9, 0
        .word 0
        .word int_im
        .word int_sm
        .word 2
        .word 0
        .word 0

class_class:
        .word txt_class
        .byte 5, 0
        .word 0
        .word class_im
        .word 0
        .word 0
        .word 0
        .word 0

console_class:
        .word txt_console
        .byte 7, 0
        .word 0
        .word 0
        .word console_sm
        .word 0
        .word 0
        .word 0

error_class:
        .word txt_error
        .byte 5, 0
        .word 0
        .word error_im
        .word 0
        .word 0
        .word 0
        .word 0

system_class:
        .word txt_system
        .byte 6, 0
        .word 0
        .word 0
        .word system_sm
        .word 0
        .word 0
        .word 0

class_list:
        .word string_class
        .word integer16_class
        .word class_class
        .word console_class
        .word error_class
        .word system_class
        .word 0

; ---------------------------------------------------------------
; method tables
string_im:
        .word txt_upper
        .byte 5
        .word h_string_upper
        .word txt_lower
        .byte 5
        .word h_string_lower
        .word txt_reverse
        .byte 7
        .word h_string_reverse
        .word txt_length
        .byte 6
        .word h_string_length
        .word txt_get
        .byte 3
        .word h_string_get
        .word txt_concat
        .byte 6
        .word h_string_concat
        .word txt_compare
        .byte 7
        .word h_string_compare
        .word txt_tostring
        .byte 8
        .word h_string_tostring
        .word txt_getclass
        .byte 8
        .word h_getclass
        .word 0
string_sm:
        .word txt_create
        .byte 6
        .word h_string_create
        .word 0

int_im:
        .word txt_add
        .byte 3
        .word h_int_add
        .word txt_subtract
        .byte 8
        .word h_int_sub
        .word txt_multiply
        .byte 8
        .word h_int_mul
        .word txt_divide
        .byte 6
        .word h_int_div
        .word txt_remainder
        .byte 9
        .word h_int_rem
        .word txt_compare
        .byte 7
        .word h_int_compare
        .word txt_tostring
        .byte 8
        .word h_int_tostring
        .word txt_getclass
        .byte 8
        .word h_getclass
        .word 0
int_sm:
        .word txt_create
        .byte 6
        .word h_int_create
        .word 0

class_im:
        .word txt_getname
        .byte 7
        .word h_class_getname
        .word txt_tostring
        .byte 8
        .word h_class_tostring
        .word txt_getclass
        .byte 8
        .word h_getclass
        .word 0

console_sm:
        .word txt_print
        .byte 5
        .word h_console_print
        .word txt_printline
        .byte 9
        .word h_console_printline
        .word 0

error_im:
        .word txt_getmessage
        .byte 10
        .word h_error_getmessage
        .word txt_tostring
        .byte 8
        .word h_error_tostring
        .word txt_getclass
        .byte 8
        .word h_getclass
        .word 0

system_sm:
        .word txt_shutdown
        .byte 8
        .word h_sys_shutdown
        .word txt_reset
        .byte 5
        .word h_sys_reset
        .word txt_getplatform
        .byte 11
        .word h_sys_getplatform
        .word 0

txt_string:     .byte "String"
txt_integer16:  .byte "Integer16"
txt_class:      .byte "Class"
txt_console:    .byte "Console"
txt_error:      .byte "Error"
txt_upper:      .byte "Upper"
txt_lower:      .byte "Lower"
txt_reverse:    .byte "Reverse"
txt_length:     .byte "Length"
txt_get:        .byte "Get"
txt_concat:     .byte "Concat"
txt_compare:    .byte "Compare"
txt_tostring:   .byte "ToString"
txt_getclass:   .byte "GetClass"
txt_create:     .byte "Create"
txt_add:        .byte "Add"
txt_subtract:   .byte "Subtract"
txt_multiply:   .byte "Multiply"
txt_divide:     .byte "Divide"
txt_remainder:  .byte "Remainder"
txt_getname:    .byte "GetName"
txt_print:      .byte "Print"
txt_printline:  .byte "PrintLine"
txt_getmessage: .byte "GetMessage"
txt_system:     .byte "System"
txt_shutdown:   .byte "Shutdown"
txt_reset:      .byte "Reset"
txt_getplatform: .byte "GetPlatform"

; ---------------------------------------------------------------
; System.Shutdown: the C64 cannot switch itself off.
h_sys_shutdown:
        lda #<ts_shutdown
        ldx #>ts_shutdown
        jmp error_msg

; System.Reset: restart the operating system from its entry point.
h_sys_reset:
        jmp start

; System.GetPlatform: return the platform name as a String.
h_sys_getplatform:
        lda #<ts_platform
        sta zpA
        lda #>ts_platform
        sta zpA+1
        lda #12
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string

ts_shutdown:    .byte "System.Shutdown is not supported on this platform", 0
ts_platform:    .byte "Commodore 64"

; ---------------------------------------------------------------
; arg 0 must be a String.  Out: zpA = bytes, zpCount = length.
str_arg:
        jsr arg0
        bcs sa_missing
        ldy #OBJ_CLASS
        lda (zpArg),y
        sta zpC
        iny
        lda (zpArg),y
        sta zpC+1
        lda zpC
        cmp #<string_class
        bne sa_type
        lda zpC+1
        cmp #>string_class
        bne sa_type
        ldy #OBJ_START
        lda (zpArg),y
        sta zpA
        iny
        lda (zpArg),y
        sta zpA+1
        ldy #OBJ_LEN
        lda (zpArg),y
        sta zpCount
        iny
        lda (zpArg),y
        sta zpCount+1
        clc
        rts
sa_missing:
        jsr error_arg_missing
        sec
        rts
sa_type:
        jsr error_arg_type
        sec
        rts

; ---------------------------------------------------------------
; arg 0 must be an Integer16.  Out: zpF = value.
int_arg:
        jsr arg0
        bcs ia_missing
        ldy #OBJ_CLASS
        lda (zpArg),y
        sta zpC
        iny
        lda (zpArg),y
        sta zpC+1
        lda zpC
        cmp #<integer16_class
        bne ia_type
        lda zpC+1
        cmp #>integer16_class
        bne ia_type
        ldy #OBJ_START
        lda (zpArg),y
        sta zpPtr
        iny
        lda (zpArg),y
        sta zpPtr+1
        ldy #0
        lda (zpPtr),y
        sta zpF
        iny
        lda (zpPtr),y
        sta zpF+1
        clc
        rts
ia_missing:
        jsr error_arg_missing
        sec
        rts
ia_type:
        jsr error_arg_type
        sec
        rts

; ---------------------------------------------------------------
; Receiver Integer16 value into zpE.
int_this_value:
        jsr span_get_this
        lda zpA
        sta zpPtr
        lda zpA+1
        sta zpPtr+1
        ldy #0
        lda (zpPtr),y
        sta zpE
        iny
        lda (zpPtr),y
        sta zpE+1
        rts

; Integer16 result from the value in zpE.
int_result:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        jmp make_int16

; ---------------------------------------------------------------
; Write zpA/zpCount bytes with the console.
print_bytes:
        lda zpCount
        ora zpCount+1
        beq pb_done
        lda zpA
        sta zpPtr
        lda zpA+1
        sta zpPtr+1
pb_loop:
        ldy #0
        lda (zpPtr),y
        jsr console_write
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne pb_loop
pb_done:
        rts

; ---------------------------------------------------------------
str_copy_this:
        jsr span_get_this
        jmp make_string

h_string_upper:
        jsr str_copy_this
        bcc :+
        rts
:
        jsr span_get_res
        jsr upper_bytes
hu_done:
        rts

h_string_lower:
        jsr str_copy_this
        bcc :+
        rts
:
        jsr span_get_res
        jsr lower_bytes
hl_done:
        rts

upper_bytes:
        lda zpCount
        ora zpCount+1
        beq ub_done
        lda zpA
        sta zpPtr
        lda zpA+1
        sta zpPtr+1
ub_loop:
        ldy #0
        lda (zpPtr),y
        cmp #'a'
        bcc ub_next
        cmp #'z'+1
        bcs ub_next
        sec
        sbc #32
        sta (zpPtr),y
ub_next:
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne ub_loop
ub_done:
        rts

lower_bytes:
        lda zpCount
        ora zpCount+1
        beq lb_done
        lda zpA
        sta zpPtr
        lda zpA+1
        sta zpPtr+1
lb_loop:
        ldy #0
        lda (zpPtr),y
        cmp #'A'
        bcc lb_next
        cmp #'Z'+1
        bcs lb_next
        clc
        adc #32
        sta (zpPtr),y
lb_next:
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne lb_loop
lb_done:
        rts

h_string_reverse:
        jsr str_copy_this
        bcc :+
        rts
:
        jsr span_get_res
        ; first pointer zpPtr, last pointer zpC
        lda zpA
        sta zpPtr
        lda zpA+1
        sta zpPtr+1
        lda zpCount
        ora zpCount+1
        beq hr_done
        lda zpA
        clc
        adc zpCount
        sta zpC
        lda zpA+1
        adc zpCount+1
        sta zpC+1
        ; last = end - 1
        lda zpC
        bne :+
        dec zpC+1
:       dec zpC
hr_loop:
        ; while first < last
        lda zpPtr+1
        cmp zpC+1
        bcc hr_swap
        bne hr_done
        lda zpPtr
        cmp zpC
        bcc :+
        rts
:
hr_swap:
        ldy #0
        lda (zpPtr),y
        sta zpTmp
        lda (zpC),y
        sta (zpPtr),y
        lda zpTmp
        sta (zpC),y
        PTR_INC zpPtr
        ; decrement zpC
        lda zpC
        bne :+
        dec zpC+1
:       dec zpC
        jmp hr_loop
hr_done:
        rts

h_string_length:
        jsr span_get_this
        lda zpCount
        sta zpE
        lda zpCount+1
        sta zpE+1
        jmp int_result

h_string_get:
        jsr int_arg
        bcc :+
        rts
:
        jsr span_get_this
        lda zpF+1
        cmp zpCount+1
        bcc hg_ok
        bne hg_range
        lda zpF
        cmp zpCount
        bcs hg_range
hg_ok:
        lda zpA
        clc
        adc zpF
        sta zpPtr
        lda zpA+1
        adc zpF+1
        sta zpPtr+1
        ldy #0
        lda (zpPtr),y
        sta zpE
        lda #0
        sta zpE+1
        jsr int_result
hg_done:
        rts
hg_range:
        jmp error_index_range

h_string_tostring:
        lda zpThis
        sta zpResult
        lda zpThis+1
        sta zpResult+1
        rts
