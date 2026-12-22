; OZone4 - x86-64 core class method handlers.

%include "defs.inc"


h_get_class:
    mov rax, [rdi + OBJ_CLASS]
    mov rax, [rax + CD_OBJ]
    ret

h_get_this:
    mov rax, rdi
    ret

h_remove_this:
    mov rax, rdi
    ret

h_not_supported:
    lea rdi, [txt_not_supported]
    jmp make_error_z

h_object_class_tostring:
    mov rax, [rdi + OBJ_CLASS]
    mov rdi, [rax + CD_NAME]
    mov rsi, [rax + CD_NAMELEN]
    jmp make_string

h_empty_list:
    mov edi, 8
    jmp make_list

; rdi = p1, rsi = l1, rdx = p2, rcx = l2.  Returns rax = String.
make_concat_string:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    mov r15, rcx
    lea rdi, [r13 + r15]
    call data_alloc
    mov rbx, rax
    xor rcx, rcx
.copy1:
    cmp rcx, r13
    jae .copy2_start
    mov al, [r12 + rcx]
    mov [rbx + rcx], al
    inc rcx
    jmp .copy1
.copy2_start:
    xor rcx, rcx
.copy2:
    cmp rcx, r15
    jae .done
    mov al, [r14 + rcx]
    lea rdx, [r13 + rcx]
    mov [rbx + rdx], al
    inc rcx
    jmp .copy2
.done:
    lea rdi, [string_class]
    mov rsi, rbx
    lea rdx, [r13 + r15]
    call make_object_span
    EPILOG

; ---------------------------------------------------------------
; String.
h_string_create:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov r15, rax
    mov rax, [r15 + OBJ_CLASS]
    lea rcx, [string_class]
    cmp rax, rcx
    jne .check_int
    mov rdi, [r15 + OBJ_DATA]
    mov rsi, [r15 + OBJ_LEN]
    call make_string
    HR
.check_int:
    lea rcx, [integer16_class]
    cmp rax, rcx
    jne .type
    mov rdi, r15
    call int16_value
    mov rdi, rax
    call int_to_dec
    mov rdi, rax
    mov rsi, rdx
    call make_string
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR

h_string_upper:
    HP
    mov rdi, [r12 + OBJ_DATA]
    mov rsi, [r12 + OBJ_LEN]
    call make_string
    mov r15, rax
    mov rbx, [r15 + OBJ_DATA]
    mov rbp, [r15 + OBJ_LEN]
    xor rcx, rcx
.loop:
    cmp rcx, rbp
    jae .done
    mov al, [rbx + rcx]
    cmp al, 'a'
    jb .next
    cmp al, 'z'
    ja .next
    sub al, 32
    mov [rbx + rcx], al
.next:
    inc rcx
    jmp .loop
.done:
    mov rax, r15
    HR

h_string_lower:
    HP
    mov rdi, [r12 + OBJ_DATA]
    mov rsi, [r12 + OBJ_LEN]
    call make_string
    mov r15, rax
    mov rbx, [r15 + OBJ_DATA]
    mov rbp, [r15 + OBJ_LEN]
    xor rcx, rcx
.loop:
    cmp rcx, rbp
    jae .done
    mov al, [rbx + rcx]
    cmp al, 'A'
    jb .next
    cmp al, 'Z'
    ja .next
    add al, 32
    mov [rbx + rcx], al
.next:
    inc rcx
    jmp .loop
.done:
    mov rax, r15
    HR

h_string_reverse:
    HP
    mov rdi, [r12 + OBJ_DATA]
    mov rsi, [r12 + OBJ_LEN]
    call make_string
    mov r15, rax
    mov rbx, [r15 + OBJ_DATA]
    mov rbp, [r15 + OBJ_LEN]
    xor rcx, rcx
    lea rdx, [rbp - 1]
.loop:
    cmp rcx, rdx
    jge .done
    mov al, [rbx + rcx]
    mov r8b, [rbx + rdx]
    mov [rbx + rcx], r8b
    mov [rbx + rdx], al
    inc rcx
    dec rdx
    jmp .loop
.done:
    mov rax, r15
    HR

h_string_length:
    HP
    mov rdi, [r12 + OBJ_LEN]
    call make_int16
    HR

h_string_get:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    mov r15, rax
    test r15, r15
    js .range
    cmp r15, [r12 + OBJ_LEN]
    jae .range
    mov rbx, [r12 + OBJ_DATA]
    movzx edi, byte [rbx + r15]
    call make_int16
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.range:
    call error_index_range
    HR

h_string_concat:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call string_value
    test rcx, rcx
    jz .type
    mov r15, rax        ; arg ptr
    mov rbx, rdx        ; arg len
    mov rdi, [r12 + OBJ_DATA]
    mov rsi, [r12 + OBJ_LEN]
    mov rdx, r15
    mov rcx, rbx
    call make_concat_string
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR

h_string_compare:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call string_value
    test rcx, rcx
    jz .type
    mov r15, rax        ; other ptr
    mov rbx, rdx        ; other len
    mov rbp, [r12 + OBJ_DATA]
    mov r13, [r12 + OBJ_LEN]
    mov r14, r13
    cmp rbx, r14
    jae .min_ok
    mov r14, rbx
.min_ok:
    xor rcx, rcx
.loop:
    cmp rcx, r14
    jae .lengths
    mov al, [rbp + rcx]
    mov dl, [r15 + rcx]
    cmp al, dl
    jb .less
    ja .greater
    inc rcx
    jmp .loop
.lengths:
    cmp r13, rbx
    jb .less
    ja .greater
    xor edi, edi
    jmp .ret
.less:
    mov rdi, -1
    jmp .ret
.greater:
    mov edi, 1
.ret:
    call make_int16
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR

; ---------------------------------------------------------------
; Integer16.
h_int_create:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov r15, rax
    mov rax, [r15 + OBJ_CLASS]
    lea rcx, [integer16_class]
    cmp rax, rcx
    jne .check_string
    mov rdi, r15
    call int16_value
    mov rdi, rax
    call make_int16
    HR
.check_string:
    lea rcx, [string_class]
    cmp rax, rcx
    jne .type
    mov rdi, [r15 + OBJ_DATA]
    mov rsi, [r15 + OBJ_LEN]
    call str_to_int16
    test rdx, rdx
    jz .type
    mov rdi, rax
    call make_int16
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR

; rdi = value.  Returns rax = 0 in signed 16-bit range, 1 otherwise.
int_range_check:
    xor eax, eax
    cmp rdi, -32768
    jl .out
    cmp rdi, 32767
    jg .out
    ret
.out:
    mov eax, 1
    ret

h_int_add:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    mov r15, rax
    mov rbx, [r12 + OBJ_DATA]
    movsxd rbx, dword [rbx]
    lea rbp, [r15 + rbx]
    mov rdi, rbp
    call int_range_check
    test rax, rax
    jnz .overflow
    mov rdi, rbp
    call make_int16
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.overflow:
    call error_overflow
    HR

h_int_subtract:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    mov r15, rax
    mov rbx, [r12 + OBJ_DATA]
    movsxd rbx, dword [rbx]
    mov rbp, rbx
    sub rbp, r15
    mov rdi, rbp
    call int_range_check
    test rax, rax
    jnz .overflow
    mov rdi, rbp
    call make_int16
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.overflow:
    call error_overflow
    HR

h_int_multiply:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    mov r15, rax
    mov rbx, [r12 + OBJ_DATA]
    movsxd rbx, dword [rbx]
    mov rbp, r15
    imul rbp, rbx
    mov rdi, rbp
    call int_range_check
    test rax, rax
    jnz .overflow
    mov rdi, rbp
    call make_int16
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.overflow:
    call error_overflow
    HR

; Signed division: rdi = a, rsi = b.  Returns rax = quotient, rdx = remainder.
sdivmod:
    mov rax, rdi
    cqo
    idiv rsi
    ret

h_int_divide:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    mov r15, rax
    test r15, r15
    jz .zero
    mov rbx, [r12 + OBJ_DATA]
    movsxd rbx, dword [rbx]
    mov rdi, rbx
    mov rsi, r15
    call sdivmod
    mov rbp, rax
    mov rdi, rbp
    call int_range_check
    test rax, rax
    jnz .overflow
    mov rdi, rbp
    call make_int16
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.zero:
    call error_divide_zero
    HR
.overflow:
    call error_overflow
    HR

h_int_remainder:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    mov r15, rax
    test r15, r15
    jz .zero
    mov rbx, [r12 + OBJ_DATA]
    movsxd rbx, dword [rbx]
    mov rdi, rbx
    mov rsi, r15
    call sdivmod
    mov rdi, rdx
    call make_int16
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.zero:
    call error_divide_zero
    HR

h_int_compare:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    mov r15, rax
    mov rbx, [r12 + OBJ_DATA]
    movsxd rbx, dword [rbx]
    cmp rbx, r15
    jl .less
    jg .greater
    xor edi, edi
    jmp .ret
.less:
    mov rdi, -1
    jmp .ret
.greater:
    mov edi, 1
.ret:
    call make_int16
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR

h_int_tostring:
    HP
    mov rbx, [r12 + OBJ_DATA]
    mov rdi, [rbx]
    movsxd rdi, edi
    call int_to_dec
    mov rdi, rax
    mov rsi, rdx
    call make_string
    HR

; ---------------------------------------------------------------
; Class.
h_class_getname:
    HP
    mov rbx, [r12 + OBJ_DATA]
    mov rdi, [rbx + CD_NAME]
    mov rsi, [rbx + CD_NAMELEN]
    call make_string
    HR

h_class_getparent:
    HP
    mov rbx, [r12 + OBJ_DATA]
    mov rbx, [rbx + CD_PARENT]
    test rbx, rbx
    jz .none
    mov rax, [rbx + CD_OBJ]
    HR
.none:
    mov rax, [null_obj]
    HR

h_class_getsize:
    HP
    mov rbx, [r12 + OBJ_DATA]
    mov rdi, [rbx + CD_SIZE]
    call make_int16
    HR

; rdi = list, rsi = name ptr, rdx = len.  Returns rax = 1 when name exists.
method_name_exists:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    mov rbx, [r12 + OBJ_LEN]
    shr rbx, 3
    xor r15, r15
.loop:
    cmp r15, rbx
    jae .no
    mov rbp, [r12 + OBJ_DATA]
    mov rbp, [rbp + r15*8]
    mov rbp, [rbp + OBJ_DATA]
    mov rax, [rbp + ME_LEN]
    cmp rax, r14
    jne .next
    mov rdi, [rbp + ME_NAME]
    mov rsi, r13
    mov rdx, r14
    call mem_eq
    test rax, rax
    jnz .yes
.next:
    inc r15
    jmp .loop
.no:
    xor eax, eax
    EPILOG
.yes:
    mov eax, 1
    EPILOG

; rdi = class desc, rsi = 0 instance / 1 static.  Returns ObjectList.
class_collect_methods:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    mov rdi, 8
    call make_list
    mov r14, rax
.class_loop:
    test r12, r12
    jz .done
    test r13, r13
    jnz .static_tbl
    mov r15, [r12 + CD_IMETH]
    jmp .have_tbl
.static_tbl:
    mov r15, [r12 + CD_SMETH]
.have_tbl:
    test r15, r15
    jz .next_class
.entry_loop:
    mov rbx, [r15 + ME_NAME]
    test rbx, rbx
    jz .next_class
    mov rdi, r14
    mov rsi, rbx
    mov rdx, [r15 + ME_LEN]
    call method_name_exists
    test rax, rax
    jnz .next_entry
    mov rdi, r15
    call make_method_obj
    mov rbp, rax
    mov rdi, r14
    mov rsi, rbp
    call list_add
.next_entry:
    add r15, ME_SIZE
    jmp .entry_loop
.next_class:
    test r13, r13
    jnz .done
    mov r12, [r12 + CD_PARENT]
    jmp .class_loop
.done:
    mov rax, r14
    EPILOG

h_class_getmethods:
    HP
    mov rdi, [r12 + OBJ_DATA]
    xor esi, esi
    call class_collect_methods
    HR

h_class_getsmethods:
    HP
    mov rdi, [r12 + OBJ_DATA]
    mov esi, 1
    call class_collect_methods
    HR

; ---------------------------------------------------------------
; Console.
h_console_print:
    HP
    xor r15d, r15d
    jmp console_print_common
h_console_printline:
    HP
    mov r15d, 1
console_print_common:
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rbx, rax
    mov rdi, rax
    call is_array_obj
    test rax, rax
    jnz .array
    mov rdi, rbx
    call string_value
    test rcx, rcx
    jz .type
    mov rdi, rax
    mov rsi, rdx
    call print_bytes_raw
    test r15d, r15d
    jz .ret_console
    mov edi, 13
    call console_write
    jmp .ret_console
.array:
    mov rdi, rbx
    call print_result
    jmp .ret_console
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.ret_console:
    lea rax, [console_class]
    mov rax, [rax + CD_OBJ]
    HR

h_console_readline:
    PROLOG
    xor r12, r12
.loop:
    call platform_keyboard_poll
    cmp eax, 0xff
    je .loop
    cmp eax, 13
    je .done
    cmp eax, 0x7f
    je .del
    cmp eax, 8
    je .del
    cmp eax, 0x20
    jb .loop
    cmp eax, 0x7e
    ja .loop
    cmp r12, 127
    jae .loop
    lea rcx, [readline_buf]
    mov [rcx + r12], al
    inc r12
    mov edi, eax
    call console_write
    jmp .loop
.del:
    test r12, r12
    jz .loop
    dec r12
    call console_backspace
    jmp .loop
.done:
    mov edi, 13
    call console_write
    lea rdi, [readline_buf]
    mov rsi, r12
    call make_string
    EPILOG

h_console_getrenderer:
    mov rax, [dev_console_renderer_obj]
    ret

h_console_return:
    lea rax, [console_class]
    mov rax, [rax + CD_OBJ]
    ret

; ---------------------------------------------------------------
; Error.
h_error_getmessage:
    HP
    mov rdi, [r12 + OBJ_DATA]
    mov rsi, [r12 + OBJ_LEN]
    call make_string
    HR

h_error_tostring:
    HP
    lea rdi, [txt_error_prefix]
    mov esi, 7
    mov rdx, [r12 + OBJ_DATA]
    mov rcx, [r12 + OBJ_LEN]
    call make_concat_string
    HR

; ---------------------------------------------------------------
; Boolean, Null, Method.
h_boolean_tostring:
    HP
    cmp qword [r12 + OBJ_AUX], 0
    je .false
    lea rdi, [txt_true]
    mov esi, 4
    jmp .make
.false:
    lea rdi, [txt_false]
    mov esi, 5
.make:
    call make_string
    HR

h_boolean_true:
    mov rax, [bool_true_obj]
    ret

h_boolean_false:
    mov rax, [bool_false_obj]
    ret

h_null_tostring:
    lea rdi, [txt_null]
    mov esi, 4
    jmp make_string

h_null_value:
    mov rax, [null_obj]
    ret

h_method_getname:
    HP
    mov rbx, [r12 + OBJ_DATA]
    mov rdi, [rbx + ME_NAME]
    mov rsi, [rbx + ME_LEN]
    call make_string
    HR

h_method_getargs:
    mov edi, 8
    jmp make_list

; ---------------------------------------------------------------
; Array / ObjectArray.
h_array_getsize:
    HP
    mov rdi, [r12 + OBJ_LEN]
    shr rdi, 3
    call make_int16
    HR

h_array_get:
    HP
    jmp h_array_get_common
h_array_get_common:
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    mov r15, rax
    mov rbx, [r12 + OBJ_LEN]
    shr rbx, 3
    test r15, r15
    js .range
    cmp r15, rbx
    jae .range
    mov rbp, [r12 + OBJ_DATA]
    mov rax, [rbp + r15*8]
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.range:
    call error_index_range
    HR

h_array_set:
    HP
    jmp h_array_set_common
h_array_set_common:
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    mov r15, rax
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rbx, rax
    mov rbp, [r12 + OBJ_LEN]
    shr rbp, 3
    test r15, r15
    js .range
    cmp r15, rbp
    jae .range
    mov rax, [r12 + OBJ_DATA]
    mov [rax + r15*8], rbx
    mov rax, r12
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.range:
    call error_index_range
    HR

h_array_first:
    HP
    mov rbx, [r12 + OBJ_LEN]
    shr rbx, 3
    test rbx, rbx
    jz .range
    mov rax, [r12 + OBJ_DATA]
    mov rax, [rax]
    HR
.range:
    call error_index_range
    HR

h_array_last:
    HP
    mov rbx, [r12 + OBJ_LEN]
    shr rbx, 3
    test rbx, rbx
    jz .range
    dec rbx
    mov rax, [r12 + OBJ_DATA]
    mov rax, [rax + rbx*8]
    HR
.range:
    call error_index_range
    HR

h_objectarray_create:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    test rax, rax
    js .range
    mov r15, rax
    lea rdi, [r15*8 + 8]
    call data_alloc
    mov rbx, rax
    xor rcx, rcx
    xor rdx, rdx
.zero:
    mov [rbx + rcx*8], rdx
    inc rcx
    lea rax, [r15 + 1]
    cmp rcx, rax
    jb .zero
    lea rdi, [objectarray_class]
    mov rsi, rbx
    lea rdx, [r15*8]
    call make_object_span
    mov [rax + OBJ_AUX], r15
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.range:
    call error_index_range
    HR

; ---------------------------------------------------------------
; List and ObjectList.
h_list_getsize:
    HP
    mov rdi, [r12 + OBJ_LEN]
    shr rdi, 3
    call make_int16
    HR

h_list_get:
    HP
    jmp h_array_get_common

h_list_set:
    HP
    jmp h_array_set_common

h_list_add:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rsi, rax
    mov rdi, r12
    call list_add
    HR
.missing:
    call error_arg_missing
    HR

h_list_remove:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    mov r15, rax
    mov rbx, [r12 + OBJ_LEN]
    shr rbx, 3
    test r15, r15
    js .range
    cmp r15, rbx
    jae .range
    mov rbp, [r12 + OBJ_DATA]
    mov rcx, r15
.shift:
    lea rdx, [rcx + 1]
    cmp rdx, rbx
    jae .shifted
    mov rax, [rbp + rdx*8]
    mov [rbp + rcx*8], rax
    mov rcx, rdx
    jmp .shift
.shifted:
    dec rbx
    shl rbx, 3
    mov [r12 + OBJ_LEN], rbx
    mov rax, r12
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.range:
    call error_index_range
    HR

h_list_getcapacity:
    HP
    mov rdi, [r12 + OBJ_AUX]
    call make_int16
    HR

h_list_first:
    jmp h_array_first
h_list_last:
    jmp h_array_last

h_list_create:
    HP
    test r13, r13
    jz .default
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .default
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    test rax, rax
    js .type
    mov rdi, rax
    call make_list
    HR
.default:
    mov rdi, 8
    call make_list
    HR
.type:
    call error_arg_type
    HR

; ---------------------------------------------------------------
; ByteArray.
h_bytearray_create:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    test rax, rax
    js .range
    mov r15, rax
    lea rdi, [r15 + 8]
    call data_alloc
    mov rbx, rax
    xor rcx, rcx
.zero:
    cmp rcx, r15
    jae .zeroed
    mov byte [rbx + rcx], 0
    inc rcx
    jmp .zero
.zeroed:
    lea rdi, [bytearray_class]
    mov rsi, rbx
    mov rdx, r15
    call make_object_span
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.range:
    call error_index_range
    HR

h_bytearray_getsize:
    HP
    mov rdi, [r12 + OBJ_LEN]
    call make_int16
    HR

h_bytearray_first:
    HP
    mov rbx, [r12 + OBJ_LEN]
    test rbx, rbx
    jz .range
    mov rbp, [r12 + OBJ_DATA]
    movzx edi, byte [rbp]
    call make_int16
    HR
.range:
    call error_index_range
    HR

h_bytearray_last:
    HP
    mov rbx, [r12 + OBJ_LEN]
    test rbx, rbx
    jz .range
    dec rbx
    mov rbp, [r12 + OBJ_DATA]
    movzx edi, byte [rbp + rbx]
    call make_int16
    HR
.range:
    call error_index_range
    HR

h_bytearray_get:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    mov r15, rax
    test r15, r15
    js .range
    cmp r15, [r12 + OBJ_LEN]
    jae .range
    mov rbp, [r12 + OBJ_DATA]
    movzx edi, byte [rbp + r15]
    call make_int16
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.range:
    call error_index_range
    HR

h_bytearray_set:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    mov r15, rax
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    mov rbx, rax
    test r15, r15
    js .range
    cmp r15, [r12 + OBJ_LEN]
    jae .range
    mov rbp, [r12 + OBJ_DATA]
    mov [rbp + r15], bl
    mov rax, r12
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.range:
    call error_index_range
    HR

; Array/List/ByteArray ToString: "[a, b, c]" or "[]".
h_array_tostring:
    HP_N 16
    mov rdi, 2048
    call data_alloc
    mov r13, rax        ; output buffer
    xor r14, r14        ; output length
    mov byte [r13], '['
    inc r14
    mov rax, [r12 + OBJ_CLASS]
    lea rcx, [bytearray_class]
    cmp rax, rcx
    jne .objects
    mov rbx, [r12 + OBJ_DATA]
    mov rbp, [r12 + OBJ_LEN]
    xor r15, r15
.byte_loop:
    cmp r15, rbp
    jae .close
    test r15, r15
    jz .byte_nosep
    mov byte [r13 + r14], ','
    inc r14
    mov byte [r13 + r14], ' '
    inc r14
.byte_nosep:
    movzx edi, byte [rbx + r15]
    call int_to_dec
    xor rcx, rcx
.copy_dec:
    cmp rcx, rdx
    jae .byte_next
    mov al, [rax + rcx]
    mov [r13 + r14], al
    inc r14
    inc rcx
    jmp .copy_dec
.byte_next:
    inc r15
    jmp .byte_loop
.objects:
    mov rbx, [r12 + OBJ_DATA]
    mov rbp, [r12 + OBJ_LEN]
    shr rbp, 3
    xor r15, r15
.obj_loop:
    cmp r15, rbp
    jae .close
    test r15, r15
    jz .obj_nosep
    mov byte [r13 + r14], ','
    inc r14
    mov byte [r13 + r14], ' '
    inc r14
.obj_nosep:
    mov rax, [rbx + r15*8]
    test rax, rax
    jnz .have_elem
    mov rax, [null_obj]
.have_elem:
    mov [rsp], rax
    mov rcx, [rax + OBJ_CLASS]
    lea rdx, [string_class]
    cmp rcx, rdx
    jne .object_elem
    mov byte [r13 + r14], '"'
    inc r14
    mov rdx, [rax + OBJ_DATA]
    mov rcx, [rax + OBJ_LEN]
    xor r8, r8
.copy_str:
    cmp r8, rcx
    jae .copy_str_done
    mov r9b, [rdx + r8]
    mov [r13 + r14], r9b
    inc r14
    inc r8
    jmp .copy_str
.copy_str_done:
    mov byte [r13 + r14], '"'
    inc r14
    jmp .obj_next
.object_elem:
    mov rdi, [rsp]
    call call_tostring
    mov rdx, [rax + OBJ_DATA]
    mov rcx, [rax + OBJ_LEN]
    xor r8, r8
.copy_txt:
    cmp r8, rcx
    jae .obj_next
    mov r9b, [rdx + r8]
    mov [r13 + r14], r9b
    inc r14
    inc r8
    jmp .copy_txt
.obj_next:
    inc r15
    jmp .obj_loop
.close:
    mov byte [r13 + r14], ']'
    inc r14
    mov rdi, r13
    mov rsi, r14
    call make_string
    HR_N 16

; ---------------------------------------------------------------
; Device.
h_device_getname:
    HP
    mov rbx, [r12 + OBJ_DATA]
    mov rdi, [rbx + 0]
    mov rsi, [rbx + 8]
    call make_string
    HR

h_device_getkind:
    HP
    mov rbx, [r12 + OBJ_DATA]
    mov rdi, [rbx + 16]
    mov rsi, [rbx + 24]
    call make_string
    HR

h_device_tostring:
    jmp h_device_getname

; Storage devices.
h_storage_getremovable:
    mov rax, [bool_true_obj]
    ret
h_storage_getblocksize:
    mov edi, 512
    jmp make_int16
h_storage_readblock:
    lea rdi, [txt_no_sd]
    jmp make_error_z
h_storage_writeblock:
    lea rdi, [txt_no_sd]
    jmp make_error_z
h_storage_getpartitions:
    mov edi, 8
    jmp make_list
h_storage_getfilesystem:
    lea rdi, [txt_no_fs]
    jmp make_error_z

h_clock_ticks:
    PROLOG
    call platform_ticks
    mov rdi, rax
    call make_int16
    EPILOG

; ---------------------------------------------------------------
; System.
h_system_shutdown:
    PROLOG
    call platform_shutdown
    lea rdi, [txt_not_supported]
    call make_error_z
    EPILOG

h_system_reset:
    PROLOG
    call platform_reset
    lea rdi, [txt_not_supported]
    call make_error_z
    EPILOG

h_system_getplatform:
    lea rdi, [txt_platform]
    mov esi, 9
    jmp make_string

h_system_getavailablememory:
    mov rax, CELLEND
    sub rax, [cell_heap]
    mov rcx, DATAEND
    sub rcx, [data_heap]
    add rax, rcx
    mov rcx, 32767
    cmp rax, rcx
    jbe .ok
    mov rax, rcx
.ok:
    mov rdi, rax
    jmp make_int16

h_system_getdevices:
    xor edi, edi
    xor esi, esi
    jmp build_device_list

h_system_getprocessors:
    PROLOG
    mov rdi, 8
    call make_list
    mov r12, rax
    xor r13, r13
.loop:
    cmp r13, 4
    jae .done
    mov rdi, r13
    call make_processor_obj
    mov rsi, rax
    mov rdi, r12
    call list_add
    inc r13
    jmp .loop
.done:
    mov rax, r12
    EPILOG

h_processor_getindex:
    mov rax, [rdi + OBJ_DATA]
    mov rdi, [rax]
    jmp make_int16

h_processor_tostring:
    lea rdi, [txt_processor_name]
    mov esi, 10
    jmp make_string

h_system_getconsole:
    lea rdi, [kd_console]
    mov esi, 7
    jmp build_device_list
h_system_getkeyboard:
    lea rdi, [kd_keyboard]
    mov esi, 8
    jmp build_device_list
h_system_getclock:
    lea rdi, [kd_clock_k]
    mov esi, 5
    jmp build_device_list
h_system_getstorage:
    lea rdi, [kd_storage]
    mov esi, 7
    jmp build_device_list
h_system_getgraphics:
    lea rdi, [kd_graphics]
    mov esi, 8
    jmp build_device_list
h_system_getaudio:
    lea rdi, [kd_audio]
    mov esi, 5
    jmp build_device_list
h_system_getnetwork:
    lea rdi, [kd_network]
    mov esi, 7
    jmp build_device_list

align 8
txt_not_supported:  db "Not supported on this platform", 0
txt_error_prefix:   db "error: "
txt_true:           db "true"
txt_false:          db "false"
txt_null:           db "null"
txt_no_sd:          db "No SD card in slot", 0
txt_no_fs:          db "No file system", 0
txt_platform:       db "x86-64 PC"
txt_processor_name: db "x86-64 CPU"
kd_console:         db "console"
kd_keyboard:        db "keyboard"
kd_clock_k:         db "clock"
kd_storage:         db "storage"
kd_graphics:        db "graphics"
kd_audio:           db "audio"
kd_network:         db "network"

align 8
readline_buf:       resb 128
