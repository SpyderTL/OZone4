; OZone4 - x86-64 core: heap, objects, evaluator and shell.

%include "defs.inc"


; ---------------------------------------------------------------
; Initialization.
core_init:
    mov eax, CELLBASE
    mov [cell_heap], rax
    mov eax, DATABASE
    mov [data_heap], rax
    call classes_initialize
    call platform_devices_init
    ret

; rdi = class descriptor.  Returns rax = new object.
obj_new:
    mov rax, [cell_heap]
    lea rcx, [rax + OBJ_SIZE]
    mov [cell_heap], rcx
    mov [rax + OBJ_CLASS], rdi
    mov qword [rax + OBJ_DATA], 0
    mov qword [rax + OBJ_LEN], 0
    mov qword [rax + OBJ_AUX], 0
    ret

; rdi = size in bytes.  Returns rax = zeroed/aligned memory.
data_alloc:
    mov rax, [data_heap]
    lea rcx, [rax + rdi + 7]
    and rcx, ~7
    mov [data_heap], rcx
    mov rdx, rax
.zero:
    cmp rdx, rcx
    jae .done
    mov qword [rdx], 0
    add rdx, 8
    jmp .zero
.done:
    ret

; rdi = class, rsi = data ptr, rdx = len.  Returns rax = object.
make_object_span:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    mov rdi, r12
    call obj_new
    mov [rax + OBJ_DATA], r13
    mov [rax + OBJ_LEN], r14
    EPILOG

; rdi = bytes ptr, rsi = length.  Returns rax = String object.
make_string:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    mov rdi, r13
    call data_alloc
    mov r14, rax
    xor rcx, rcx
.copy:
    cmp rcx, r13
    jae .copied
    movzx eax, byte [r12 + rcx]
    mov [r14 + rcx], al
    inc rcx
    jmp .copy
.copied:
    lea rdi, [string_class]
    mov rsi, r14
    mov rdx, r13
    call make_object_span
    EPILOG

make_string_len:
    jmp make_string

; rdi = zero-terminated bytes ptr.  Returns rax = String object.
make_string_z:
    PROLOG
    mov r12, rdi
    xor ecx, ecx
.len:
    cmp byte [r12 + rcx], 0
    je .have
    inc rcx
    jmp .len
.have:
    mov rdi, r12
    mov rsi, rcx
    call make_string
    EPILOG

; rdi = signed value.  Returns rax = Integer16 object.
make_int16:
    PROLOG
    mov r12, rdi
    mov rdi, 4
    call data_alloc
    mov [rax], r12d
    mov r13, rax
    lea rdi, [integer16_class]
    mov rsi, r13
    mov rdx, 4
    call make_object_span
    EPILOG

; rdi = message ptr, rsi = length.  Returns rax = Error object.
make_error:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    lea rdi, [r13 + 1]
    call data_alloc
    mov r14, rax
    xor rcx, rcx
.copy:
    cmp rcx, r13
    jae .copied
    movzx eax, byte [r12 + rcx]
    mov [r14 + rcx], al
    inc rcx
    jmp .copy
.copied:
    mov byte [r14 + r13], 0
    lea rdi, [error_class]
    mov rsi, r14
    mov rdx, r13
    call make_object_span
    EPILOG

; rdi = zero-terminated message ptr.  Returns rax = Error object.
make_error_z:
    PROLOG
    mov r12, rdi
    xor ecx, ecx
.len:
    cmp byte [r12 + rcx], 0
    je .have
    inc rcx
    jmp .len
.have:
    mov rdi, r12
    mov rsi, rcx
    call make_error
    EPILOG

; rdi = capacity.  Returns rax = ObjectList object.
make_list:
    PROLOG
    mov r12, rdi
    test r12, r12
    jns .ok
    mov r12, 8
.ok:
    mov rdi, r12
    shl rdi, 3
    call data_alloc
    mov r13, rax
    lea rdi, [objectlist_class]
    mov rsi, r13
    xor edx, edx
    call make_object_span
    mov rcx, r12
    mov [rax + OBJ_AUX], rcx
    EPILOG

; rdi = list, rsi = object.  Adds, growing when full.  Returns rax = list.
list_add:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    mov r14, [r12 + OBJ_LEN]
    shr r14, 3
    mov r15, [r12 + OBJ_AUX]
    cmp r14, r15
    jb .store
    cmp r15, 8
    jae .double
    mov r15, 8
    jmp .alloc
.double:
    add r15, r15
.alloc:
    mov rdi, r15
    shl rdi, 3
    call data_alloc
    mov rbx, rax
    mov rdx, [r12 + OBJ_DATA]
    xor rcx, rcx
.copy:
    cmp rcx, r14
    jae .copied
    mov rax, [rdx + rcx*8]
    mov [rbx + rcx*8], rax
    inc rcx
    jmp .copy
.copied:
    mov [r12 + OBJ_DATA], rbx
    mov [r12 + OBJ_AUX], r15
.store:
    mov rdx, [r12 + OBJ_DATA]
    mov [rdx + r14*8], r13
    inc r14
    shl r14, 3
    mov [r12 + OBJ_LEN], r14
    mov rax, r12
    EPILOG

; ---------------------------------------------------------------
; Message buffer helpers.
msg_clear:
    mov qword [msg_len], 0
    ret

; rdi = bytes, rsi = len
msg_append_bytes:
    mov rcx, [msg_len]
    lea rdx, [msg_buf]
    xor r8, r8
.copy:
    cmp r8, rsi
    jae .done
    mov al, [rdi + r8]
    mov [rdx + rcx], al
    inc rcx
    inc r8
    jmp .copy
.done:
    mov [msg_len], rcx
    ret

; rdi = zero-terminated bytes
msg_append_z:
    PROLOG
    mov r12, rdi
    xor ecx, ecx
.len:
    cmp byte [r12 + rcx], 0
    je .have
    inc rcx
    jmp .len
.have:
    mov rdi, r12
    mov rsi, rcx
    call msg_append_bytes
    EPILOG

; rdi = character
msg_append_char:
    mov rcx, [msg_len]
    lea rdx, [msg_buf]
    mov [rdx + rcx], dil
    inc rcx
    mov [msg_len], rcx
    ret

msg_finish:
    lea rdi, [msg_buf]
    mov rsi, [msg_len]
    jmp make_error

error_arg_missing:
    lea rdi, [et_arg_missing]
    jmp make_error_z
error_arg_type:
    lea rdi, [et_arg_type]
    jmp make_error_z
error_index_range:
    lea rdi, [et_index_range]
    jmp make_error_z
error_divide_zero:
    lea rdi, [et_divide_zero]
    jmp make_error_z
error_overflow:
    PROLOG
    call msg_clear
    lea rdi, [et_overflow]
    call msg_append_z
    mov rdi, [cur_m_name]
    mov rsi, [cur_m_len]
    call msg_append_bytes
    call msg_finish
    EPILOG
error_literal_overflow:
    lea rdi, [et_literal_overflow]
    jmp make_error_z
error_syntax:
    lea rdi, [et_syntax]
    jmp make_error_z
error_too_deep:
    lea rdi, [et_too_deep]
    jmp make_error_z
error_out_of_memory:
    lea rdi, [et_oom]
    jmp make_error_z
error_message_z:
    jmp make_error_z

; rdi = name ptr, rsi = name len.  Unknown class "Name".
error_unknown_class:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    call msg_clear
    lea rdi, [et_unknown_class]
    call msg_append_z
    mov edi, '"'
    call msg_append_char
    mov rdi, r12
    mov rsi, r13
    call msg_append_bytes
    mov edi, '"'
    call msg_append_char
    call msg_finish
    EPILOG

; rdi = class descriptor, rsi = method name ptr, rdx = method name len.
error_no_method:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    call msg_clear
    mov rdi, [r12 + CD_NAME]
    mov rsi, [r12 + CD_NAMELEN]
    call msg_append_bytes
    lea rdi, [et_no_method]
    call msg_append_z
    mov edi, '"'
    call msg_append_char
    mov rdi, r13
    mov rsi, r14
    call msg_append_bytes
    mov edi, '"'
    call msg_append_char
    call msg_finish
    EPILOG

; rdi = object.  Returns rax = 1 when Error, else 0.
is_error:
    mov rax, [rdi + OBJ_CLASS]
    lea rcx, [error_class]
    cmp rax, rcx
    sete al
    movzx eax, al
    ret

; rdi = index, rsi = argc, rdx = args.  Returns rax = object or 0.
get_arg:
    cmp rdi, rsi
    jae .none
    mov rax, [rdx + rdi*8]
    ret
.none:
    xor eax, eax
    ret

; rdi = Integer16 object.  Returns rax = signed value, rdx = 1 if valid.
int16_value:
    mov rcx, [rdi + OBJ_CLASS]
    lea r8, [integer16_class]
    cmp rcx, r8
    jne .bad
    mov rcx, [rdi + OBJ_DATA]
    test rcx, rcx
    jz .bad
    movsxd rax, dword [rcx]
    mov edx, 1
    ret
.bad:
    xor eax, eax
    xor edx, edx
    ret

; rdi = String object.  Returns rax = data ptr, rdx = len, rcx = 1 valid.
string_value:
    mov r8, [rdi + OBJ_CLASS]
    lea r9, [string_class]
    cmp r8, r9
    jne .bad
    mov rax, [rdi + OBJ_DATA]
    mov rdx, [rdi + OBJ_LEN]
    mov ecx, 1
    ret
.bad:
    xor eax, eax
    xor edx, edx
    xor ecx, ecx
    ret

; rdi = signed value.  Returns rax = decimal string in num_buf, rdx = len.
int_to_dec:
    PROLOG
    mov r15, rdi
    lea r12, [num_buf]
    xor r13, r13
    test r15, r15
    jns .pos
    mov r13, 1
    neg r15
.pos:
    xor r14, r14
    test r15, r15
    jnz .digits
    mov byte [r12], '0'
    mov r14, 1
    jmp .finish
.digits:
    mov rax, r15
    xor edx, edx
    mov ecx, 10
    div rcx
    add dl, '0'
    mov [r12 + r14], dl
    inc r14
    mov r15, rax
    test r15, r15
    jnz .digits
    xor ecx, ecx
    lea rdx, [r14 - 1]
.rev:
    cmp rcx, rdx
    jge .finish
    mov al, [r12 + rcx]
    mov bl, [r12 + rdx]
    mov [r12 + rcx], bl
    mov [r12 + rdx], al
    inc rcx
    dec rdx
    jmp .rev
.finish:
    test r13, r13
    jz .done
    mov rcx, r14
.shift:
    test rcx, rcx
    jz .minus
    dec rcx
    mov al, [r12 + rcx]
    mov [r12 + rcx + 1], al
    jmp .shift
.minus:
    mov byte [r12], '-'
    inc r14
.done:
    mov rax, r12
    mov rdx, r14
    EPILOG

; rdi = bytes ptr, rsi = len.  Returns rax = value, rdx = 1 on success.
str_to_int16:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    xor r14, r14
    xor r15, r15
    xor ebx, ebx
    test r13, r13
    jz .bad
    movzx eax, byte [r12]
    cmp al, '-'
    jne .start
    mov r15, 1
    mov rbx, 1
.start:
    mov rbp, rbx
.loop:
    cmp rbx, r13
    jae .after
    movzx eax, byte [r12 + rbx]
    sub eax, '0'
    cmp eax, 9
    ja .bad
    imul r14, r14, 10
    add r14, rax
    cmp r14, 40000
    ja .bad
    inc rbx
    jmp .loop
.after:
    cmp rbx, rbp
    je .bad
    test r15, r15
    jnz .neg
    cmp r14, 32767
    ja .bad
    mov rax, r14
    mov rdx, 1
    EPILOG
.neg:
    cmp r14, 32768
    ja .bad
    mov rax, r14
    neg rax
    mov rdx, 1
    EPILOG
.bad:
    xor eax, eax
    xor edx, edx
    EPILOG

; ---------------------------------------------------------------
; Lookup helpers.
; rdi = bytes a, rsi = bytes b, rdx = len.  Returns rax = 1 on equal.
mem_eq:
    xor rcx, rcx
.loop:
    cmp rcx, rdx
    jae .eq
    mov al, [rdi + rcx]
    cmp al, [rsi + rcx]
    jne .ne
    inc rcx
    jmp .loop
.eq:
    mov eax, 1
    ret
.ne:
    xor eax, eax
    ret

; rdi = class descriptor.  Returns rax = Class object.
class_object:
    mov rax, [rdi + CD_OBJ]
    ret

; rdi = name ptr, rsi = len.  Returns rax = class descriptor or 0.
class_find:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    lea r14, [class_list]
.loop:
    mov r15, [r14]
    test r15, r15
    jz .none
    add r14, 8
    mov rax, [r15 + CD_NAMELEN]
    cmp rax, r13
    jne .loop
    mov rdi, [r15 + CD_NAME]
    mov rsi, r12
    mov rdx, r13
    call mem_eq
    test rax, rax
    jz .loop
    mov rax, r15
    EPILOG
.none:
    xor eax, eax
    EPILOG

; rdi = class desc, rsi = 0 instance / 1 static, rdx = name ptr, rcx = name len.
; Returns rax = handler or 0.
find_method:
    PROLOG
    mov r12, rdi        ; class desc
    mov r13, rsi        ; static flag
    mov r14, rdx        ; name ptr
    mov r15, rcx        ; name len
.class:
    test r12, r12
    jz .none
    test r13, r13
    jnz .static_table
    mov rbx, [r12 + CD_IMETH]
    jmp .have_table
.static_table:
    mov rbx, [r12 + CD_SMETH]
.have_table:
    test rbx, rbx
    jz .parent
.entry:
    mov rdi, [rbx + ME_NAME]
    test rdi, rdi
    jz .parent
    mov rax, [rbx + ME_LEN]
    cmp rax, r15
    jne .next
    mov rsi, r14
    mov rdx, r15
    call mem_eq
    test rax, rax
    jz .next
    mov rax, [rbx + ME_FUNC]
    EPILOG
.next:
    add rbx, ME_SIZE
    jmp .entry
.parent:
    mov r12, [r12 + CD_PARENT]
    jmp .class
.none:
    xor eax, eax
    EPILOG

; Call the ToString method of the object in rdi.  Returns rax = String or Error.
call_tostring:
    PROLOG
    mov r12, rdi
    mov rdi, [r12 + OBJ_CLASS]
    xor esi, esi
    lea rdx, [str_Tostring]
    mov rcx, 8
    call find_method
    test rax, rax
    jz .no_method
    mov r13, rax
    mov rdi, r12
    xor esi, esi
    xor edx, edx
    call r13
    EPILOG
.no_method:
    mov rdi, [r12 + OBJ_CLASS]
    lea rsi, [str_Tostring]
    mov rdx, 8
    call error_no_method
    EPILOG

; ---------------------------------------------------------------
; Evaluator.
evaluate_line:
    PROLOG
    lea rax, [line_buf]
    mov [parse_ptr], rax
    mov qword [eval_depth], 0
    call skip_spaces
    call peek
    test eax, eax
    jz .empty
    call eval_chain
    EPILOG
.empty:
    call error_syntax
    EPILOG

skip_spaces:
    PROLOG
.loop:
    call peek
    cmp eax, ' '
    jne .done
    inc qword [parse_ptr]
    jmp .loop
.done:
    EPILOG

peek:
    mov rax, [parse_ptr]
    movzx eax, byte [rax]
    ret

; Returns rax = start ptr, rdx = length, rcx = 1 if a name was read.
parse_name:
    mov r8, [parse_ptr]
    mov rax, r8
    xor edx, edx
.loop:
    mov r9, [parse_ptr]
    movzx r9d, byte [r9]
    cmp r9b, '0'
    jb .not_digit
    cmp r9b, '9'
    jbe .accept
.not_digit:
    cmp r9b, 'A'
    jb .not_upper
    cmp r9b, 'Z'
    jbe .accept
.not_upper:
    cmp r9b, 'a'
    jb .done
    cmp r9b, 'z'
    ja .done
.accept:
    inc qword [parse_ptr]
    inc rdx
    jmp .loop
.done:
    xor ecx, ecx
    test rdx, rdx
    setnz cl
    ret

; rdi = args base.  Returns rax = argc, rdx = error object or 0.
parse_arglist:
    PROLOG
    sub rsp, 8
    mov r12, rdi        ; args base
    xor r13, r13        ; count
    call skip_spaces
    call peek
    cmp eax, '('
    jne .done
    inc qword [parse_ptr]
.loop:
    call skip_spaces
    call peek
    cmp eax, ')'
    je .close
    test eax, eax
    jz .syntax
    cmp r13, 8
    jae .deep
    call eval_chain
    mov r14, rax
    mov rdi, rax
    call is_error
    test rax, rax
    jnz .err_result
    mov [r12 + r13*8], r14
    inc r13
    call skip_spaces
    call peek
    cmp eax, ','
    je .comma
    cmp eax, ')'
    je .close
    jmp .syntax
.comma:
    inc qword [parse_ptr]
    jmp .loop
.close:
    inc qword [parse_ptr]
.done:
    mov rax, r13
    xor edx, edx
    add rsp, 8
    EPILOG
.err_result:
    mov rax, r13
    mov rdx, r14
    add rsp, 8
    EPILOG
.syntax:
    call error_syntax
    mov rdx, rax
    xor eax, eax
    add rsp, 8
    EPILOG
.deep:
    call error_too_deep
    mov rdx, rax
    xor eax, eax
    add rsp, 8
    EPILOG

; Evaluate one literal or chain expression.  Returns rax = object.
; Stack locals: [rsp+0..63] args, [rsp+64] name ptr, [rsp+72] name len,
; [rsp+80] argc.
eval_chain:
    PROLOG
    sub rsp, 88
    mov rax, [eval_depth]
    cmp rax, 16
    jae .deep
    inc rax
    mov [eval_depth], rax
    call skip_spaces
    call peek
    cmp eax, '"'
    je .string
    cmp eax, '-'
    je .number
    cmp eax, '0'
    jb .name_start
    cmp eax, '9'
    jbe .number
.name_start:
    call parse_name
    test rcx, rcx
    jz .syntax
    mov [rsp + 64], rax
    mov [rsp + 72], rdx
    ; Check literals null / true / false.
    cmp rdx, 4
    jne .check_false
    mov rdi, rax
    lea rsi, [kw_null]
    mov rdx, 4
    call mem_eq
    test rax, rax
    jz .check_true
    mov r12, [null_obj]
    jmp .chain_loop
.check_true:
    mov rdi, [rsp + 64]
    lea rsi, [kw_true]
    mov rdx, 4
    call mem_eq
    test rax, rax
    jz .check_false
    mov r12, [bool_true_obj]
    jmp .chain_loop
.check_false:
    mov rax, [rsp + 72]
    cmp rax, 5
    jne .class_start
    mov rdi, [rsp + 64]
    lea rsi, [kw_false]
    mov rdx, 5
    call mem_eq
    test rax, rax
    jz .class_start
    mov r12, [bool_false_obj]
    jmp .chain_loop
.class_start:
    mov rdi, [rsp + 64]
    mov rsi, [rsp + 72]
    call class_find
    test rax, rax
    jz .unknown_class
    mov r14, rax        ; class desc
    call skip_spaces
    call peek
    cmp eax, '.'
    jne .syntax
    inc qword [parse_ptr]
    call skip_spaces
    call parse_name
    test rcx, rcx
    jz .syntax
    mov [rsp + 64], rax
    mov [rsp + 72], rdx
    lea rdi, [rsp]
    call parse_arglist
    test rdx, rdx
    jnz .return_error_rdx
    mov [rsp + 80], rax
    mov rdi, r14
    mov esi, 1
    mov rdx, [rsp + 64]
    mov rcx, [rsp + 72]
    call find_method
    test rax, rax
    jz .no_method_class
    mov r15, rax
    mov rax, [rsp + 64]
    mov [cur_m_name], rax
    mov rax, [rsp + 72]
    mov [cur_m_len], rax
    mov rdi, r14
    call class_object
    mov rdi, rax
    mov rsi, [rsp + 80]
    lea rdx, [rsp]
    call r15
    mov r12, rax
    jmp .chain_loop
.unknown_class:
    mov rdi, [rsp + 64]
    mov rsi, [rsp + 72]
    call error_unknown_class
    mov r12, rax
    jmp .done
.no_method_class:
    mov rdi, r14
    mov rsi, [rsp + 64]
    mov rdx, [rsp + 72]
    call error_no_method
    mov r12, rax
    jmp .done
.string:
    call parse_string_literal
    mov r12, rax
    jmp .chain_loop
.number:
    call parse_number
    test rdx, rdx
    jnz .number_error
    mov r12, rax
    jmp .chain_loop
.number_error:
    mov r12, rax
    jmp .done
.syntax:
    call error_syntax
    mov r12, rax
    jmp .done
.deep:
    call error_too_deep
    add rsp, 88
    EPILOG
.chain_loop:
    call skip_spaces
    call peek
    test eax, eax
    jz .done
    cmp eax, ','
    je .done
    cmp eax, ')'
    je .done
    cmp eax, '.'
    jne .syntax
    inc qword [parse_ptr]
    call skip_spaces
    call parse_name
    test rcx, rcx
    jz .syntax
    mov [rsp + 64], rax
    mov [rsp + 72], rdx
    lea rdi, [rsp]
    call parse_arglist
    test rdx, rdx
    jnz .return_error_rdx
    mov [rsp + 80], rax
    mov rdi, [r12 + OBJ_CLASS]
    xor esi, esi
    mov rdx, [rsp + 64]
    mov rcx, [rsp + 72]
    call find_method
    test rax, rax
    jz .no_method_inst
    mov r15, rax
    mov rax, [rsp + 64]
    mov [cur_m_name], rax
    mov rax, [rsp + 72]
    mov [cur_m_len], rax
    mov rdi, r12
    mov rsi, [rsp + 80]
    lea rdx, [rsp]
    call r15
    mov r12, rax
    mov rdi, rax
    call is_error
    test rax, rax
    jnz .done
    jmp .chain_loop
.no_method_inst:
    mov rdi, [r12 + OBJ_CLASS]
    mov rsi, [rsp + 64]
    mov rdx, [rsp + 72]
    call error_no_method
    mov r12, rax
    jmp .done
.return_error_rdx:
    mov r12, rdx
.done:
    dec qword [eval_depth]
    mov rax, r12
    add rsp, 88
    EPILOG

parse_string_literal:
    PROLOG
    mov r12, [parse_ptr]
    inc r12              ; skip opening quote
    mov r13, r12         ; start
    xor ecx, ecx         ; length
.loop:
    movzx eax, byte [r12 + rcx]
    cmp al, '"'
    je .close
    test al, al
    jz .syntax
    inc rcx
    jmp .loop
.close:
    mov rax, [parse_ptr]
    lea rax, [rax + rcx + 2]
    mov [parse_ptr], rax
    mov rdi, r13
    mov rsi, rcx
    call make_string
    EPILOG
.syntax:
    call error_syntax
    EPILOG

; Number literal: returns rax = Integer16 (or error), rdx = 0 normal, 1 error.
parse_number:
    PROLOG
    mov r12, [parse_ptr]  ; start
    mov r13, r12
.loop:
    movzx eax, byte [r13]
    cmp al, '-'
    je .accept
    cmp al, '0'
    jb .stop
    cmp al, '9'
    ja .stop
.accept:
    inc r13
    jmp .loop
.stop:
    mov r14, r13
    sub r14, r12          ; len
    mov [parse_ptr], r13
    test r14, r14
    jz .syntax
    movzx eax, byte [r12]
    cmp al, '-'
    jne .parse
    cmp r14, 1
    je .syntax
.parse:
    mov rdi, r12
    mov rsi, r14
    call str_to_int16
    test rdx, rdx
    jz .overflow
    mov rdi, rax
    call make_int16
    xor edx, edx
    EPILOG
.syntax:
    call error_syntax
    mov rdx, 1
    EPILOG
.overflow:
    call error_literal_overflow
    mov rdx, 1
    EPILOG

; ---------------------------------------------------------------
; Shell and line editor.
shell_run:
    PROLOG
    call new_prompt
shell_loop:
    call platform_keyboard_poll
    cmp eax, KEY_NONE
    je shell_loop
    cmp eax, 13
    je shell_enter
    cmp eax, 0x7f
    je shell_delete
    cmp eax, 8
    je shell_delete
    cmp eax, KEY_UP
    je shell_up
    cmp eax, KEY_UP_FWD
    je shell_down
    cmp eax, KEY_STOP
    je shell_stop
    cmp eax, 9
    jne shell_not_tab
    call shell_tab
    jmp shell_loop
shell_not_tab:
    cmp eax, 0x20
    jb shell_loop
    cmp eax, 0x7e
    ja shell_loop
    mov r12, rax
    mov rax, [line_len]
    cmp rax, LINEMAX
    jae shell_loop
    lea rcx, [line_buf]
    mov [rcx + rax], r12b
    inc rax
    mov [line_len], rax
    mov byte [rcx + rax], 0
    mov qword [hist_sel], 0
    mov qword [m_tab_len], 0
    mov qword [c_tab_len], 0
    mov edi, r12d
    call console_write
    jmp shell_loop
shell_delete:
    mov rax, [line_len]
    test rax, rax
    jz shell_loop
    dec rax
    mov [line_len], rax
    lea rcx, [line_buf]
    mov byte [rcx + rax], 0
    mov qword [hist_sel], 0
    mov qword [m_tab_len], 0
    mov qword [c_tab_len], 0
    call console_backspace
    jmp shell_loop
shell_stop:
    call gfx_disable
    jmp shell_loop
shell_up:
    mov qword [m_tab_len], 0
    mov qword [c_tab_len], 0
    call history_older
    jmp shell_loop
shell_down:
    mov qword [m_tab_len], 0
    mov qword [c_tab_len], 0
    call history_newer
    jmp shell_loop
shell_enter:
    mov edi, 13
    call console_write
    call history_add
    lea rcx, [line_buf]
    mov rax, [line_len]
    mov byte [rcx + rax], 0
    call evaluate_line
    mov r12, rax
    mov rdi, rax
    call print_result
    test eax, eax
    jz .no_cr
    mov edi, 13
    call console_write
.no_cr:
    call new_prompt
    jmp shell_loop

new_prompt:
    PROLOG
    mov qword [line_len], 0
    mov qword [hist_sel], 0
    mov qword [m_tab_len], 0
    mov qword [c_tab_len], 0
    mov byte [line_buf], 0
    mov edi, '>'
    call console_write
    EPILOG

; rdi = result object.  Returns rax = 1 if shell should write CR,
; 0 if array elements already end in CR.
print_result:
    PROLOG
    mov r12, rdi
    mov rdi, r12
    call is_array_obj
    test rax, rax
    jz .scalar
    mov rax, [r12 + OBJ_CLASS]
    lea rcx, [bytearray_class]
    cmp rax, rcx
    jne .array
    mov r13, [r12 + OBJ_DATA]
    mov r14, [r12 + OBJ_LEN]
    xor r15, r15
.byte_loop:
    cmp r15, r14
    jae .array_done
    movzx edi, byte [r13 + r15]
    call int_to_dec
    mov rdi, rax
    mov rsi, rdx
    call print_bytes_raw
    mov edi, 13
    call console_write
    inc r15
    jmp .byte_loop
.array:
    mov r13, [r12 + OBJ_DATA]
    mov r14, [r12 + OBJ_LEN]
    shr r14, 3
    xor r15, r15
.elem_loop:
    cmp r15, r14
    jae .array_done
    mov rbx, [r13 + r15*8]
    test rbx, rbx
    jnz .have_elem
    mov rbx, [null_obj]
.have_elem:
    mov rdi, rbx
    call call_tostring
    mov rbx, rax
    mov rdi, rax
    call is_error
    test rax, rax
    jnz .elem_cr
    mov rdi, [rbx + OBJ_DATA]
    mov rsi, [rbx + OBJ_LEN]
    call print_bytes_raw
.elem_cr:
    mov edi, 13
    call console_write
    inc r15
    jmp .elem_loop
.array_done:
    xor eax, eax
    EPILOG
.scalar:
    mov rdi, r12
    call call_tostring
    mov r12, rax
    mov rdi, [r12 + OBJ_DATA]
    mov rsi, [r12 + OBJ_LEN]
    call print_bytes_raw
    mov eax, 1
    EPILOG

; rdi = ptr, rsi = len.
print_bytes_raw:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    xor r14, r14
.loop:
    cmp r14, r13
    jae .done
    movzx edi, byte [r12 + r14]
    call console_write
    inc r14
    jmp .loop
.done:
    EPILOG

; rdi = object.  Returns rax = 1 when its class is Array or a child.
is_array_obj:
    mov rax, [rdi + OBJ_CLASS]
    lea rcx, [array_class]
.loop:
    test rax, rax
    jz .no
    cmp rax, rcx
    je .yes
    mov rax, [rax + CD_PARENT]
    jmp .loop
.yes:
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

; ---------------------------------------------------------------
; History (8 entries of 128 bytes: length byte + text).
; rdi = slot index.  Returns rax = slot pointer.
history_slot:
    lea rax, [hist_buf]
    shl rdi, 7
    add rax, rdi
    ret

history_add:
    PROLOG
    mov rax, [line_len]
    test rax, rax
    jz .done
    mov rax, [hist_count]
    cmp rax, 8
    jb .store
    ; Shift 7 entries down by 128 bytes.
    lea rdx, [hist_buf]
    xor ecx, ecx
.shift:
    cmp rcx, 896
    jae .shifted
    mov al, [rdx + rcx + 128]
    mov [rdx + rcx], al
    inc rcx
    jmp .shift
.shifted:
    mov qword [hist_count], 7
.store:
    mov rdi, [hist_count]
    call history_slot
    mov r12, rax
    mov r13, [line_len]
    mov [r12], r13b
    inc r12
    lea rcx, [line_buf]
    xor rdx, rdx
.copy:
    cmp rdx, r13
    jae .copied
    mov al, [rcx + rdx]
    mov [r12 + rdx], al
    inc rdx
    jmp .copy
.copied:
    inc qword [hist_count]
.done:
    mov qword [hist_sel], 0
    EPILOG

history_older:
    PROLOG
    mov rax, [hist_sel]
    cmp rax, [hist_count]
    jae .done
    inc rax
    mov [hist_sel], rax
    call history_show
.done:
    EPILOG

history_newer:
    PROLOG
    mov rax, [hist_sel]
    test rax, rax
    jz .done
    dec rax
    mov [hist_sel], rax
    call history_show
.done:
    EPILOG

history_show:
    PROLOG
    mov r12, [line_len]         ; old line length for erase
    mov rax, [hist_sel]
    test rax, rax
    jnz .entry
    mov qword [line_len], 0
    mov byte [line_buf], 0
    jmp .redraw
.entry:
    mov rcx, [hist_count]
    sub rcx, rax
    mov rdi, rcx
    call history_slot
    mov r13, rax
    movzx r14d, byte [r13]
    inc r13
    mov [line_len], r14
    lea r15, [line_buf]
    xor rcx, rcx
.copy:
    cmp rcx, r14
    jae .copied
    mov al, [r13 + rcx]
    mov [r15 + rcx], al
    inc rcx
    jmp .copy
.copied:
    mov byte [r15 + r14], 0
.redraw:
    lea rbx, [r12 + 1]
.erase:
    test rbx, rbx
    jz .write_prompt
    call console_backspace
    dec rbx
    jmp .erase
.write_prompt:
    mov edi, '>'
    call console_write
    lea r15, [line_buf]
    mov r14, [line_len]
    xor ebx, ebx
.write:
    cmp rbx, r14
    jae .done
    movzx edi, byte [r15 + rbx]
    call console_write
    inc rbx
    jmp .write
.done:
    EPILOG

; ---------------------------------------------------------------
; Tab completion.
; rdi = old line length.
tab_redraw_inline:
    PROLOG
    mov r12, rdi
    lea rbx, [r12 + 1]
.erase:
    test rbx, rbx
    jz .prompt
    call console_backspace
    dec rbx
    jmp .erase
.prompt:
    mov edi, '>'
    call console_write
    lea r13, [line_buf]
    mov r14, [line_len]
    xor r15, r15
.write:
    cmp r15, r14
    jae .done
    movzx edi, byte [r13 + r15]
    call console_write
    inc r15
    jmp .write
.done:
    EPILOG

; rdi = character.  Returns eax = folded character.
tab_fold:
    mov eax, edi
    cmp al, 'a'
    jb .done
    cmp al, 'z'
    ja .done
    sub eax, 32
.done:
    ret

; rdi = character.  Returns eax = 1 if name char.
tab_is_name_char:
    mov eax, 0
    cmp dil, '0'
    jb .not_digit
    cmp dil, '9'
    jbe .yes
.not_digit:
    cmp dil, 'A'
    jb .not_upper
    cmp dil, 'Z'
    jbe .yes
.not_upper:
    cmp dil, 'a'
    jb .done
    cmp dil, 'z'
    ja .done
.yes:
    mov eax, 1
.done:
    ret

; rdi = bytes, rsi = len.  Returns rax = class desc or 0, rdx = index.
tab_find_class_exact:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    lea r14, [class_list]
    xor r15, r15
.loop:
    mov rbx, [r14]
    test rbx, rbx
    jz .none
    add r14, 8
    mov rax, [rbx + CD_NAMELEN]
    cmp rax, r13
    jne .next
    xor rcx, rcx
.cmp:
    cmp rcx, r13
    jae .found
    movzx edi, byte [r12 + rcx]
    call tab_fold
    mov ebp, eax
    mov rdi, [rbx + CD_NAME]
    movzx edi, byte [rdi + rcx]
    call tab_fold
    cmp ebp, eax
    jne .next
    inc rcx
    jmp .cmp
.found:
    mov rax, rbx
    mov rdx, r15
    EPILOG
.next:
    inc r15
    jmp .loop
.none:
    xor eax, eax
    xor edx, edx
    EPILOG

tab_class_count:
    lea rcx, [class_list]
    xor eax, eax
.loop:
    mov rdx, [rcx]
    test rdx, rdx
    jz .done
    add rcx, 8
    inc rax
    jmp .loop
.done:
    ret

; rdi = method name ptr, rsi = len, rdx = prefix ptr, rcx = prefix len.
; Returns rax = 1 when name starts with prefix, case-insensitive.
tab_method_match:
    PROLOG
    mov r12, rdi
    mov r13, rdx
    mov r14, rcx
    cmp rsi, r14
    jb .no
    xor r15, r15
.loop:
    cmp r15, r14
    jae .yes
    movzx edi, byte [r13 + r15]
    call tab_fold
    mov ebp, eax
    movzx edi, byte [r12 + r15]
    call tab_fold
    cmp ebp, eax
    jne .no
    inc r15
    jmp .loop
.yes:
    mov eax, 1
    EPILOG
.no:
    xor eax, eax
    EPILOG

; rdi = method table, rsi = prefix ptr, rdx = prefix len, rcx = target ordinal,
; r8 = pointer to match count.  Returns rax = matching entry or 0.
tab_scan_table:
    PROLOG
    mov r12, rdi        ; table
    mov r13, rsi        ; prefix ptr
    mov r14, rdx        ; prefix len
    mov r15, rcx        ; target ordinal
    mov rbx, r8         ; count ptr
    test r12, r12
    jz .none
.loop:
    mov rdi, [r12 + ME_NAME]
    test rdi, rdi
    jz .none
    mov rsi, [r12 + ME_LEN]
    mov rdx, r13
    mov rcx, r14
    call tab_method_match
    test rax, rax
    jz .next
    mov rax, [rbx]
    cmp rax, r15
    je .found
    inc rax
    mov [rbx], rax
.next:
    add r12, ME_SIZE
    jmp .loop
.found:
    mov rax, [rbx]
    inc rax
    mov [rbx], rax
    mov rax, r12
    EPILOG
.none:
    xor eax, eax
    EPILOG

; Tab handling: list classes on an empty line, list static methods after
; "Class.", complete member names, or cycle class names.
shell_tab:
    PROLOG
    sub rsp, 32
    mov r12, [line_len]
    test r12, r12
    jnz .member_check
    mov edi, 13
    call console_write
    lea r13, [class_list]
    xor r14, r14
.list_loop:
    mov r15, [r13]
    add r13, 8
    test r15, r15
    jz .list_done
    test r14, r14
    jz .list_nospace
    mov edi, ' '
    call console_write
.list_nospace:
    mov r14, 1
    mov rdi, [r15 + CD_NAME]
    mov rsi, [r15 + CD_NAMELEN]
    call print_bytes_raw
    jmp .list_loop
.list_done:
    mov edi, 13
    call console_write
    call new_prompt
    add rsp, 32
    EPILOG
.member_check:
    cmp r12, 2
    jb .class_complete
    lea r13, [line_buf]
    lea r14, [r12 - 1]
    movzx eax, byte [r13 + r14]
    cmp al, '.'
    jne .member_complete
    mov rdi, r13
    mov rsi, r14
    call tab_find_class_exact
    test rax, rax
    jz .member_complete
    mov r15, rax
    mov edi, 13
    call console_write
    mov rbx, [r15 + CD_SMETH]
    test rbx, rbx
    jz .smeth_done
.smeth_loop:
    mov rdi, [rbx + ME_NAME]
    test rdi, rdi
    jz .smeth_done
    mov edi, ' '
    call console_write
    mov rdi, [rbx + ME_NAME]
    mov rsi, [rbx + ME_LEN]
    call print_bytes_raw
    add rbx, ME_SIZE
    jmp .smeth_loop
.smeth_done:
    mov edi, 13
    call console_write
    mov edi, '>'
    call console_write
    lea r13, [line_buf]
    mov r14, [line_len]
    xor r15, r15
.smeth_redraw:
    cmp r15, r14
    jae .smeth_end
    movzx edi, byte [r13 + r15]
    call console_write
    inc r15
    jmp .smeth_redraw
.smeth_end:
    add rsp, 32
    EPILOG
.member_complete:
    mov rax, [m_tab_len]
    test rax, rax
    jnz .sm_have_state
    lea r13, [line_buf]
    xor r14, r14
.find_dot:
    cmp r14, r12
    jae .class_complete
    movzx eax, byte [r13 + r14]
    cmp al, '.'
    je .got_dot
    inc r14
    jmp .find_dot
.got_dot:
    mov r15, r12
    sub r15, r14
    dec r15
    test r15, r15
    jz .class_complete
    xor ebx, ebx
.check_chars:
    cmp rbx, r15
    jae .chars_ok
    lea rax, [r14 + rbx + 1]
    movzx edi, byte [r13 + rax]
    call tab_is_name_char
    test eax, eax
    jz .class_complete
    inc rbx
    jmp .check_chars
.chars_ok:
    mov [m_tab_dot], r14
    mov [m_tab_plen], r15
    lea rdi, [line_buf]
    mov rsi, r14
    call tab_find_class_exact
    test rax, rax
    jnz .sm_got_class
    lea r13, [line_buf]
    movzx eax, byte [r13]
    cmp al, '"'
    jne .sm_num
    mov rbx, r14
    dec rbx
    movzx eax, byte [r13 + rbx]
    cmp al, '"'
    jne .sm_num
    lea rax, [string_class]
    jmp .sm_got_cls
.sm_num:
    movzx eax, byte [r13]
    cmp al, '-'
    je .sm_int
    sub eax, '0'
    cmp eax, 9
    ja .sm_unknown
.sm_int:
    lea rax, [integer16_class]
.sm_got_cls:
    mov [m_tab_cls], rax
    mov qword [m_tab_mode], 2
    jmp .sm_start
.sm_got_class:
    mov [m_tab_cls], rax
    mov qword [m_tab_mode], 1
.sm_start:
    mov [m_tab_len], r15
    mov qword [m_tab_pos], 0
.sm_have_state:
    mov r14, [m_tab_dot]
    mov r15, [m_tab_plen]
    mov r13, [m_tab_pos]
    mov rbx, [m_tab_cls]
    mov rbp, [m_tab_mode]
    lea rax, [line_buf]
    add rax, r14
    inc rax
    mov [rsp + 8], rax
    cmp rbp, 3
    je .sm_unknown
    mov qword [rsp], 0
    cmp rbp, 1
    jne .sm_try_inst
    mov rdi, [rbx + CD_SMETH]
    mov rsi, [rsp + 8]
    mov rdx, r15
    mov rcx, r13
    lea r8, [rsp]
    call tab_scan_table
    test rax, rax
    jnz .sm_found
.sm_try_inst:
    mov rdi, [rbx + CD_IMETH]
    mov rsi, [rsp + 8]
    mov rdx, r15
    mov rcx, r13
    lea r8, [rsp]
    call tab_scan_table
    test rax, rax
    jnz .sm_found
    test r13, r13
    jz .sm_unknown
    mov qword [rsp], 0
    cmp rbp, 1
    jne .sm_retry_inst
    mov rdi, [rbx + CD_SMETH]
    mov rsi, [rsp + 8]
    mov rdx, r15
    xor ecx, ecx
    lea r8, [rsp]
    call tab_scan_table
    test rax, rax
    jnz .sm_found
.sm_retry_inst:
    mov rdi, [rbx + CD_IMETH]
    mov rsi, [rsp + 8]
    mov rdx, r15
    xor ecx, ecx
    lea r8, [rsp]
    call tab_scan_table
    test rax, rax
    jz .sm_unknown
.sm_found:
    mov rcx, [rsp]
    mov [m_tab_pos], rcx
    mov rbx, [rax + ME_NAME]
    mov rbp, [rax + ME_LEN]
    mov rdi, [rsp + 8]
    xor rcx, rcx
.copy_name:
    cmp rcx, rbp
    jae .name_done
    mov al, [rbx + rcx]
    mov [rdi + rcx], al
    inc rcx
    jmp .copy_name
.name_done:
    mov byte [rdi + rbp], 0
    lea rax, [r14 + rbp + 1]
    mov [line_len], rax
    mov rdi, r12
    call tab_redraw_inline
    add rsp, 32
    EPILOG
.sm_unknown:
    add rsp, 32
    EPILOG
.class_complete:
    lea r13, [line_buf]
    mov rbx, r12
    call tab_class_count
    mov r14, rax
    mov rax, [c_tab_len]
    test rax, rax
    jz .cc_first
    mov rbx, rax
    jmp .cc_start
.cc_first:
    mov [c_tab_len], rbx
    lea rax, [r14 - 1]
    mov [c_tab_pos], rax
.cc_start:
    mov r15, r14
.cc_try:
    mov rbp, [c_tab_pos]
    inc rbp
    cmp rbp, r14
    jb .cc_ok
    xor ebp, ebp
.cc_ok:
    mov [c_tab_pos], rbp
    lea rax, [class_list]
    mov rax, [rax + rbp*8]
    test rax, rax
    jz .cc_done
    mov rcx, [rax + CD_NAMELEN]
    cmp rcx, rbx
    jb .cc_next
    mov rdi, [rax + CD_NAME]
    xor rdx, rdx
.cc_cmp:
    cmp rdx, rbx
    jae .cc_found
    movzx r8d, byte [rdi + rdx]
    cmp r8b, 'a'
    jb .fold_name_done
    cmp r8b, 'z'
    ja .fold_name_done
    sub r8d, 32
.fold_name_done:
    movzx r9d, byte [r13 + rdx]
    cmp r9b, 'a'
    jb .fold_line_done
    cmp r9b, 'z'
    ja .fold_line_done
    sub r9d, 32
.fold_line_done:
    cmp r8d, r9d
    jne .cc_next
    inc rdx
    jmp .cc_cmp
.cc_next:
    dec r15
    jnz .cc_try
    jmp .cc_done
.cc_found:
    mov rdi, [rax + CD_NAME]
    mov rsi, [rax + CD_NAMELEN]
    mov rcx, rsi
    xor rdx, rdx
.cc_copy:
    cmp rdx, rcx
    jae .cc_copied
    mov al, [rdi + rdx]
    mov [r13 + rdx], al
    inc rdx
    jmp .cc_copy
.cc_copied:
    mov byte [r13 + rcx], 0
    mov [line_len], rcx
    mov rdi, r12
    call tab_redraw_inline
.cc_done:
    add rsp, 32
    EPILOG

align 8
str_Tostring:   db "ToString"
str_GetClass:   db "GetClass"
str_Create:     db "Create"
str_GetSize:    db "GetSize"
str_Get:        db "Get"
kw_null:        db "null"
kw_true:        db "true"
kw_false:       db "false"

et_arg_missing: db "Argument expected", 0
et_arg_type:    db "Wrong argument type", 0
et_index_range: db "Index out of range", 0
et_divide_zero: db "Divide by zero", 0
et_overflow:    db "Integer16 overflow in ", 0
et_literal_overflow: db "Integer16 overflow in literal", 0
et_syntax:      db "Syntax error", 0
et_too_deep:    db "Expression too deep", 0
et_oom:         db "Out of memory", 0
et_unknown_class: db "Unknown class ", 0
et_no_method:   db " has no function ", 0
et_not_supported: db "Not supported on this platform", 0

align 8
cell_heap:      resq 1
data_heap:      resq 1
parse_ptr:      resq 1
eval_depth:     resq 1
msg_len:        resq 1
msg_buf:        resb 256
num_buf:        resb 32
cur_m_name:     resq 1
cur_m_len:      resq 1
null_obj:       resq 1
bool_true_obj:  resq 1
bool_false_obj: resq 1
line_buf:       resb 128
line_len:       resq 1
hist_buf:       resb 8*128
hist_count:     resq 1
hist_sel:       resq 1
c_tab_len:      resq 1
c_tab_pos:      resq 1
m_tab_len:      resq 1
m_tab_plen:     resq 1
m_tab_dot:      resq 1
m_tab_mode:     resq 1
m_tab_cls:      resq 1
m_tab_pos:      resq 1
