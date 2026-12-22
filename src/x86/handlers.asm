; OZone4 - x86 (32-bit) core class method handlers.

%include "defs.inc"


h_get_class:
    mov eax, [eax + OBJ_CLASS]
    mov eax, [eax + CD_OBJ]
    ret

h_get_this:
    ret

h_remove_this:
    ret

h_not_supported:
    mov eax, txt_not_supported
    jmp make_error_z

h_object_class_tostring:
    mov eax, [eax + OBJ_CLASS]
    mov edx, [eax + CD_NAMELEN]
    mov eax, [eax + CD_NAME]
    jmp make_string

h_empty_list:
    mov eax, 8
    jmp make_list

; eax = index, edx = argc, ecx = args.
; Returns eax = value, edx = 1 valid, 2 missing, 0 wrong type.
arg_int:
    PROLOG
    mov ebx, ecx            ; args saved
    call get_arg
    test eax, eax
    jz .missing
    call int16_value
    test edx, edx
    jz .bad
    mov edx, 1
    EPILOG
.missing:
    xor eax, eax
    mov edx, 2
    EPILOG
.bad:
    xor eax, eax
    xor edx, edx
    EPILOG

; eax = p1, edx = l1, ecx = p2, ebx = l2.  Returns eax = String.
make_concat_string:
    PROLOG
    sub esp, 16
    mov [esp + 0], eax
    mov [esp + 4], edx
    mov [esp + 8], ecx
    mov [esp + 12], ebx
    mov eax, edx
    add eax, ebx
    call data_alloc
    mov ebp, eax            ; buffer
    mov esi, [esp + 0]
    mov ecx, [esp + 4]
    xor edx, edx
.copy1:
    cmp edx, ecx
    jae .copy2_start
    mov al, [esi + edx]
    mov [ebp + edx], al
    inc edx
    jmp .copy1
.copy2_start:
    mov esi, [esp + 8]
    mov ecx, [esp + 12]
    xor edx, edx
.copy2:
    cmp edx, ecx
    jae .done
    mov al, [esi + edx]
    mov edi, [esp + 4]
    add edi, edx
    mov [ebp + edi], al
    inc edx
    jmp .copy2
.done:
    mov eax, [esp + 4]
    add eax, [esp + 12]
    mov edx, ebp
    mov ecx, eax
    mov eax, string_class
    call make_object_span
    add esp, 16
    EPILOG

; ---------------------------------------------------------------
; String.
h_string_create:
    HP
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    mov ebx, eax
    mov eax, [ebx + OBJ_CLASS]
    cmp eax, string_class
    jne .check_int
    mov eax, [ebx + OBJ_DATA]
    mov edx, [ebx + OBJ_LEN]
    call make_string
    HR
.check_int:
    cmp eax, integer16_class
    jne .type
    mov eax, ebx
    call int16_value
    call int_to_dec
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
    mov eax, [esi + OBJ_DATA]
    mov edx, [esi + OBJ_LEN]
    call make_string
    mov ebx, eax
    mov edx, [ebx + OBJ_DATA]
    mov ecx, [ebx + OBJ_LEN]
    xor eax, eax
.loop:
    cmp eax, ecx
    jae .done
    push ecx
    mov cl, [edx + eax]
    cmp cl, 'a'
    jb .next
    cmp cl, 'z'
    ja .next
    sub cl, 32
    mov [edx + eax], cl
.next:
    pop ecx
    inc eax
    jmp .loop
.done:
    mov eax, ebx
    HR

h_string_lower:
    HP
    mov eax, [esi + OBJ_DATA]
    mov edx, [esi + OBJ_LEN]
    call make_string
    mov ebx, eax
    mov edx, [ebx + OBJ_DATA]
    mov ecx, [ebx + OBJ_LEN]
    xor eax, eax
.loop:
    cmp eax, ecx
    jae .done
    push ecx
    mov cl, [edx + eax]
    cmp cl, 'A'
    jb .next
    cmp cl, 'Z'
    ja .next
    add cl, 32
    mov [edx + eax], cl
.next:
    pop ecx
    inc eax
    jmp .loop
.done:
    mov eax, ebx
    HR

h_string_reverse:
    HP
    mov eax, [esi + OBJ_DATA]
    mov edx, [esi + OBJ_LEN]
    call make_string
    mov ebx, eax
    mov edx, [ebx + OBJ_DATA]
    mov ecx, [ebx + OBJ_LEN]
    xor eax, eax
    lea edi, [ecx - 1]
.loop:
    cmp eax, edi
    jge .done
    mov cl, [edx + eax]
    mov ch, [edx + edi]
    mov [edx + eax], ch
    mov [edx + edi], cl
    inc eax
    dec edi
    jmp .loop
.done:
    mov eax, ebx
    HR

h_string_length:
    HP
    mov eax, [esi + OBJ_LEN]
    call make_int16
    HR

h_string_get:
    HP
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    call int16_value
    test edx, edx
    jz .type
    test eax, eax
    js .range
    cmp eax, [esi + OBJ_LEN]
    jae .range
    mov ebx, [esi + OBJ_DATA]
    movzx eax, byte [ebx + eax]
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
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    call string_value
    test ecx, ecx
    jz .type
    mov ebx, edx            ; arg len
    mov ecx, eax            ; arg ptr
    mov eax, [esi + OBJ_DATA]
    mov edx, [esi + OBJ_LEN]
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
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    call string_value
    test ecx, ecx
    jz .type
    mov ebx, eax            ; other ptr
    mov ecx, edx            ; other len
    mov edx, [esi + OBJ_DATA]
    mov edx, edx
    mov eax, [esi + OBJ_DATA] ; a ptr
    mov edi, [esi + OBJ_LEN] ; a len
    mov esi, ecx             ; other len (reuse esi as len temp)
    mov ebp, esi
    cmp edi, ebp
    jae .min_ok
    mov ebp, edi
.min_ok:
    xor ecx, ecx
.loop:
    cmp ecx, ebp
    jae .lengths
    mov dl, [eax + ecx]
    cmp dl, [ebx + ecx]
    jb .less
    ja .greater
    inc ecx
    jmp .loop
.lengths:
    cmp edi, esi
    jb .less
    ja .greater
    xor eax, eax
    jmp .ret
.less:
    mov eax, -1
    jmp .ret
.greater:
    mov eax, 1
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
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    mov ebx, eax
    mov eax, [ebx + OBJ_CLASS]
    cmp eax, integer16_class
    jne .check_string
    mov eax, ebx
    call int16_value
    call make_int16
    HR
.check_string:
    cmp eax, string_class
    jne .type
    mov eax, [ebx + OBJ_DATA]
    mov edx, [ebx + OBJ_LEN]
    call str_to_int16
    test edx, edx
    jz .type
    call make_int16
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR

; eax = value. Returns eax = 0 in range, 1 otherwise.
int_range_check:
    cmp eax, -32768
    jl .out
    cmp eax, 32767
    jg .out
    xor eax, eax
    ret
.out:
    mov eax, 1
    ret

; Common pattern: get int arg into ebx, this value into eax.
; Clobbers eax, ebx, ecx, edx; preserves esi, edi, ebp.
get_this_and_arg_int:
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    call int16_value
    test edx, edx
    jz .type
    mov ebx, eax
    mov eax, [esi + OBJ_DATA]
    mov ecx, [eax]
    mov eax, ecx
    mov edx, 1
    ret
.missing:
    xor eax, eax
    mov edx, 2
    ret
.type:
    xor eax, eax
    xor edx, edx
    ret

h_int_add:
    HP
    call get_this_and_arg_int
    cmp edx, 1
    jne .fail
    add eax, ebx
    call int_range_check
    test eax, eax
    jnz .overflow
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax]
    add eax, ebx
    call make_int16
    HR
.fail:
    cmp edx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR
.overflow:
    call error_overflow
    HR

h_int_subtract:
    HP
    call get_this_and_arg_int
    cmp edx, 1
    jne .fail
    mov ecx, eax
    sub ecx, ebx
    mov eax, ecx
    call int_range_check
    test eax, eax
    jnz .overflow
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax]
    sub eax, ebx
    call make_int16
    HR
.fail:
    cmp edx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR
.overflow:
    call error_overflow
    HR

h_int_multiply:
    HP
    call get_this_and_arg_int
    cmp edx, 1
    jne .fail
    mov ecx, eax
    imul ecx, ebx
    mov eax, ecx
    call int_range_check
    test eax, eax
    jnz .overflow
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax]
    imul eax, ebx
    call make_int16
    HR
.fail:
    cmp edx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR
.overflow:
    call error_overflow
    HR

; eax = a, ecx = b.  Returns eax = quotient, edx = remainder.
sdivmod:
    push ebx
    mov ebx, ecx
    cdq
    idiv ebx
    pop ebx
    ret

h_int_divide:
    HP
    call get_this_and_arg_int
    cmp edx, 1
    jne .fail
    test ebx, ebx
    jz .zero
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax]
    mov ecx, ebx
    call sdivmod
    mov ebx, eax
    mov eax, ebx
    call int_range_check
    test eax, eax
    jnz .overflow
    mov eax, ebx
    call make_int16
    HR
.fail:
    cmp edx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR
.zero:
    call error_divide_zero
    HR
.overflow:
    call error_overflow
    HR

h_int_remainder:
    HP
    call get_this_and_arg_int
    cmp edx, 1
    jne .fail
    test ebx, ebx
    jz .zero
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax]
    mov ecx, ebx
    call sdivmod
    mov eax, edx
    call make_int16
    HR
.fail:
    cmp edx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR
.zero:
    call error_divide_zero
    HR

h_int_compare:
    HP
    call get_this_and_arg_int
    cmp edx, 1
    jne .fail
    mov ecx, eax            ; this value
    cmp ecx, ebx
    jl .less
    jg .greater
    xor eax, eax
    jmp .ret
.less:
    mov eax, -1
    jmp .ret
.greater:
    mov eax, 1
.ret:
    call make_int16
    HR
.fail:
    cmp edx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR

h_int_tostring:
    HP
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax]
    call int_to_dec
    call make_string
    HR

; ---------------------------------------------------------------
; Class.
h_class_getname:
    HP
    mov ebx, [esi + OBJ_DATA]
    mov eax, [ebx + CD_NAME]
    mov edx, [ebx + CD_NAMELEN]
    call make_string
    HR

h_class_getparent:
    HP
    mov ebx, [esi + OBJ_DATA]
    mov ebx, [ebx + CD_PARENT]
    test ebx, ebx
    jz .none
    mov eax, [ebx + CD_OBJ]
    HR
.none:
    mov eax, [null_obj]
    HR

h_class_getsize:
    HP
    mov ebx, [esi + OBJ_DATA]
    mov eax, [ebx + CD_SIZE]
    call make_int16
    HR

; eax = list, edx = name ptr, ecx = len.  Returns eax = 1 when name exists.
method_name_exists:
    PROLOG
    mov esi, eax
    mov edi, edx
    mov ebp, ecx
    mov ebx, [esi + OBJ_LEN]
    shr ebx, 2
    xor ecx, ecx
.loop:
    cmp ecx, ebx
    jae .no
    push ecx
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax + ecx*4]
    mov eax, [eax + OBJ_DATA]
    mov edx, [eax + ME_LEN]
    cmp edx, ebp
    jne .next
    mov edx, edi
    mov ecx, ebp
    mov eax, [eax + ME_NAME]
    call mem_eq
    test eax, eax
    jnz .yes
.next:
    pop ecx
    inc ecx
    jmp .loop
.no:
    xor eax, eax
    EPILOG
.yes:
    pop ecx
    mov eax, 1
    EPILOG

; eax = class desc, edx = 0 instance / 1 static.  Returns ObjectList.
class_collect_methods:
    PROLOG
    sub esp, 8
    mov [esp], eax
    mov [esp + 4], edx
    mov eax, 8
    call make_list
    mov ebp, eax            ; list
.class_loop:
    mov ebx, [esp]
    test ebx, ebx
    jz .done
    cmp dword [esp + 4], 1
    jne .inst_tbl
    mov edi, [ebx + CD_SMETH]
    jmp .have_tbl
.inst_tbl:
    mov edi, [ebx + CD_IMETH]
.have_tbl:
    test edi, edi
    jz .next_class
.entry_loop:
    mov eax, [edi + ME_NAME]
    test eax, eax
    jz .next_class
    mov edx, [edi + ME_LEN]
    mov eax, ebp
    call method_name_exists
    test eax, eax
    jnz .next_entry
    mov eax, edi
    call make_method_obj
    mov edx, eax
    mov eax, ebp
    call list_add
    jmp .next_entry
.next_entry:
    add edi, ME_SIZE
    jmp .entry_loop
.next_class:
    cmp dword [esp + 4], 1
    je .done
    mov ebx, [esp]
    mov ebx, [ebx + CD_PARENT]
    mov [esp], ebx
    jmp .class_loop
.done:
    mov eax, ebp
    add esp, 8
    EPILOG

h_class_getmethods:
    HP
    mov eax, [esi + OBJ_DATA]
    xor edx, edx
    call class_collect_methods
    HR

h_class_getsmethods:
    HP
    mov eax, [esi + OBJ_DATA]
    mov edx, 1
    call class_collect_methods
    HR

; ---------------------------------------------------------------
; Console.
h_console_print:
    HP
    xor ebx, ebx
    jmp console_print_common
h_console_printline:
    HP
    mov ebx, 1
console_print_common:
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    mov edi, eax
    call is_array_obj
    test eax, eax
    jnz .array
    mov eax, edi
    call string_value
    test ecx, ecx
    jz .type
    call print_bytes_raw
    test ebx, ebx
    jz .ret_console
    mov eax, 13
    call console_write
    jmp .ret_console
.array:
    mov eax, edi
    call print_result
    jmp .ret_console
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.ret_console:
    mov eax, [console_class + CD_OBJ]
    HR

h_console_readline:
    PROLOG
    xor esi, esi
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
    cmp esi, 127
    jae .loop
    mov [readline_buf + esi], al
    inc esi
    call console_write
    jmp .loop
.del:
    test esi, esi
    jz .loop
    dec esi
    call console_backspace
    jmp .loop
.done:
    mov eax, 13
    call console_write
    mov eax, readline_buf
    mov edx, esi
    call make_string
    EPILOG

h_console_getrenderer:
    mov eax, [dev_console_renderer_obj]
    ret

h_console_return:
    mov eax, [console_class + CD_OBJ]
    ret

; ---------------------------------------------------------------
; Error.
h_error_getmessage:
    HP
    mov eax, [esi + OBJ_DATA]
    mov edx, [esi + OBJ_LEN]
    call make_string
    HR

h_error_tostring:
    HP
    mov eax, txt_error_prefix
    mov edx, 7
    mov ecx, [esi + OBJ_DATA]
    mov ebx, [esi + OBJ_LEN]
    call make_concat_string
    HR

; ---------------------------------------------------------------
; Boolean, Null, Method.
h_boolean_tostring:
    HP
    cmp dword [esi + OBJ_AUX], 0
    je .false
    mov eax, txt_true
    mov edx, 4
    jmp .make
.false:
    mov eax, txt_false
    mov edx, 5
.make:
    call make_string
    HR

h_boolean_true:
    mov eax, [bool_true_obj]
    ret

h_boolean_false:
    mov eax, [bool_false_obj]
    ret

h_null_tostring:
    mov eax, txt_null
    mov edx, 4
    jmp make_string

h_null_value:
    mov eax, [null_obj]
    ret

h_method_getname:
    HP
    mov ebx, [esi + OBJ_DATA]
    mov eax, [ebx + ME_NAME]
    mov edx, [ebx + ME_LEN]
    call make_string
    HR

h_method_getargs:
    mov eax, 8
    jmp make_list

; ---------------------------------------------------------------
; Array / ObjectArray.
h_array_getsize:
    HP
    mov eax, [esi + OBJ_LEN]
    shr eax, 2
    call make_int16
    HR

h_array_get:
    HP
h_array_get_common:
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    call int16_value
    test edx, edx
    jz .type
    mov ebx, eax
    mov ecx, [esi + OBJ_LEN]
    shr ecx, 2
    test ebx, ebx
    js .range
    cmp ebx, ecx
    jae .range
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax + ebx*4]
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
h_array_set_common:
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    call int16_value
    test edx, edx
    jz .type
    mov ebx, eax
    mov eax, 1
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    mov ecx, eax            ; value
    mov edx, [esi + OBJ_LEN]
    shr edx, 2
    test ebx, ebx
    js .range
    cmp ebx, edx
    jae .range
    mov eax, [esi + OBJ_DATA]
    mov [eax + ebx*4], ecx
    mov eax, esi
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
    mov ebx, [esi + OBJ_LEN]
    shr ebx, 2
    test ebx, ebx
    jz .range
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax]
    HR
.range:
    call error_index_range
    HR

h_array_last:
    HP
    mov ebx, [esi + OBJ_LEN]
    shr ebx, 2
    test ebx, ebx
    jz .range
    dec ebx
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax + ebx*4]
    HR
.range:
    call error_index_range
    HR

h_objectarray_create:
    HP
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    call int16_value
    test edx, edx
    jz .type
    test eax, eax
    js .range
    mov ebx, eax            ; count
    mov eax, ebx
    inc eax
    shl eax, 2
    call data_alloc
    mov edx, eax            ; buffer
    xor ecx, ecx
.zero:
    mov dword [edx + ecx*4], 0
    inc ecx
    lea eax, [ebx + 1]
    cmp ecx, eax
    jb .zero
    mov eax, objectarray_class
    mov ecx, ebx
    shl ecx, 2
    call make_object_span
    mov [eax + OBJ_AUX], ebx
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
    mov eax, [esi + OBJ_LEN]
    shr eax, 2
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
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    mov edx, eax
    mov eax, esi
    call list_add
    HR
.missing:
    call error_arg_missing
    HR

h_list_remove:
    HP
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    call int16_value
    test edx, edx
    jz .type
    mov ebx, eax
    mov ecx, [esi + OBJ_LEN]
    shr ecx, 2
    test ebx, ebx
    js .range
    cmp ebx, ecx
    jae .range
    mov edx, [esi + OBJ_DATA]
.shift:
    lea eax, [ebx + 1]
    cmp eax, ecx
    jae .shifted
    mov eax, [edx + ebx*4 + 4]
    mov [edx + ebx*4], eax
    inc ebx
    jmp .shift
.shifted:
    dec ecx
    shl ecx, 2
    mov [esi + OBJ_LEN], ecx
    mov eax, esi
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
    mov eax, [esi + OBJ_AUX]
    call make_int16
    HR

h_list_first:
    jmp h_array_first
h_list_last:
    jmp h_array_last

h_list_create:
    HP
    test edi, edi
    jz .default
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .default
    call int16_value
    test edx, edx
    jz .type
    test eax, eax
    js .type
    call make_list
    HR
.default:
    mov eax, 8
    call make_list
    HR
.type:
    call error_arg_type
    HR

; ---------------------------------------------------------------
; ByteArray.
h_bytearray_create:
    HP
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    call int16_value
    test edx, edx
    jz .type
    test eax, eax
    js .range
    mov ebx, eax
    mov eax, ebx
    add eax, 8
    call data_alloc
    mov edx, eax
    xor ecx, ecx
.zero:
    cmp ecx, ebx
    jae .zeroed
    mov byte [edx + ecx], 0
    inc ecx
    jmp .zero
.zeroed:
    push edx
    mov eax, bytearray_class
    mov ecx, ebx
    call make_object_span
    pop edx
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
    mov eax, [esi + OBJ_LEN]
    call make_int16
    HR

h_bytearray_first:
    HP
    mov ebx, [esi + OBJ_LEN]
    test ebx, ebx
    jz .range
    mov eax, [esi + OBJ_DATA]
    movzx eax, byte [eax]
    call make_int16
    HR
.range:
    call error_index_range
    HR

h_bytearray_last:
    HP
    mov ebx, [esi + OBJ_LEN]
    test ebx, ebx
    jz .range
    dec ebx
    mov eax, [esi + OBJ_DATA]
    movzx eax, byte [eax + ebx]
    call make_int16
    HR
.range:
    call error_index_range
    HR

h_bytearray_get:
    HP
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    call int16_value
    test edx, edx
    jz .type
    test eax, eax
    js .range
    cmp eax, [esi + OBJ_LEN]
    jae .range
    mov ebx, [esi + OBJ_DATA]
    movzx eax, byte [ebx + eax]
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
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    call int16_value
    test edx, edx
    jz .type
    mov ebx, eax
    mov eax, 1
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    call int16_value
    test edx, edx
    jz .type
    test ebx, ebx
    js .range
    cmp ebx, [esi + OBJ_LEN]
    jae .range
    mov edx, [esi + OBJ_DATA]
    mov [edx + ebx], al
    mov eax, esi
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

; Append ", " to the output buffer at [esp+0], updating [esp+4].
; Local helper macro is not available, so this is done inline below.

; Array/List/ByteArray ToString: "[a, b, c]" or "[]".
h_array_tostring:
    HP_N 16
    mov eax, 2048
    call data_alloc
    mov [esp + 0], eax      ; output buffer
    mov byte [eax], '['
    mov dword [esp + 4], 1
    mov eax, [esi + OBJ_CLASS]
    cmp eax, bytearray_class
    jne .objects
    mov eax, [esi + OBJ_DATA]
    mov [esp + 12], eax     ; data ptr
    mov eax, [esi + OBJ_LEN]
    mov [esp + 8], eax      ; count
    xor ebp, ebp
.byte_loop:
    cmp ebp, [esp + 8]
    jae .close
    test ebp, ebp
    jz .byte_nosep
    mov ecx, [esp + 0]
    mov edi, [esp + 4]
    mov byte [ecx + edi], ','
    inc edi
    mov byte [ecx + edi], ' '
    inc edi
    mov [esp + 4], edi
.byte_nosep:
    mov ebx, [esp + 12]
    movzx eax, byte [ebx + ebp]
    call int_to_dec
    mov ecx, [esp + 0]
    mov edi, [esp + 4]
.copy_dec:
    test edx, edx
    jz .byte_next
    mov bl, [eax]
    mov [ecx + edi], bl
    inc edi
    inc eax
    dec edx
    jmp .copy_dec
.byte_next:
    mov [esp + 4], edi
    inc ebp
    jmp .byte_loop
.objects:
    mov eax, [esi + OBJ_DATA]
    mov [esp + 12], eax     ; object array data ptr
    mov eax, [esi + OBJ_LEN]
    shr eax, 2
    mov [esp + 8], eax      ; count
    xor ebp, ebp
.obj_loop:
    cmp ebp, [esp + 8]
    jae .close
    test ebp, ebp
    jz .obj_nosep
    mov ecx, [esp + 0]
    mov edi, [esp + 4]
    mov byte [ecx + edi], ','
    inc edi
    mov byte [ecx + edi], ' '
    inc edi
    mov [esp + 4], edi
.obj_nosep:
    mov ebx, [esp + 12]
    mov eax, [ebx + ebp*4]
    test eax, eax
    jnz .have_elem
    mov eax, [null_obj]
.have_elem:
    mov ecx, [eax + OBJ_CLASS]
    cmp ecx, string_class
    jne .object_elem
    mov ecx, [esp + 0]
    mov edx, [esp + 4]
    mov byte [ecx + edx], '"'
    inc edx
    mov esi, [eax + OBJ_DATA]
    mov eax, [eax + OBJ_LEN]
    xor edi, edi
.copy_str:
    cmp edi, eax
    jae .copy_str_done
    mov bl, [esi + edi]
    mov [ecx + edx], bl
    inc edx
    inc edi
    jmp .copy_str
.copy_str_done:
    mov byte [ecx + edx], '"'
    inc edx
    mov [esp + 4], edx
    jmp .obj_next
.object_elem:
    call call_tostring
    mov edx, [eax + OBJ_DATA]
    mov ecx, [eax + OBJ_LEN]
    mov eax, [esp + 0]
    mov edi, [esp + 4]
    xor esi, esi
    push ecx
.copy_txt:
    test ecx, ecx
    jz .copy_txt_done
    mov bl, [edx + esi]
    mov [eax + edi], bl
    inc edi
    inc esi
    dec ecx
    jmp .copy_txt
.copy_txt_done:
    pop ecx
    mov [esp + 4], edi
    jmp .obj_next
.obj_next:
    inc ebp
    jmp .obj_loop
.close:
    mov eax, [esp + 0]
    mov edx, [esp + 4]
    mov byte [eax + edx], ']'
    inc edx
    call make_string
    HR_N 16

; ---------------------------------------------------------------
; Device.
h_device_getname:
    HP
    mov ebx, [esi + OBJ_DATA]
    mov eax, [ebx + 0]
    mov edx, [ebx + 4]
    call make_string
    HR

h_device_getkind:
    HP
    mov ebx, [esi + OBJ_DATA]
    mov eax, [ebx + 8]
    mov edx, [ebx + 12]
    call make_string
    HR

h_device_tostring:
    jmp h_device_getname

; Storage devices.
h_storage_getremovable:
    mov eax, [bool_true_obj]
    ret
h_storage_getblocksize:
    mov eax, 512
    jmp make_int16
h_storage_readblock:
    mov eax, txt_no_sd
    jmp make_error_z
h_storage_writeblock:
    mov eax, txt_no_sd
    jmp make_error_z
h_storage_getpartitions:
    mov eax, 8
    jmp make_list
h_storage_getfilesystem:
    mov eax, txt_no_fs
    jmp make_error_z

h_clock_ticks:
    PROLOG
    call platform_ticks
    mov edx, eax
    mov eax, edx
    call make_int16
    EPILOG

; ---------------------------------------------------------------
; System.
h_system_shutdown:
    PROLOG
    call platform_shutdown
    mov eax, txt_not_supported
    call make_error_z
    EPILOG

h_system_reset:
    PROLOG
    call platform_reset
    mov eax, txt_not_supported
    call make_error_z
    EPILOG

h_system_getplatform:
    mov eax, txt_platform
    mov edx, 6
    jmp make_string

h_system_getavailablememory:
    mov eax, CELLEND
    sub eax, [cell_heap]
    mov ecx, DATAEND
    sub ecx, [data_heap]
    add eax, ecx
    cmp eax, 32767
    jbe .ok
    mov eax, 32767
.ok:
    call make_int16
    ret

h_system_getdevices:
    xor eax, eax
    xor edx, edx
    jmp build_device_list

h_system_getprocessors:
    PROLOG
    mov eax, 8
    call make_list
    mov esi, eax
    xor ebx, ebx
.loop:
    cmp ebx, 4
    jae .done
    mov eax, ebx
    call make_processor_obj
    mov edx, eax
    mov eax, esi
    call list_add
    inc ebx
    jmp .loop
.done:
    mov eax, esi
    EPILOG

h_processor_getindex:
    mov eax, [eax + OBJ_DATA]
    mov eax, [eax]
    jmp make_int16

h_processor_tostring:
    mov eax, txt_processor_name
    mov edx, 7
    jmp make_string

h_system_getconsole:
    mov eax, kd_console
    mov edx, 7
    jmp build_device_list
h_system_getkeyboard:
    mov eax, kd_keyboard
    mov edx, 8
    jmp build_device_list
h_system_getclock:
    mov eax, kd_clock_k
    mov edx, 5
    jmp build_device_list
h_system_getstorage:
    mov eax, kd_storage
    mov edx, 7
    jmp build_device_list
h_system_getgraphics:
    mov eax, kd_graphics
    mov edx, 8
    jmp build_device_list
h_system_getaudio:
    mov eax, kd_audio
    mov edx, 5
    jmp build_device_list
h_system_getnetwork:
    mov eax, kd_network
    mov edx, 7
    jmp build_device_list

align 8
txt_not_supported:  db "Not supported on this platform", 0
txt_error_prefix:   db "error: "
txt_true:           db "true"
txt_false:          db "false"
txt_null:           db "null"
txt_no_sd:          db "No SD card in slot", 0
txt_no_fs:          db "No file system", 0
txt_platform:       db "x86 PC"
txt_processor_name: db "x86 CPU"
kd_console:         db "console"
kd_keyboard:        db "keyboard"
kd_clock_k:         db "clock"
kd_storage:         db "storage"
kd_graphics:        db "graphics"
kd_audio:           db "audio"
kd_network:         db "network"

align 8
readline_buf:       resb 128
