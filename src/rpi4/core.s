// OZone4 - Raspberry Pi 4 AArch64 core: heap, objects, evaluator and shell.

.arch armv8-a
.include "defs.inc"

.text
.global core_init, shell_run
.global cell_heap, data_heap, msg_len, msg_buf, num_buf
.global null_obj, bool_true_obj, bool_false_obj
.global obj_new, data_alloc, make_object_span, make_string, make_string_z
.global make_int16, make_error, make_error_z, make_list, list_add
.global msg_clear, msg_append_bytes, msg_append_z, msg_append_char, msg_finish
.global error_arg_missing, error_arg_type, error_index_range
.global error_divide_zero, error_overflow, error_literal_overflow
.global error_syntax, error_too_deep, error_out_of_memory, error_message_z
.global int_to_dec, str_to_int16, get_arg, is_error, call_tostring
.global find_method, class_find, class_object, mem_eq
.global build_device_list, make_string_len
.global str_Tostring, str_GetClass, str_Create, str_GetSize, str_Get
.global int16_value, string_value

core_init:
        stp     x29, x30, [sp, #-16]!
        ldr     x0, =CELLBASE
        ldr     x1, =cell_heap
        str     x0, [x1]
        ldr     x0, =DATABASE
        ldr     x1, =data_heap
        str     x0, [x1]
        bl      classes_initialize
        bl      pi_devices_init
        ldp     x29, x30, [sp], #16
        ret

// ---------------------------------------------------------------
// x0 = class descriptor.  Returns x0 = new zeroed object.
obj_new:
        ldr     x1, =cell_heap
        ldr     x2, [x1]
        add     x3, x2, #OBJ_SIZE
        str     x3, [x1]
        str     x0, [x2, #OBJ_CLASS]
        str     xzr, [x2, #OBJ_DATA]
        str     xzr, [x2, #OBJ_LEN]
        str     xzr, [x2, #OBJ_AUX]
        mov     x0, x2
        ret

// x0 = size in bytes.  Returns x0 = zeroed/aligned memory.
data_alloc:
        ldr     x1, =data_heap
        ldr     x2, [x1]
        add     x3, x2, x0
        add     x3, x3, #7
        bic     x3, x3, #7
        str     x3, [x1]
        mov     x0, x2
        sub     x4, x3, x2
2:      cbz     x4, 3f
        sub     x4, x4, #8
        str     xzr, [x0, x4]
        b       2b
3:      ret

// x0 = class, x1 = data ptr, x2 = len.  Returns x0 = object.
make_object_span:
        stp     x29, x30, [sp, #-32]!
        stp     x19, x20, [sp, #16]
        mov     x19, x1
        mov     x20, x2
        bl      obj_new
        str     x19, [x0, #OBJ_DATA]
        str     x20, [x0, #OBJ_LEN]
        ldp     x19, x20, [sp, #16]
        ldp     x29, x30, [sp], #32
        ret

// x0 = bytes ptr, x1 = length.  Returns x0 = String object.
make_string:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x0, x20
        bl      data_alloc
        mov     x21, x0
        mov     x2, #0
1:      cmp     x2, x20
        b.hs    2f
        ldrb    w3, [x19, x2]
        strb    w3, [x21, x2]
        add     x2, x2, #1
        b       1b
2:      ldr     x0, =string_class
        mov     x1, x21
        mov     x22, x20
        mov     x2, x22
        bl      make_object_span
        RESTORE_ALL

make_string_len:
        b       make_string

// x0 = zero-terminated bytes ptr.  Returns x0 = String object.
make_string_z:
        PROLOG
        mov     x19, x0
        mov     x1, #0
1:      ldrb    w2, [x19, x1]
        cbz     w2, 2f
        add     x1, x1, #1
        b       1b
2:      mov     x0, x19
        bl      make_string
        EPILOG

// x0 = signed value.  Returns x0 = Integer16 object.
make_int16:
        stp     x29, x30, [sp, #-32]!
        stp     x19, x20, [sp, #16]
        mov     w19, w0
        mov     x0, #4
        bl      data_alloc
        mov     x20, x0
        str     w19, [x20]
        ldr     x0, =integer16_class
        mov     x1, x20
        mov     x2, #4
        bl      make_object_span
        ldp     x19, x20, [sp, #16]
        ldp     x29, x30, [sp], #32
        ret

// x0 = message ptr, x1 = length.  Returns x0 = Error object.
make_error:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        add     x0, x20, #1
        bl      data_alloc
        mov     x21, x0
        mov     x2, #0
1:      cmp     x2, x20
        b.hs    2f
        ldrb    w3, [x19, x2]
        strb    w3, [x21, x2]
        add     x2, x2, #1
        b       1b
2:      strb    wzr, [x21, x20]
        ldr     x0, =error_class
        mov     x1, x21
        mov     x2, x20
        bl      make_object_span
        RESTORE_ALL

// x0 = zero-terminated message ptr.  Returns x0 = Error object.
make_error_z:
        PROLOG
        mov     x19, x0
        mov     x1, #0
1:      ldrb    w2, [x19, x1]
        cbz     w2, 2f
        add     x1, x1, #1
        b       1b
2:      mov     x0, x19
        bl      make_error
        EPILOG

// x0 = capacity.  Returns x0 = ObjectList object.
make_list:
        stp     x29, x30, [sp, #-32]!
        stp     x19, x20, [sp, #16]
        mov     x19, x0
        cmp     x19, #0
        b.ge    1f
        mov     x19, #8
1:      lsl     x0, x19, #3
        bl      data_alloc
        mov     x20, x0
        ldr     x0, =objectlist_class
        mov     x1, x20
        mov     x2, #0
        bl      make_object_span
        str     x19, [x0, #OBJ_AUX]
        ldp     x19, x20, [sp, #16]
        ldp     x29, x30, [sp], #32
        ret

// x0 = list, x1 = object.  Adds, growing when full.  Returns x0 = list.
list_add:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        ldr     x21, [x19, #OBJ_LEN]
        lsr     x21, x21, #3              // count
        ldr     x22, [x19, #OBJ_AUX]      // capacity
        cmp     x21, x22
        b.lo    3f
        cmp     x22, #8
        b.hs    1f
        mov     x22, #8
        b       2f
1:      lsl     x22, x22, #1
2:      lsl     x0, x22, #3
        bl      data_alloc
        mov     x23, x0
        ldr     x2, [x19, #OBJ_DATA]
        mov     x3, #0
21:     cmp     x3, x21
        b.hs    22f
        ldr     x0, [x2, x3, lsl #3]
        str     x0, [x23, x3, lsl #3]
        add     x3, x3, #1
        b       21b
22:     str     x23, [x19, #OBJ_DATA]
        str     x22, [x19, #OBJ_AUX]
3:      ldr     x2, [x19, #OBJ_DATA]
        str     x20, [x2, x21, lsl #3]
        add     x21, x21, #1
        lsl     x21, x21, #3
        str     x21, [x19, #OBJ_LEN]
        mov     x0, x19
        RESTORE_ALL

// ---------------------------------------------------------------
// Message buffer helpers.
msg_clear:
        ldr     x0, =msg_len
        str     xzr, [x0]
        ret

// x0 = bytes, x1 = len
msg_append_bytes:
        stp     x29, x30, [sp, #-16]!
        mov     x4, #0
        ldr     x5, =msg_len
        ldr     x6, [x5]
        ldr     x7, =msg_buf
1:      cmp     x4, x1
        b.hs    2f
        ldrb    w3, [x0, x4]
        add     x8, x7, x6
        strb    w3, [x8]
        add     x6, x6, #1
        add     x4, x4, #1
        b       1b
2:      str     x6, [x5]
        ldp     x29, x30, [sp], #16
        ret

// x0 = zero-terminated bytes
msg_append_z:
        PROLOG
        mov     x19, x0
        mov     x1, #0
1:      ldrb    w2, [x19, x1]
        cbz     w2, 2f
        add     x1, x1, #1
        b       1b
2:      mov     x0, x19
        bl      msg_append_bytes
        EPILOG

// x0 = character
msg_append_char:
        ldr     x1, =msg_len
        ldr     x2, [x1]
        ldr     x3, =msg_buf
        add     x3, x3, x2
        strb    w0, [x3]
        add     x2, x2, #1
        str     x2, [x1]
        ret

msg_finish:
        ldr     x0, =msg_buf
        ldr     x1, =msg_len
        ldr     x1, [x1]
        b       make_error

error_arg_missing:
        ldr     x0, =et_arg_missing
        b       make_error_z
error_arg_type:
        ldr     x0, =et_arg_type
        b       make_error_z
error_index_range:
        ldr     x0, =et_index_range
        b       make_error_z
error_divide_zero:
        ldr     x0, =et_divide_zero
        b       make_error_z
error_overflow:
        PROLOG
        bl      msg_clear
        ldr     x0, =et_overflow
        bl      msg_append_z
        ldr     x0, =cur_m_name
        ldr     x0, [x0]
        ldr     x1, =cur_m_len
        ldr     x1, [x1]
        bl      msg_append_bytes
        bl      msg_finish
        EPILOG
error_literal_overflow:
        ldr     x0, =et_literal_overflow
        b       make_error_z
error_syntax:
        ldr     x0, =et_syntax
        b       make_error_z
error_too_deep:
        ldr     x0, =et_too_deep
        b       make_error_z
error_out_of_memory:
        ldr     x0, =et_oom
        b       make_error_z

error_message_z:
        b       make_error_z

// x0 = name ptr, x1 = name len.  Unknown class "Name".
error_unknown_class:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        bl      msg_clear
        ldr     x0, =et_unknown_class
        bl      msg_append_z
        mov     x0, #'"'
        bl      msg_append_char
        mov     x0, x19
        mov     x1, x20
        bl      msg_append_bytes
        mov     x0, #'"'
        bl      msg_append_char
        bl      msg_finish
        RESTORE_ALL

// x0 = class descriptor, x1 = method name ptr, x2 = method name len.
error_no_method:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, x2
        bl      msg_clear
        ldr     x0, [x19, #CD_NAME]
        ldr     x1, [x19, #CD_NAMELEN]
        bl      msg_append_bytes
        ldr     x0, =et_no_method
        bl      msg_append_z
        mov     x0, #'"'
        bl      msg_append_char
        mov     x0, x20
        mov     x1, x21
        bl      msg_append_bytes
        mov     x0, #'"'
        bl      msg_append_char
        bl      msg_finish
        RESTORE_ALL

// x0 = object.  Returns x0 = 1 when Error, else 0.
is_error:
        ldr     x1, [x0, #OBJ_CLASS]
        ldr     x2, =error_class
        cmp     x1, x2
        cset    x0, eq
        ret

// x0 = index, x1 = argc, x2 = args.  Returns x0 = object or 0.
get_arg:
        cmp     x0, x1
        b.hs    1f
        ldr     x0, [x2, x0, lsl #3]
        ret
1:      mov     x0, #0
        ret

// x0 = Integer16 object.  Returns x0 = signed value, x1 = 1 if valid.
int16_value:
        ldr     x2, [x0, #OBJ_CLASS]
        ldr     x3, =integer16_class
        cmp     x2, x3
        b.ne    1f
        ldr     x2, [x0, #OBJ_DATA]
        cbz     x2, 1f
        ldr     w0, [x2]
        sxtw    x0, w0
        mov     x1, #1
        ret
1:      mov     x0, #0
        mov     x1, #0
        ret

// x0 = String object.  Returns x0 = data ptr, x1 = len, x2 = 1 if valid.
string_value:
        ldr     x3, [x0, #OBJ_CLASS]
        ldr     x4, =string_class
        cmp     x3, x4
        b.ne    1f
        ldr     x1, [x0, #OBJ_LEN]
        ldr     x0, [x0, #OBJ_DATA]
        mov     x2, #1
        ret
1:      mov     x0, #0
        mov     x1, #0
        mov     x2, #0
        ret

// x0 = signed value.  Returns x0 = decimal string ptr in num_buf, x1 = len.
int_to_dec:
        SAVE_ALL
        ldr     x19, =num_buf
        mov     x20, #0                   // negative flag
        cmp     x0, #0
        b.ge    1f
        mov     x20, #1
        neg     x0, x0
1:      mov     x21, #0                   // digit count
        cbnz    x0, 2f
        mov     w2, #'0'
        strb    w2, [x19]
        mov     x21, #1
        b       4f
2:      mov     x22, #10
3:      sdiv    x23, x0, x22
        msub    x24, x23, x22, x0          // remainder
        add     x24, x24, #'0'
        strb    w24, [x19, x21]
        add     x21, x21, #1
        mov     x0, x23
        cbnz    x0, 3b
        // reverse digits in place
        mov     x1, #0
        sub     x2, x21, #1
33:     cmp     x1, x2
        b.ge    4f
        ldrb    w3, [x19, x1]
        ldrb    w4, [x19, x2]
        strb    w4, [x19, x1]
        strb    w3, [x19, x2]
        add     x1, x1, #1
        sub     x2, x2, #1
        b       33b
4:      cbz     x20, 5f
        // shift right one and put minus in front
        mov     x1, x21
41:     subs    x2, x1, #1
        b.lt    42f
        ldrb    w3, [x19, x2]
        add     x4, x2, #1
        strb    w3, [x19, x4]
        mov     x1, x2
        b       41b
42:     mov     w3, #'-'
        strb    w3, [x19]
        add     x21, x21, #1
5:      mov     x0, x19
        mov     x1, x21
        RESTORE_ALL

// x0 = bytes ptr, x1 = len.  Returns x0 = value, x1 = 1 on success.
str_to_int16:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, #0                   // value
        mov     x22, #0                   // negative
        mov     x23, #0                   // index
        cbz     x20, sti_bad
        ldrb    w0, [x19]
        cmp     w0, #'-'
        b.ne    1f
        mov     x22, #1
        mov     x23, #1
1:      mov     x24, x23                  // digit count
2:      cmp     x23, x20
        b.hs    4f
        ldrb    w0, [x19, x23]
        sub     x1, x0, #'0'
        cmp     x1, #9
        b.hi    sti_bad
        mov     x2, #10
        mul     x21, x21, x2
        add     x21, x21, x1
        ldr     x2, =40000
        cmp     x21, x2
        b.hi    sti_bad
        add     x23, x23, #1
        b       2b
4:      cmp     x23, x24
        b.eq    sti_bad
        cbz     x23, sti_bad
        cbnz    x22, 5f
        ldr     x2, =32767
        cmp     x21, x2
        b.hi    sti_bad
        mov     x0, x21
        mov     x1, #1
        RESTORE_ALL
5:      cmp     x21, #32768
        b.hi    sti_bad
        neg     x0, x21
        mov     x1, #1
        RESTORE_ALL
sti_bad:
        mov     x0, #0
        mov     x1, #0
        RESTORE_ALL

// ---------------------------------------------------------------
// Lookup helpers.
// x0 = bytes a, x1 = bytes b, x2 = len.  Returns x0 = 1 on equal.
mem_eq:
        mov     x3, #0
1:      cmp     x3, x2
        b.hs    2f
        ldrb    w4, [x0, x3]
        ldrb    w5, [x1, x3]
        cmp     w4, w5
        b.ne    3f
        add     x3, x3, #1
        b       1b
2:      mov     x0, #1
        ret
3:      mov     x0, #0
        ret

// x0 = class descriptor.  Returns x0 = Class object.
class_object:
        ldr     x0, [x0, #CD_OBJ]
        ret

// x0 = name ptr, x1 = len.  Returns x0 = class descriptor or 0.
class_find:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        ldr     x21, =class_list
1:      ldr     x22, [x21], #8
        cbz     x22, 2f
        ldr     x0, [x22, #CD_NAMELEN]
        cmp     x0, x20
        b.ne    1b
        ldr     x0, [x22, #CD_NAME]
        mov     x1, x19
        mov     x2, x20
        bl      mem_eq
        cbz     x0, 1b
        mov     x0, x22
        RESTORE_ALL
2:      mov     x0, #0
        RESTORE_ALL

// x0 = class desc, x1 = 0 instance / 1 static, x2 = name ptr, x3 = name len.
// Returns x0 = handler or 0.
find_method:
        SAVE_ALL
        mov     x19, x0                   // class desc
        mov     x20, x1                   // static flag
        mov     x21, x2                   // name ptr
        mov     x22, x3                   // name len
fm_class:
        cbz     x19, fm_none
        cbnz    x20, 1f
        ldr     x23, [x19, #CD_IMETH]
        b       2f
1:      ldr     x23, [x19, #CD_SMETH]
2:      cbz     x23, fm_parent
fm_entry:
        ldr     x24, [x23, #ME_NAME]
        cbz     x24, fm_parent
        ldr     x25, [x23, #ME_LEN]
        cmp     x25, x22
        b.ne    fm_next
        mov     x0, x24
        mov     x1, x21
        mov     x2, x22
        bl      mem_eq
        cbz     x0, fm_next
        ldr     x0, [x23, #ME_FUNC]
        RESTORE_ALL
fm_next:
        add     x23, x23, #ME_SIZE
        b       fm_entry
fm_parent:
        ldr     x19, [x19, #CD_PARENT]
        b       fm_class
fm_none:
        mov     x0, #0
        RESTORE_ALL

// Call the ToString method of the object in x0.  Returns x0 = String or Error.
call_tostring:
        PROLOG
        mov     x19, x0
        ldr     x0, [x19, #OBJ_CLASS]
        mov     x1, #0
        ldr     x2, =str_Tostring
        mov     x3, #8
        bl      find_method
        cbz     x0, 1f
        mov     x9, x0
        mov     x0, x19
        mov     x1, #0
        mov     x2, #0
        blr     x9
        EPILOG
1:      ldr     x0, [x19, #OBJ_CLASS]
        ldr     x1, =str_Tostring
        mov     x2, #8
        bl      error_no_method
        EPILOG

// ---------------------------------------------------------------
// Evaluator.
.global evaluate_line
evaluate_line:
        PROLOG
        ldr     x0, =line_buf
        ldr     x1, =parse_ptr
        str     x0, [x1]
        ldr     x1, =eval_depth
        str     xzr, [x1]
        bl      skip_spaces
        bl      peek
        cbz     w0, el_empty
        bl      eval_chain
        EPILOG
el_empty:
        bl      error_syntax
        EPILOG

skip_spaces:
        PROLOG
1:      bl      peek
        cmp     w0, #' '
        b.ne    2f
        ldr     x4, =parse_ptr
        ldr     x1, [x4]
        add     x1, x1, #1
        str     x1, [x4]
        b       1b
2:      EPILOG

peek:
        ldr     x1, =parse_ptr
        ldr     x1, [x1]
        ldrb    w0, [x1]
        ret

// Returns x0 = start ptr, x1 = length, x2 = 1 if a name was read.
parse_name:
        PROLOG
        ldr     x4, =parse_ptr
        ldr     x5, [x4]                  // start
        mov     x6, #0                    // length
1:      ldr     x0, [x4]
        ldrb    w0, [x0]
        cmp     w0, #'0'
        b.lo    2f
        cmp     w0, #'9'
        b.ls    3f
2:      cmp     w0, #'A'
        b.lo    4f
        cmp     w0, #'Z'
        b.ls    3f
        cmp     w0, #'a'
        b.lo    4f
        cmp     w0, #'z'
        b.hi    4f
3:      ldr     x1, [x4]
        add     x1, x1, #1
        str     x1, [x4]
        add     x6, x6, #1
        b       1b
4:      mov     x0, x5
        mov     x1, x6
        cmp     x6, #0
        cset    x2, ne
        EPILOG

// Parse optional "(arg,arg,...)" into x0 = args base.
// Returns x0 = argc (>=0), x1 = error object or 0.
parse_arglist:
        SAVE_ALL
        mov     x19, x0                   // args base
        mov     x20, #0                   // count
        bl      skip_spaces
        bl      peek
        cmp     w0, #'('
        b.ne    pa_done
        ldr     x21, =parse_ptr
        ldr     x1, [x21]
        add     x1, x1, #1
        str     x1, [x21]
pa_loop:
        bl      skip_spaces
        bl      peek
        cmp     w0, #')'
        b.eq    pa_close
        cbz     w0, pa_syntax
        cmp     x20, #8
        b.hs    pa_deep
        bl      eval_chain
        mov     x22, x0
        bl      is_error
        cbnz    x0, pa_err_result
        str     x22, [x19, x20, lsl #3]
        add     x20, x20, #1
        bl      skip_spaces
        bl      peek
        cmp     w0, #','
        b.eq    pa_comma
        cmp     w0, #')'
        b.eq    pa_close
        b       pa_syntax
pa_comma:
        ldr     x21, =parse_ptr
        ldr     x1, [x21]
        add     x1, x1, #1
        str     x1, [x21]
        b       pa_loop
pa_close:
        ldr     x21, =parse_ptr
        ldr     x1, [x21]
        add     x1, x1, #1
        str     x1, [x21]
pa_done:
        mov     x0, x20
        mov     x1, #0
        RESTORE_ALL
pa_err_result:
        mov     x0, x20
        mov     x1, x22
        RESTORE_ALL
pa_syntax:
        bl      error_syntax
        mov     x1, x0
        mov     x0, #0
        RESTORE_ALL
pa_deep:
        bl      error_too_deep
        mov     x1, x0
        mov     x0, #0
        RESTORE_ALL

// Evaluate one literal or chain expression.  Returns x0 = object.
eval_chain:
        SAVE_ALL
        sub     sp, sp, #80
        mov     x22, sp                   // args base
        ldr     x26, =eval_depth
        ldr     x0, [x26]
        cmp     x0, #16
        b.hs    ec_deep
        add     x0, x0, #1
        str     x0, [x26]
        bl      skip_spaces
        bl      peek
        cmp     w0, #'"'
        b.eq    ec_string
        cmp     w0, #'-'
        b.eq    ec_number
        cmp     w0, #'0'
        b.lo    ec_name_start
        cmp     w0, #'9'
        b.ls    ec_number
ec_name_start:
        bl      parse_name
        cbz     x2, ec_syntax
        mov     x19, x0                   // name ptr
        mov     x20, x1                   // name len
        // "null" literal?
        cmp     x20, #4
        b.ne    ec_false_check
        mov     x0, x19
        ldr     x1, =kw_null
        mov     x2, #4
        bl      mem_eq
        cbz     x0, ec_true_check
        ldr     x19, =null_obj
        ldr     x19, [x19]
        b       ec_chain_loop
ec_true_check:
        cmp     x20, #4
        b.ne    ec_false_check
        mov     x0, x19
        ldr     x1, =kw_true
        mov     x2, #4
        bl      mem_eq
        cbz     x0, ec_false_check
        ldr     x19, =bool_true_obj
        ldr     x19, [x19]
        b       ec_chain_loop
ec_false_check:
        mov     x0, x19
        ldr     x1, =kw_false
        mov     x2, #5
        bl      mem_eq
        cbz     x0, ec_class_start
        ldr     x19, =bool_false_obj
        ldr     x19, [x19]
        b       ec_chain_loop
ec_class_start:
        mov     x0, x19
        mov     x1, x20
        bl      class_find
        cbz     x0, ec_unknown_class
        mov     x19, x0                   // class desc
        bl      skip_spaces
        bl      peek
        cmp     w0, #'.'
        b.ne    ec_syntax
        ldr     x24, =parse_ptr
        ldr     x1, [x24]
        add     x1, x1, #1
        str     x1, [x24]
        bl      skip_spaces
        bl      parse_name
        cbz     x2, ec_syntax
        mov     x20, x0                   // method name ptr
        mov     x21, x1                   // method name len
        mov     x0, x22
        bl      parse_arglist
        cbnz    x1, ec_return_error_r1
        mov     x23, x0                   // argc
        mov     x0, x19
        mov     x1, #1                    // static
        mov     x2, x20
        mov     x3, x21
        bl      find_method
        cbz     x0, ec_no_method_class
        mov     x24, x0                   // handler
        ldr     x25, =cur_m_name
        str     x20, [x25]
        ldr     x25, =cur_m_len
        str     x21, [x25]
        mov     x0, x19
        bl      class_object
        mov     x1, x23
        mov     x2, x22
        blr     x24
        mov     x19, x0
        b       ec_chain_loop
ec_unknown_class:
        mov     x0, x19
        mov     x1, x20
        bl      error_unknown_class
        b       ec_return_r0
ec_no_method_class:
        mov     x0, x19
        mov     x1, x20
        mov     x2, x21
        bl      error_no_method
        b       ec_return_r0
ec_string:
        bl      parse_string_literal
        mov     x19, x0
        b       ec_chain_loop
ec_number:
        bl      parse_number
        cbnz    x1, ec_number_error
        mov     x19, x0
        b       ec_chain_loop
ec_number_error:
        mov     x0, x1
        b       ec_return_r0
ec_syntax:
        bl      error_syntax
        b       ec_return_r0
ec_deep:
        bl      error_too_deep
        mov     x19, x0
        add     sp, sp, #80
        RESTORE_ALL
ec_chain_loop:
        bl      skip_spaces
        bl      peek
        cbz     w0, ec_done
        cmp     w0, #','
        b.eq    ec_done
        cmp     w0, #')'
        b.eq    ec_done
        cmp     w0, #'.'
        b.ne    ec_syntax
        ldr     x24, =parse_ptr
        ldr     x1, [x24]
        add     x1, x1, #1
        str     x1, [x24]
        bl      skip_spaces
        bl      parse_name
        cbz     x2, ec_syntax
        mov     x20, x0
        mov     x21, x1
        mov     x0, x22
        bl      parse_arglist
        cbnz    x1, ec_return_error_r1
        mov     x23, x0
        ldr     x0, [x19, #OBJ_CLASS]
        mov     x1, #0                    // instance
        mov     x2, x20
        mov     x3, x21
        bl      find_method
        cbz     x0, ec_no_method_inst
        mov     x24, x0
        ldr     x25, =cur_m_name
        str     x20, [x25]
        ldr     x25, =cur_m_len
        str     x21, [x25]
        mov     x0, x19
        mov     x1, x23
        mov     x2, x22
        blr     x24
        mov     x19, x0
        bl      is_error
        cbnz    x0, ec_done
        b       ec_chain_loop
ec_no_method_inst:
        ldr     x0, [x19, #OBJ_CLASS]
        mov     x1, x20
        mov     x2, x21
        bl      error_no_method
        b       ec_return_r0
ec_error_from_r1:
        mov     x0, x1
ec_return_error_r1:
        mov     x0, x1
        b       ec_return_r0
ec_return_r0:
        mov     x19, x0
ec_done:
        ldr     x26, =eval_depth
        ldr     x0, [x26]
        sub     x0, x0, #1
        str     x0, [x26]
        mov     x0, x19
        add     sp, sp, #80
        RESTORE_ALL

parse_string_literal:
        SAVE_ALL
        ldr     x19, =parse_ptr
        ldr     x20, [x19]
        add     x20, x20, #1              // skip opening quote
        mov     x21, x20                  // start
        mov     x1, #0                    // length
1:      ldrb    w0, [x20]
        cmp     w0, #'"'
        b.eq    2f
        cbz     w0, 3f
        add     x20, x20, #1
        add     x1, x1, #1
        b       1b
2:      add     x20, x20, #1
        str     x20, [x19]
        mov     x0, x21
        bl      make_string
        RESTORE_ALL
3:      bl      error_syntax
        RESTORE_ALL

// Number literal: returns x0 = Integer16, x1 = 0 normal; on error x0/x1.
parse_number:
        SAVE_ALL
        ldr     x19, =parse_ptr
        ldr     x20, [x19]                // start
        mov     x21, x20
1:      ldrb    w0, [x21]
        cmp     w0, #'-'
        b.eq    2f
        cmp     w0, #'0'
        b.lo    3f
        cmp     w0, #'9'
        b.hi    3f
2:      add     x21, x21, #1
        b       1b
3:      sub     x1, x21, x20              // len
        mov     x0, x20
        mov     x22, x1
        str     x21, [x19]
        cbz     x22, pn_syntax
        ldrb    w3, [x0]
        cmp     w3, #'-'
        b.ne    4f
        cmp     x22, #1
        b.eq    pn_syntax
4:      mov     x1, x22
        bl      str_to_int16
        cbz     x1, pn_overflow
        bl      make_int16
        mov     x1, #0
        RESTORE_ALL
pn_syntax:
        bl      error_syntax
        mov     x1, x0
        RESTORE_ALL
pn_overflow:
        bl      error_literal_overflow
        mov     x1, x0
        RESTORE_ALL

// ---------------------------------------------------------------
// Shell and line editor.
.global shell_run
shell_run:
        PROLOG
        bl      new_prompt
shell_loop:
        bl      platform_keyboard_poll
        cmp     w0, #KEY_NONE
        b.eq    shell_loop
        cmp     w0, #13
        b.eq    shell_enter
        cmp     w0, #0x7f
        b.eq    shell_delete
        cmp     w0, #0x08
        b.eq    shell_delete
        cmp     w0, #KEY_UP
        b.eq    shell_up
        cmp     w0, #KEY_UP_FWD
        b.eq    shell_down
        cmp     w0, #KEY_STOP
        b.eq    shell_stop
        cmp     w0, #9
        b.ne    shell_not_tab
        bl      shell_tab
        b       shell_loop
shell_not_tab:
        cmp     w0, #0x20
        b.lo    shell_loop
        cmp     w0, #0x7e
        b.hi    shell_loop
        mov     x19, x0
        ldr     x1, =line_len
        ldr     x2, [x1]
        cmp     x2, #LINEMAX
        b.hs    shell_loop
        ldr     x3, =line_buf
        strb    w19, [x3, x2]
        add     x2, x2, #1
        str     x2, [x1]
        strb    wzr, [x3, x2]
        ldr     x0, =hist_sel
        str     xzr, [x0]
        ldr     x0, =m_tab_len
        str     xzr, [x0]
        ldr     x0, =c_tab_len
        str     xzr, [x0]
        mov     w0, w19
        bl      console_write
        b       shell_loop
shell_delete:
        ldr     x19, =line_len
        ldr     x0, [x19]
        cbz     x0, shell_loop
        sub     x0, x0, #1
        str     x0, [x19]
        ldr     x1, =line_buf
        strb    wzr, [x1, x0]
        ldr     x0, =hist_sel
        str     xzr, [x0]
        ldr     x0, =m_tab_len
        str     xzr, [x0]
        ldr     x0, =c_tab_len
        str     xzr, [x0]
        bl      console_backspace
        b       shell_loop
shell_stop:
        bl      gfx_disable
        b       shell_loop
shell_up:
        ldr     x0, =m_tab_len
        str     xzr, [x0]
        ldr     x0, =c_tab_len
        str     xzr, [x0]
        bl      history_older
        b       shell_loop
shell_down:
        ldr     x0, =m_tab_len
        str     xzr, [x0]
        ldr     x0, =c_tab_len
        str     xzr, [x0]
        bl      history_newer
        b       shell_loop
shell_enter:
        mov     w0, #13
        bl      console_write
        bl      history_add
        ldr     x1, =line_len
        ldr     x2, [x1]
        ldr     x3, =line_buf
        strb    wzr, [x3, x2]
        bl      evaluate_line
        mov     x19, x0
        bl      print_result
        cbz     x0, shell_enter_no_cr
        mov     w0, #13
        bl      console_write
shell_enter_no_cr:
        bl      new_prompt
        b       shell_loop

new_prompt:
        PROLOG
        ldr     x0, =line_len
        str     xzr, [x0]
        ldr     x0, =hist_sel
        str     xzr, [x0]
        ldr     x0, =m_tab_len
        str     xzr, [x0]
        ldr     x0, =c_tab_len
        str     xzr, [x0]
        ldr     x0, =line_buf
        strb    wzr, [x0]
        mov     w0, #'>'
        bl      console_write
        EPILOG

// Print the result object.  Returns x0 = 1 if shell should write CR,
// 0 if array elements already end in CR.
.global print_result, print_bytes_raw, is_array_obj
print_result:
        SAVE_ALL
        mov     x19, x0
        bl      is_array_obj
        cbz     x0, pr_scalar
        ldr     x0, [x19, #OBJ_CLASS]
        ldr     x1, =bytearray_class
        cmp     x0, x1
        b.ne    pr_array
        ldr     x20, [x19, #OBJ_DATA]
        ldr     x21, [x19, #OBJ_LEN]
        mov     x22, #0
1:      cmp     x22, x21
        b.hs    pr_array_done
        ldrb    w0, [x20, x22]
        bl      int_to_dec
        bl      print_bytes_raw
        mov     w0, #13
        bl      console_write
        add     x22, x22, #1
        b       1b
pr_array:
        ldr     x20, [x19, #OBJ_DATA]
        ldr     x21, [x19, #OBJ_LEN]
        lsr     x21, x21, #3
        mov     x22, #0
2:      cmp     x22, x21
        b.hs    pr_array_done
        ldr     x23, [x20, x22, lsl #3]
        cbnz    x23, pr_null_elem
        ldr     x23, =null_obj
        ldr     x23, [x23]
pr_null_elem:
        mov     x0, x23
        bl      call_tostring
        mov     x23, x0
        bl      is_error
        cbnz    x0, 3f
        ldr     x0, [x23, #OBJ_DATA]
        ldr     x1, [x23, #OBJ_LEN]
        bl      print_bytes_raw
3:      mov     w0, #13
        bl      console_write
        add     x22, x22, #1
        b       2b
pr_array_done:
        mov     x0, #0
        RESTORE_ALL
pr_scalar:
        mov     x0, x19
        bl      call_tostring
        mov     x19, x0
        bl      is_error
4:      ldr     x0, [x19, #OBJ_DATA]
        ldr     x1, [x19, #OBJ_LEN]
        bl      print_bytes_raw
        mov     x0, #1
        RESTORE_ALL

print_bytes_raw:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, #0
1:      cmp     x21, x20
        b.hs    2f
        ldrb    w0, [x19, x21]
        bl      console_write
        add     x21, x21, #1
        b       1b
2:      RESTORE_ALL

// x0 = object.  Returns x0 = 1 when its class is Array or a child.
is_array_obj:
        ldr     x4, [x0, #OBJ_CLASS]
        ldr     x5, =array_class
1:      cbz     x4, 2f
        cmp     x4, x5
        b.eq    3f
        ldr     x4, [x4, #CD_PARENT]
        b       1b
2:      mov     x0, #0
        ret
3:      mov     x0, #1
        ret

// ---------------------------------------------------------------
// History (8 entries of 128 bytes: length byte + text).
history_slot:
        ldr     x1, =hist_buf
        lsl     x0, x0, #7
        add     x0, x1, x0
        ret

history_add:
        SAVE_ALL
        ldr     x19, =line_len
        ldr     x0, [x19]
        cbz     x0, ha_done
        ldr     x20, =hist_count
        ldr     x1, [x20]
        cmp     x1, #8
        b.hs    ha_shift
        b       ha_store
ha_shift:
        ldr     x2, =hist_buf
        mov     x3, #0
21:     cmp     x3, #896
        b.hs    22f
        add     x4, x2, x3
        ldrb    w5, [x4, #128]
        strb    w5, [x4]
        add     x3, x3, #1
        b       21b
22:     ldr     x20, =hist_count
        mov     x1, #7
        str     x1, [x20]
ha_store:
        ldr     x20, =hist_count
        ldr     x0, [x20]
        bl      history_slot
        mov     x21, x0
        ldr     x22, =line_len
        ldr     x1, [x22]
        strb    w1, [x21]
        add     x21, x21, #1
        ldr     x2, =line_buf
        mov     x3, #0
3:      cmp     x3, x1
        b.hs    4f
        ldrb    w0, [x2, x3]
        strb    w0, [x21, x3]
        add     x3, x3, #1
        b       3b
4:      ldr     x20, =hist_count
        ldr     x0, [x20]
        add     x0, x0, #1
        str     x0, [x20]
ha_done:
        ldr     x0, =hist_sel
        str     xzr, [x0]
        RESTORE_ALL

history_older:
        PROLOG
        ldr     x19, =hist_sel
        ldr     x0, [x19]
        ldr     x20, =hist_count
        ldr     x1, [x20]
        cmp     x0, x1
        b.hs    1f
        add     x0, x0, #1
        str     x0, [x19]
        bl      history_show
1:      EPILOG

history_newer:
        PROLOG
        ldr     x19, =hist_sel
        ldr     x0, [x19]
        cbz     x0, 1f
        sub     x0, x0, #1
        str     x0, [x19]
        bl      history_show
1:      EPILOG

history_show:
        SAVE_ALL
        ldr     x19, =line_len
        ldr     x22, [x19]                // old line length for erase
        ldr     x0, =hist_sel
        ldr     x0, [x0]
        cbnz    x0, 1f
        str     xzr, [x19]
        ldr     x0, =line_buf
        strb    wzr, [x0]
        b       3f
1:      ldr     x1, =hist_count
        ldr     x1, [x1]
        sub     x0, x1, x0               // hist_count - hist_sel
        bl      history_slot
        mov     x20, x0
        ldrb    w21, [x20]
        add     x20, x20, #1
        str     x21, [x19]
        ldr     x19, =line_buf
        mov     x2, #0
2:      cmp     x2, x21
        b.hs    21f
        ldrb    w3, [x20, x2]
        strb    w3, [x19, x2]
        add     x2, x2, #1
        b       2b
21:     strb    wzr, [x19, x21]
3:      add     x20, x22, #1              // erase old prompt + line
31:     cbz     x20, 32f
        bl      console_backspace
        sub     x20, x20, #1
        b       31b
32:     mov     w0, #'>'
        bl      console_write
        ldr     x19, =line_buf
        ldr     x20, =line_len
        ldr     x20, [x20]
        mov     x21, #0
4:      cmp     x21, x20
        b.hs    5f
        ldrb    w0, [x19, x21]
        bl      console_write
        add     x21, x21, #1
        b       4b
5:      RESTORE_ALL

// ---------------------------------------------------------------
// Tab completion.
tab_redraw_inline:
        SAVE_ALL
        add     x20, x0, #1               // erase old line + prompt
1:      cbz     x20, 2f
        bl      console_backspace
        sub     x20, x20, #1
        b       1b
2:      mov     w0, #'>'
        bl      console_write
        ldr     x19, =line_buf
        ldr     x20, =line_len
        ldr     x20, [x20]
        mov     x21, #0
3:      cmp     x21, x20
        b.hs    4f
        ldrb    w0, [x19, x21]
        bl      console_write
        add     x21, x21, #1
        b       3b
4:      RESTORE_ALL

tab_fold:
        cmp     w0, #'a'
        b.lo    1f
        cmp     w0, #'z'
        b.hi    1f
        sub     w0, w0, #32
1:      ret

tab_is_name_char:
        cmp     w0, #'0'
        b.lo    1f
        cmp     w0, #'9'
        b.ls    2f
1:      cmp     w0, #'A'
        b.lo    3f
        cmp     w0, #'Z'
        b.ls    2f
        cmp     w0, #'a'
        b.lo    3f
        cmp     w0, #'z'
        b.hi    3f
2:      mov     w0, #1
        ret
3:      mov     w0, #0
        ret

// x0 = bytes, x1 = len.  Returns x0 = class desc or 0, x1 = index.
tab_find_class_exact:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        ldr     x21, =class_list
        mov     x22, #0
1:      ldr     x23, [x21], #8
        cbz     x23, 5f
        ldr     x24, [x23, #CD_NAMELEN]
        cmp     x24, x20
        b.ne    4f
        mov     x25, #0
2:      cmp     x25, x20
        b.hs    3f
        ldrb    w0, [x19, x25]
        bl      tab_fold
        mov     w26, w0
        ldr     x0, [x23, #CD_NAME]
        ldrb    w0, [x0, x25]
        bl      tab_fold
        cmp     w26, w0
        b.ne    4f
        add     x25, x25, #1
        b       2b
3:      mov     x0, x23
        mov     x1, x22
        RESTORE_ALL
4:      add     x22, x22, #1
        b       1b
5:      mov     x0, #0
        mov     x1, #0
        RESTORE_ALL

tab_class_count:
        ldr     x1, =class_list
        mov     x0, #0
1:      ldr     x2, [x1], #8
        cbz     x2, 2f
        add     x0, x0, #1
        b       1b
2:      ret

// x0 = method name ptr, x1 = len, x2 = prefix ptr, x3 = prefix len.
// Returns x0 = 1 when name starts with prefix, case-insensitive.
tab_method_match:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x2
        mov     x21, x3
        cmp     x1, x21
        b.lo    4f
        mov     x22, #0
1:      cmp     x22, x21
        b.hs    3f
        ldrb    w0, [x20, x22]
        bl      tab_fold
        mov     w23, w0
        ldrb    w0, [x19, x22]
        bl      tab_fold
        cmp     w23, w0
        b.ne    4f
        add     x22, x22, #1
        b       1b
3:      mov     x0, #1
        RESTORE_ALL
4:      mov     x0, #0
        RESTORE_ALL

// x0 = method table, x1 = prefix ptr, x2 = prefix len, x3 = target ordinal,
// x4 = pointer to match count.  Returns x0 = matching entry or 0.
tab_scan_table:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, x2
        mov     x22, x3
        mov     x23, x4
        cbz     x19, tst_none
1:      ldr     x0, [x19, #ME_NAME]
        cbz     x0, tst_none
        ldr     x1, [x19, #ME_LEN]
        mov     x2, x20
        mov     x3, x21
        bl      tab_method_match
        cbz     x0, tst_next
        ldr     x0, [x23]
        cmp     x0, x22
        b.eq    tst_found
        add     x0, x0, #1
        str     x0, [x23]
tst_next:
        add     x19, x19, #ME_SIZE
        b       1b
tst_found:
        ldr     x0, [x23]
        add     x0, x0, #1
        str     x0, [x23]
        mov     x0, x19
        RESTORE_ALL
tst_none:
        mov     x0, #0
        RESTORE_ALL

// Tab handling: list classes on an empty line, list static methods after
// "Class.", complete member names, or cycle class names.
shell_tab:
        SAVE_ALL
        ldr     x19, =line_len
        ldr     x20, [x19]
        cbnz    x20, st_member_check
        mov     w0, #13
        bl      console_write
        ldr     x21, =class_list
        mov     x22, #0
1:      ldr     x23, [x21], #8
        cbz     x23, 2f
        cbnz    x22, 11f
        b       12f
11:     mov     w0, #' '
        bl      console_write
12:     mov     x22, #1
        ldr     x0, [x23, #CD_NAME]
        ldr     x1, [x23, #CD_NAMELEN]
        bl      print_bytes_raw
        b       1b
2:      mov     w0, #13
        bl      console_write
        bl      new_prompt
        RESTORE_ALL
st_member_check:
        // If line ends in '.', list static methods when the receiver is a class.
        cmp     x20, #2
        b.lo    st_class_complete
        ldr     x21, =line_buf
        sub     x22, x20, #1
        ldrb    w0, [x21, x22]
        cmp     w0, #'.'
        b.ne    st_member_complete
        mov     x0, x21
        mov     x1, x22
        bl      tab_find_class_exact
        cbz     x0, st_member_complete
        mov     x23, x0
        mov     w0, #13
        bl      console_write
        ldr     x24, [x23, #CD_SMETH]
        cbz     x24, 4f
        mov     x25, #0
3:      ldr     x0, [x24, #ME_NAME]
        cbz     x0, 4f
        mov     w0, #' '
        bl      console_write
        ldr     x0, [x24, #ME_NAME]
        ldr     x1, [x24, #ME_LEN]
        bl      print_bytes_raw
        add     x24, x24, #ME_SIZE
        b       3b
4:      mov     w0, #13
        bl      console_write
        mov     w0, #'>'
        bl      console_write
        ldr     x21, =line_buf
        ldr     x20, =line_len
        ldr     x20, [x20]
        mov     x22, #0
41:     cmp     x22, x20
        b.hs    42f
        ldrb    w0, [x21, x22]
        bl      console_write
        add     x22, x22, #1
        b       41b
42:     RESTORE_ALL
st_member_complete:
        // Use saved member state when present; else parse the line once.
        ldr     x0, =m_tab_len
        ldr     x1, [x0]
        cbnz    x1, sm_have_state
        ldr     x21, =line_buf
        mov     x22, #0
5:      cmp     x22, x20
        b.hs    st_class_complete
        ldrb    w0, [x21, x22]
        cmp     w0, #'.'
        b.eq    6f
        add     x22, x22, #1
        b       5b
6:      sub     x23, x20, x22
        sub     x23, x23, #1
        cbz     x23, st_class_complete
        mov     x24, #0
7:      cmp     x24, x23
        b.hs    8f
        add     x25, x22, x24
        add     x25, x25, #1
        ldrb    w0, [x21, x25]
        bl      tab_is_name_char
        cbz     w0, st_class_complete
        add     x24, x24, #1
        b       7b
8:      ldr     x0, =m_tab_dot
        str     x22, [x0]
        ldr     x0, =m_tab_plen
        str     x23, [x0]
        ldr     x0, =line_buf
        mov     x1, x22
        bl      tab_find_class_exact
        cbnz    x0, sm_got_class
        ldr     x21, =line_buf
        ldrb    w0, [x21]
        cmp     w0, #'"'
        b.ne    sm_num
        sub     x2, x22, #1
        ldrb    w0, [x21, x2]
        cmp     w0, #'"'
        b.ne    sm_num
        ldr     x0, =string_class
        b       sm_got_cls
sm_num:
        ldrb    w0, [x21]
        cmp     w0, #'-'
        b.eq    sm_int
        sub     w0, w0, #'0'
        cmp     w0, #9
        b.hi    sm_unknown
sm_int: ldr     x0, =integer16_class
sm_got_cls:
        ldr     x1, =m_tab_cls
        str     x0, [x1]
        ldr     x1, =m_tab_mode
        mov     x2, #2
        str     x2, [x1]
        b       sm_start
sm_got_class:
        ldr     x1, =m_tab_cls
        str     x0, [x1]
        ldr     x1, =m_tab_mode
        mov     x2, #1
        str     x2, [x1]
sm_start:
        ldr     x0, =m_tab_len
        str     x23, [x0]
        ldr     x0, =m_tab_pos
        str     xzr, [x0]
sm_have_state:
        ldr     x0, =m_tab_dot
        ldr     x22, [x0]
        ldr     x0, =m_tab_plen
        ldr     x23, [x0]
        ldr     x0, =m_tab_pos
        ldr     x26, [x0]
        ldr     x0, =m_tab_cls
        ldr     x24, [x0]
        ldr     x0, =m_tab_mode
        ldr     x25, [x0]
        ldr     x27, =line_buf
        add     x27, x27, x22
        add     x27, x27, #1
        cmp     x25, #3
        b.eq    sm_unknown
        sub     sp, sp, #32
        str     xzr, [sp]
        cmp     x25, #1
        b.ne    sm_try_inst
        ldr     x0, [x24, #CD_SMETH]
        mov     x1, x27
        mov     x2, x23
        mov     x3, x26
        mov     x4, sp
        bl      tab_scan_table
        cbnz    x0, sm_found
sm_try_inst:
        ldr     x0, [x24, #CD_IMETH]
        mov     x1, x27
        mov     x2, x23
        mov     x3, x26
        mov     x4, sp
        bl      tab_scan_table
        cbnz    x0, sm_found
        cbz     x26, sm_fail_sp
        str     xzr, [sp]
        cmp     x25, #1
        b.ne    sm_retry_inst
        ldr     x0, [x24, #CD_SMETH]
        mov     x1, x27
        mov     x2, x23
        mov     x3, #0
        mov     x4, sp
        bl      tab_scan_table
        cbnz    x0, sm_found
sm_retry_inst:
        ldr     x0, [x24, #CD_IMETH]
        mov     x1, x27
        mov     x2, x23
        mov     x3, #0
        mov     x4, sp
        bl      tab_scan_table
        cbz     x0, sm_fail_sp
sm_found:
        ldr     x1, [sp]
        ldr     x2, =m_tab_pos
        str     x1, [x2]
        add     sp, sp, #32
        ldr     x25, [x0, #ME_NAME]
        ldr     x26, [x0, #ME_LEN]
        ldr     x27, =line_buf
        add     x27, x27, x22
        add     x27, x27, #1
        mov     x24, #0
10:     cmp     x24, x26
        b.hs    11f
        ldrb    w4, [x25, x24]
        strb    w4, [x27, x24]
        add     x24, x24, #1
        b       10b
11:     strb    wzr, [x27, x26]
        add     x26, x26, x22
        add     x26, x26, #1
        ldr     x4, =line_len
        str     x26, [x4]
        mov     x0, x20
        bl      tab_redraw_inline
        RESTORE_ALL
sm_fail_sp:
        add     sp, sp, #32
sm_unknown:
        RESTORE_ALL

st_class_complete:
        // Cycle through class names starting with the typed prefix.
        ldr     x21, =line_buf
        mov     x22, x20                  // prefix length
        bl      tab_class_count
        mov     x24, x0
        ldr     x0, =c_tab_len
        ldr     x1, [x0]
        cbz     x1, 1f
        mov     x22, x1
        b       2f
1:      str     x22, [x0]
        ldr     x0, =c_tab_pos
        sub     x1, x24, #1
        str     x1, [x0]
2:      mov     x25, x24
2:      ldr     x0, =c_tab_pos
        ldr     x3, [x0]
        add     x3, x3, #1
        cmp     x3, x24
        b.lo    3f
        mov     x3, #0
3:      str     x3, [x0]
        ldr     x4, =class_list
        ldr     x5, [x4, x3, lsl #3]
        cbz     x5, st_class_done
        ldr     x1, [x5, #CD_NAMELEN]
        cmp     x1, x22
        b.lo    4f
        ldr     x0, [x5, #CD_NAME]
        mov     x2, #0
5:      cmp     x2, x22
        b.hs    6f
        ldrb    w3, [x0, x2]
        cmp     w3, #'a'
        b.lo    51f
        cmp     w3, #'z'
        b.hi    51f
        sub     w3, w3, #32
51:     ldrb    w4, [x21, x2]
        cmp     w4, #'a'
        b.lo    52f
        cmp     w4, #'z'
        b.hi    52f
        sub     w4, w4, #32
52:     cmp     w3, w4
        b.ne    4f
        add     x2, x2, #1
        b       5b
4:      sub     x25, x25, #1
        cbnz    x25, 2b
        b       st_class_done
6:      // found
        ldr     x1, [x5, #CD_NAMELEN]
        ldr     x0, [x5, #CD_NAME]
        mov     x2, #0
7:      cmp     x2, x1
        b.hs    8f
        ldrb    w3, [x0, x2]
        strb    w3, [x21, x2]
        add     x2, x2, #1
        b       7b
8:      strb    wzr, [x21, x1]
        ldr     x0, =line_len
        str     x1, [x0]
        mov     x0, x20
        bl      tab_redraw_inline
st_class_done:
        RESTORE_ALL

// ---------------------------------------------------------------
.data
.balign 8
.global str_Tostring, str_GetClass, str_Create, str_GetSize, str_Get
str_Tostring:   .ascii "ToString"
str_GetClass:   .ascii "GetClass"
str_Create:     .ascii "Create"
str_GetSize:    .ascii "GetSize"
str_Get:        .ascii "Get"
kw_null:        .ascii "null"
kw_true:        .ascii "true"
kw_false:       .ascii "false"

et_arg_missing: .asciz "Argument expected"
et_arg_type:    .asciz "Wrong argument type"
et_index_range: .asciz "Index out of range"
et_divide_zero: .asciz "Divide by zero"
et_overflow:    .asciz "Integer16 overflow in "
et_literal_overflow: .asciz "Integer16 overflow in literal"
et_syntax:      .asciz "Syntax error"
et_too_deep:    .asciz "Expression too deep"
et_oom:         .asciz "Out of memory"
et_unknown_class: .asciz "Unknown class "
et_no_method:   .asciz " has no function "
et_not_supported: .asciz "Not supported on this platform"

.bss
.balign 8
.global cell_heap, data_heap, msg_len, msg_buf, num_buf
.global null_obj, bool_true_obj, bool_false_obj
cell_heap:      .skip 8
data_heap:      .skip 8
parse_ptr:      .skip 8
eval_depth:     .skip 8
msg_len:        .skip 8
msg_buf:        .skip 256
num_buf:        .skip 32
.global cur_m_name, cur_m_len
cur_m_name:     .skip 8
cur_m_len:      .skip 8
null_obj:       .skip 8
bool_true_obj:  .skip 8
bool_false_obj: .skip 8
line_buf:       .skip 128
line_len:       .skip 8
hist_buf:       .skip 8*128
hist_count:     .skip 8
hist_sel:       .skip 8
c_tab_len:      .skip 8
c_tab_pos:      .skip 8
m_tab_len:      .skip 8
m_tab_plen:     .skip 8
m_tab_dot:      .skip 8
m_tab_mode:     .skip 8
m_tab_cls:      .skip 8
m_tab_pos:      .skip 8
m_tab_off:      .skip 8
tab_cls_count:  .skip 8
.ltorg
