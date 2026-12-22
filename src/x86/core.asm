; OZone4 - x86 (32-bit) core: heap, objects, evaluator and shell.

%include "defs.inc"


; ---------------------------------------------------------------
; Initialization.
core_init:
    mov dword [cell_heap], CELLBASE
    mov dword [data_heap], DATABASE
    call classes_initialize
    call platform_devices_init
    ret

; eax = class descriptor.  Returns eax = new object.
obj_new:
    mov ecx, [cell_heap]
    mov edx, ecx
    add edx, OBJ_SIZE
    mov [cell_heap], edx
    mov [ecx + OBJ_CLASS], eax
    mov dword [ecx + OBJ_DATA], 0
    mov dword [ecx + OBJ_LEN], 0
    mov dword [ecx + OBJ_AUX], 0
    mov eax, ecx
    ret

; eax = size in bytes.  Returns eax = zeroed/aligned memory.
data_alloc:
    mov edx, [data_heap]
    mov ecx, edx
    add ecx, eax
    add ecx, 7
    and ecx, ~7
    mov [data_heap], ecx
    mov eax, edx
.zero:
    cmp edx, ecx
    jae .done
    mov dword [edx], 0
    add edx, 4
    jmp .zero
.done:
    ret

; eax = class, edx = data ptr, ecx = len.  Returns eax = object.
make_object_span:
    PROLOG
    mov esi, eax
    mov edi, edx
    mov ebp, ecx
    mov eax, esi
    call obj_new
    mov [eax + OBJ_DATA], edi
    mov [eax + OBJ_LEN], ebp
    EPILOG

; eax = bytes ptr, edx = length.  Returns eax = String object.
make_string:
    PROLOG
    mov esi, eax
    mov edi, edx
    mov eax, edi
    call data_alloc
    mov ebx, eax
    xor ecx, ecx
.copy:
    cmp ecx, edi
    jae .copied
    movzx eax, byte [esi + ecx]
    mov [ebx + ecx], al
    inc ecx
    jmp .copy
.copied:
    mov eax, string_class
    mov edx, ebx
    mov ecx, edi
    call make_object_span
    EPILOG

make_string_len:
    jmp make_string

; eax = zero-terminated bytes ptr.  Returns eax = String object.
make_string_z:
    PROLOG
    mov esi, eax
    xor ecx, ecx
.len:
    cmp byte [esi + ecx], 0
    je .have
    inc ecx
    jmp .len
.have:
    mov eax, esi
    mov edx, ecx
    call make_string
    EPILOG

; eax = signed value.  Returns eax = Integer16 object.
make_int16:
    PROLOG
    mov esi, eax
    mov edx, 4
    mov eax, 4
    call data_alloc
    mov [eax], esi
    mov ebx, eax
    mov eax, integer16_class
    mov edx, ebx
    mov ecx, 4
    call make_object_span
    EPILOG

; eax = message ptr, edx = length.  Returns eax = Error object.
make_error:
    PROLOG
    mov esi, eax
    mov edi, edx
    mov eax, edi
    inc eax
    call data_alloc
    mov ebx, eax
    xor ecx, ecx
.copy:
    cmp ecx, edi
    jae .copied
    movzx eax, byte [esi + ecx]
    mov [ebx + ecx], al
    inc ecx
    jmp .copy
.copied:
    mov byte [ebx + edi], 0
    mov eax, error_class
    mov edx, ebx
    mov ecx, edi
    call make_object_span
    EPILOG

; eax = zero-terminated message ptr.  Returns eax = Error object.
make_error_z:
    PROLOG
    mov esi, eax
    xor ecx, ecx
.len:
    cmp byte [esi + ecx], 0
    je .have
    inc ecx
    jmp .len
.have:
    mov eax, esi
    mov edx, ecx
    call make_error
    EPILOG

; eax = capacity.  Returns eax = ObjectList object.
make_list:
    PROLOG
    mov esi, eax
    test esi, esi
    jns .ok
    mov esi, 8
.ok:
    mov edx, esi
    shl edx, 2
    mov eax, edx
    call data_alloc
    mov ebx, eax
    mov eax, objectlist_class
    mov edx, ebx
    xor ecx, ecx
    call make_object_span
    mov [eax + OBJ_AUX], esi
    EPILOG

; eax = list, edx = object.  Adds, growing when full.  Returns eax = list.
list_add:
    PROLOG
    mov esi, eax
    mov edi, edx
    mov ebx, [esi + OBJ_LEN]
    shr ebx, 2              ; count
    mov ebp, [esi + OBJ_AUX]
    cmp ebx, ebp
    jb .store
    cmp ebp, 8
    jae .double
    mov ebp, 8
    jmp .alloc
.double:
    add ebp, ebp
.alloc:
    mov eax, ebp
    shl eax, 2
    call data_alloc
    push edi                ; object
    push eax                ; new buffer
    mov edx, [esi + OBJ_DATA]
    xor ecx, ecx
.copy:
    cmp ecx, ebx
    jae .copied
    mov eax, [edx + ecx*4]
    mov edi, [esp]
    mov [edi + ecx*4], eax
    inc ecx
    jmp .copy
.copied:
    pop eax
    pop edi
    mov [esi + OBJ_DATA], eax
    mov [esi + OBJ_AUX], ebp
.store:
    mov edx, [esi + OBJ_DATA]
    mov eax, edi
    mov [edx + ebx*4], eax
    inc ebx
    shl ebx, 2
    mov [esi + OBJ_LEN], ebx
    mov eax, esi
    EPILOG

; ---------------------------------------------------------------
; Message buffer helpers.
msg_clear:
    mov dword [msg_len], 0
    ret

; eax = bytes, edx = len
msg_append_bytes:
    push ebx
    push esi
    push edi
    mov ecx, [msg_len]
    mov esi, msg_buf
    xor edi, edi
.copy:
    cmp edi, edx
    jae .done
    mov bl, [eax + edi]
    mov [esi + ecx], bl
    inc ecx
    inc edi
    jmp .copy
.done:
    mov [msg_len], ecx
    pop edi
    pop esi
    pop ebx
    ret

; eax = zero-terminated bytes
msg_append_z:
    PROLOG
    mov esi, eax
    xor ecx, ecx
.len:
    cmp byte [esi + ecx], 0
    je .have
    inc ecx
    jmp .len
.have:
    mov eax, esi
    mov edx, ecx
    call msg_append_bytes
    EPILOG

; eax = character
msg_append_char:
    push esi
    mov ecx, [msg_len]
    mov esi, msg_buf
    mov [esi + ecx], al
    inc ecx
    mov [msg_len], ecx
    pop esi
    ret

msg_finish:
    mov eax, msg_buf
    mov edx, [msg_len]
    jmp make_error

error_arg_missing:
    mov eax, et_arg_missing
    jmp make_error_z
error_arg_type:
    mov eax, et_arg_type
    jmp make_error_z
error_index_range:
    mov eax, et_index_range
    jmp make_error_z
error_divide_zero:
    mov eax, et_divide_zero
    jmp make_error_z
error_overflow:
    PROLOG
    call msg_clear
    mov eax, et_overflow
    call msg_append_z
    mov eax, [cur_m_name]
    mov edx, [cur_m_len]
    call msg_append_bytes
    call msg_finish
    EPILOG
error_literal_overflow:
    mov eax, et_literal_overflow
    jmp make_error_z
error_syntax:
    mov eax, et_syntax
    jmp make_error_z
error_too_deep:
    mov eax, et_too_deep
    jmp make_error_z
error_out_of_memory:
    mov eax, et_oom
    jmp make_error_z
error_message_z:
    jmp make_error_z

; eax = name ptr, edx = name len.  Unknown class "Name".
error_unknown_class:
    PROLOG
    mov esi, eax
    mov edi, edx
    call msg_clear
    mov eax, et_unknown_class
    call msg_append_z
    mov eax, '"'
    call msg_append_char
    mov eax, esi
    mov edx, edi
    call msg_append_bytes
    mov eax, '"'
    call msg_append_char
    call msg_finish
    EPILOG

; eax = class descriptor, edx = method name ptr, ecx = method name len.
error_no_method:
    PROLOG
    mov esi, eax
    mov edi, edx
    mov ebp, ecx
    call msg_clear
    mov eax, [esi + CD_NAME]
    mov edx, [esi + CD_NAMELEN]
    call msg_append_bytes
    mov eax, et_no_method
    call msg_append_z
    mov eax, '"'
    call msg_append_char
    mov eax, edi
    mov edx, ebp
    call msg_append_bytes
    mov eax, '"'
    call msg_append_char
    call msg_finish
    EPILOG

; eax = object.  Returns eax = 1 when Error, else 0.
is_error:
    mov eax, [eax + OBJ_CLASS]
    cmp eax, error_class
    sete al
    movzx eax, al
    ret

; eax = index, edx = argc, ecx = args.  Returns eax = object or 0.
get_arg:
    cmp eax, edx
    jae .none
    mov eax, [ecx + eax*4]
    ret
.none:
    xor eax, eax
    ret

; eax = Integer16 object.  Returns eax = signed value, edx = 1 if valid.
int16_value:
    mov ecx, [eax + OBJ_CLASS]
    cmp ecx, integer16_class
    jne .bad
    mov ecx, [eax + OBJ_DATA]
    test ecx, ecx
    jz .bad
    mov eax, [ecx]
    mov edx, 1
    ret
.bad:
    xor eax, eax
    xor edx, edx
    ret

; eax = String object.  Returns eax = data ptr, edx = len, ecx = 1 valid.
string_value:
    mov ecx, [eax + OBJ_CLASS]
    cmp ecx, string_class
    jne .bad
    mov ecx, [eax + OBJ_DATA]
    mov edx, [eax + OBJ_LEN]
    mov eax, ecx
    mov ecx, 1
    ret
.bad:
    xor eax, eax
    xor edx, edx
    xor ecx, ecx
    ret

; eax = signed value.  Returns eax = decimal string in num_buf, edx = len.
int_to_dec:
    PROLOG
    mov esi, eax
    mov ebx, num_buf
    xor edi, edi            ; negative flag
    test esi, esi
    jns .pos
    mov edi, 1
    neg esi
.pos:
    xor ebp, ebp            ; digit count
    test esi, esi
    jnz .digits
    mov byte [ebx], '0'
    mov ebp, 1
    jmp .finish
.digits:
    mov eax, esi
    xor edx, edx
    mov ecx, 10
    div ecx
    add dl, '0'
    mov [ebx + ebp], dl
    inc ebp
    mov esi, eax
    test esi, esi
    jnz .digits
    xor ecx, ecx
    lea edx, [ebp - 1]
.rev:
    cmp ecx, edx
    jge .finish
    mov al, [ebx + ecx]
    mov ah, [ebx + edx]
    mov [ebx + ecx], ah
    mov [ebx + edx], al
    inc ecx
    dec edx
    jmp .rev
.finish:
    test edi, edi
    jz .done
    mov ecx, ebp
.shift:
    test ecx, ecx
    jz .minus
    dec ecx
    mov al, [ebx + ecx]
    mov [ebx + ecx + 1], al
    jmp .shift
.minus:
    mov byte [ebx], '-'
    inc ebp
.done:
    mov eax, ebx
    mov edx, ebp
    EPILOG

; eax = bytes ptr, edx = len.  Returns eax = value, edx = 1 on success.
str_to_int16:
    PROLOG
    mov esi, eax
    mov edi, edx
    xor ebx, ebx            ; value
    xor ebp, ebp            ; negative flag
    xor ecx, ecx            ; index
    test edi, edi
    jz .bad
    movzx eax, byte [esi]
    cmp al, '-'
    jne .start
    mov ebp, 1
    mov ecx, 1
.start:
    push ecx
.loop:
    cmp ecx, edi
    jae .after
    movzx eax, byte [esi + ecx]
    sub eax, '0'
    cmp eax, 9
    ja .bad_pop
    imul ebx, ebx, 10
    add ebx, eax
    cmp ebx, 40000
    ja .bad_pop
    inc ecx
    jmp .loop
.after:
    pop eax
    cmp eax, edi
    je .bad
    test ebp, ebp
    jnz .neg
    cmp ebx, 32767
    ja .bad
    mov eax, ebx
    mov edx, 1
    EPILOG
.neg:
    cmp ebx, 32768
    ja .bad
    mov eax, ebx
    neg eax
    mov edx, 1
    EPILOG
.bad_pop:
    pop ecx
.bad:
    xor eax, eax
    xor edx, edx
    EPILOG

; ---------------------------------------------------------------
; Lookup helpers.
; eax = bytes a, edx = bytes b, ecx = len.  Returns eax = 1 on equal.
mem_eq:
    push esi
    push edi
    mov esi, eax
    mov edi, edx
    test ecx, ecx
    jz .eq
.loop:
    mov al, [esi]
    cmp al, [edi]
    jne .ne
    inc esi
    inc edi
    dec ecx
    jnz .loop
.eq:
    mov eax, 1
    pop edi
    pop esi
    ret
.ne:
    xor eax, eax
    pop edi
    pop esi
    ret

; eax = class descriptor.  Returns eax = Class object.
class_object:
    mov eax, [eax + CD_OBJ]
    ret

; eax = name ptr, edx = len.  Returns eax = class descriptor or 0.
class_find:
    PROLOG
    mov esi, eax
    mov edi, edx
    mov ebx, class_list
.loop:
    mov ecx, [ebx]
    test ecx, ecx
    jz .none
    add ebx, 4
    mov eax, [ecx + CD_NAMELEN]
    cmp eax, edi
    jne .loop
    push ecx
    mov eax, [ecx + CD_NAME]
    mov edx, esi
    mov ecx, edi
    call mem_eq
    pop ecx
    test eax, eax
    jz .loop
    mov eax, ecx
    EPILOG
.none:
    xor eax, eax
    EPILOG

; eax = class desc, edx = 0 instance / 1 static, ecx = name ptr, ebx = name len.
; Returns eax = handler or 0.
find_method:
    PROLOG
    mov esi, eax            ; class desc
    mov edi, edx            ; static flag
    mov ebp, ecx            ; name ptr
    ; ebx = name len
.class:
    test esi, esi
    jz .none
    test edi, edi
    jnz .static_table
    mov ecx, [esi + CD_IMETH]
    jmp .have_table
.static_table:
    mov ecx, [esi + CD_SMETH]
.have_table:
    test ecx, ecx
    jz .parent
.entry:
    mov eax, [ecx + ME_NAME]
    test eax, eax
    jz .parent
    cmp [ecx + ME_LEN], ebx
    jne .next
    push ecx
    mov edx, ebp
    mov ecx, ebx
    call mem_eq
    pop ecx
    test eax, eax
    jz .next
    mov eax, [ecx + ME_FUNC]
    EPILOG
.next:
    add ecx, ME_SIZE
    jmp .entry
.parent:
    mov esi, [esi + CD_PARENT]
    jmp .class
.none:
    xor eax, eax
    EPILOG

; Call the ToString method of the object in eax.  Returns eax = String or Error.
call_tostring:
    PROLOG
    mov esi, eax
    mov eax, [esi + OBJ_CLASS]
    xor edx, edx
    mov ecx, str_Tostring
    mov ebx, 8
    call find_method
    test eax, eax
    jz .no_method
    mov edi, eax
    mov eax, esi
    xor edx, edx
    xor ecx, ecx
    call edi
    EPILOG
.no_method:
    mov eax, [esi + OBJ_CLASS]
    mov edx, str_Tostring
    mov ecx, 8
    call error_no_method
    EPILOG

; ---------------------------------------------------------------
; Evaluator.
evaluate_line:
    PROLOG
    mov dword [parse_ptr], line_buf
    mov dword [eval_depth], 0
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
    inc dword [parse_ptr]
    jmp .loop
.done:
    EPILOG

peek:
    mov eax, [parse_ptr]
    movzx eax, byte [eax]
    ret

; Returns eax = start ptr, edx = length, ecx = 1 if a name was read.
parse_name:
    push esi
    mov esi, [parse_ptr]
    mov eax, esi
    xor edx, edx
.loop:
    mov ecx, [parse_ptr]
    movzx ecx, byte [ecx]
    cmp cl, '0'
    jb .not_digit
    cmp cl, '9'
    jbe .accept
.not_digit:
    cmp cl, 'A'
    jb .not_upper
    cmp cl, 'Z'
    jbe .accept
.not_upper:
    cmp cl, 'a'
    jb .done
    cmp cl, 'z'
    ja .done
.accept:
    inc dword [parse_ptr]
    inc edx
    jmp .loop
.done:
    xor ecx, ecx
    test edx, edx
    setnz cl
    pop esi
    ret

; eax = args base.  Returns eax = argc, edx = error object or 0.
parse_arglist:
    PROLOG
    sub esp, 8
    mov esi, eax            ; args base
    xor edi, edi            ; count
    call skip_spaces
    call peek
    cmp eax, '('
    jne .done
    inc dword [parse_ptr]
.loop:
    call skip_spaces
    call peek
    cmp eax, ')'
    je .close
    test eax, eax
    jz .syntax
    cmp edi, 8
    jae .deep
    call eval_chain
    mov ebx, eax
    mov eax, ebx
    call is_error
    test eax, eax
    jnz .err_result
    mov [esi + edi*4], ebx
    inc edi
    call skip_spaces
    call peek
    cmp eax, ','
    je .comma
    cmp eax, ')'
    je .close
    jmp .syntax
.comma:
    inc dword [parse_ptr]
    jmp .loop
.close:
    inc dword [parse_ptr]
.done:
    mov eax, edi
    xor edx, edx
    add esp, 8
    EPILOG
.err_result:
    mov eax, edi
    mov edx, ebx
    add esp, 8
    EPILOG
.syntax:
    call error_syntax
    mov edx, eax
    xor eax, eax
    add esp, 8
    EPILOG
.deep:
    call error_too_deep
    mov edx, eax
    xor eax, eax
    add esp, 8
    EPILOG

; Evaluate one literal or chain expression.  Returns eax = object.
; Locals: [esp+0..31] args, [esp+32] name ptr, [esp+36] name len,
; [esp+40] argc.
eval_chain:
    PROLOG
    sub esp, 48
    mov eax, [eval_depth]
    cmp eax, 16
    jae .deep
    inc eax
    mov [eval_depth], eax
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
    test ecx, ecx
    jz .syntax
    mov [esp + 32], eax
    mov [esp + 36], edx
    ; Check literals null / true / false.
    cmp edx, 4
    jne .check_false
    mov eax, [esp + 32]
    mov edx, kw_null
    mov ecx, 4
    call mem_eq
    test eax, eax
    jz .check_true
    mov esi, [null_obj]
    jmp .chain_loop
.check_true:
    mov eax, [esp + 32]
    mov edx, kw_true
    mov ecx, 4
    call mem_eq
    test eax, eax
    jz .check_false
    mov esi, [bool_true_obj]
    jmp .chain_loop
.check_false:
    mov eax, [esp + 36]
    cmp eax, 5
    jne .class_start
    mov eax, [esp + 32]
    mov edx, kw_false
    mov ecx, 5
    call mem_eq
    test eax, eax
    jz .class_start
    mov esi, [bool_false_obj]
    jmp .chain_loop
.class_start:
    mov eax, [esp + 32]
    mov edx, [esp + 36]
    call class_find
    test eax, eax
    jz .unknown_class
    mov [esp + 44], eax     ; class desc
    call skip_spaces
    call peek
    cmp eax, '.'
    jne .syntax
    inc dword [parse_ptr]
    call skip_spaces
    call parse_name
    test ecx, ecx
    jz .syntax
    mov [esp + 32], eax
    mov [esp + 36], edx
    mov eax, esp
    call parse_arglist
    test edx, edx
    jnz .return_error_rdx
    mov [esp + 40], eax
    mov eax, [esp + 44]
    mov edx, 1
    mov ecx, [esp + 32]
    mov ebx, [esp + 36]
    call find_method
    test eax, eax
    jz .no_method_class
    mov edi, eax
    mov eax, [esp + 32]
    mov [cur_m_name], eax
    mov eax, [esp + 36]
    mov [cur_m_len], eax
    mov eax, [esp + 44]
    call class_object
    mov edx, [esp + 40]
    mov ecx, esp
    call edi
    mov esi, eax
    jmp .chain_loop
.unknown_class:
    mov eax, [esp + 32]
    mov edx, [esp + 36]
    call error_unknown_class
    mov esi, eax
    jmp .done
.no_method_class:
    mov eax, [esp + 44]
    mov edx, [esp + 32]
    mov ecx, [esp + 36]
    call error_no_method
    mov esi, eax
    jmp .done
.string:
    call parse_string_literal
    mov esi, eax
    jmp .chain_loop
.number:
    call parse_number
    test edx, edx
    jnz .number_error
    mov esi, eax
    jmp .chain_loop
.number_error:
    mov esi, eax
    jmp .done
.syntax:
    call error_syntax
    mov esi, eax
    jmp .done
.deep:
    call error_too_deep
    mov esi, eax
    add esp, 48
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
    inc dword [parse_ptr]
    call skip_spaces
    call parse_name
    test ecx, ecx
    jz .syntax
    mov [esp + 32], eax
    mov [esp + 36], edx
    mov eax, esp
    call parse_arglist
    test edx, edx
    jnz .return_error_rdx
    mov [esp + 40], eax
    mov eax, [esi + OBJ_CLASS]
    xor edx, edx
    mov ecx, [esp + 32]
    mov ebx, [esp + 36]
    call find_method
    test eax, eax
    jz .no_method_inst
    mov edi, eax
    mov eax, [esp + 32]
    mov [cur_m_name], eax
    mov eax, [esp + 36]
    mov [cur_m_len], eax
    mov eax, esi
    mov edx, [esp + 40]
    mov ecx, esp
    call edi
    mov esi, eax
    mov eax, esi
    call is_error
    test eax, eax
    jnz .done
    jmp .chain_loop
.no_method_inst:
    mov eax, [esi + OBJ_CLASS]
    mov edx, [esp + 32]
    mov ecx, [esp + 36]
    call error_no_method
    mov esi, eax
    jmp .done
.return_error_rdx:
    mov esi, edx
.done:
    dec dword [eval_depth]
    mov eax, esi
    add esp, 48
    EPILOG

parse_string_literal:
    PROLOG
    mov esi, [parse_ptr]
    inc esi
    mov edi, esi
    xor ecx, ecx
.loop:
    movzx eax, byte [esi + ecx]
    cmp al, '"'
    je .close
    test al, al
    jz .syntax
    inc ecx
    jmp .loop
.close:
    mov eax, [parse_ptr]
    lea eax, [eax + ecx + 2]
    mov [parse_ptr], eax
    mov eax, edi
    mov edx, ecx
    call make_string
    EPILOG
.syntax:
    call error_syntax
    EPILOG

; Number literal: returns eax = Integer16 (or error), edx = 0 normal, 1 error.
parse_number:
    PROLOG
    mov esi, [parse_ptr]
    mov edi, esi
.loop:
    movzx eax, byte [edi]
    cmp al, '-'
    je .accept
    cmp al, '0'
    jb .stop
    cmp al, '9'
    ja .stop
.accept:
    inc edi
    jmp .loop
.stop:
    mov ebx, edi
    sub ebx, esi
    mov [parse_ptr], edi
    test ebx, ebx
    jz .syntax
    movzx eax, byte [esi]
    cmp al, '-'
    jne .parse
    cmp ebx, 1
    je .syntax
.parse:
    mov eax, esi
    mov edx, ebx
    call str_to_int16
    test edx, edx
    jz .overflow
    call make_int16
    xor edx, edx
    EPILOG
.syntax:
    call error_syntax
    mov edx, 1
    EPILOG
.overflow:
    call error_literal_overflow
    mov edx, 1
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
    mov ebx, eax
    mov eax, [line_len]
    cmp eax, LINEMAX
    jae shell_loop
    mov ecx, line_buf
    mov [ecx + eax], bl
    inc eax
    mov [line_len], eax
    mov byte [ecx + eax], 0
    mov dword [hist_sel], 0
    mov dword [m_tab_len], 0
    mov dword [c_tab_len], 0
    mov eax, ebx
    call console_write
    jmp shell_loop
shell_delete:
    mov eax, [line_len]
    test eax, eax
    jz shell_loop
    dec eax
    mov [line_len], eax
    mov ecx, line_buf
    mov byte [ecx + eax], 0
    mov dword [hist_sel], 0
    mov dword [m_tab_len], 0
    mov dword [c_tab_len], 0
    call console_backspace
    jmp shell_loop
shell_stop:
    call gfx_disable
    jmp shell_loop
shell_up:
    mov dword [m_tab_len], 0
    mov dword [c_tab_len], 0
    call history_older
    jmp shell_loop
shell_down:
    mov dword [m_tab_len], 0
    mov dword [c_tab_len], 0
    call history_newer
    jmp shell_loop
shell_enter:
    mov eax, 13
    call console_write
    call history_add
    mov ecx, line_buf
    mov eax, [line_len]
    mov byte [ecx + eax], 0
    call evaluate_line
    mov ebx, eax
    mov eax, ebx
    call print_result
    test eax, eax
    jz .no_cr
    mov eax, 13
    call console_write
.no_cr:
    call new_prompt
    jmp shell_loop

new_prompt:
    PROLOG
    mov dword [line_len], 0
    mov dword [hist_sel], 0
    mov dword [m_tab_len], 0
    mov dword [c_tab_len], 0
    mov byte [line_buf], 0
    mov eax, '>'
    call console_write
    EPILOG

; eax = result object.  Returns eax = 1 if shell should write CR,
; 0 if array elements already end in CR.
print_result:
    PROLOG
    mov esi, eax
    mov eax, esi
    call is_array_obj
    test eax, eax
    jz .scalar
    mov eax, [esi + OBJ_CLASS]
    cmp eax, bytearray_class
    jne .array
    mov ebx, [esi + OBJ_DATA]
    mov edi, [esi + OBJ_LEN]
    xor ebp, ebp
.byte_loop:
    cmp ebp, edi
    jae .array_done
    movzx eax, byte [ebx + ebp]
    call int_to_dec
    mov eax, eax
    mov edx, edx
    call print_bytes_raw
    mov eax, 13
    call console_write
    inc ebp
    jmp .byte_loop
.array:
    mov ebx, [esi + OBJ_DATA]
    mov edi, [esi + OBJ_LEN]
    shr edi, 2
    xor ebp, ebp
.elem_loop:
    cmp ebp, edi
    jae .array_done
    mov eax, [ebx + ebp*4]
    test eax, eax
    jnz .have_elem
    mov eax, [null_obj]
.have_elem:
    call call_tostring
    mov ebx, eax
    mov eax, ebx
    call is_error
    test eax, eax
    jnz .elem_cr
    mov eax, [ebx + OBJ_DATA]
    mov edx, [ebx + OBJ_LEN]
    call print_bytes_raw
.elem_cr:
    mov eax, 13
    call console_write
    inc ebp
    jmp .elem_loop
.array_done:
    xor eax, eax
    EPILOG
.scalar:
    mov eax, esi
    call call_tostring
    mov esi, eax
    mov eax, [esi + OBJ_DATA]
    mov edx, [esi + OBJ_LEN]
    call print_bytes_raw
    mov eax, 1
    EPILOG

; eax = ptr, edx = len.
print_bytes_raw:
    PROLOG
    mov esi, eax
    mov edi, edx
    xor ebp, ebp
.loop:
    cmp ebp, edi
    jae .done
    movzx eax, byte [esi + ebp]
    call console_write
    inc ebp
    jmp .loop
.done:
    EPILOG

; eax = object.  Returns eax = 1 when its class is Array or a child.
is_array_obj:
    mov eax, [eax + OBJ_CLASS]
    mov ecx, array_class
.loop:
    test eax, eax
    jz .no
    cmp eax, ecx
    je .yes
    mov eax, [eax + CD_PARENT]
    jmp .loop
.yes:
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret

; ---------------------------------------------------------------
; History (8 entries of 128 bytes: length byte + text).
; eax = slot index.  Returns eax = slot pointer.
history_slot:
    shl eax, 7
    add eax, hist_buf
    ret

history_add:
    PROLOG
    mov eax, [line_len]
    test eax, eax
    jz .done
    mov eax, [hist_count]
    cmp eax, 8
    jb .store
    mov edx, hist_buf
    xor ecx, ecx
.shift:
    cmp ecx, 896
    jae .shifted
    mov al, [edx + ecx + 128]
    mov [edx + ecx], al
    inc ecx
    jmp .shift
.shifted:
    mov dword [hist_count], 7
.store:
    mov eax, [hist_count]
    call history_slot
    mov esi, eax
    mov edi, [line_len]
    mov [esi], edi
    inc esi
    mov ecx, line_buf
    xor edx, edx
.copy:
    cmp edx, edi
    jae .copied
    mov al, [ecx + edx]
    mov [esi + edx], al
    inc edx
    jmp .copy
.copied:
    inc dword [hist_count]
.done:
    mov dword [hist_sel], 0
    EPILOG

history_older:
    PROLOG
    mov eax, [hist_sel]
    cmp eax, [hist_count]
    jae .done
    inc eax
    mov [hist_sel], eax
    call history_show
.done:
    EPILOG

history_newer:
    PROLOG
    mov eax, [hist_sel]
    test eax, eax
    jz .done
    dec eax
    mov [hist_sel], eax
    call history_show
.done:
    EPILOG

history_show:
    PROLOG
    mov ebx, [line_len]
    mov eax, [hist_sel]
    test eax, eax
    jnz .entry
    mov dword [line_len], 0
    mov byte [line_buf], 0
    jmp .redraw
.entry:
    mov ecx, [hist_count]
    sub ecx, eax
    mov eax, ecx
    call history_slot
    mov esi, eax
    movzx edi, byte [esi]
    inc esi
    mov [line_len], edi
    mov ebp, line_buf
    xor ecx, ecx
.copy:
    cmp ecx, edi
    jae .copied
    mov al, [esi + ecx]
    mov [ebp + ecx], al
    inc ecx
    jmp .copy
.copied:
    mov byte [ebp + edi], 0
.redraw:
    lea edx, [ebx + 1]
.erase:
    test edx, edx
    jz .write_prompt
    push edx
    call console_backspace
    pop edx
    dec edx
    jmp .erase
.write_prompt:
    mov eax, '>'
    call console_write
    mov ebp, line_buf
    mov edi, [line_len]
    xor ebx, ebx
.write:
    cmp ebx, edi
    jae .done
    movzx eax, byte [ebp + ebx]
    call console_write
    inc ebx
    jmp .write
.done:
    EPILOG

; ---------------------------------------------------------------
; Tab completion.
; eax = old line length.
tab_redraw_inline:
    PROLOG
    mov ebx, eax
    inc ebx
.erase:
    test ebx, ebx
    jz .prompt
    call console_backspace
    dec ebx
    jmp .erase
.prompt:
    mov eax, '>'
    call console_write
    mov esi, line_buf
    mov edi, [line_len]
    xor ebp, ebp
.write:
    cmp ebp, edi
    jae .done
    movzx eax, byte [esi + ebp]
    call console_write
    inc ebp
    jmp .write
.done:
    EPILOG

; eax = character.  Returns eax = folded character.
tab_fold:
    cmp al, 'a'
    jb .done
    cmp al, 'z'
    ja .done
    sub eax, 32
.done:
    ret

; eax = character.  Returns eax = 1 if name char.
tab_is_name_char:
    xor edx, edx
    cmp al, '0'
    jb .not_digit
    cmp al, '9'
    jbe .yes
.not_digit:
    cmp al, 'A'
    jb .not_upper
    cmp al, 'Z'
    jbe .yes
.not_upper:
    cmp al, 'a'
    jb .done
    cmp al, 'z'
    ja .done
.yes:
    mov eax, 1
    ret
.done:
    xor eax, eax
    ret

; eax = a, edx = b, ecx = len.  Returns eax = 1 when equal, case-insensitive.
str_equal_ci:
    PROLOG
    mov esi, eax
    mov edi, edx
    mov ebx, ecx
    xor ebp, ebp
.loop:
    cmp ebp, ebx
    jae .yes
    movzx eax, byte [esi + ebp]
    call tab_fold
    push eax
    movzx eax, byte [edi + ebp]
    call tab_fold
    pop edx
    cmp eax, edx
    jne .no
    inc ebp
    jmp .loop
.yes:
    mov eax, 1
    EPILOG
.no:
    xor eax, eax
    EPILOG

; eax = bytes, edx = len.  Returns eax = class desc or 0, edx = index.
tab_find_class_exact:
    PROLOG
    mov esi, eax
    mov edi, edx
    mov ebx, class_list
    xor ebp, ebp
.loop:
    mov ecx, [ebx]
    test ecx, ecx
    jz .none
    add ebx, 4
    mov eax, [ecx + CD_NAMELEN]
    cmp eax, edi
    jne .next
    push ecx
    mov eax, esi
    mov edx, [ecx + CD_NAME]
    mov ecx, edi
    call str_equal_ci
    pop ecx
    test eax, eax
    jz .next
    mov eax, ecx
    mov edx, ebp
    EPILOG
.next:
    inc ebp
    jmp .loop
.none:
    xor eax, eax
    xor edx, edx
    EPILOG

tab_class_count:
    mov ecx, class_list
    xor eax, eax
.loop:
    mov edx, [ecx]
    test edx, edx
    jz .done
    add ecx, 4
    inc eax
    jmp .loop
.done:
    ret

; eax = method name ptr, edx = len, ecx = prefix ptr, ebx = prefix len.
; Returns eax = 1 when name starts with prefix, case-insensitive.
tab_method_match:
    PROLOG
    mov esi, eax
    mov edi, ecx
    mov ebp, ebx
    cmp edx, ebp
    jb .no
    xor ebx, ebx
.loop:
    cmp ebx, ebp
    jae .yes
    movzx eax, byte [edi + ebx]
    call tab_fold
    push eax
    movzx eax, byte [esi + ebx]
    call tab_fold
    pop edx
    cmp eax, edx
    jne .no
    inc ebx
    jmp .loop
.yes:
    mov eax, 1
    EPILOG
.no:
    xor eax, eax
    EPILOG

; eax = method table, edx = prefix ptr, ecx = prefix len, ebx = target ordinal.
; Uses global tab_count_ptr for the match count.  Returns eax = entry or 0.
tab_scan_table:
    PROLOG
    mov esi, eax            ; table
    mov edi, edx            ; prefix ptr
    mov ebp, ecx            ; prefix len
    test esi, esi
    jz .none
.loop:
    mov eax, [esi + ME_NAME]
    test eax, eax
    jz .none
    push ebx
    mov edx, [esi + ME_LEN]
    mov ecx, edi
    mov ebx, ebp
    call tab_method_match
    pop ebx
    test eax, eax
    jz .next
    mov edx, [tab_count_ptr]
    mov eax, [edx]
    cmp eax, ebx
    je .found
    inc eax
    mov [edx], eax
.next:
    add esi, ME_SIZE
    jmp .loop
.found:
    mov edx, [tab_count_ptr]
    mov eax, [edx]
    inc eax
    mov [edx], eax
    mov eax, esi
    EPILOG
.none:
    xor eax, eax
    EPILOG

; Tab handling: list classes on an empty line, list static methods after
; "Class.", complete member names, or cycle class names.
shell_tab:
    PROLOG
    sub esp, 32
    mov ebx, [line_len]
    test ebx, ebx
    jnz .member_check
    mov eax, 13
    call console_write
    mov esi, class_list
    xor edi, edi
.list_loop:
    mov eax, [esi]
    add esi, 4
    test eax, eax
    jz .list_done
    test edi, edi
    jz .list_nospace
    push eax
    mov eax, ' '
    call console_write
    pop eax
.list_nospace:
    mov edi, 1
    push eax
    mov edx, [eax + CD_NAMELEN]
    mov eax, [eax + CD_NAME]
    call print_bytes_raw
    pop eax
    jmp .list_loop
.list_done:
    mov eax, 13
    call console_write
    call new_prompt
    add esp, 32
    EPILOG
.member_check:
    cmp ebx, 2
    jb .class_complete
    mov esi, line_buf
    lea edi, [ebx - 1]
    movzx eax, byte [esi + edi]
    cmp al, '.'
    jne .member_complete
    mov eax, esi
    mov edx, edi
    call tab_find_class_exact
    test eax, eax
    jz .member_complete
    mov ebp, eax
    mov eax, 13
    call console_write
    mov esi, [ebp + CD_SMETH]
    test esi, esi
    jz .smeth_done
.smeth_loop:
    mov eax, [esi + ME_NAME]
    test eax, eax
    jz .smeth_done
    mov eax, ' '
    call console_write
    mov eax, [esi + ME_NAME]
    mov edx, [esi + ME_LEN]
    call print_bytes_raw
    add esi, ME_SIZE
    jmp .smeth_loop
.smeth_done:
    mov eax, 13
    call console_write
    mov eax, '>'
    call console_write
    mov esi, line_buf
    mov edi, [line_len]
    xor ebp, ebp
.smeth_redraw:
    cmp ebp, edi
    jae .smeth_end
    movzx eax, byte [esi + ebp]
    call console_write
    inc ebp
    jmp .smeth_redraw
.smeth_end:
    add esp, 32
    EPILOG
.member_complete:
    mov [esp], ebx          ; original line length
    mov esi, line_buf
    xor edi, edi
.find_dot:
    cmp edi, ebx
    jae .class_complete
    movzx eax, byte [esi + edi]
    cmp al, '.'
    je .got_dot
    inc edi
    jmp .find_dot
.got_dot:
    mov ebp, ebx
    sub ebp, edi
    dec ebp
    test ebp, ebp
    jz .class_complete
    xor eax, eax
.check_chars:
    cmp eax, ebp
    jae .chars_ok
    push eax
    mov ecx, esi
    add ecx, edi
    movzx eax, byte [ecx + eax + 1]
    call tab_is_name_char
    test eax, eax
    pop eax
    jz .class_complete
    inc eax
    jmp .check_chars
.chars_ok:
    mov [m_tab_dot], edi
    mov [m_tab_plen], ebp
    mov eax, line_buf
    mov edx, edi
    call tab_find_class_exact
    test eax, eax
    jnz .sm_got_class
    mov esi, line_buf
    movzx eax, byte [esi]
    cmp al, '"'
    jne .sm_num
    mov ecx, edi
    dec ecx
    movzx eax, byte [esi + ecx]
    cmp al, '"'
    jne .sm_num
    mov eax, string_class
    jmp .sm_got_cls
.sm_num:
    movzx eax, byte [esi]
    cmp al, '-'
    je .sm_int
    sub eax, '0'
    cmp eax, 9
    ja .tab_done
.sm_int:
    mov eax, integer16_class
.sm_got_cls:
    mov [m_tab_cls], eax
    mov dword [m_tab_mode], 2
    jmp .sm_start
.sm_got_class:
    mov [m_tab_cls], eax
    mov dword [m_tab_mode], 1
.sm_start:
    mov [m_tab_len], ebp
    mov dword [m_tab_pos], 0
.sm_do:
    mov dword [tab_count_ptr], tab_count
    ; Try instance methods at current ordinal.
    mov eax, [m_tab_cls]
    mov eax, [eax + CD_IMETH]
    test eax, eax
    jz .try_static
    mov dword [tab_count], 0
    mov ebx, [m_tab_pos]
    mov edx, line_buf
    add edx, [m_tab_dot]
    inc edx
    mov ecx, [m_tab_plen]
    call tab_scan_table
    test eax, eax
    jnz .sm_found_try
    ; Retry from ordinal 0.
    mov eax, [m_tab_cls]
    mov eax, [eax + CD_IMETH]
    mov dword [tab_count], 0
    xor ebx, ebx
    mov edx, line_buf
    add edx, [m_tab_dot]
    inc edx
    mov ecx, [m_tab_plen]
    call tab_scan_table
    test eax, eax
    jnz .sm_found_try
.try_static:
    cmp dword [m_tab_mode], 1
    jne .tab_done
    mov eax, [m_tab_cls]
    mov eax, [eax + CD_SMETH]
    test eax, eax
    jz .tab_done
    mov dword [tab_count], 0
    mov ebx, [m_tab_pos]
    mov edx, line_buf
    add edx, [m_tab_dot]
    inc edx
    mov ecx, [m_tab_plen]
    call tab_scan_table
    test eax, eax
    jnz .sm_found_try
    mov eax, [m_tab_cls]
    mov eax, [eax + CD_SMETH]
    mov dword [tab_count], 0
    xor ebx, ebx
    mov edx, line_buf
    add edx, [m_tab_dot]
    inc edx
    mov ecx, [m_tab_plen]
    call tab_scan_table
    test eax, eax
    jz .tab_done
.sm_found_try:
    mov ebx, eax
    mov eax, [tab_count]
    mov [m_tab_pos], eax
    mov esi, [ebx + ME_NAME]
    mov edi, [ebx + ME_LEN]
    mov edx, [m_tab_dot]
    mov eax, line_buf
    add eax, edx
    inc eax
    xor ecx, ecx
.copy_name:
    cmp ecx, edi
    jae .name_copied
    mov dl, [esi + ecx]
    mov [eax + ecx], dl
    inc ecx
    jmp .copy_name
.name_copied:
    mov byte [eax + ecx], 0
    mov ecx, [m_tab_dot]
    add ecx, edi
    inc ecx
    mov [line_len], ecx
    mov eax, [esp]
    call tab_redraw_inline
    jmp .tab_done
.class_complete:
    mov eax, [c_tab_len]
    test eax, eax
    jnz .cc_have
    mov [c_tab_len], ebx
    mov dword [c_tab_pos], -1
.cc_have:
    call tab_class_count
    mov edi, eax
    mov [esp + 4], edi
    mov ebp, [c_tab_pos]
.cc_next:
    cmp dword [esp + 4], 0
    jle .tab_done
    dec dword [esp + 4]
    inc ebp
    cmp ebp, edi
    jb .cc_idx
    xor ebp, ebp
.cc_idx:
    mov [c_tab_pos], ebp
    mov eax, class_list
    mov eax, [eax + ebp*4]
    test eax, eax
    jz .tab_done
    mov ecx, [eax + CD_NAMELEN]
    cmp ecx, ebx
    jb .cc_next
    push eax
    mov edx, [eax + CD_NAME]
    mov ecx, ebx
    mov eax, line_buf
    call str_equal_ci
    pop ecx
    test eax, eax
    jz .cc_next
    mov esi, [ecx + CD_NAME]
    mov edi, [ecx + CD_NAMELEN]
    mov eax, line_buf
    xor edx, edx
.cc_copy:
    cmp edx, edi
    jae .cc_copied
    mov bl, [esi + edx]
    mov [eax + edx], bl
    inc edx
    jmp .cc_copy
.cc_copied:
    mov byte [eax + edi], 0
    mov [line_len], edi
    mov eax, [esp]
    call tab_redraw_inline
    jmp .tab_done
.tab_done:
    add esp, 32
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
cell_heap:      resd 1
data_heap:      resd 1
parse_ptr:      resd 1
eval_depth:     resd 1
msg_len:        resd 1
msg_buf:        resb 256
num_buf:        resb 32
cur_m_name:     resd 1
cur_m_len:      resd 1
null_obj:       resd 1
bool_true_obj:  resd 1
bool_false_obj: resd 1
line_buf:       resb 128
line_len:       resd 1
hist_buf:       resb 8*128
hist_count:     resd 1
hist_sel:       resd 1
c_tab_len:      resd 1
c_tab_pos:      resd 1
m_tab_len:      resd 1
m_tab_plen:     resd 1
m_tab_dot:      resd 1
m_tab_mode:     resd 1
m_tab_cls:      resd 1
m_tab_pos:      resd 1
tab_count:      resd 1
tab_count_ptr:  resd 1
