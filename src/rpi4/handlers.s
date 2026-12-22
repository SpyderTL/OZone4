// OZone4 - Raspberry Pi 4 AArch64 core class method handlers.

.arch armv8-a
.include "defs.inc"

.text
.global h_get_class, h_get_this, h_not_supported, h_object_class_tostring
.global h_empty_list, h_remove_this
.global h_string_create, h_string_upper, h_string_lower, h_string_reverse
.global h_string_length, h_string_get, h_string_concat, h_string_compare
.global h_int_create, h_int_add, h_int_subtract, h_int_multiply
.global h_int_divide, h_int_remainder, h_int_compare, h_int_tostring
.global h_class_getname, h_class_getparent, h_class_getmethods
.global h_class_getsmethods, h_class_getsize
.global h_console_print, h_console_printline, h_console_readline
.global h_console_getrenderer, h_console_return
.global h_error_getmessage, h_error_tostring
.global h_boolean_tostring, h_boolean_true, h_boolean_false
.global h_null_tostring, h_null_value, h_method_getname, h_method_getargs
.global h_array_getsize, h_array_get, h_array_set, h_array_first, h_array_last
.global h_array_tostring, h_objectarray_create
.global h_list_getsize, h_list_get, h_list_set, h_list_add, h_list_remove
.global h_list_getcapacity, h_list_first, h_list_last, h_list_create
.global h_bytearray_create, h_bytearray_getsize, h_bytearray_get, h_bytearray_set
.global h_bytearray_first, h_bytearray_last
.global h_device_getname, h_device_getkind, h_device_tostring
.global h_storage_getremovable, h_storage_getblocksize, h_storage_readblock
.global h_storage_writeblock, h_storage_getpartitions, h_storage_getfilesystem
.global h_clock_ticks
.global h_system_shutdown, h_system_reset, h_system_getplatform
.global h_system_getdevices, h_system_getprocessors, h_processor_getindex, h_processor_tostring
.global h_system_getconsole, h_system_getkeyboard
.global h_system_getclock, h_system_getstorage, h_system_getgraphics
.global h_system_getaudio, h_system_getnetwork, h_system_getavailablememory
.global print_result, print_bytes_raw, is_array_obj, sdivmod
.global make_concat_string

h_get_class:
        ldr     x1, [x0, #OBJ_CLASS]
        ldr     x0, [x1, #CD_OBJ]
        ret
h_get_this:
        ret
h_remove_this:
        ret
h_not_supported:
        ldr     x0, =txt_not_supported
        b       make_error_z
h_object_class_tostring:
        PROLOG
        ldr     x1, [x0, #OBJ_CLASS]
        ldr     x0, [x1, #CD_NAME]
        ldr     x1, [x1, #CD_NAMELEN]
        bl      make_string
        EPILOG
h_empty_list:
        mov     x0, #8
        b       make_list

// x0 = p1, x1 = l1, x2 = p2, x3 = l2.  Returns x0 = String.
make_concat_string:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, x2
        mov     x22, x3
        add     x0, x20, x22
        bl      data_alloc
        mov     x23, x0
        mov     x24, #0
1:      cmp     x24, x20
        b.hs    2f
        ldrb    w0, [x19, x24]
        strb    w0, [x23, x24]
        add     x24, x24, #1
        b       1b
2:      mov     x24, #0
3:      cmp     x24, x22
        b.hs    4f
        ldrb    w0, [x21, x24]
        add     x25, x20, x24
        strb    w0, [x23, x25]
        add     x24, x24, #1
        b       3b
4:      ldr     x0, =string_class
        mov     x1, x23
        add     x2, x20, x22
        bl      make_object_span
        RESTORE_ALL

// ---------------------------------------------------------------
// String.
h_string_create:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hsc_missing
        mov     x22, x0
        ldr     x1, [x22, #OBJ_CLASS]
        ldr     x2, =string_class
        cmp     x1, x2
        b.ne    hsc_int
        ldr     x0, [x22, #OBJ_DATA]
        ldr     x1, [x22, #OBJ_LEN]
        bl      make_string
        HR
hsc_int:
        ldr     x2, =integer16_class
        cmp     x1, x2
        b.ne    hsc_type
        mov     x0, x22
        bl      int16_value
        bl      int_to_dec
        bl      make_string
        HR
hsc_missing:
        bl      error_arg_missing
        HR
hsc_type:
        bl      error_arg_type
        HR

h_string_upper:
        HP
        ldr     x0, [x19, #OBJ_DATA]
        ldr     x1, [x19, #OBJ_LEN]
        bl      make_string
        mov     x22, x0
        ldr     x23, [x22, #OBJ_DATA]
        ldr     x24, [x22, #OBJ_LEN]
        mov     x1, #0
1:      cmp     x1, x24
        b.hs    2f
        ldrb    w2, [x23, x1]
        cmp     w2, #'a'
        b.lo    11f
        cmp     w2, #'z'
        b.hi    11f
        sub     w2, w2, #32
        strb    w2, [x23, x1]
11:     add     x1, x1, #1
        b       1b
2:      mov     x0, x22
        HR

h_string_lower:
        HP
        ldr     x0, [x19, #OBJ_DATA]
        ldr     x1, [x19, #OBJ_LEN]
        bl      make_string
        mov     x22, x0
        ldr     x23, [x22, #OBJ_DATA]
        ldr     x24, [x22, #OBJ_LEN]
        mov     x1, #0
1:      cmp     x1, x24
        b.hs    2f
        ldrb    w2, [x23, x1]
        cmp     w2, #'A'
        b.lo    11f
        cmp     w2, #'Z'
        b.hi    11f
        add     w2, w2, #32
        strb    w2, [x23, x1]
11:     add     x1, x1, #1
        b       1b
2:      mov     x0, x22
        HR

h_string_reverse:
        HP
        ldr     x0, [x19, #OBJ_DATA]
        ldr     x1, [x19, #OBJ_LEN]
        bl      make_string
        mov     x22, x0
        ldr     x23, [x22, #OBJ_DATA]
        ldr     x24, [x22, #OBJ_LEN]
        mov     x1, #0
        sub     x2, x24, #1
1:      cmp     x1, x2
        b.ge    2f
        ldrb    w3, [x23, x1]
        ldrb    w4, [x23, x2]
        strb    w4, [x23, x1]
        strb    w3, [x23, x2]
        add     x1, x1, #1
        sub     x2, x2, #1
        b       1b
2:      mov     x0, x22
        HR

h_string_length:
        HP
        ldr     x0, [x19, #OBJ_LEN]
        bl      make_int16
        HR

h_string_get:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hsg_missing
        bl      int16_value
        cbz     x1, hsg_type
        mov     x22, x0
        cmp     x22, #0
        b.lt    hsg_range
        ldr     x23, [x19, #OBJ_LEN]
        cmp     x22, x23
        b.hs    hsg_range
        ldr     x24, [x19, #OBJ_DATA]
        ldrb    w0, [x24, x22]
        bl      make_int16
        HR
hsg_missing:
        bl      error_arg_missing
        HR
hsg_type:
        bl      error_arg_type
        HR
hsg_range:
        bl      error_index_range
        HR

h_string_concat:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hscc_missing
        bl      string_value
        cbz     x2, hscc_type
        mov     x2, x0
        mov     x3, x1
        ldr     x0, [x19, #OBJ_DATA]
        ldr     x1, [x19, #OBJ_LEN]
        bl      make_concat_string
        HR
hscc_missing:
        bl      error_arg_missing
        HR
hscc_type:
        bl      error_arg_type
        HR

h_string_compare:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hscmp_missing
        bl      string_value
        cbz     x2, hscmp_type
        mov     x22, x0                  // other ptr
        mov     x23, x1                  // other len
        ldr     x24, [x19, #OBJ_DATA]
        ldr     x25, [x19, #OBJ_LEN]
        mov     x2, #0
        mov     x26, x25
        cmp     x23, x26
        csel    x26, x23, x26, lo
1:      cmp     x2, x26
        b.hs    2f
        ldrb    w0, [x24, x2]
        ldrb    w1, [x22, x2]
        cmp     w0, w1
        b.lo    hscmp_less
        b.hi    hscmp_greater
        add     x2, x2, #1
        b       1b
2:      cmp     x25, x23
        b.lo    hscmp_less
        b.hi    hscmp_greater
        mov     x0, #0
        b       hscmp_ret
hscmp_less:
        mov     x0, #-1
        b       hscmp_ret
hscmp_greater:
        mov     x0, #1
hscmp_ret:
        bl      make_int16
        HR
hscmp_missing:
        bl      error_arg_missing
        HR
hscmp_type:
        bl      error_arg_type
        HR

// ---------------------------------------------------------------
// Integer16.
h_int_create:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hic_missing
        mov     x22, x0
        ldr     x1, [x22, #OBJ_CLASS]
        ldr     x2, =integer16_class
        cmp     x1, x2
        b.ne    hic_string
        mov     x0, x22
        bl      int16_value
        bl      make_int16
        HR
hic_string:
        ldr     x2, =string_class
        cmp     x1, x2
        b.ne    hic_type
        ldr     x0, [x22, #OBJ_DATA]
        ldr     x1, [x22, #OBJ_LEN]
        bl      str_to_int16
        cbz     x1, hic_type
        bl      make_int16
        HR
hic_missing:
        bl      error_arg_missing
        HR
hic_type:
        bl      error_arg_type
        HR

// x0 = value.  Returns x0 = 0 when in signed 16-bit range, 1 otherwise.
int_range_check:
        ldr     x1, =0xFFFFFFFFFFFF8000
        cmp     x0, x1
        b.lt    1f
        ldr     x1, =32767
        cmp     x0, x1
        b.gt    1f
        mov     x0, #0
        ret
1:      mov     x0, #1
        ret

h_int_add:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hia_missing
        bl      int16_value
        cbz     x1, hia_type
        mov     x22, x0
        ldr     x23, [x19, #OBJ_DATA]
        ldr     w23, [x23]
        sxtw    x23, w23
        add     x0, x22, x23
        bl      int_range_check
        cbnz    x0, hia_over
        add     x0, x22, x23
        bl      make_int16
        HR
hia_missing:
        bl      error_arg_missing
        HR
hia_type:
        bl      error_arg_type
        HR
hia_over:
        bl      error_overflow
        HR

h_int_subtract:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, his_missing
        bl      int16_value
        cbz     x1, his_type
        mov     x22, x0
        ldr     x23, [x19, #OBJ_DATA]
        ldrsw   x23, [x23]
        sub     x24, x23, x22
        mov     x0, x24
        bl      int_range_check
        cbnz    x0, his_over
        mov     x0, x24
        bl      make_int16
        HR
his_missing:
        bl      error_arg_missing
        HR
his_type:
        bl      error_arg_type
        HR
his_over:
        bl      error_overflow
        HR

h_int_multiply:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, him_missing
        bl      int16_value
        cbz     x1, him_type
        mov     x22, x0
        ldr     x23, [x19, #OBJ_DATA]
        ldrsw   x23, [x23]
        mul     x24, x22, x23
        mov     x0, x24
        bl      int_range_check
        cbnz    x0, him_over
        mov     x0, x24
        bl      make_int16
        HR
him_missing:
        bl      error_arg_missing
        HR
him_type:
        bl      error_arg_type
        HR
him_over:
        bl      error_overflow
        HR

// Signed division: x0 = a, x1 = b.  Returns x0 = quotient, x1 = remainder.
sdivmod:
        sdiv    x2, x0, x1
        msub    x1, x2, x1, x0
        mov     x0, x2
        ret

h_int_divide:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hid_missing
        bl      int16_value
        cbz     x1, hid_type
        mov     x22, x0
        cbz     x22, hid_zero
        ldr     x23, [x19, #OBJ_DATA]
        ldrsw   x23, [x23]
        mov     x0, x23
        mov     x1, x22
        bl      sdivmod
        mov     x24, x0
        mov     x0, x24
        bl      int_range_check
        cbnz    x0, hid_over
        mov     x0, x24
        bl      make_int16
        HR
hid_missing:
        bl      error_arg_missing
        HR
hid_type:
        bl      error_arg_type
        HR
hid_zero:
        bl      error_divide_zero
        HR
hid_over:
        bl      error_overflow
        HR

h_int_remainder:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hir_missing
        bl      int16_value
        cbz     x1, hir_type
        mov     x22, x0
        cbz     x22, hir_zero
        ldr     x23, [x19, #OBJ_DATA]
        ldrsw   x23, [x23]
        mov     x0, x23
        mov     x1, x22
        bl      sdivmod
        mov     x0, x1
        bl      make_int16
        HR
hir_missing:
        bl      error_arg_missing
        HR
hir_type:
        bl      error_arg_type
        HR
hir_zero:
        bl      error_divide_zero
        HR

h_int_compare:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hico_missing
        bl      int16_value
        cbz     x1, hico_type
        mov     x22, x0
        ldr     x23, [x19, #OBJ_DATA]
        ldrsw   x23, [x23]
        cmp     x23, x22
        b.lt    hico_less
        b.gt    hico_greater
        mov     x0, #0
        b       hico_ret
hico_less:
        mov     x0, #-1
        b       hico_ret
hico_greater:
        mov     x0, #1
hico_ret:
        bl      make_int16
        HR
hico_missing:
        bl      error_arg_missing
        HR
hico_type:
        bl      error_arg_type
        HR

h_int_tostring:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     w0, [x22]
        sxtw    x0, w0
        bl      int_to_dec
        bl      make_string
        HR

// ---------------------------------------------------------------
// Class.
h_class_getname:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #CD_NAME]
        ldr     x1, [x22, #CD_NAMELEN]
        bl      make_string
        HR

h_class_getparent:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x22, [x22, #CD_PARENT]
        cbz     x22, 1f
        ldr     x0, [x22, #CD_OBJ]
        HR
1:      ldr     x0, =null_obj
        ldr     x0, [x0]
        HR

h_class_getsize:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #CD_SIZE]
        bl      make_int16
        HR

// x0 = list, x1 = name ptr, x2 = len.  Returns 1 when name exists.
method_name_exists:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, x2
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x23, [x19, #OBJ_LEN]
        lsr     x23, x23, #3
        mov     x24, #0
1:      cmp     x24, x23
        b.hs    4f
        ldr     x0, [x22, x24, lsl #3]
        ldr     x0, [x0, #OBJ_DATA]
        ldr     x1, [x0, #ME_LEN]
        cmp     x1, x21
        b.ne    3f
        ldr     x0, [x0, #ME_NAME]
        mov     x1, x20
        mov     x2, x21
        bl      mem_eq
        cbnz    x0, 5f
3:      add     x24, x24, #1
        b       1b
4:      mov     x0, #0
        RESTORE_ALL
5:      mov     x0, #1
        RESTORE_ALL

// x0 = class desc, x1 = 0 instance / 1 static.  Returns ObjectList.
class_collect_methods:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x0, #8
        bl      make_list
        mov     x21, x0
1:      cbz     x19, 4f
        cbnz    x20, 11f
        ldr     x22, [x19, #CD_IMETH]
        b       12f
11:     ldr     x22, [x19, #CD_SMETH]
12:     cbz     x22, 3f
2:      ldr     x23, [x22, #ME_NAME]
        cbz     x23, 3f
        mov     x0, x21
        mov     x1, x23
        ldr     x2, [x22, #ME_LEN]
        bl      method_name_exists
        cbnz    x0, 21f
        mov     x0, x22
        bl      make_method_obj
        mov     x24, x0
        mov     x0, x21
        mov     x1, x24
        bl      list_add
21:     add     x22, x22, #ME_SIZE
        b       2b
3:      cbnz    x20, 4f
        ldr     x19, [x19, #CD_PARENT]
        b       1b
4:      mov     x0, x21
        RESTORE_ALL

h_class_getmethods:
        HP
        ldr     x0, [x19, #OBJ_DATA]
        mov     x1, #0
        bl      class_collect_methods
        HR
h_class_getsmethods:
        HP
        ldr     x0, [x19, #OBJ_DATA]
        mov     x1, #1
        bl      class_collect_methods
        HR

// ---------------------------------------------------------------
// Console.
h_console_print:
        HP
        mov     x22, #0
        b       hcp_common
h_console_printline:
        HP
        mov     x22, #1
hcp_common:
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hcp_missing
        mov     x23, x0
        bl      is_array_obj
        cbnz    x0, hcp_array
        mov     x0, x23
        bl      string_value
        cbz     x2, hcp_type
        bl      print_bytes_raw
        cbz     x22, hcp_return
        mov     w0, #13
        bl      console_write
        b       hcp_return
hcp_array:
        mov     x0, x23
        bl      print_result
        b       hcp_return
hcp_missing:
        bl      error_arg_missing
        HR
hcp_type:
        bl      error_arg_type
        HR
hcp_return:
        ldr     x0, =console_class
        ldr     x0, [x0, #CD_OBJ]
        HR

h_console_readline:
        SAVE_ALL
        mov     x19, #0
1:      bl      platform_keyboard_poll
        cmp     w0, #0xff
        b.eq    1b
        cmp     w0, #13
        b.eq    hcr_done
        cmp     w0, #0x7f
        b.eq    hcr_del
        cmp     w0, #0x08
        b.eq    hcr_del
        cmp     w0, #0x20
        b.lo    1b
        cmp     w0, #0x7e
        b.hi    1b
        cmp     x19, #127
        b.hs    1b
        ldr     x1, =readline_buf
        strb    w0, [x1, x19]
        add     x19, x19, #1
        mov     w20, w0
        mov     w0, w20
        bl      console_write
        b       1b
hcr_del:
        cbz     x19, 1b
        sub     x19, x19, #1
        bl      console_backspace
        b       1b
hcr_done:
        mov     w0, #13
        bl      console_write
        ldr     x0, =readline_buf
        mov     x1, x19
        bl      make_string
        RESTORE_ALL

h_console_getrenderer:
        ldr     x0, =dev_console_renderer_obj
        ldr     x0, [x0]
        ret
h_console_return:
        ldr     x0, =console_class
        ldr     x0, [x0, #CD_OBJ]
        ret

// ---------------------------------------------------------------
// Error.
h_error_getmessage:
        HP
        ldr     x0, [x19, #OBJ_DATA]
        ldr     x1, [x19, #OBJ_LEN]
        bl      make_string
        HR
h_error_tostring:
        HP
        ldr     x2, [x19, #OBJ_DATA]
        ldr     x3, [x19, #OBJ_LEN]
        ldr     x0, =txt_error_prefix
        mov     x1, #7
        bl      make_concat_string
        HR

// Boolean, Null, Method.
h_boolean_tostring:
        HP
        ldr     x22, [x19, #OBJ_AUX]
        cbz     x22, 1f
        ldr     x0, =txt_true
        mov     x1, #4
        b       2f
1:      ldr     x0, =txt_false
        mov     x1, #5
2:      bl      make_string
        HR
h_boolean_true:
        ldr     x0, =bool_true_obj
        ldr     x0, [x0]
        ret
h_boolean_false:
        ldr     x0, =bool_false_obj
        ldr     x0, [x0]
        ret
h_null_tostring:
        ldr     x0, =txt_null
        mov     x1, #4
        b       make_string
h_null_value:
        ldr     x0, =null_obj
        ldr     x0, [x0]
        ret
h_method_getname:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #ME_NAME]
        ldr     x1, [x22, #ME_LEN]
        bl      make_string
        HR
h_method_getargs:
        mov     x0, #8
        b       make_list

// ---------------------------------------------------------------
// Array / ObjectArray.
h_array_getsize:
        HP
        ldr     x0, [x19, #OBJ_LEN]
        lsr     x0, x0, #3
        bl      make_int16
        HR
h_array_get:
        HP
        b       h_array_get_common
h_array_get_common:
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hag_missing
        bl      int16_value
        cbz     x1, hag_type
        mov     x22, x0
        ldr     x23, [x19, #OBJ_LEN]
        lsr     x23, x23, #3
        cmp     x22, #0
        b.lt    hag_range
        cmp     x22, x23
        b.hs    hag_range
        ldr     x24, [x19, #OBJ_DATA]
        ldr     x0, [x24, x22, lsl #3]
        HR
hag_missing:
        bl      error_arg_missing
        HR
hag_type:
        bl      error_arg_type
        HR
hag_range:
        bl      error_index_range
        HR

h_array_set:
        HP
        b       h_array_set_common
h_array_set_common:
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, has_missing
        bl      int16_value
        cbz     x1, has_type
        mov     x22, x0
        mov     x0, #1
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, has_missing
        mov     x23, x0
        ldr     x24, [x19, #OBJ_LEN]
        lsr     x24, x24, #3
        cmp     x22, #0
        b.lt    has_range
        cmp     x22, x24
        b.hs    has_range
        ldr     x25, [x19, #OBJ_DATA]
        str     x23, [x25, x22, lsl #3]
        mov     x0, x19
        HR
has_missing:
        bl      error_arg_missing
        HR
has_type:
        bl      error_arg_type
        HR
has_range:
        bl      error_index_range
        HR

h_array_first:
        HP
        ldr     x22, [x19, #OBJ_LEN]
        lsr     x22, x22, #3
        cbz     x22, 1f
        ldr     x23, [x19, #OBJ_DATA]
        ldr     x0, [x23]
        HR
1:      bl      error_index_range
        HR
h_array_last:
        HP
        ldr     x22, [x19, #OBJ_LEN]
        lsr     x22, x22, #3
        cbz     x22, 1f
        sub     x22, x22, #1
        ldr     x23, [x19, #OBJ_DATA]
        ldr     x0, [x23, x22, lsl #3]
        HR
1:      bl      error_index_range
        HR

h_objectarray_create:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hoac_missing
        bl      int16_value
        cbz     x1, hoac_type
        cmp     x0, #0
        b.lt    hoac_range
        mov     x22, x0
        lsl     x0, x22, #3
        add     x0, x0, #8
        bl      data_alloc
        mov     x23, x0
        mov     x1, #0
        mov     x2, #0
1:      str     x2, [x23, x1, lsl #3]
        add     x1, x1, #1
        add     x3, x22, #1
        cmp     x1, x3
        b.ne    1b
        ldr     x0, =objectarray_class
        mov     x1, x23
        lsl     x2, x22, #3
        bl      make_object_span
        str     x22, [x0, #OBJ_AUX]
        HR
hoac_missing:
        bl      error_arg_missing
        HR
hoac_type:
        bl      error_arg_type
        HR
hoac_range:
        bl      error_index_range
        HR

// ---------------------------------------------------------------
// List and ObjectList.
h_list_getsize:
        HP
        ldr     x0, [x19, #OBJ_LEN]
        lsr     x0, x0, #3
        bl      make_int16
        HR
h_list_get:
        HP
        b       h_array_get_common
h_list_set:
        HP
        b       h_array_set_common
h_list_add:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hla_missing
        mov     x1, x0
        mov     x0, x19
        bl      list_add
        HR
hla_missing:
        bl      error_arg_missing
        HR
h_list_remove:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hlr_missing
        bl      int16_value
        cbz     x1, hlr_type
        mov     x22, x0
        ldr     x23, [x19, #OBJ_LEN]
        lsr     x23, x23, #3
        cmp     x22, #0
        b.lt    hlr_range
        cmp     x22, x23
        b.hs    hlr_range
        ldr     x24, [x19, #OBJ_DATA]
        mov     x1, x22
1:      add     x2, x1, #1
        cmp     x2, x23
        b.hs    2f
        ldr     x3, [x24, x2, lsl #3]
        str     x3, [x24, x1, lsl #3]
        mov     x1, x2
        b       1b
2:      sub     x23, x23, #1
        lsl     x23, x23, #3
        str     x23, [x19, #OBJ_LEN]
        mov     x0, x19
        HR
hlr_missing:
        bl      error_arg_missing
        HR
hlr_type:
        bl      error_arg_type
        HR
hlr_range:
        bl      error_index_range
        HR
h_list_getcapacity:
        HP
        ldr     x0, [x19, #OBJ_AUX]
        bl      make_int16
        HR
h_list_first:
        b       h_array_first
h_list_last:
        b       h_array_last
h_list_create:
        HP
        cbz     x20, 1f
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, 1f
        bl      int16_value
        cbz     x1, hlc_type
        cmp     x0, #0
        b.lt    hlc_type
        bl      make_list
        HR
1:      mov     x0, #8
        bl      make_list
        HR
hlc_type:
        bl      error_arg_type
        HR

// ---------------------------------------------------------------
// ByteArray.
h_bytearray_create:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hbac_missing
        bl      int16_value
        cbz     x1, hbac_type
        cmp     x0, #0
        b.lt    hbac_range
        mov     x22, x0
        add     x0, x22, #8
        bl      data_alloc
        mov     x23, x0
        mov     x1, #0
2:      cmp     x1, x22
        b.hs    3f
        strb    wzr, [x23, x1]
        add     x1, x1, #1
        b       2b
3:      ldr     x0, =bytearray_class
        mov     x1, x23
        mov     x2, x22
        bl      make_object_span
        HR
hbac_missing:
        bl      error_arg_missing
        HR
hbac_type:
        bl      error_arg_type
        HR
hbac_range:
        bl      error_index_range
        HR

h_bytearray_getsize:
        HP
        ldr     x0, [x19, #OBJ_LEN]
        bl      make_int16
        HR
h_bytearray_first:
        HP
        ldr     x22, [x19, #OBJ_LEN]
        cbz     x22, 1f
        ldr     x23, [x19, #OBJ_DATA]
        ldrb    w0, [x23]
        bl      make_int16
        HR
1:      bl      error_index_range
        HR
h_bytearray_last:
        HP
        ldr     x22, [x19, #OBJ_LEN]
        cbz     x22, 1f
        sub     x22, x22, #1
        ldr     x23, [x19, #OBJ_DATA]
        ldrb    w0, [x23, x22]
        bl      make_int16
        HR
1:      bl      error_index_range
        HR
h_bytearray_get:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hbag_missing
        bl      int16_value
        cbz     x1, hbag_type
        mov     x22, x0
        cmp     x22, #0
        b.lt    hbag_range
        ldr     x23, [x19, #OBJ_LEN]
        cmp     x22, x23
        b.hs    hbag_range
        ldr     x24, [x19, #OBJ_DATA]
        ldrb    w0, [x24, x22]
        bl      make_int16
        HR
hbag_missing:
        bl      error_arg_missing
        HR
hbag_type:
        bl      error_arg_type
        HR
hbag_range:
        bl      error_index_range
        HR
h_bytearray_set:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hbas_missing
        bl      int16_value
        cbz     x1, hbas_type
        mov     x22, x0
        mov     x0, #1
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hbas_missing
        bl      int16_value
        cbz     x1, hbas_type
        mov     x23, x0
        cmp     x22, #0
        b.lt    hbas_range
        ldr     x24, [x19, #OBJ_LEN]
        cmp     x22, x24
        b.hs    hbas_range
        ldr     x25, [x19, #OBJ_DATA]
        strb    w23, [x25, x22]
        mov     x0, x19
        HR
hbas_missing:
        bl      error_arg_missing
        HR
hbas_type:
        bl      error_arg_type
        HR
hbas_range:
        bl      error_index_range
        HR

// Array/List/ByteArray ToString: "[a, b, c]" or "[]".
h_array_tostring:
        HP
        mov     x0, #2048
        bl      data_alloc
        mov     x24, x0                  // output buffer
        mov     x25, #0                  // output length
        mov     w2, #'['
        strb    w2, [x24, x25]
        add     x25, x25, #1
        ldr     x0, [x19, #OBJ_CLASS]
        ldr     x1, =bytearray_class
        cmp     x0, x1
        b.ne    hat_objects
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x23, [x19, #OBJ_LEN]
        mov     x26, #0
1:      cmp     x26, x23
        b.hs    hat_close
        cbz     x26, 11f
        mov     w2, #','
        strb    w2, [x24, x25]
        add     x25, x25, #1
        mov     w2, #' '
        strb    w2, [x24, x25]
        add     x25, x25, #1
11:     ldrb    w0, [x22, x26]
        bl      int_to_dec
        mov     x2, #0
12:     cmp     x2, x1
        b.hs    13f
        ldrb    w3, [x0, x2]
        strb    w3, [x24, x25]
        add     x25, x25, #1
        add     x2, x2, #1
        b       12b
13:     add     x26, x26, #1
        b       1b
hat_objects:
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x23, [x19, #OBJ_LEN]
        lsr     x23, x23, #3
        mov     x26, #0
2:      cmp     x26, x23
        b.hs    hat_close
        cbz     x26, 21f
        mov     w2, #','
        strb    w2, [x24, x25]
        add     x25, x25, #1
        mov     w2, #' '
        strb    w2, [x24, x25]
        add     x25, x25, #1
21:     ldr     x0, [x22, x26, lsl #3]
        cbnz    x0, 22f
        ldr     x0, =null_obj
        ldr     x0, [x0]
22:     mov     x27, x0
        ldr     x1, [x0, #OBJ_CLASS]
        ldr     x2, =string_class
        cmp     x1, x2
        b.ne    hat_obj_elem
        mov     w2, #'"'
        strb    w2, [x24, x25]
        add     x25, x25, #1
        ldr     x1, [x27, #OBJ_DATA]
        ldr     x2, [x27, #OBJ_LEN]
        mov     x3, #0
24:     cmp     x3, x2
        b.hs    25f
        ldrb    w4, [x1, x3]
        strb    w4, [x24, x25]
        add     x25, x25, #1
        add     x3, x3, #1
        b       24b
25:     mov     w2, #'"'
        strb    w2, [x24, x25]
        add     x25, x25, #1
        b       23f
hat_obj_elem:
        mov     x0, x27
        bl      call_tostring
        ldr     x1, [x0, #OBJ_DATA]
        ldr     x2, [x0, #OBJ_LEN]
        mov     x3, #0
26:     cmp     x3, x2
        b.hs    23f
        ldrb    w4, [x1, x3]
        strb    w4, [x24, x25]
        add     x25, x25, #1
        add     x3, x3, #1
        b       26b
23:     add     x26, x26, #1
        b       2b
hat_close:
        mov     w2, #']'
        strb    w2, [x24, x25]
        add     x25, x25, #1
        mov     x0, x24
        mov     x1, x25
        bl      make_string
        HR

// ---------------------------------------------------------------
// Device.
h_device_getname:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #0]
        ldr     x1, [x22, #8]
        bl      make_string
        HR
h_device_getkind:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #16]
        ldr     x1, [x22, #24]
        bl      make_string
        HR
h_device_tostring:
        b       h_device_getname

// Storage devices.
h_storage_getremovable:
        ldr     x0, =bool_true_obj
        ldr     x0, [x0]
        ret
h_storage_getblocksize:
        mov     x0, #512
        b       make_int16
h_storage_readblock:
        ldr     x0, =txt_no_sd
        b       make_error_z
h_storage_writeblock:
        ldr     x0, =txt_no_sd
        b       make_error_z
h_storage_getpartitions:
        mov     x0, #8
        b       make_list
h_storage_getfilesystem:
        ldr     x0, =txt_no_fs
        b       make_error_z
h_clock_ticks:
        PROLOG
        bl      platform_ticks
        lsl     x0, x0, #48
        asr     x0, x0, #48
        bl      make_int16
        EPILOG

// ---------------------------------------------------------------
// System.
h_system_shutdown:
        PROLOG
        bl      platform_shutdown
        ldr     x0, =txt_not_supported
        bl      make_error_z
        EPILOG
h_system_reset:
        PROLOG
        bl      platform_reset
        ldr     x0, =txt_not_supported
        bl      make_error_z
        EPILOG
h_system_getplatform:
        ldr     x0, =txt_platform
        mov     x1, #22
        b       make_string
h_system_getavailablememory:
        PROLOG
        ldr     x1, =cell_heap
        ldr     x2, [x1]
        ldr     x3, =CELLEND
        sub     x4, x3, x2
        ldr     x1, =data_heap
        ldr     x2, [x1]
        ldr     x3, =DATAEND
        sub     x5, x3, x2
        add     x0, x4, x5
        ldr     x1, =32767
        cmp     x0, x1
        b.ls    1f
        mov     x0, x1
1:      bl      make_int16
        EPILOG
h_system_getdevices:
        mov     x0, #0
        mov     x1, #0
        b       build_device_list
h_system_getprocessors:
        SAVE_ALL
        mov     x0, #8
        bl      make_list
        mov     x19, x0
        mov     x20, #0
1:      cmp     x20, #4
        b.hs    2f
        mov     x0, x20
        bl      make_processor_obj
        mov     x1, x0
        mov     x0, x19
        bl      list_add
        add     x20, x20, #1
        b       1b
2:      mov     x0, x19
        RESTORE_ALL
h_processor_getindex:
        ldr     x0, [x0, #OBJ_DATA]
        ldr     x0, [x0]
        b       make_int16
h_processor_tostring:
        ldr     x0, =txt_processor_name
        mov     x1, #14
        b       make_string
h_system_getconsole:
        ldr     x0, =kd_console
        mov     x1, #7
        b       build_device_list
h_system_getkeyboard:
        ldr     x0, =kd_keyboard
        mov     x1, #8
        b       build_device_list
h_system_getclock:
        ldr     x0, =kd_clock_k
        mov     x1, #5
        b       build_device_list
h_system_getstorage:
        ldr     x0, =kd_storage
        mov     x1, #7
        b       build_device_list
h_system_getgraphics:
        ldr     x0, =kd_graphics
        mov     x1, #8
        b       build_device_list
h_system_getaudio:
        ldr     x0, =kd_audio
        mov     x1, #5
        b       build_device_list
h_system_getnetwork:
        ldr     x0, =kd_network
        mov     x1, #7
        b       build_device_list

// ---------------------------------------------------------------
.section .rodata
.balign 8
txt_not_supported: .asciz "Not supported on this platform"
txt_error_prefix:  .ascii "error: "
txt_true:          .ascii "true"
txt_false:         .ascii "false"
txt_null:          .ascii "null"
txt_no_sd:         .asciz "No SD card in slot"
txt_no_fs:         .asciz "No file system"
txt_platform:      .ascii "Raspberry Pi 4 Model B"
txt_processor_name: .ascii "ARM Cortex-A72"
kd_console:        .ascii "console"
kd_keyboard:       .ascii "keyboard"
kd_clock_k:        .ascii "clock"
kd_storage:        .ascii "storage"
kd_graphics:       .ascii "graphics"
kd_audio:          .ascii "audio"
kd_network:        .ascii "network"

.bss
.balign 8
readline_buf:      .skip 128
.ltorg
