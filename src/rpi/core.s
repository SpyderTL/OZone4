@ OZone4 - Raspberry Pi 1 core: heap, objects, evaluator and shell.

.syntax unified
.arm

.equ OBJ_CLASS,     0
.equ OBJ_DATA,      4
.equ OBJ_LEN,       8
.equ OBJ_AUX,       12
.equ OBJ_SIZE,      16

.equ CD_NAME,       0
.equ CD_NAMELEN,    4
.equ CD_PARENT,     8
.equ CD_IMETH,      12
.equ CD_SMETH,      16
.equ CD_SIZE,       20
.equ CD_OBJ,        24
.equ CD_TOTAL,      32

.equ ME_NAME,       0
.equ ME_LEN,        4
.equ ME_FUNC,       8
.equ ME_SIZE,       12

.equ CELLBASE,      0x01000000
.equ CELLEND,       0x01800000
.equ DATABASE,      0x02000000
.equ DATAEND,       0x04000000

.equ KEY_NONE,      0xff
.equ KEY_UP,        0x80
.equ KEY_UP_FWD,    0x81
.equ KEY_STOP,      0x82

.equ LINEMAX,       127

.section .text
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

@ ---------------------------------------------------------------
core_init:
        push    {r4, lr}
        ldr     r0, =CELLBASE
        ldr     r1, =cell_heap
        str     r0, [r1]
        ldr     r0, =DATABASE
        ldr     r1, =data_heap
        str     r0, [r1]
        bl      classes_initialize
        bl      pi_devices_init
        pop     {r4, pc}

@ ---------------------------------------------------------------
@ Heap and object helpers.
.global obj_new
@ r0 = class descriptor.  Returns r0 = new zeroed object.
obj_new:
        ldr     r1, =cell_heap
        ldr     r2, [r1]
        mov     r3, r2
        add     r3, r3, #OBJ_SIZE
        str     r3, [r1]
        mov     r3, #0
        str     r0, [r2, #OBJ_CLASS]
        str     r3, [r2, #OBJ_DATA]
        str     r3, [r2, #OBJ_LEN]
        str     r3, [r2, #OBJ_AUX]
        mov     r0, r2
        bx      lr

@ r0 = size in bytes.  Returns r0 = zeroed/aligned memory.
.global data_alloc
data_alloc:
        ldr     r1, =data_heap
        ldr     r2, [r1]
        add     r3, r2, r0
        add     r3, r3, #3
        bic     r3, r3, #3
        str     r3, [r1]
        mov     r0, r2
        sub     r1, r3, r2
        mov     r3, #0
1:      cmp     r1, #0
        beq     2f
        sub     r1, r1, #1
        strb    r3, [r0, r1]
        b       1b
2:      bx      lr

@ r0 = class, r1 = data ptr, r2 = len.  Returns r0 = object.
.global make_object_span
make_object_span:
        push    {r4-r6, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, r2
        bl      obj_new
        str     r5, [r0, #OBJ_DATA]
        str     r6, [r0, #OBJ_LEN]
        pop     {r4-r6, pc}

@ r0 = bytes ptr, r1 = length.  Returns r0 = String object.
.global make_string
make_string:
        push    {r4-r7, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r0, r5
        bl      data_alloc
        mov     r6, r0
        mov     r1, #0
1:      cmp     r1, r5
        bhs     2f
        ldrb    r2, [r4, r1]
        strb    r2, [r6, r1]
        add     r1, r1, #1
        b       1b
2:      ldr     r0, =string_class
        mov     r1, r6
        mov     r2, r5
        bl      make_object_span
        pop     {r4-r7, pc}

.global make_string_len
make_string_len:
        b       make_string

@ r0 = zero-terminated bytes ptr.  Returns String object.
.global make_string_z
make_string_z:
        push    {r4, lr}
        mov     r4, r0
        mov     r1, #0
1:      ldrb    r2, [r4, r1]
        cmp     r2, #0
        beq     2f
        add     r1, r1, #1
        b       1b
2:      mov     r0, r4
        bl      make_string
        pop     {r4, pc}

@ r0 = signed value.  Returns r0 = Integer16 object.
.global make_int16
make_int16:
        push    {r4-r6, lr}
        mov     r4, r0
        mov     r0, #4
        bl      data_alloc
        mov     r5, r0
        str     r4, [r5]
        ldr     r0, =integer16_class
        mov     r1, r5
        mov     r2, #4
        bl      make_object_span
        pop     {r4-r6, pc}

@ r0 = message ptr, r1 = length.  Returns r0 = Error object.
.global make_error
make_error:
        push    {r4-r7, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r0, r5
        add     r0, r0, #1
        bl      data_alloc
        mov     r6, r0
        mov     r1, #0
1:      cmp     r1, r5
        bhs     2f
        ldrb    r2, [r4, r1]
        strb    r2, [r6, r1]
        add     r1, r1, #1
        b       1b
2:      mov     r2, #0
        strb    r2, [r6, r5]
        ldr     r0, =error_class
        mov     r1, r6
        mov     r2, r5
        bl      make_object_span
        pop     {r4-r7, pc}

.global make_error_z
make_error_z:
        push    {r4, lr}
        mov     r4, r0
        mov     r1, #0
1:      ldrb    r2, [r4, r1]
        cmp     r2, #0
        beq     2f
        add     r1, r1, #1
        b       1b
2:      mov     r0, r4
        bl      make_error
        pop     {r4, pc}

@ r0 = capacity.  Returns r0 = ObjectList object.
.global make_list
make_list:
        push    {r4-r6, lr}
        mov     r4, r0
        cmp     r4, #0
        bge     1f
        mov     r4, #8
1:      lsl     r0, r4, #2
        bl      data_alloc
        mov     r5, r0
        ldr     r0, =objectlist_class
        mov     r1, r5
        mov     r2, #0
        bl      make_object_span
        str     r4, [r0, #OBJ_AUX]
        pop     {r4-r6, pc}

@ r0 = list, r1 = object ptr.  Adds, growing when full.  Returns r0 = list.
.global list_add
list_add:
        push    {r4-r8, lr}
        mov     r4, r0
        mov     r5, r1
        ldr     r6, [r4, #OBJ_LEN]
        lsr     r6, r6, #2              @ count
        ldr     r7, [r4, #OBJ_AUX]      @ capacity
        cmp     r6, r7
        blo     3f
        @ Grow: new capacity = max(8, capacity*2).
        cmp     r7, #8
        bhs     1f
        mov     r7, #8
        b       2f
1:      lsl     r7, r7, #1
2:      mov     r0, r7
        lsl     r0, r0, #2
        bl      data_alloc
        mov     r8, r0                  @ new data
        ldr     r2, [r4, #OBJ_DATA]
        mov     r3, #0
21:     cmp     r3, r6
        bhs     22f
        ldr     r0, [r2, r3, lsl #2]
        str     r0, [r8, r3, lsl #2]
        add     r3, r3, #1
        b       21b
22:     str     r8, [r4, #OBJ_DATA]
        str     r7, [r4, #OBJ_AUX]
3:      ldr     r2, [r4, #OBJ_DATA]
        str     r5, [r2, r6, lsl #2]
        add     r6, r6, #1
        lsl     r6, r6, #2
        str     r6, [r4, #OBJ_LEN]
        mov     r0, r4
        pop     {r4-r8, pc}

@ ---------------------------------------------------------------
@ Message buffer helpers.
msg_clear:
        ldr     r0, =msg_len
        mov     r1, #0
        str     r1, [r0]
        bx      lr

@ r0 = bytes, r1 = len
msg_append_bytes:
        push    {r4-r6, lr}
        mov     r4, r0
        mov     r5, r1
        ldr     r6, =msg_len
        ldr     r2, [r6]
        mov     r3, #0
1:      cmp     r3, r5
        bhs     2f
        ldrb    r0, [r4, r3]
        ldr     r1, =msg_buf
        add     r1, r1, r2
        strb    r0, [r1]
        add     r2, r2, #1
        add     r3, r3, #1
        b       1b
2:      str     r2, [r6]
        pop     {r4-r6, pc}

@ r0 = zero-terminated bytes
msg_append_z:
        push    {r4, lr}
        mov     r4, r0
        mov     r1, #0
1:      ldrb    r2, [r4, r1]
        cmp     r2, #0
        beq     2f
        add     r1, r1, #1
        b       1b
2:      mov     r0, r4
        bl      msg_append_bytes
        pop     {r4, pc}

@ r0 = character
msg_append_char:
        ldr     r1, =msg_len
        ldr     r2, [r1]
        ldr     r3, =msg_buf
        add     r3, r3, r2
        strb    r0, [r3]
        add     r2, r2, #1
        str     r2, [r1]
        bx      lr

msg_finish:
        ldr     r0, =msg_buf
        ldr     r1, =msg_len
        ldr     r1, [r1]
        b       make_error
.ltorg

error_arg_missing:
        ldr     r0, =et_arg_missing
        b       make_error_z
error_arg_type:
        ldr     r0, =et_arg_type
        b       make_error_z
error_index_range:
        ldr     r0, =et_index_range
        b       make_error_z
error_divide_zero:
        ldr     r0, =et_divide_zero
        b       make_error_z
error_overflow:
        push    {r4-r6, lr}
        bl      msg_clear
        ldr     r0, =et_overflow
        bl      msg_append_z
        ldr     r0, =cur_m_name
        ldr     r1, [r0]
        ldr     r0, =cur_m_len
        ldr     r2, [r0]
        ldr     r0, =cur_m_name
        ldr     r0, [r0]
        bl      msg_append_bytes
        bl      msg_finish
        pop     {r4-r6, pc}
error_literal_overflow:
        ldr     r0, =et_literal_overflow
        b       make_error_z
error_syntax:
        ldr     r0, =et_syntax
        b       make_error_z
error_too_deep:
        ldr     r0, =et_too_deep
        b       make_error_z
error_out_of_memory:
        ldr     r0, =et_oom
        b       make_error_z
.global error_message_z
error_message_z:
        b       make_error_z

@ r0 = name ptr, r1 = name len.  Unknown class "Name".
error_unknown_class:
        push    {r4-r6, lr}
        mov     r4, r0
        mov     r5, r1
        bl      msg_clear
        ldr     r0, =et_unknown_class
        bl      msg_append_z
        mov     r0, #'"'
        bl      msg_append_char
        mov     r0, r4
        mov     r1, r5
        bl      msg_append_bytes
        mov     r0, #'"'
        bl      msg_append_char
        bl      msg_finish
        pop     {r4-r6, pc}

@ r0 = class descriptor, r1 = method name ptr, r2 = method name len.
error_no_method:
        push    {r4-r6, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, r2
        bl      msg_clear
        ldr     r0, [r4, #CD_NAME]
        ldr     r1, [r4, #CD_NAMELEN]
        bl      msg_append_bytes
        ldr     r0, =et_no_method
        bl      msg_append_z
        mov     r0, #'"'
        bl      msg_append_char
        mov     r0, r5
        mov     r1, r6
        bl      msg_append_bytes
        mov     r0, #'"'
        bl      msg_append_char
        bl      msg_finish
        pop     {r4-r6, pc}
.ltorg

@ r0 = object.  Returns r0 = 1 when it is an Error, else 0.
.global is_error
is_error:
        ldr     r1, [r0, #OBJ_CLASS]
        ldr     r2, =error_class
        cmp     r1, r2
        moveq   r0, #1
        movne   r0, #0
        bx      lr

@ r0 = index, r1 = argc, r2 = args array.  Returns r0 = object or 0.
.global get_arg
get_arg:
        cmp     r0, r1
        bhs     1f
        ldr     r0, [r2, r0, lsl #2]
        bx      lr
1:      mov     r0, #0
        bx      lr

@ r0 = Integer16 object.  Returns r0 = signed value, r1 = 1 if valid else 0.
.global int16_value
int16_value:
        ldr     r2, [r0, #OBJ_CLASS]
        ldr     r3, =integer16_class
        cmp     r2, r3
        bne     1f
        ldr     r2, [r0, #OBJ_DATA]
        cmp     r2, #0
        beq     1f
        ldr     r0, [r2]
        mov     r1, #1
        bx      lr
1:      mov     r0, #0
        mov     r1, #0
        bx      lr

@ r0 = String object.  Returns r0 = data ptr, r1 = len, r2 = 1 if valid.
.global string_value
string_value:
        ldr     r3, [r0, #OBJ_CLASS]
        ldr     r12, =string_class
        cmp     r3, r12
        bne     1f
        ldr     r2, [r0, #OBJ_DATA]
        ldr     r1, [r0, #OBJ_LEN]
        mov     r0, r2
        mov     r2, #1
        bx      lr
1:      mov     r0, #0
        mov     r1, #0
        mov     r2, #0
        bx      lr

@ r0 = signed value.  Returns r0 = decimal string ptr in num_buf, r1 = len.
.global int_to_dec
int_to_dec:
        push    {r4-r8, lr}
        ldr     r4, =num_buf
        mov     r5, #0                  @ is negative
        cmp     r0, #0
        bge     1f
        mov     r5, #1
        neg     r0, r0
1:      mov     r6, #0                  @ digit count
        cmp     r0, #0
        bne     2f
        mov     r2, #'0'
        strb    r2, [r4]
        mov     r6, #1
        b       4f
2:      ldr     r7, =10
3:      mov     r1, r7
        mov     r2, #0
        @ simple repeated subtraction is fine for 16-bit values
31:     cmp     r0, r7
        blo     32f
        sub     r0, r0, r7
        add     r2, r2, #1
        b       31b
32:     add     r3, r0, #'0'
        strb    r3, [r4, r6]
        add     r6, r6, #1
        mov     r0, r2
        cmp     r0, #0
        bne     3b
        @ reverse digits in place
        mov     r1, #0
        sub     r2, r6, #1
33:     cmp     r1, r2
        bge     4f
        ldrb    r3, [r4, r1]
        ldrb    r12, [r4, r2]
        strb    r12, [r4, r1]
        strb    r3, [r4, r2]
        add     r1, r1, #1
        sub     r2, r2, #1
        b       33b
4:      cmp     r5, #0
        beq     5f
        @ shift right one and put minus in front
        mov     r1, r6
41:     subs    r2, r1, #1
        blt     42f
        ldrb    r3, [r4, r2]
        add     r12, r2, #1
        strb    r3, [r4, r12]
        mov     r1, r2
        b       41b
42:     mov     r3, #'-'
        strb    r3, [r4]
        add     r6, r6, #1
5:      mov     r0, r4
        mov     r1, r6
        pop     {r4-r8, pc}
.ltorg

@ r0 = bytes ptr, r1 = len.  Returns r0 = signed value, r1 = 1 on success.
@ Parses an optional minus sign followed by decimal digits, Integer16 range.
.global str_to_int16
str_to_int16:
        push    {r4-r7, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, #0                  @ value
        mov     r7, #0                  @ negative flag
        mov     r12, #0                 @ index
        cmp     r5, #0
        beq     sti_bad
        ldrb    r0, [r4]
        cmp     r0, #'-'
        bne     1f
        mov     r7, #1
        mov     r12, #1
1:      mov     r3, r12                 @ digit count
2:      cmp     r12, r5
        bhs     4f
        ldrb    r0, [r4, r12]
        sub     r1, r0, #'0'
        cmp     r1, #9
        bhi     sti_bad
        mov     r2, #10
        mul     r6, r6, r2
        add     r6, r6, r1
        ldr     r2, =40000
        cmp     r6, r2
        bhi     sti_bad
        add     r12, r12, #1
        b       2b
4:      cmp     r12, r3
        beq     sti_bad
        cmp     r12, #0
        beq     sti_bad
        cmp     r7, #0
        bne     5f
        ldr     r2, =32767
        cmp     r6, r2
        bhi     sti_bad
        mov     r0, r6
        mov     r1, #1
        pop     {r4-r7, pc}
5:      cmp     r6, #32768
        bhi     sti_bad
        neg     r0, r6
        mov     r1, #1
        pop     {r4-r7, pc}
sti_bad:
        mov     r0, #0
        mov     r1, #0
        pop     {r4-r7, pc}
.ltorg

@ ---------------------------------------------------------------
@ Lookup helpers.
@ r0 = bytes a, r1 = bytes b, r2 = len.  Returns r0 = 1 on equal.
mem_eq:
        push    {r4, lr}
        mov     r3, #0
1:      cmp     r3, r2
        bhs     2f
        ldrb    r12, [r0, r3]
        ldrb    r4, [r1, r3]
        cmp     r12, r4
        bne     3f
        add     r3, r3, #1
        b       1b
2:      mov     r0, #1
        pop     {r4, pc}
3:      mov     r0, #0
        pop     {r4, pc}

@ r0 = class descriptor.  Returns r0 = Class object.
.global class_object
class_object:
        ldr     r0, [r0, #CD_OBJ]
        bx      lr

@ r0 = name ptr, r1 = len.  Returns r0 = class descriptor or 0.
.global class_find
class_find:
        push    {r4-r7, lr}
        mov     r4, r0
        mov     r5, r1
        ldr     r6, =class_list
1:      ldr     r7, [r6], #4
        cmp     r7, #0
        beq     2f
        ldr     r0, [r7, #CD_NAMELEN]
        cmp     r0, r5
        bne     1b
        ldr     r0, [r7, #CD_NAME]
        mov     r1, r4
        mov     r2, r5
        bl      mem_eq
        cmp     r0, #0
        beq     1b
        mov     r0, r7
        pop     {r4-r7, pc}
2:      mov     r0, #0
        pop     {r4-r7, pc}

@ r0 = class desc, r1 = 0 instance / 1 static, r2 = name ptr, r3 = name len.
@ Returns r0 = handler or 0.
.global find_method
find_method:
        push    {r4-r10, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, r2
        mov     r7, r3
fm_class:
        cmp     r4, #0
        beq     fm_none
        cmp     r5, #0
        bne     1f
        ldr     r8, [r4, #CD_IMETH]
        b       2f
1:      ldr     r8, [r4, #CD_SMETH]
2:      cmp     r8, #0
        beq     fm_parent
fm_entry:
        ldr     r9, [r8, #ME_NAME]
        cmp     r9, #0
        beq     fm_parent
        ldr     r10, [r8, #ME_LEN]
        cmp     r10, r7
        bne     fm_next
        mov     r0, r9
        mov     r1, r6
        mov     r2, r7
        bl      mem_eq
        cmp     r0, #0
        beq     fm_next
        ldr     r0, [r8, #ME_FUNC]
        pop     {r4-r10, pc}
fm_next:
        add     r8, r8, #ME_SIZE
        b       fm_entry
fm_parent:
        ldr     r4, [r4, #CD_PARENT]
        b       fm_class
fm_none:
        mov     r0, #0
        pop     {r4-r10, pc}
.ltorg

@ Call the ToString method of the object in r0.  Returns r0 = String or Error.
.global call_tostring
call_tostring:
        push    {r4-r6, lr}
        mov     r4, r0
        ldr     r0, [r4, #OBJ_CLASS]
        mov     r1, #0
        ldr     r2, =str_Tostring
        mov     r3, #8
        bl      find_method
        cmp     r0, #0
        beq     1f
        mov     r2, #0
        mov     r1, #0
        mov     r1, #0                  @ argc
        mov     r2, #0                  @ args
        mov     r3, r0                  @ handler
        mov     r0, r4                  @ this
        blx     r3
        pop     {r4-r6, pc}
1:      ldr     r0, [r4, #OBJ_CLASS]
        ldr     r1, =str_Tostring
        mov     r2, #8
        bl      error_no_method
        pop     {r4-r6, pc}

@ ---------------------------------------------------------------
@ Evaluator.
.global evaluate_line
evaluate_line:
        push    {r4, lr}
        ldr     r0, =line_buf
        ldr     r1, =parse_ptr
        str     r0, [r1]
        ldr     r1, =eval_depth
        mov     r2, #0
        str     r2, [r1]
        bl      skip_spaces
        bl      peek
        cmp     r0, #0
        beq     el_empty
        bl      eval_chain
        pop     {r4, pc}
el_empty:
        bl      error_syntax
        pop     {r4, pc}

@ Advance parse_ptr while the current character is a space.
skip_spaces:
        push    {r4, lr}
1:      bl      peek
        cmp     r0, #' '
        bne     2f
        ldr     r4, =parse_ptr
        ldr     r1, [r4]
        add     r1, r1, #1
        str     r1, [r4]
        b       1b
2:      pop     {r4, pc}

peek:
        ldr     r1, =parse_ptr
        ldr     r1, [r1]
        ldrb    r0, [r1]
        bx      lr

@ Returns r0 = start ptr, r1 = length, r2 = 1 if a name was read.
parse_name:
        push    {r4-r6, lr}
        ldr     r4, =parse_ptr
        ldr     r5, [r4]                @ start
        mov     r6, #0                  @ length
1:      ldr     r0, [r4]
        ldrb    r0, [r0]
        cmp     r0, #'0'
        blo     2f
        cmp     r0, #'9'
        bls     3f
2:      cmp     r0, #'A'
        blo     4f
        cmp     r0, #'Z'
        bls     3f
        cmp     r0, #'a'
        blo     4f
        cmp     r0, #'z'
        bhi     4f
3:      ldr     r1, [r4]
        add     r1, r1, #1
        str     r1, [r4]
        add     r6, r6, #1
        b       1b
4:      mov     r0, r5
        mov     r1, r6
        cmp     r6, #0
        movne   r2, #1
        moveq   r2, #0
        pop     {r4-r6, pc}

@ Parse optional "(arg,arg,...)" into r0 = args base.
@ Returns r0 = argc (>=0), r1 = error object or 0.
parse_arglist:
        push    {r4-r8, lr}
        mov     r4, r0                  @ args base
        mov     r5, #0                  @ count
        bl      skip_spaces
        bl      peek
        cmp     r0, #'('
        bne     pa_done
        ldr     r6, =parse_ptr
        ldr     r1, [r6]
        add     r1, r1, #1
        str     r1, [r6]
pa_loop:
        bl      skip_spaces
        bl      peek
        cmp     r0, #')'
        beq     pa_close
        cmp     r0, #0
        beq     pa_syntax
        cmp     r5, #8
        bhs     pa_deep
        bl      eval_chain
        mov     r7, r0
        bl      is_error
        cmp     r0, #0
        bne     pa_err_result
        str     r7, [r4, r5, lsl #2]
        add     r5, r5, #1
        bl      skip_spaces
        bl      peek
        cmp     r0, #','
        beq     pa_comma
        cmp     r0, #')'
        beq     pa_close
        b       pa_syntax
pa_comma:
        ldr     r6, =parse_ptr
        ldr     r1, [r6]
        add     r1, r1, #1
        str     r1, [r6]
        b       pa_loop
pa_close:
        ldr     r6, =parse_ptr
        ldr     r1, [r6]
        add     r1, r1, #1
        str     r1, [r6]
pa_done:
        mov     r0, r5
        mov     r1, #0
        pop     {r4-r8, pc}
pa_err_result:
        mov     r0, r5
        mov     r1, r7
        pop     {r4-r8, pc}
pa_syntax:
        bl      error_syntax
        mov     r1, r0
        mov     r0, #0
        pop     {r4-r8, pc}
pa_deep:
        bl      error_too_deep
        mov     r1, r0
        mov     r0, #0
        pop     {r4-r8, pc}
.ltorg

@ Evaluate one literal or chain expression.  Returns r0 = object.
eval_chain:
        push    {r4-r11, lr}
        sub     sp, sp, #40             @ args[8] + alignment
        mov     r7, sp                  @ args base
        ldr     r11, =eval_depth
        ldr     r0, [r11]
        cmp     r0, #16
        bhs     ec_deep
        add     r0, r0, #1
        str     r0, [r11]
        bl      skip_spaces
        bl      peek
        cmp     r0, #'"'
        beq     ec_string
        cmp     r0, #'-'
        beq     ec_number
        cmp     r0, #'0'
        blo     ec_name_start
        cmp     r0, #'9'
        bls     ec_number
ec_name_start:
        bl      parse_name
        cmp     r2, #0
        beq     ec_syntax
        mov     r4, r0                  @ name ptr
        mov     r5, r1                  @ name len
        @ "null" literal?
        cmp     r5, #4
        bne     ec_class_start
        mov     r0, r4
        ldr     r1, =kw_null
        mov     r2, #4
        bl      mem_eq
        cmp     r0, #0
        beq     ec_class_start
        ldr     r4, =null_obj
        ldr     r4, [r4]
        b       ec_chain_loop
ec_class_start:
        mov     r0, r4
        mov     r1, r5
        bl      class_find
        cmp     r0, #0
        beq     ec_unknown_class
        mov     r4, r0                  @ class desc
        bl      skip_spaces
        bl      peek
        cmp     r0, #'.'
        bne     ec_syntax
        ldr     r8, =parse_ptr
        ldr     r1, [r8]
        add     r1, r1, #1
        str     r1, [r8]
        bl      skip_spaces
        bl      parse_name
        cmp     r2, #0
        beq     ec_syntax
        mov     r5, r0                  @ method name ptr
        mov     r6, r1                  @ method name len
        mov     r0, r7
        bl      parse_arglist
        cmp     r1, #0
        bne     ec_return_error_r1
        mov     r8, r0                  @ argc
        mov     r0, r4
        mov     r1, #1                  @ static
        mov     r2, r5
        mov     r3, r6
        bl      find_method
        cmp     r0, #0
        beq     ec_no_method_class
        mov     r9, r0                  @ handler
        ldr     r10, =cur_m_name
        str     r5, [r10]
        ldr     r10, =cur_m_len
        str     r6, [r10]
        mov     r0, r4
        bl      class_object
        mov     r1, r8
        mov     r2, r7
        blx     r9
        mov     r4, r0
        b       ec_chain_loop
ec_unknown_class:
        @ name ptr in r4, length in r5
        mov     r0, r4
        mov     r1, r5
        bl      error_unknown_class
        b       ec_return_r0
ec_no_method_class:
        mov     r0, r4
        mov     r1, r5
        mov     r2, r6
        bl      error_no_method
        b       ec_return_r0
ec_string:
        bl      parse_string_literal
        mov     r4, r0
        b       ec_chain_loop
ec_number:
        bl      parse_number
        cmp     r1, #0
        bne     ec_number_error
        mov     r4, r0
        b       ec_chain_loop
ec_number_error:
        mov     r0, r1
        b       ec_return_r0
ec_syntax:
        bl      error_syntax
        b       ec_return_r0
ec_deep:
        bl      error_too_deep
        mov     r4, r0
        add     sp, sp, #40
        pop     {r4-r11, pc}
ec_chain_loop:
        bl      skip_spaces
        bl      peek
        cmp     r0, #0
        beq     ec_done
        cmp     r0, #','
        beq     ec_done
        cmp     r0, #')'
        beq     ec_done
        cmp     r0, #'.'
        bne     ec_syntax
        ldr     r8, =parse_ptr
        ldr     r1, [r8]
        add     r1, r1, #1
        str     r1, [r8]
        bl      skip_spaces
        bl      parse_name
        cmp     r2, #0
        beq     ec_syntax
        mov     r5, r0
        mov     r6, r1
        mov     r0, r7
        bl      parse_arglist
        cmp     r1, #0
        bne     ec_error_from_r1
        mov     r8, r0                  @ argc
        ldr     r0, [r4, #OBJ_CLASS]
        mov     r1, #0                  @ instance
        mov     r2, r5
        mov     r3, r6
        bl      find_method
        cmp     r0, #0
        beq     ec_no_method_inst
        mov     r9, r0
        ldr     r10, =cur_m_name
        str     r5, [r10]
        ldr     r10, =cur_m_len
        str     r6, [r10]
        mov     r0, r4                  @ this
        mov     r1, r8
        mov     r2, r7
        blx     r9
        mov     r4, r0
        bl      is_error
        cmp     r0, #0
        bne     ec_done
        b       ec_chain_loop
ec_no_method_inst:
        ldr     r0, [r4, #OBJ_CLASS]
        mov     r1, r5
        mov     r2, r6
        bl      error_no_method
        b       ec_return_r0
ec_error_from_r1:
        mov     r0, r1
ec_return_error_r1:
        mov     r0, r1
        b       ec_return_r0
ec_return_r0:
        mov     r4, r0
ec_done:
        ldr     r11, =eval_depth
        ldr     r0, [r11]
        sub     r0, r0, #1
        str     r0, [r11]
        mov     r0, r4
        add     sp, sp, #40
        pop     {r4-r11, pc}
.ltorg

parse_string_literal:
        push    {r4-r6, lr}
        ldr     r4, =parse_ptr
        ldr     r5, [r4]
        add     r5, r5, #1              @ skip opening quote
        mov     r6, r5                  @ start
        mov     r1, #0                  @ length
1:      ldrb    r0, [r5]
        cmp     r0, #'"'
        beq     2f
        cmp     r0, #0
        beq     3f
        add     r5, r5, #1
        add     r1, r1, #1
        b       1b
2:      add     r5, r5, #1
        str     r5, [r4]
        mov     r0, r6
        bl      make_string
        pop     {r4-r6, pc}
3:      bl      error_syntax
        pop     {r4-r6, pc}

@ Number literal: returns r0 = Integer16, r1 = 0 normal@ on error r0/r1 = error.
parse_number:
        push    {r4-r6, lr}
        ldr     r4, =parse_ptr
        ldr     r5, [r4]                @ start
        mov     r6, r5
1:      ldrb    r0, [r6]
        cmp     r0, #'-'
        beq     2f
        cmp     r0, #'0'
        blo     3f
        cmp     r0, #'9'
        bhi     3f
2:      add     r6, r6, #1
        b       1b
3:      sub     r1, r6, r5              @ len
        mov     r0, r5
        mov     r2, r1
        str     r6, [r4]
        @ must contain at least one digit after optional minus
        cmp     r2, #0
        beq     pn_syntax
        ldrb    r3, [r0]
        cmp     r3, #'-'
        bne     4f
        sub     r2, r2, #1
        cmp     r2, #0
        beq     pn_syntax
4:      bl      str_to_int16
        cmp     r1, #0
        beq     pn_overflow
        bl      make_int16
        mov     r1, #0
        pop     {r4-r6, pc}
pn_syntax:
        bl      error_syntax
        mov     r1, r0
        pop     {r4-r6, pc}
pn_overflow:
        bl      error_literal_overflow
        mov     r1, r0
        pop     {r4-r6, pc}
.ltorg

@ ---------------------------------------------------------------
@ Shell and line editor.
.global shell_run
shell_run:
        push    {r4, lr}
        bl      new_prompt
shell_loop:
        bl      platform_keyboard_poll
        cmp     r0, #KEY_NONE
        beq     shell_loop
        cmp     r0, #13
        beq     shell_enter
        cmp     r0, #0x7f
        beq     shell_delete
        cmp     r0, #0x08
        beq     shell_delete
        cmp     r0, #KEY_UP
        beq     shell_up
        cmp     r0, #KEY_UP_FWD
        beq     shell_down
        cmp     r0, #KEY_STOP
        beq     shell_stop
        cmp     r0, #9
        bne     shell_not_tab
        bl      shell_tab
        b       shell_loop
shell_not_tab:
        cmp     r0, #0x20
        blo     shell_loop
        cmp     r0, #0x7e
        bhi     shell_loop
        mov     r4, r0
        ldr     r1, =line_len
        ldr     r2, [r1]
        cmp     r2, #LINEMAX
        bhs     shell_loop
        ldr     r3, =line_buf
        strb    r4, [r3, r2]
        add     r2, r2, #1
        str     r2, [r1]
        mov     r0, #0
        strb    r0, [r3, r2]
        ldr     r0, =hist_sel
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =m_tab_len
        str     r1, [r0]
        ldr     r0, =c_tab_len
        str     r1, [r0]
        mov     r0, r4
        bl      console_write
        b       shell_loop
shell_delete:
        ldr     r4, =line_len
        ldr     r0, [r4]
        cmp     r0, #0
        beq     shell_loop
        sub     r0, r0, #1
        str     r0, [r4]
        ldr     r1, =line_buf
        mov     r2, #0
        strb    r2, [r1, r0]
        ldr     r0, =hist_sel
        str     r2, [r0]
        ldr     r0, =m_tab_len
        str     r2, [r0]
        ldr     r0, =c_tab_len
        str     r2, [r0]
        bl      console_backspace
        b       shell_loop
shell_stop:
        bl      gfx_disable
        b       shell_loop
shell_up:
        ldr     r0, =m_tab_len
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =c_tab_len
        str     r1, [r0]
        bl      history_older
        b       shell_loop
shell_down:
        ldr     r0, =m_tab_len
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =c_tab_len
        str     r1, [r0]
        bl      history_newer
        b       shell_loop
shell_enter:
        mov     r0, #13
        bl      console_write
        bl      history_add
        ldr     r1, =line_len
        ldr     r2, [r1]
        ldr     r3, =line_buf
        mov     r0, #0
        strb    r0, [r3, r2]
        bl      evaluate_line
        mov     r4, r0
        bl      print_result
        cmp     r0, #0
        beq     shell_enter_no_cr
        mov     r0, #13
        bl      console_write
shell_enter_no_cr:
        bl      new_prompt
        b       shell_loop

new_prompt:
        push    {r4, lr}
        ldr     r0, =line_len
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =hist_sel
        str     r1, [r0]
        ldr     r0, =m_tab_len
        str     r1, [r0]
        ldr     r0, =c_tab_len
        str     r1, [r0]
        ldr     r0, =line_buf
        strb    r1, [r0]
        mov     r0, #'>'
        bl      console_write
        pop     {r4, pc}

@ ---------------------------------------------------------------
@ Print the result object.  Returns r0 = 1 if the shell should write CR,
@ 0 if the object was an array/byte array (elements already end in CR).
.global print_result, print_bytes_raw, is_array_obj
print_result:
        push    {r4-r9, lr}
        mov     r4, r0
        bl      is_array_obj
        cmp     r0, #0
        beq     pr_scalar
        @ ByteArray prints each byte in decimal on its own line.
        ldr     r0, [r4, #OBJ_CLASS]
        ldr     r1, =bytearray_class
        cmp     r0, r1
        bne     pr_array
        ldr     r5, [r4, #OBJ_DATA]
        ldr     r6, [r4, #OBJ_LEN]
        mov     r7, #0
1:      cmp     r7, r6
        bhs     pr_array_done
        ldrb    r0, [r5, r7]
        bl      int_to_dec
        bl      print_bytes_raw
        mov     r0, #13
        bl      console_write
        add     r7, r7, #1
        b       1b
pr_array:
        ldr     r5, [r4, #OBJ_DATA]
        ldr     r6, [r4, #OBJ_LEN]
        lsr     r6, r6, #2
        mov     r7, #0
2:      cmp     r7, r6
        bhs     pr_array_done
        ldr     r8, [r5, r7, lsl #2]
        cmp     r8, #0
        bne     pr_null_elem
        ldr     r8, =null_obj
        ldr     r8, [r8]
pr_null_elem:
        mov     r0, r8
        bl      call_tostring
        mov     r8, r0
        bl      is_error
        cmp     r0, #0
        bne     3f
        ldr     r0, [r8, #OBJ_DATA]
        ldr     r1, [r8, #OBJ_LEN]
        bl      print_bytes_raw
3:      mov     r0, #13
        bl      console_write
        add     r7, r7, #1
        b       2b
pr_array_done:
        mov     r0, #0
        pop     {r4-r9, pc}
pr_scalar:
        mov     r0, r4
        bl      call_tostring
        mov     r4, r0
        bl      is_error
        cmp     r0, #0
        beq     4f
        @ failed ToString: print the error's message via make_string
4:      ldr     r0, [r4, #OBJ_DATA]
        ldr     r1, [r4, #OBJ_LEN]
        bl      print_bytes_raw
        mov     r0, #1
        pop     {r4-r9, pc}

print_bytes_raw:
        push    {r4-r6, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, #0
1:      cmp     r6, r5
        bhs     2f
        ldrb    r0, [r4, r6]
        bl      console_write
        add     r6, r6, #1
        b       1b
2:      pop     {r4-r6, pc}

@ r0 = object.  Returns r0 = 1 when its class is Array or a child.
is_array_obj:
        push    {r4-r5, lr}
        ldr     r4, [r0, #OBJ_CLASS]
        ldr     r5, =array_class
1:      cmp     r4, #0
        beq     2f
        cmp     r4, r5
        beq     3f
        ldr     r4, [r4, #CD_PARENT]
        b       1b
2:      mov     r0, #0
        pop     {r4-r5, pc}
3:      mov     r0, #1
        pop     {r4-r5, pc}
.ltorg

@ ---------------------------------------------------------------
@ Command history (8 entries of 128 bytes: length byte + text).
history_slot:
        @ r0 = slot (0..7).  Returns r0 = pointer to slot.
        ldr     r1, =hist_buf
        lsl     r0, r0, #7
        add     r0, r1, r0
        bx      lr

history_add:
        push    {r4-r7, lr}
        ldr     r4, =line_len
        ldr     r0, [r4]
        cmp     r0, #0
        beq     ha_done
        ldr     r5, =hist_count
        ldr     r1, [r5]
        cmp     r1, #8
        bhs     ha_shift
        b       ha_store
ha_shift:
        @ copy slots 1..7 to 0..6, byte by byte from the start
        ldr     r2, =hist_buf
        mov     r3, #0
21:     cmp     r3, #896
        bhs     22f
        add     r4, r2, r3
        ldrb    r6, [r4, #128]
        strb    r6, [r4]
        add     r3, r3, #1
        b       21b
22:     ldr     r5, =hist_count
        mov     r1, #7
        str     r1, [r5]
ha_store:
        ldr     r5, =hist_count
        ldr     r0, [r5]
        bl      history_slot
        mov     r6, r0
        ldr     r7, =line_len
        ldr     r1, [r7]
        strb    r1, [r6]
        add     r6, r6, #1
        ldr     r2, =line_buf
        mov     r3, #0
3:      cmp     r3, r1
        bhs     4f
        ldrb    r0, [r2, r3]
        strb    r0, [r6, r3]
        add     r3, r3, #1
        b       3b
4:      ldr     r5, =hist_count
        ldr     r0, [r5]
        add     r0, r0, #1
        str     r0, [r5]
ha_done:
        ldr     r0, =hist_sel
        mov     r1, #0
        str     r1, [r0]
        pop     {r4-r7, pc}

history_older:
        push    {r4-r5, lr}
        ldr     r4, =hist_sel
        ldr     r0, [r4]
        ldr     r5, =hist_count
        ldr     r1, [r5]
        cmp     r0, r1
        bhs     1f
        add     r0, r0, #1
        str     r0, [r4]
        bl      history_show
1:      pop     {r4-r5, pc}

history_newer:
        push    {r4-r5, lr}
        ldr     r4, =hist_sel
        ldr     r0, [r4]
        cmp     r0, #0
        beq     1f
        sub     r0, r0, #1
        str     r0, [r4]
        bl      history_show
1:      pop     {r4-r5, pc}

history_show:
        push    {r4-r7, lr}
        ldr     r4, =line_len
        ldr     r5, [r4]                @ old line length for erase
        ldr     r0, =hist_sel
        ldr     r0, [r0]
        cmp     r0, #0
        bne     1f
        @ empty line
        mov     r1, #0
        str     r1, [r4]
        ldr     r0, =line_buf
        strb    r1, [r0]
        b       3f
1:      ldr     r1, =hist_count
        ldr     r1, [r1]
        sub     r0, r1, r0              @ hist_count - hist_sel
        bl      history_slot
        mov     r6, r0
        ldrb    r7, [r6]
        add     r6, r6, #1
        ldr     r4, =line_len
        str     r7, [r4]
        ldr     r4, =line_buf
        mov     r2, #0
2:      cmp     r2, r7
        bhs     21f
        ldrb    r3, [r6, r2]
        strb    r3, [r4, r2]
        add     r2, r2, #1
        b       2b
21:     mov     r3, #0
        strb    r3, [r4, r7]
3:      add     r6, r5, #1              @ erase old prompt + line
31:     cmp     r6, #0
        beq     32f
        bl      console_backspace
        sub     r6, r6, #1
        b       31b
32:     mov     r0, #'>'
        bl      console_write
        ldr     r4, =line_buf
        ldr     r5, =line_len
        ldr     r5, [r5]
        mov     r6, #0
4:      cmp     r6, r5
        bhs     5f
        ldrb    r0, [r4, r6]
        bl      console_write
        add     r6, r6, #1
        b       4b
5:      pop     {r4-r7, pc}
.ltorg

@ ---------------------------------------------------------------
@ Tab: list classes on an empty line, list static methods after
@ "Class.", complete a member name after ".", or complete a class.
tab_redraw_line:
        push    {r4-r6, lr}
        mov     r0, #13
        bl      console_write
        mov     r0, #'>'
        bl      console_write
        ldr     r4, =line_buf
        ldr     r5, =line_len
        ldr     r5, [r5]
        mov     r6, #0
trl_loop:
        cmp     r6, r5
        bhs     trl_done
        ldrb    r0, [r4, r6]
        bl      console_write
        add     r6, r6, #1
        b       trl_loop
trl_done:
        pop     {r4-r6, pc}

@ r0 = old visible line length (not counting prompt).  Erases the
@ current prompt line and writes the new prompt and line in place.
tab_redraw_inline:
        push    {r4-r6, lr}
        add     r5, r0, #1
        b       tri_erase_check
tri_erase:
        bl      console_backspace
        sub     r5, r5, #1
tri_erase_check:
        cmp     r5, #0
        bne     tri_erase
        mov     r0, #'>'
        bl      console_write
        ldr     r4, =line_buf
        ldr     r5, =line_len
        ldr     r5, [r5]
        mov     r6, #0
tri_print:
        cmp     r6, r5
        bhs     tri_done
        ldrb    r0, [r4, r6]
        bl      console_write
        add     r6, r6, #1
        b       tri_print
tri_done:
        pop     {r4-r6, pc}

@ r0 = character.  Returns upper-case ASCII character.
tab_fold:
        cmp     r0, #'a'
        blo     tf_done
        cmp     r0, #'z'
        bhi     tf_done
        sub     r0, r0, #32
tf_done:
        bx      lr

@ r0 = character.  Returns 1 when it can be part of a name.
tab_is_name_char:
        cmp     r0, #'0'
        blo     tinc_no
        cmp     r0, #'9'
        bls     tinc_yes
        cmp     r0, #'A'
        blo     tinc_no
        cmp     r0, #'Z'
        bls     tinc_yes
        cmp     r0, #'a'
        blo     tinc_no
        cmp     r0, #'z'
        bhi     tinc_no
tinc_yes:
        mov     r0, #1
        bx      lr
tinc_no:
        mov     r0, #0
        bx      lr

@ r0 = bytes, r1 = len.  Returns r0 = class descriptor or 0, r1 = index.
tab_find_class_exact:
        push    {r4-r9, lr}
        mov     r4, r0
        mov     r5, r1
        ldr     r6, =class_list
        mov     r7, #0
tfce_loop:
        ldr     r8, [r6], #4
        cmp     r8, #0
        beq     tfce_none
        ldr     r9, [r8, #CD_NAMELEN]
        cmp     r9, r5
        bne     tfce_next
        mov     r2, #0
tfce_cmp:
        cmp     r2, r5
        bhs     tfce_found
        ldrb    r0, [r4, r2]
        bl      tab_fold
        mov     r3, r0
        ldr     r0, [r8, #CD_NAME]
        ldrb    r0, [r0, r2]
        bl      tab_fold
        cmp     r3, r0
        bne     tfce_next
        add     r2, r2, #1
        b       tfce_cmp
tfce_found:
        mov     r0, r8
        mov     r1, r7
        pop     {r4-r9, pc}
tfce_next:
        add     r7, r7, #1
        b       tfce_loop
tfce_none:
        mov     r0, #0
        mov     r1, #0
        pop     {r4-r9, pc}

@ Returns r0 = number of classes in class_list.
tab_class_count:
        ldr     r1, =class_list
        mov     r0, #0
tcc_loop:
        ldr     r2, [r1], #4
        cmp     r2, #0
        beq     tcc_done
        add     r0, r0, #1
        b       tcc_loop
tcc_done:
        bx      lr

@ r0 = method name ptr, r1 = name len, r2 = prefix ptr, r3 = prefix len.
@ Returns r0 = 1 when the name starts with the prefix (case-insensitive).
tab_method_match:
        push    {r4-r8, lr}
        mov     r4, r0
        mov     r5, r2
        mov     r6, r3
        cmp     r1, r6
        blo     tmm_no
        mov     r7, #0
tmm_loop:
        cmp     r7, r6
        bhs     tmm_yes
        ldrb    r0, [r5, r7]
        bl      tab_fold
        mov     r8, r0
        ldrb    r0, [r4, r7]
        bl      tab_fold
        cmp     r8, r0
        bne     tmm_no
        add     r7, r7, #1
        b       tmm_loop
tmm_yes:
        mov     r0, #1
        pop     {r4-r8, pc}
tmm_no:
        mov     r0, #0
        pop     {r4-r8, pc}

shell_tab:
        push    {r4-r11, lr}
        ldr     r4, =line_len
        ldr     r5, [r4]
        cmp     r5, #0
        bne     st_member_check
        mov     r0, #13
        bl      console_write
        ldr     r5, =class_list
        mov     r6, #0
st_list_classes:
        ldr     r7, [r5], #4
        cmp     r7, #0
        beq     st_list_classes_done
        cmp     r6, #0
        beq     st_list_classes_first
        mov     r0, #' '
        bl      console_write
st_list_classes_first:
        mov     r6, #1
        ldr     r0, [r7, #CD_NAME]
        ldr     r1, [r7, #CD_NAMELEN]
        bl      print_bytes_raw
        b       st_list_classes
st_list_classes_done:
        mov     r0, #13
        bl      console_write
        bl      new_prompt
        b       st_return

st_member_check:
        @ line ending in '.' after an exact class name: list static methods
        cmp     r5, #2
        blo     st_class_complete
        ldr     r8, =line_buf
        sub     r6, r5, #1
        ldrb    r0, [r8, r6]
        cmp     r0, #'.'
        bne     st_member_complete
        mov     r0, r8
        mov     r1, r6
        bl      tab_find_class_exact
        cmp     r0, #0
        beq     st_member_complete
        mov     r7, r0
        mov     r0, #13
        bl      console_write
        ldr     r6, [r7, #CD_SMETH]
        cmp     r6, #0
        beq     st_methods_done
        mov     r7, #0
st_methods_loop:
        ldr     r0, [r6, #ME_NAME]
        cmp     r0, #0
        beq     st_methods_done
        cmp     r7, #0
        beq     st_methods_first
        mov     r0, #' '
        bl      console_write
st_methods_first:
        mov     r7, #1
        ldr     r0, [r6, #ME_NAME]
        ldr     r1, [r6, #ME_LEN]
        bl      print_bytes_raw
        add     r6, r6, #ME_SIZE
        b       st_methods_loop
st_methods_done:
        bl      tab_redraw_line
        b       st_return

st_member_complete:
        ldr     r0, =m_tab_len
        ldr     r1, [r0]
        cmp     r1, #0
        bne     st_member_scan
        @ fresh: find the first dot
        ldr     r8, =line_buf
        mov     r6, #0
st_find_dot:
        cmp     r6, r5
        bhs     st_class_complete
        ldrb    r0, [r8, r6]
        cmp     r0, #'.'
        beq     st_have_dot
        add     r6, r6, #1
        b       st_find_dot
st_have_dot:
        sub     r7, r5, r6
        sub     r7, r7, #1
        cmp     r7, #0
        beq     st_class_complete
        mov     r9, #0
st_check_prefix:
        cmp     r9, r7
        bhs     st_prefix_ok
        add     r10, r6, r9
        add     r10, r10, #1
        ldrb    r0, [r8, r10]
        bl      tab_is_name_char
        cmp     r0, #0
        beq     st_class_complete
        add     r9, r9, #1
        b       st_check_prefix
st_prefix_ok:
        ldr     r0, =m_tab_dot
        str     r6, [r0]
        ldr     r0, =m_tab_plen
        str     r7, [r0]
        mov     r0, r8
        mov     r1, r6
        bl      tab_find_class_exact
        cmp     r0, #0
        beq     st_receiver_literal
        ldr     r2, =m_tab_mode
        mov     r3, #1
        str     r3, [r2]
        ldr     r2, =m_tab_cls
        str     r0, [r2]
        b       st_member_ready
st_receiver_literal:
        ldr     r8, =line_buf
        ldr     r6, =m_tab_dot
        ldr     r6, [r6]
        ldrb    r0, [r8, #0]
        cmp     r0, #'"'
        bne     st_receiver_number
        sub     r2, r6, #1
        ldrb    r0, [r8, r2]
        cmp     r0, #'"'
        bne     st_receiver_number
        ldr     r0, =string_class
        ldr     r2, =m_tab_mode
        mov     r3, #2
        str     r3, [r2]
        ldr     r2, =m_tab_cls
        str     r0, [r2]
        b       st_member_ready
st_receiver_number:
        ldrb    r0, [r8, #0]
        cmp     r0, #'-'
        beq     st_receiver_integer
        sub     r0, r0, #'0'
        cmp     r0, #9
        bhi     st_receiver_unknown
st_receiver_integer:
        ldr     r0, =integer16_class
        ldr     r2, =m_tab_mode
        mov     r3, #2
        str     r3, [r2]
        ldr     r2, =m_tab_cls
        str     r0, [r2]
        b       st_member_ready
st_receiver_unknown:
        ldr     r2, =m_tab_mode
        mov     r3, #3
        str     r3, [r2]
        ldr     r2, =m_tab_pos
        mov     r3, #0
        str     r3, [r2]
        bl      tab_class_count
        ldr     r1, =tab_cls_count
        str     r0, [r1]
st_member_ready:
        ldr     r0, =m_tab_off
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =m_tab_len
        ldr     r1, =m_tab_plen
        ldr     r1, [r1]
        str     r1, [r0]

st_member_scan:
        mov     r10, #128
st_scan_loop:
        cmp     r10, #0
        beq     st_member_fail
        sub     r10, r10, #1
        ldr     r0, =m_tab_mode
        ldr     r11, [r0]
        cmp     r11, #3
        beq     st_scan_all
        ldr     r0, =m_tab_cls
        ldr     r4, [r0]
        cmp     r11, #1
        bne     st_scan_imeth
        ldr     r5, [r4, #CD_SMETH]
        b       st_scan_table
st_scan_imeth:
        ldr     r5, [r4, #CD_IMETH]
st_scan_table:
        cmp     r5, #0
        beq     st_member_fail
        ldr     r0, =m_tab_off
        ldr     r6, [r0]
        add     r7, r5, r6
        b       st_scan_entry
st_scan_all:
        ldr     r0, =m_tab_pos
        ldr     r1, [r0]
        ldr     r5, =class_list
        ldr     r4, [r5, r1, lsl #2]
        cmp     r4, #0
        beq     st_member_fail
        ldr     r5, [r4, #CD_IMETH]
        cmp     r5, #0
        beq     st_scan_next_class
        ldr     r0, =m_tab_off
        ldr     r6, [r0]
        add     r7, r5, r6
st_scan_entry:
        ldr     r0, [r7, #ME_NAME]
        cmp     r0, #0
        beq     st_scan_end_table
        ldr     r1, [r7, #ME_LEN]
        ldr     r2, =line_buf
        ldr     r3, =m_tab_dot
        ldr     r3, [r3]
        add     r2, r2, r3
        add     r2, r2, #1
        ldr     r3, =m_tab_plen
        ldr     r3, [r3]
        bl      tab_method_match
        cmp     r0, #0
        bne     st_scan_found
        ldr     r0, =m_tab_off
        ldr     r1, [r0]
        add     r1, r1, #ME_SIZE
        str     r1, [r0]
        b       st_scan_loop
st_scan_end_table:
        cmp     r11, #3
        beq     st_scan_next_class
        ldr     r0, =m_tab_off
        ldr     r1, [r0]
        cmp     r1, #0
        beq     st_member_fail
        mov     r1, #0
        str     r1, [r0]
        b       st_scan_loop
st_scan_next_class:
        ldr     r0, =m_tab_pos
        ldr     r1, [r0]
        add     r1, r1, #1
        ldr     r2, =tab_cls_count
        ldr     r2, [r2]
        cmp     r1, r2
        blo     st_scan_pos_ok
        mov     r1, #0
st_scan_pos_ok:
        str     r1, [r0]
        ldr     r0, =m_tab_off
        mov     r1, #0
        str     r1, [r0]
        b       st_scan_loop
st_scan_found:
        ldr     r0, =m_tab_off
        ldr     r1, [r0]
        add     r1, r1, #ME_SIZE
        str     r1, [r0]
        ldr     r0, =line_len
        ldr     r8, [r0]
        ldr     r0, [r7, #ME_NAME]
        ldr     r1, [r7, #ME_LEN]
        ldr     r2, =line_buf
        ldr     r3, =m_tab_dot
        ldr     r3, [r3]
        add     r2, r2, r3
        add     r2, r2, #1
        mov     r3, #0
st_copy_member:
        cmp     r3, r1
        bhs     st_copy_member_done
        ldrb    r4, [r0, r3]
        strb    r4, [r2, r3]
        add     r3, r3, #1
        b       st_copy_member
st_copy_member_done:
        mov     r4, #0
        strb    r4, [r2, r3]
        ldr     r4, [r7, #ME_LEN]
        ldr     r5, =m_tab_dot
        ldr     r5, [r5]
        add     r4, r4, r5
        add     r4, r4, #1
        ldr     r5, =line_len
        str     r4, [r5]
        mov     r0, r8
        bl      tab_redraw_inline
        b       st_return
st_member_fail:
        b       st_return

st_class_complete:
        ldr     r0, =line_len
        ldr     r9, [r0]                @ old visible line length
        mov     r6, r9                  @ default prefix length
        mov     r5, #0                  @ fresh state flag
        ldr     r0, =c_tab_len
        ldr     r1, [r0]
        cmp     r1, #0
        bne     st_cm_have_len
        str     r9, [r0]
        mov     r5, #1
        b       st_cm_count
st_cm_have_len:
        mov     r6, r1
st_cm_count:
        bl      tab_class_count
        mov     r10, r0
        cmp     r10, #0
        beq     st_return
        cmp     r5, #0
        beq     st_cm_ready
        ldr     r0, =c_tab_pos
        sub     r1, r10, #1
        str     r1, [r0]
st_cm_ready:
        mov     r11, r10
st_cm_loop:
        ldr     r0, =c_tab_pos
        ldr     r3, [r0]
        add     r3, r3, #1
        cmp     r3, r10
        blo     st_cm_pos_ok
        mov     r3, #0
st_cm_pos_ok:
        str     r3, [r0]
        ldr     r4, =class_list
        ldr     r7, [r4, r3, lsl #2]
        cmp     r7, #0
        beq     st_return
        ldr     r1, [r7, #CD_NAMELEN]
        cmp     r1, r6
        blo     st_cm_next
        ldr     r0, [r7, #CD_NAME]
        ldr     r8, =line_buf
        mov     r2, #0
st_cm_cmp:
        cmp     r2, r6
        bhs     st_cm_found
        ldrb    r3, [r0, r2]
        ldrb    r12, [r8, r2]
        cmp     r3, #'a'
        blo     st_cm_f1
        cmp     r3, #'z'
        bhi     st_cm_f1
        sub     r3, r3, #32
st_cm_f1:
        cmp     r12, #'a'
        blo     st_cm_f2
        cmp     r12, #'z'
        bhi     st_cm_f2
        sub     r12, r12, #32
st_cm_f2:
        cmp     r3, r12
        bne     st_cm_next
        add     r2, r2, #1
        b       st_cm_cmp
st_cm_next:
        subs    r11, r11, #1
        bne     st_cm_loop
        b       st_return
st_cm_found:
        ldr     r1, [r7, #CD_NAMELEN]
        ldr     r0, [r7, #CD_NAME]
        mov     r2, #0
st_cm_copy:
        cmp     r2, r1
        bhs     st_cm_copy_done
        ldrb    r3, [r0, r2]
        strb    r3, [r8, r2]
        add     r2, r2, #1
        b       st_cm_copy
st_cm_copy_done:
        mov     r3, #0
        strb    r3, [r8, r1]
        ldr     r0, =line_len
        str     r1, [r0]
        mov     r0, r9
        bl      tab_redraw_inline
st_return:
        pop     {r4-r11, pc}
.ltorg

@ ---------------------------------------------------------------
.section .data
.balign 4
.global str_Tostring, str_GetClass, str_Create, str_GetSize, str_Get
str_Tostring:   .ascii "ToString"
str_GetClass:   .ascii "GetClass"
str_Create:     .ascii "Create"
str_GetSize:    .ascii "GetSize"
str_Get:        .ascii "Get"
kw_null:        .ascii "null"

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

.section .bss
.balign 4
.global cell_heap, data_heap, msg_len, msg_buf, num_buf
.global null_obj, bool_true_obj, bool_false_obj
cell_heap:      .skip 4
data_heap:      .skip 4
parse_ptr:      .skip 4
eval_depth:     .skip 4
msg_len:        .skip 4
msg_buf:        .skip 256
num_buf:        .skip 16
.global cur_m_name, cur_m_len
cur_m_name:     .skip 4
cur_m_len:      .skip 4
null_obj:       .skip 4
bool_true_obj:  .skip 4
bool_false_obj: .skip 4
line_buf:       .skip 128
line_len:       .skip 4
hist_buf:       .skip 8*128
hist_count:     .skip 4
hist_sel:       .skip 4
c_tab_len:      .skip 4
c_tab_pos:      .skip 4
m_tab_len:      .skip 4
m_tab_plen:     .skip 4
m_tab_dot:      .skip 4
m_tab_mode:     .skip 4
m_tab_cls:      .skip 4
m_tab_pos:      .skip 4
m_tab_off:      .skip 4
tab_cls_count:  .skip 4
