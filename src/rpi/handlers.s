@ OZone4 - Raspberry Pi core class method handlers.

.syntax unified
.arm

.equ OBJ_CLASS,     0
.equ OBJ_DATA,      4
.equ OBJ_LEN,       8
.equ OBJ_AUX,       12
.equ CD_NAME,       0
.equ CD_NAMELEN,    4
.equ CD_PARENT,     8
.equ CD_IMETH,      12
.equ CD_SMETH,      16
.equ CD_SIZE,       20
.equ CD_OBJ,        24
.equ ME_NAME,       0
.equ ME_LEN,        4
.equ ME_FUNC,       8
.equ ME_SIZE,       12

.macro HP
        push    {r4-r11, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, r2
.endm
.macro HR
        pop     {r4-r11, pc}
.endm

.section .text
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
.global h_system_shutdown, h_system_reset, h_system_getplatform, h_system_getavailablememory
.global h_system_getdevices, h_system_getprocessors, h_processor_getindex, h_processor_tostring
.global h_system_getconsole, h_system_getkeyboard
.global h_system_getclock, h_system_getstorage, h_system_getgraphics
.global h_system_getaudio, h_system_getnetwork
.global print_result, print_bytes_raw, is_array_obj, sdivmod
.global make_concat_string

@ ---------------------------------------------------------------
h_get_class:
        ldr     r1, [r0, #OBJ_CLASS]
        ldr     r0, [r1, #CD_OBJ]
        bx      lr

h_get_this:
        bx      lr

h_remove_this:
        pop     {r4-r11, pc}

h_not_supported:
        ldr     r0, =txt_not_supported
        b       make_error_z

h_object_class_tostring:
        push    {r4, lr}
        ldr     r1, [r0, #OBJ_CLASS]
        ldr     r0, [r1, #CD_NAME]
        ldr     r1, [r1, #CD_NAMELEN]
        bl      make_string
        pop     {r4, pc}

h_empty_list:
        mov     r0, #8
        b       make_list
.ltorg

@ r0 = p1, r1 = l1, r2 = p2, r3 = l2.  Returns r0 = String.
make_concat_string:
        push    {r4-r11, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, r2
        mov     r7, r3
        add     r0, r5, r7
        mov     r8, r0
        bl      data_alloc
        mov     r9, r0
        mov     r1, #0
1:      cmp     r1, r5
        bhs     2f
        ldrb    r2, [r4, r1]
        strb    r2, [r9, r1]
        add     r1, r1, #1
        b       1b
2:      mov     r2, #0
3:      cmp     r2, r7
        bhs     4f
        ldrb    r3, [r6, r2]
        add     r1, r5, r2
        strb    r3, [r9, r1]
        add     r2, r2, #1
        b       3b
4:      ldr     r0, =string_class
        mov     r1, r9
        mov     r2, r8
        bl      make_object_span
        pop     {r4-r11, pc}
.ltorg

@ ---------------------------------------------------------------
@ String.
h_string_create:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hsc_missing
        mov     r7, r0
        ldr     r1, [r7, #OBJ_CLASS]
        ldr     r2, =string_class
        cmp     r1, r2
        bne     hsc_int
        ldr     r0, [r7, #OBJ_DATA]
        ldr     r1, [r7, #OBJ_LEN]
        bl      make_string
        HR
hsc_int:
        ldr     r2, =integer16_class
        cmp     r1, r2
        bne     hsc_type
        mov     r0, r7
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
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r8, [r4, #OBJ_LEN]
        mov     r0, r7
        mov     r1, r8
        bl      make_string
        mov     r9, r0
        ldr     r7, [r9, #OBJ_DATA]
        mov     r1, #0
1:      cmp     r1, r8
        bhs     2f
        ldrb    r2, [r7, r1]
        cmp     r2, #'a'
        blo     11f
        cmp     r2, #'z'
        bhi     11f
        sub     r2, r2, #32
        strb    r2, [r7, r1]
11:     add     r1, r1, #1
        b       1b
2:      mov     r0, r9
        HR

h_string_lower:
        HP
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r8, [r4, #OBJ_LEN]
        mov     r0, r7
        mov     r1, r8
        bl      make_string
        mov     r9, r0
        ldr     r7, [r9, #OBJ_DATA]
        mov     r1, #0
1:      cmp     r1, r8
        bhs     2f
        ldrb    r2, [r7, r1]
        cmp     r2, #'A'
        blo     11f
        cmp     r2, #'Z'
        bhi     11f
        add     r2, r2, #32
        strb    r2, [r7, r1]
11:     add     r1, r1, #1
        b       1b
2:      mov     r0, r9
        HR

h_string_reverse:
        HP
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r8, [r4, #OBJ_LEN]
        mov     r0, r7
        mov     r1, r8
        bl      make_string
        mov     r9, r0
        ldr     r7, [r9, #OBJ_DATA]
        mov     r1, #0
        sub     r2, r8, #1
1:      cmp     r1, r2
        bge     2f
        ldrb    r3, [r7, r1]
        ldrb    r10, [r7, r2]
        strb    r10, [r7, r1]
        strb    r3, [r7, r2]
        add     r1, r1, #1
        sub     r2, r2, #1
        b       1b
2:      mov     r0, r9
        HR

h_string_length:
        HP
        ldr     r0, [r4, #OBJ_LEN]
        bl      make_int16
        HR

h_string_get:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hsg_missing
        bl      int16_value
        cmp     r1, #0
        beq     hsg_type
        mov     r7, r0
        cmp     r7, #0
        blt     hsg_range
        ldr     r8, [r4, #OBJ_LEN]
        cmp     r7, r8
        bhs     hsg_range
        ldr     r9, [r4, #OBJ_DATA]
        ldrb    r0, [r9, r7]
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
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hscc_missing
        bl      string_value
        cmp     r2, #0
        beq     hscc_type
        mov     r2, r0
        mov     r3, r1
        ldr     r0, [r4, #OBJ_DATA]
        ldr     r1, [r4, #OBJ_LEN]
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
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hscmp_missing
        bl      string_value
        cmp     r2, #0
        beq     hscmp_type
        mov     r7, r0                  @ other ptr
        mov     r8, r1                  @ other len
        ldr     r9, [r4, #OBJ_DATA]
        ldr     r10, [r4, #OBJ_LEN]
        mov     r2, #0                  @ index
        @ limit = min(len)
        mov     r11, r10
        cmp     r8, r11
        movlo   r11, r8
1:      cmp     r2, r11
        bhs     2f
        ldrb    r0, [r9, r2]
        ldrb    r1, [r7, r2]
        cmp     r0, r1
        blo     hscmp_less
        bhi     hscmp_greater
        add     r2, r2, #1
        b       1b
2:      cmp     r10, r8
        blo     hscmp_less
        bhi     hscmp_greater
        mov     r0, #0
        b       hscmp_ret
hscmp_less:
        mvn     r0, #0
        b       hscmp_ret
hscmp_greater:
        mov     r0, #1
hscmp_ret:
        bl      make_int16
        HR
hscmp_missing:
        bl      error_arg_missing
        HR
hscmp_type:
        bl      error_arg_type
        HR
.ltorg

@ ---------------------------------------------------------------
@ Integer16.
h_int_create:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hic_missing
        mov     r7, r0
        ldr     r1, [r7, #OBJ_CLASS]
        ldr     r2, =integer16_class
        cmp     r1, r2
        bne     hic_string
        mov     r0, r7
        bl      int16_value
        bl      make_int16
        HR
hic_string:
        ldr     r2, =string_class
        cmp     r1, r2
        bne     hic_type
        ldr     r0, [r7, #OBJ_DATA]
        ldr     r1, [r7, #OBJ_LEN]
        bl      str_to_int16
        cmp     r1, #0
        beq     hic_type
        bl      make_int16
        HR
hic_missing:
        bl      error_arg_missing
        HR
hic_type:
        bl      error_arg_type
        HR

@ r0 = value.  Returns r0 = 0 when in signed 16-bit range, 1 otherwise.
int_range_check:
        ldr     r1, =0xFFFF8000
        cmp     r0, r1
        blt     1f
        ldr     r1, =32767
        cmp     r0, r1
        bgt     1f
        mov     r0, #0
        bx      lr
1:      mov     r0, #1
        bx      lr

h_int_add:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hia_missing
        bl      int16_value
        cmp     r1, #0
        beq     hia_type
        mov     r7, r0
        ldr     r8, [r4, #OBJ_DATA]
        ldr     r8, [r8]
        add     r0, r7, r8
        bl      int_range_check
        cmp     r0, #0
        bne     hia_over
        add     r0, r7, r8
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
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     his_missing
        bl      int16_value
        cmp     r1, #0
        beq     his_type
        mov     r7, r0
        ldr     r8, [r4, #OBJ_DATA]
        ldr     r8, [r8]
        sub     r9, r8, r7
        mov     r0, r9
        bl      int_range_check
        cmp     r0, #0
        bne     his_over
        mov     r0, r9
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
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     him_missing
        bl      int16_value
        cmp     r1, #0
        beq     him_type
        mov     r7, r0
        ldr     r8, [r4, #OBJ_DATA]
        ldr     r8, [r8]
        mul     r9, r7, r8
        mov     r0, r9
        bl      int_range_check
        cmp     r0, #0
        bne     him_over
        mov     r0, r9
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

@ Signed division: r0 = a, r1 = b.  Returns r0 = quotient, r1 = remainder.
sdivmod:
        push    {r4-r9, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, #0                  @ quotient sign
        mov     r7, #0                  @ remainder sign
        cmp     r4, #0
        bge     1f
        neg     r4, r4
        mov     r6, #1
        mov     r7, #1
1:      cmp     r5, #0
        bge     2f
        neg     r5, r5
        eor     r6, r6, #1
2:      mov     r8, r4                  @ dividend
        mov     r0, #0                  @ quotient
        mov     r1, #0                  @ remainder
        mov     r2, #32
3:      lsls    r8, r8, #1
        adc     r1, r1, r1
        lsl     r0, r0, #1
        cmp     r1, r5
        blo     4f
        sub     r1, r1, r5
        orr     r0, r0, #1
4:      subs    r2, r2, #1
        bne     3b
        cmp     r6, #0
        beq     5f
        neg     r0, r0
5:      cmp     r7, #0
        beq     6f
        neg     r1, r1
6:      pop     {r4-r9, pc}
.ltorg

h_int_divide:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hid_missing
        bl      int16_value
        cmp     r1, #0
        beq     hid_type
        mov     r7, r0
        cmp     r7, #0
        beq     hid_zero
        ldr     r8, [r4, #OBJ_DATA]
        ldr     r8, [r8]
        mov     r0, r8
        mov     r1, r7
        bl      sdivmod
        mov     r9, r0
        mov     r0, r9
        bl      int_range_check
        cmp     r0, #0
        bne     hid_over
        mov     r0, r9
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
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hir_missing
        bl      int16_value
        cmp     r1, #0
        beq     hir_type
        mov     r7, r0
        cmp     r7, #0
        beq     hir_zero
        ldr     r8, [r4, #OBJ_DATA]
        ldr     r8, [r8]
        mov     r0, r8
        mov     r1, r7
        bl      sdivmod
        mov     r0, r1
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
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hico_missing
        bl      int16_value
        cmp     r1, #0
        beq     hico_type
        mov     r7, r0
        ldr     r8, [r4, #OBJ_DATA]
        ldr     r8, [r8]
        cmp     r8, r7
        blt     hico_less
        bgt     hico_greater
        mov     r0, #0
        b       hico_ret
hico_less:
        mvn     r0, #0
        b       hico_ret
hico_greater:
        mov     r0, #1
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
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r0, [r7]
        bl      int_to_dec
        bl      make_string
        HR
.ltorg

@ ---------------------------------------------------------------
@ Class.
h_class_getname:
        HP
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r0, [r7, #CD_NAME]
        ldr     r1, [r7, #CD_NAMELEN]
        bl      make_string
        HR

h_class_getparent:
        HP
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r7, [r7, #CD_PARENT]
        cmp     r7, #0
        beq     1f
        ldr     r0, [r7, #CD_OBJ]
        HR
1:      ldr     r0, =null_obj
        ldr     r0, [r0]
        HR

h_class_getsize:
        HP
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r0, [r7, #CD_SIZE]
        bl      make_int16
        HR

@ r0 = list, r1 = name ptr, r2 = len.  Returns 1 when the list already
@ holds a Method with that name.
method_name_exists:
        push    {r4-r9, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, r2
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r8, [r4, #OBJ_LEN]
        lsr     r8, r8, #2
        mov     r9, #0
1:      cmp     r9, r8
        bhs     4f
        ldr     r0, [r7, r9, lsl #2]
        ldr     r0, [r0, #OBJ_DATA]
        ldr     r1, [r0, #ME_LEN]
        cmp     r1, r6
        bne     3f
        ldr     r0, [r0, #ME_NAME]
        mov     r1, r5
        mov     r2, r6
        bl      mem_eq
        cmp     r0, #0
        bne     5f
3:      add     r9, r9, #1
        b       1b
4:      mov     r0, #0
        pop     {r4-r9, pc}
5:      mov     r0, #1
        pop     {r4-r9, pc}

@ Collect method entries from the class chain into an ObjectList.
@ r0 = class desc, r1 = 0 instance / 1 static (static only current class).
class_collect_methods:
        push    {r4-r11, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r0, #8
        bl      make_list
        mov     r6, r0
1:      cmp     r4, #0
        beq     4f
        cmp     r5, #0
        bne     11f
        ldr     r7, [r4, #CD_IMETH]
        b       12f
11:     ldr     r7, [r4, #CD_SMETH]
12:     cmp     r7, #0
        beq     3f
2:      ldr     r8, [r7, #ME_NAME]
        cmp     r8, #0
        beq     3f
        mov     r0, r6
        mov     r1, r8
        ldr     r2, [r7, #ME_LEN]
        bl      method_name_exists
        cmp     r0, #0
        bne     21f
        mov     r0, r7
        bl      make_method_obj
        mov     r9, r0
        mov     r0, r6
        mov     r1, r9
        bl      list_add
21:     add     r7, r7, #ME_SIZE
        b       2b
3:      cmp     r5, #0
        bne     4f
        ldr     r4, [r4, #CD_PARENT]
        b       1b
4:      mov     r0, r6
        pop     {r4-r11, pc}

h_class_getmethods:
        HP
        ldr     r0, [r4, #OBJ_DATA]
        mov     r1, #0
        bl      class_collect_methods
        HR

h_class_getsmethods:
        HP
        ldr     r0, [r4, #OBJ_DATA]
        mov     r1, #1
        bl      class_collect_methods
        HR

@ ---------------------------------------------------------------
@ Console.
h_console_print:
        HP
        mov     r7, #0                  @ no line ending
        b       hcp_common
h_console_printline:
        HP
        mov     r7, #1
hcp_common:
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hcp_missing
        mov     r8, r0
        bl      is_array_obj
        cmp     r0, #0
        beq     hcp_string
        mov     r0, r8
        bl      print_result
        b       hcp_return
hcp_string:
        mov     r0, r8
        bl      string_value
        cmp     r2, #0
        beq     hcp_type
        bl      print_bytes_raw
        cmp     r7, #0
        beq     hcp_return
        mov     r0, #13
        bl      console_write
        b       hcp_return
hcp_missing:
        bl      error_arg_missing
        HR
hcp_type:
        bl      error_arg_type
        HR
hcp_return:
        ldr     r0, =console_class
        ldr     r0, [r0, #CD_OBJ]
        HR

h_console_readline:
        push    {r4-r6, lr}
        mov     r4, #0                  @ length
1:      bl      platform_keyboard_poll
        cmp     r0, #0xff
        beq     1b
        cmp     r0, #13
        beq     hcr_done
        cmp     r0, #0x7f
        beq     hcr_del
        cmp     r0, #0x08
        beq     hcr_del
        cmp     r0, #0x20
        blo     1b
        cmp     r0, #0x7e
        bhi     1b
        cmp     r4, #127
        bhs     1b
        ldr     r1, =readline_buf
        strb    r0, [r1, r4]
        add     r4, r4, #1
        mov     r5, r0
        mov     r0, r5
        bl      console_write
        b       1b
hcr_del:
        cmp     r4, #0
        beq     1b
        sub     r4, r4, #1
        bl      console_backspace
        b       1b
hcr_done:
        mov     r0, #13
        bl      console_write
        ldr     r0, =readline_buf
        mov     r1, r4
        bl      make_string
        pop     {r4-r6, pc}

h_console_getrenderer:
        ldr     r0, =dev_console_renderer_obj
        ldr     r0, [r0]
        bx      lr

h_console_return:
        ldr     r0, =console_class
        ldr     r0, [r0, #CD_OBJ]
        bx      lr

@ ---------------------------------------------------------------
@ Error.
h_error_getmessage:
        HP
        ldr     r0, [r4, #OBJ_DATA]
        ldr     r1, [r4, #OBJ_LEN]
        bl      make_string
        HR

h_error_tostring:
        HP
        ldr     r0, [r4, #OBJ_DATA]
        ldr     r1, [r4, #OBJ_LEN]
        ldr     r2, =txt_error_prefix
        mov     r3, #7
        mov     r11, r0
        mov     r10, r1
        mov     r0, r2
        mov     r1, r3
        mov     r2, r11
        mov     r3, r10
        bl      make_concat_string
        HR
.ltorg

@ ---------------------------------------------------------------
@ Boolean, Null, Method.
h_boolean_tostring:
        HP
        ldr     r7, [r4, #OBJ_AUX]
        cmp     r7, #0
        beq     1f
        ldr     r0, =txt_true
        mov     r1, #4
        b       2f
1:      ldr     r0, =txt_false
        mov     r1, #5
2:      bl      make_string
        HR
h_boolean_true:
        ldr     r0, =bool_true_obj
        ldr     r0, [r0]
        bx      lr
h_boolean_false:
        ldr     r0, =bool_false_obj
        ldr     r0, [r0]
        bx      lr
h_null_tostring:
        ldr     r0, =txt_null
        mov     r1, #4
        b       make_string
h_null_value:
        ldr     r0, =null_obj
        ldr     r0, [r0]
        bx      lr
h_method_getname:
        HP
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r0, [r7, #ME_NAME]
        ldr     r1, [r7, #ME_LEN]
        bl      make_string
        HR
h_method_getargs:
        mov     r0, #8
        b       make_list
.ltorg

@ ---------------------------------------------------------------
@ Array / ObjectArray.
h_array_getsize:
        HP
        ldr     r0, [r4, #OBJ_LEN]
        lsr     r0, r0, #2
        bl      make_int16
        HR
h_array_get:
        HP
        b       h_array_get_common
h_array_get_common:
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hag_missing
        bl      int16_value
        cmp     r1, #0
        beq     hag_type
        mov     r7, r0
        ldr     r8, [r4, #OBJ_LEN]
        lsr     r8, r8, #2
        cmp     r7, #0
        blt     hag_range
        cmp     r7, r8
        bhs     hag_range
        ldr     r9, [r4, #OBJ_DATA]
        ldr     r0, [r9, r7, lsl #2]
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
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     has_missing
        bl      int16_value
        cmp     r1, #0
        beq     has_type
        mov     r7, r0
        mov     r0, #1
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     has_missing
        mov     r8, r0
        ldr     r9, [r4, #OBJ_LEN]
        lsr     r9, r9, #2
        cmp     r7, #0
        blt     has_range
        cmp     r7, r9
        bhs     has_range
        ldr     r10, [r4, #OBJ_DATA]
        str     r8, [r10, r7, lsl #2]
        mov     r0, r4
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
        ldr     r7, [r4, #OBJ_LEN]
        lsr     r7, r7, #2
        cmp     r7, #0
        beq     1f
        ldr     r8, [r4, #OBJ_DATA]
        ldr     r0, [r8]
        HR
1:      bl      error_index_range
        HR
h_array_last:
        HP
        ldr     r7, [r4, #OBJ_LEN]
        lsr     r7, r7, #2
        cmp     r7, #0
        beq     1f
        sub     r7, r7, #1
        ldr     r8, [r4, #OBJ_DATA]
        ldr     r0, [r8, r7, lsl #2]
        HR
1:      bl      error_index_range
        HR
h_objectarray_create:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hoac_missing
        bl      int16_value
        cmp     r1, #0
        beq     hoac_type
        cmp     r0, #0
        blt     hoac_range
        mov     r7, r0
        mov     r0, r7
        lsl     r0, r0, #2
        add     r0, r0, #4
        bl      data_alloc
        mov     r8, r0
        mov     r1, #0
        mov     r2, #0
1:      str     r2, [r8, r1, lsl #2]
        add     r1, r1, #1
        add     r3, r7, #1
        cmp     r1, r3
        bne     1b
        ldr     r0, =objectarray_class
        mov     r1, r8
        lsl     r2, r7, #2
        bl      make_object_span
        str     r7, [r0, #OBJ_AUX]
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
.ltorg

@ ---------------------------------------------------------------
@ List and ObjectList.
h_list_getsize:
        HP
        ldr     r0, [r4, #OBJ_LEN]
        lsr     r0, r0, #2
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
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hla_missing
        mov     r1, r0
        mov     r0, r4
        bl      list_add
        HR
hla_missing:
        bl      error_arg_missing
        HR
h_list_remove:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hlr_missing
        bl      int16_value
        cmp     r1, #0
        beq     hlr_type
        mov     r7, r0
        ldr     r8, [r4, #OBJ_LEN]
        lsr     r8, r8, #2
        cmp     r7, #0
        blt     hlr_range
        cmp     r7, r8
        bhs     hlr_range
        ldr     r9, [r4, #OBJ_DATA]
        mov     r1, r7
1:      add     r2, r1, #1
        cmp     r2, r8
        bhs     2f
        ldr     r3, [r9, r2, lsl #2]
        str     r3, [r9, r1, lsl #2]
        mov     r1, r2
        b       1b
2:      sub     r8, r8, #1
        lsl     r8, r8, #2
        str     r8, [r4, #OBJ_LEN]
        mov     r0, r4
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
        ldr     r0, [r4, #OBJ_AUX]
        bl      make_int16
        HR
h_list_first:
        b       h_array_first
h_list_last:
        b       h_array_last
h_list_create:
        HP
        cmp     r5, #0
        beq     1f
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     1f
        bl      int16_value
        cmp     r1, #0
        beq     hlc_type
        cmp     r0, #0
        blt     hlc_type
        bl      make_list
        HR
1:      mov     r0, #8
        bl      make_list
        HR
hlc_type:
        bl      error_arg_type
        HR
.ltorg

@ ---------------------------------------------------------------
@ ByteArray.
h_bytearray_create:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hbac_missing
        bl      int16_value
        cmp     r1, #0
        beq     hbac_type
        cmp     r0, #0
        blt     hbac_range
        mov     r7, r0
        add     r0, r7, #4
        bl      data_alloc
        mov     r8, r0
        mov     r1, #0
        mov     r2, r7
1:      cmp     r1, r2
        bhs     2f
        mov     r3, #0
        strb    r3, [r8, r1]
        add     r1, r1, #1
        b       1b
2:      ldr     r0, =bytearray_class
        mov     r1, r8
        mov     r2, r7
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
        ldr     r0, [r4, #OBJ_LEN]
        bl      make_int16
        HR

h_bytearray_first:
        HP
        ldr     r7, [r4, #OBJ_LEN]
        cmp     r7, #0
        beq     1f
        ldr     r8, [r4, #OBJ_DATA]
        ldrb    r0, [r8]
        bl      make_int16
        HR
1:      bl      error_index_range
        HR

h_bytearray_last:
        HP
        ldr     r7, [r4, #OBJ_LEN]
        cmp     r7, #0
        beq     1f
        sub     r7, r7, #1
        ldr     r8, [r4, #OBJ_DATA]
        ldrb    r0, [r8, r7]
        bl      make_int16
        HR
1:      bl      error_index_range
        HR
h_bytearray_get:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hbag_missing
        bl      int16_value
        cmp     r1, #0
        beq     hbag_type
        mov     r7, r0
        cmp     r7, #0
        blt     hbag_range
        ldr     r8, [r4, #OBJ_LEN]
        cmp     r7, r8
        bhs     hbag_range
        ldr     r9, [r4, #OBJ_DATA]
        ldrb    r0, [r9, r7]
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
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hbas_missing
        bl      int16_value
        cmp     r1, #0
        beq     hbas_type
        mov     r7, r0
        mov     r0, #1
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     hbas_missing
        bl      int16_value
        cmp     r1, #0
        beq     hbas_type
        mov     r8, r0
        cmp     r7, #0
        blt     hbas_range
        ldr     r9, [r4, #OBJ_LEN]
        cmp     r7, r9
        bhs     hbas_range
        ldr     r10, [r4, #OBJ_DATA]
        strb    r8, [r10, r7]
        mov     r0, r4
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
.ltorg

@ Array/List/ByteArray ToString: "[a, b, c]" or "[]".
h_array_tostring:
        HP
        mov     r0, #2048
        bl      data_alloc
        mov     r9, r0                  @ output buffer
        mov     r10, #0                 @ output length
        mov     r2, #'['
        strb    r2, [r9, r10]
        add     r10, r10, #1
        ldr     r0, [r4, #OBJ_CLASS]
        ldr     r1, =bytearray_class
        cmp     r0, r1
        bne     hat_objects
        @ ByteArray values.
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r8, [r4, #OBJ_LEN]
        mov     r11, #0
1:      cmp     r11, r8
        bhs     hat_close
        cmp     r11, #0
        beq     11f
        mov     r2, #','
        strb    r2, [r9, r10]
        add     r10, r10, #1
        mov     r2, #' '
        strb    r2, [r9, r10]
        add     r10, r10, #1
11:     ldrb    r0, [r7, r11]
        bl      int_to_dec
        mov     r2, #0
12:     cmp     r2, r1
        bhs     13f
        ldrb    r3, [r0, r2]
        strb    r3, [r9, r10]
        add     r10, r10, #1
        add     r2, r2, #1
        b       12b
13:     add     r11, r11, #1
        b       1b
hat_objects:
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r8, [r4, #OBJ_LEN]
        lsr     r8, r8, #2
        mov     r11, #0
2:      cmp     r11, r8
        bhs     hat_close
        cmp     r11, #0
        beq     21f
        mov     r2, #','
        strb    r2, [r9, r10]
        add     r10, r10, #1
        mov     r2, #' '
        strb    r2, [r9, r10]
        add     r10, r10, #1
21:     ldr     r0, [r7, r11, lsl #2]
        cmp     r0, #0
        bne     hat_elem
        ldr     r0, =null_obj
        ldr     r0, [r0]
hat_elem:
        ldr     r1, [r0, #OBJ_CLASS]
        ldr     r2, =string_class
        cmp     r1, r2
        bne     hat_obj_elem
        @ Quote string elements.
        mov     r2, #'"'
        strb    r2, [r9, r10]
        add     r10, r10, #1
        ldr     r1, [r0, #OBJ_DATA]
        ldr     r2, [r0, #OBJ_LEN]
        mov     r3, #0
24:     cmp     r3, r2
        bhs     25f
        ldrb    r12, [r1, r3]
        strb    r12, [r9, r10]
        add     r10, r10, #1
        add     r3, r3, #1
        b       24b
25:     mov     r2, #'"'
        strb    r2, [r9, r10]
        add     r10, r10, #1
        b       23f
hat_obj_elem:
        bl      call_tostring
        ldr     r1, [r0, #OBJ_DATA]
        ldr     r2, [r0, #OBJ_LEN]
        mov     r3, #0
22:     cmp     r3, r2
        bhs     23f
        ldrb    r12, [r1, r3]
        strb    r12, [r9, r10]
        add     r10, r10, #1
        add     r3, r3, #1
        b       22b
23:     add     r11, r11, #1
        b       2b
hat_close:
        mov     r2, #']'
        strb    r2, [r9, r10]
        add     r10, r10, #1
        mov     r0, r9
        mov     r1, r10
        bl      make_string
        HR
.ltorg

@ ---------------------------------------------------------------
@ Device.
h_device_getname:
        HP
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r0, [r7, #0]
        ldr     r1, [r7, #4]
        bl      make_string
        HR
h_device_getkind:
        HP
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r0, [r7, #8]
        ldr     r1, [r7, #12]
        bl      make_string
        HR
h_device_tostring:
        b       h_device_getname
.ltorg

@ ---------------------------------------------------------------
@ Storage devices.
h_storage_getremovable:
        ldr     r0, =bool_true_obj
        ldr     r0, [r0]
        bx      lr
h_storage_getblocksize:
        mov     r0, #512
        b       make_int16
h_storage_readblock:
        ldr     r0, =txt_no_sd
        b       make_error_z
h_storage_writeblock:
        ldr     r0, =txt_no_sd
        b       make_error_z
h_storage_getpartitions:
        mov     r0, #8
        b       make_list
h_storage_getfilesystem:
        ldr     r0, =txt_no_fs
        b       make_error_z
h_clock_ticks:
        push    {r4, lr}
        bl      platform_ticks
        lsl     r0, r0, #16
        asr     r0, r0, #16
        bl      make_int16
        pop     {r4, pc}

@ ---------------------------------------------------------------
@ System.
h_system_shutdown:
        push    {r4, lr}
        bl      platform_shutdown
        ldr     r0, =txt_not_supported
        bl      make_error_z
        pop     {r4, pc}
h_system_reset:
        push    {r4, lr}
        bl      platform_reset
        ldr     r0, =txt_not_supported
        bl      make_error_z
        pop     {r4, pc}
h_system_getplatform:
        ldr     r0, =txt_platform
        mov     r1, #22
        b       make_string
h_system_getavailablememory:
        ldr     r1, =cell_heap
        ldr     r2, [r1]
        ldr     r1, =0x01800000
        sub     r2, r1, r2
        ldr     r1, =data_heap
        ldr     r3, [r1]
        ldr     r1, =0x04000000
        sub     r3, r1, r3
        add     r0, r2, r3
        ldr     r1, =32767
        cmp     r0, r1
        movhi   r0, r1
        b       make_int16
h_system_getdevices:
        mov     r0, #0
        mov     r1, #0
        b       build_device_list
h_system_getprocessors:
        push    {r4-r6, lr}
        mov     r0, #8
        bl      make_list
        mov     r4, r0
        mov     r5, #0
1:      cmp     r5, #1
        bhs     2f
        mov     r0, r5
        bl      make_processor_obj
        mov     r1, r0
        mov     r0, r4
        bl      list_add
        add     r5, r5, #1
        b       1b
2:      mov     r0, r4
        pop     {r4-r6, pc}
h_processor_getindex:
        ldr     r0, [r0, #OBJ_DATA]
        ldr     r0, [r0]
        b       make_int16
h_processor_tostring:
        ldr     r0, =txt_processor_name
        mov     r1, #12
        b       make_string
h_system_getconsole:
        ldr     r0, =kd_console
        mov     r1, #7
        b       build_device_list
h_system_getkeyboard:
        ldr     r0, =kd_keyboard
        mov     r1, #8
        b       build_device_list
h_system_getclock:
        ldr     r0, =kd_clock_k
        mov     r1, #5
        b       build_device_list
h_system_getstorage:
        ldr     r0, =kd_storage
        mov     r1, #7
        b       build_device_list
h_system_getgraphics:
        ldr     r0, =kd_graphics
        mov     r1, #8
        b       build_device_list
h_system_getaudio:
        ldr     r0, =kd_audio
        mov     r1, #5
        b       build_device_list
h_system_getnetwork:
        ldr     r0, =kd_network
        mov     r1, #7
        b       build_device_list
.ltorg

.section .rodata
.balign 4
txt_not_supported: .asciz "Not supported on this platform"
txt_error_prefix:  .ascii "error: "
txt_true:          .ascii "true"
txt_false:         .ascii "false"
txt_null:          .ascii "null"
txt_no_sd:         .asciz "No SD card in slot"
txt_no_fs:         .asciz "No file system"
txt_platform:      .ascii "Raspberry Pi 1 Model A"
txt_processor_name: .ascii "ARM1176JZF-S"
kd_console:        .ascii "console"
kd_keyboard:       .ascii "keyboard"
kd_clock_k:        .ascii "clock"
kd_storage:        .ascii "storage"
kd_graphics:       .ascii "graphics"
kd_audio:          .ascii "audio"
kd_network:        .ascii "network"

.section .bss
.balign 4
readline_buf:      .skip 128
