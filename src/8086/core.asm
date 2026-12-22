; OZone4 - 8086 core: heap, objects, evaluator and shell.

%include "defs.inc"

; ---------------------------------------------------------------
; Initialization.
core_init:
    mov word [cell_heap], CELLBASE
    mov word [data_heap], DATABASE
    call classes_initialize
    call platform_devices_init
    ret

; AX = class descriptor. Returns AX = new object.
obj_new:
    push bx
    push cx
    push di
    push es
    mov cx, ax
    mov bx, [cell_heap]
    mov ax, bx
    add ax, OBJ_SIZE
    mov [cell_heap], ax
    mov di, bx
    mov ax, ds
    mov es, ax
    cld
    mov ax, cx
    stosw               ; class
    xor ax, ax
    stosw               ; data
    stosw               ; len
    stosw               ; aux
    mov ax, bx
    pop es
    pop di
    pop cx
    pop bx
    ret

; AX = size in bytes. Returns AX = zeroed, word-aligned memory offset.
data_alloc:
    push bx
    push cx
    push di
    push es
    mov cx, ax
    mov bx, [data_heap]
    mov ax, ds
    mov es, ax
    mov di, bx
    add di, cx
    inc di
    and di, 0xFFFE
    mov [data_heap], di
    mov di, bx
    mov al, 0
    cld
    rep stosb
    mov ax, bx
    pop es
    pop di
    pop cx
    pop bx
    ret

; AX = class, BX = data ptr, CX = len. Returns AX = object.
make_object_span:
    push bx
    push cx
    push di
    push si
    mov si, ax
    mov di, bx
    mov ax, si
    call obj_new
    mov bx, ax
    mov [bx + OBJ_DATA], di
    mov [bx + OBJ_LEN], cx
    mov ax, bx
    pop si
    pop di
    pop cx
    pop bx
    ret

; AX = bytes ptr, BX = length. Returns AX = String object.
make_string:
    push bx
    push di
    push si
    mov si, ax
    mov cx, bx
    mov ax, cx
    call data_alloc
    mov di, ax
    mov bx, ax
    cld
    rep movsb
    pop si
    pop di
    pop cx
    mov ax, string_class
    call make_object_span
    ret

; AX = zero-terminated bytes ptr. Returns AX = String object.
make_string_z:
    push si
    mov si, ax
    xor cx, cx
.len:
    cmp byte [si], 0
    je .have
    inc si
    inc cx
    jmp .len
.have:
    mov bx, cx
    pop si
    call make_string
    ret

; AX = signed value. Returns AX = Integer16 object.
make_int16:
    push bx
    push dx
    push ax
    mov ax, 2
    call data_alloc
    mov bx, ax
    pop dx
    mov [bx], dx
    mov cx, 2
    mov ax, integer16_class
    call make_object_span
    pop dx
    pop bx
    ret

; AX = message ptr, BX = length. Returns AX = Error object.
make_error:
    push bx
    push di
    push si
    mov si, ax
    mov cx, bx
    mov ax, cx
    inc ax
    call data_alloc
    mov di, ax
    mov bx, ax
    cld
    rep movsb
    mov byte [di], 0
    pop si
    pop di
    pop cx
    mov ax, error_class
    call make_object_span
    ret

; AX = zero-terminated message ptr. Returns AX = Error object.
make_error_z:
    push si
    mov si, ax
    xor cx, cx
.len:
    cmp byte [si], 0
    je .have
    inc si
    inc cx
    jmp .len
.have:
    mov bx, cx
    pop si
    call make_error
    ret

; AX = capacity. Returns AX = ObjectList object.
make_list:
    push bx
    push cx
    push dx
    mov dx, ax
    test dx, dx
    jns .ok
    mov dx, 8
.ok:
    mov ax, dx
    shl ax, 1           ; capacity * 2 bytes
    call data_alloc
    mov bx, ax
    mov ax, objectlist_class
    xor cx, cx
    call make_object_span
    push bx
    mov bx, ax
    mov [bx + OBJ_AUX], dx
    pop bx
    pop dx
    pop cx
    pop bx
    ret

; AX = list, BX = object. Adds, growing when full. Returns AX = list.
list_add:
    push bp
    mov bp, sp
    push bx
    push cx
    push dx
    push si
    push di
    push es
    sub sp, 10
    mov [bp-14], ax     ; list
    mov [bp-16], bx     ; object
    mov si, ax
    mov bx, [si + OBJ_LEN]
    shr bx, 1           ; count
    mov [bp-18], bx     ; count
    mov dx, [si + OBJ_AUX]
    cmp bx, dx
    jb .store
    cmp dx, 8
    jae .double
    mov dx, 8
    jmp .alloc
.double:
    shl dx, 1
.alloc:
    mov [bp-20], dx     ; new capacity
    mov ax, dx
    shl ax, 1
    call data_alloc
    mov [bp-22], ax     ; new data ptr
    mov cx, [bp-18]
    mov bx, [si + OBJ_DATA]
    mov di, ax
.copy:
    test cx, cx
    jz .copied
    mov dx, [bx]
    mov [di], dx
    add bx, 2
    add di, 2
    dec cx
    jmp .copy
.copied:
    mov si, [bp-14]
    mov ax, [bp-22]
    mov [si + OBJ_DATA], ax
    mov ax, [bp-20]
    mov [si + OBJ_AUX], ax
.store:
    mov si, [bp-14]
    mov bx, [si + OBJ_DATA]
    mov ax, [bp-18]
    shl ax, 1
    add bx, ax
    mov ax, [bp-16]
    mov [bx], ax
    inc word [bp-18]
    mov ax, [bp-18]
    shl ax, 1
    mov [si + OBJ_LEN], ax
    mov ax, si
    add sp, 10
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop bp
    ret

; ---------------------------------------------------------------
; Message buffer helpers.
msg_clear:
    mov word [msg_len], 0
    ret

; AX = bytes ptr, BX = len
msg_append_bytes:
    push bx
    push cx
    push si
    push di
    push es
    mov si, ax
    mov cx, bx
    mov di, [msg_len]
    add di, msg_buf
    mov ax, ds
    mov es, ax
    cld
    rep movsb
    sub di, msg_buf
    mov [msg_len], di
    pop es
    pop di
    pop si
    pop cx
    pop bx
    ret

; AX = zero-terminated bytes ptr
msg_append_z:
    push si
    push bx
    mov si, ax
    xor bx, bx
.len:
    cmp byte [si], 0
    je .have
    inc si
    inc bx
    jmp .len
.have:
    pop bx
    pop si
    ; recompute length into BX
    push si
    mov si, ax
    xor bx, bx
.len2:
    cmp byte [si], 0
    je .have2
    inc si
    inc bx
    jmp .len2
.have2:
    pop si
    jmp msg_append_bytes

; AL = character
msg_append_char:
    push bx
    mov bx, [msg_len]
    add bx, msg_buf
    mov [bx], al
    inc word [msg_len]
    pop bx
    ret

msg_finish:
    mov ax, msg_buf
    mov bx, [msg_len]
    jmp make_error

error_arg_missing:
    mov ax, et_arg_missing
    jmp make_error_z
error_arg_type:
    mov ax, et_arg_type
    jmp make_error_z
error_index_range:
    mov ax, et_index_range
    jmp make_error_z
error_divide_zero:
    mov ax, et_divide_zero
    jmp make_error_z
error_overflow:
    call msg_clear
    mov ax, et_overflow
    call msg_append_z
    mov ax, [cur_m_name]
    mov bx, [cur_m_len]
    call msg_append_bytes
    call msg_finish
    ret
error_literal_overflow:
    mov ax, et_literal_overflow
    jmp make_error_z
error_syntax:
    mov ax, et_syntax
    jmp make_error_z
error_too_deep:
    mov ax, et_too_deep
    jmp make_error_z
error_out_of_memory:
    mov ax, et_oom
    jmp make_error_z

; AX = name ptr, BX = name len. Unknown class "Name".
error_unknown_class:
    ENTER 4
    mov NL(0), ax
    mov NL(2), bx
    call msg_clear
    mov ax, et_unknown_class
    call msg_append_z
    mov al, '"'
    call msg_append_char
    mov ax, NL(0)
    mov bx, NL(2)
    call msg_append_bytes
    mov al, '"'
    call msg_append_char
    call msg_finish
    LEAVE 4
    ret

; AX = class desc, BX = method name ptr, CX = method name len.
error_no_method:
    ENTER 8
    mov NL(0), ax
    mov NL(2), bx
    mov NL(4), cx
    call msg_clear
    mov di, NL(0)
    mov ax, [di + CD_NAME]
    mov bx, [di + CD_NAMELEN]
    call msg_append_bytes
    mov ax, et_no_method
    call msg_append_z
    mov al, '"'
    call msg_append_char
    mov ax, NL(2)
    mov bx, NL(4)
    call msg_append_bytes
    mov al, '"'
    call msg_append_char
    call msg_finish
    LEAVE 8
    ret

; AX = object. Returns AX = 1 when Error, else 0.
is_error:
    mov bx, ax
    xor ax, ax
    cmp word [bx + OBJ_CLASS], error_class
    jne .no
    inc ax
.no:
    ret

; AX = index, BX = argc, CX = args. Returns AX = object or 0.
get_arg:
    cmp ax, bx
    jae .none
    shl ax, 1
    add ax, cx
    mov bx, ax
    mov ax, [bx]
    ret
.none:
    xor ax, ax
    ret

; AX = Integer16 object. Returns AX = value, DX = 1 if valid.
int16_value:
    mov bx, ax
    cmp word [bx + OBJ_CLASS], integer16_class
    jne .bad
    mov bx, [bx + OBJ_DATA]
    test bx, bx
    jz .bad
    mov ax, [bx]
    mov dx, 1
    ret
.bad:
    xor ax, ax
    xor dx, dx
    ret

; AX = String object. Returns AX = data ptr, BX = len, DX = 1 valid.
string_value:
    mov bx, ax
    cmp word [bx + OBJ_CLASS], string_class
    jne .bad
    mov ax, [bx + OBJ_DATA]
    mov bx, [bx + OBJ_LEN]
    mov dx, 1
    ret
.bad:
    xor ax, ax
    xor bx, bx
    xor dx, dx
    ret

; AX = signed value. Returns AX = decimal string ptr, BX = length.
int_to_dec:
    ENTER 8
    mov word NL(0), num_buf
    mov word NL(2), 0
    mov NL(4), ax
    test ax, ax
    jns .pos
    mov word NL(2), 1
    neg word NL(4)
.pos:
    mov si, NL(0)
    xor cx, cx
    cmp word NL(4), 0
    jne .digits
    mov byte [si], '0'
    inc si
    mov cx, 1
    jmp .reverse
.digits:
    mov ax, NL(4)
    xor dx, dx
    mov bx, 10
    div bx
    mov NL(4), ax
    mov ax, dx
    add al, '0'
    mov [si], al
    inc si
    inc cx
    cmp word NL(4), 0
    jne .digits
.reverse:
    mov di, NL(0)
    mov si, NL(0)
    add si, cx
    dec si
.rev_loop:
    cmp di, si
    jae .rev_done
    mov al, [di]
    mov ah, [si]
    mov [di], ah
    mov [si], al
    inc di
    dec si
    jmp .rev_loop
.rev_done:
    cmp word NL(2), 0
    je .done
    mov si, NL(0)
    add si, cx
.shift:
    cmp si, NL(0)
    jbe .minus_done
    dec si
    mov al, [si]
    mov [si + 1], al
    jmp .shift
.minus_done:
    mov di, NL(0)
    mov byte [di], '-'
    inc cx
.done:
    mov ax, NL(0)
    mov NL(6), cx
    add sp, 8
    pop es
    pop di
    pop si
    pop dx
    pop cx
    mov bx, NL(6)
    add sp, 2
    pop bp
    ret

; AX = bytes ptr, BX = len. Returns AX = value, DX = 1 on success.
str_to_int16:
    ENTER 12
    mov NL(0), ax
    mov NL(2), bx
    mov word NL(4), 0      ; value
    mov word NL(6), 0      ; negative
    mov word NL(8), 0      ; index
    mov word NL(10), 0     ; start index
    cmp bx, 0
    je .bad
    mov si, ax
    mov al, [si]
    cmp al, '-'
    jne .start
    mov word NL(6), 1
    mov word NL(8), 1
    mov word NL(10), 1
.start:
.loop:
    mov ax, NL(8)
    cmp ax, NL(2)
    jae .after
    mov di, NL(0)
    add di, ax
    mov al, [di]
    sub al, '0'
    cmp al, 9
    ja .bad
    xor ah, ah
    push ax
    mov ax, NL(4)
    mov bx, 10
    mul bx
    test dx, dx
    jnz .bad_pop
    pop dx
    add ax, dx
    cmp ax, 40000
    ja .bad
    mov NL(4), ax
    inc word NL(8)
    jmp .loop
.bad_pop:
    pop ax
    jmp .bad
.after:
    mov ax, NL(8)
    cmp ax, NL(10)
    je .bad
    mov ax, NL(4)
    cmp word NL(6), 0
    jne .neg
    cmp ax, 32767
    ja .bad
    mov dx, 1
    LEAVE_DX 12
    ret
.neg:
    cmp ax, 32768
    ja .bad
    neg ax
    mov dx, 1
    LEAVE_DX 12
    ret
.bad:
    xor ax, ax
    xor dx, dx
    LEAVE_DX 12
    ret

; ---------------------------------------------------------------
; Lookup helpers.
; AX = bytes a, BX = bytes b, CX = len. Returns AX = 1 on equal.
mem_eq:
    push cx
    push si
    push di
    mov si, ax
    mov di, bx
    test cx, cx
    jz .eq
.loop:
    mov al, [si]
    cmp al, [di]
    jne .ne
    inc si
    inc di
    dec cx
    jnz .loop
.eq:
    mov ax, 1
    jmp .done
.ne:
    xor ax, ax
.done:
    pop di
    pop si
    pop cx
    ret

; AX = class descriptor. Returns AX = Class object.
class_object:
    mov bx, ax
    mov ax, [bx + CD_OBJ]
    ret

; AX = name ptr, BX = len. Returns AX = class descriptor or 0.
class_find:
    ENTER 4
    mov NL(0), ax
    mov NL(2), bx
    mov si, class_list
.loop:
    mov di, [si]
    test di, di
    jz .none
    add si, 2
    mov ax, [di + CD_NAMELEN]
    cmp ax, NL(2)
    jne .loop
    mov ax, [di + CD_NAME]
    mov bx, NL(0)
    mov cx, NL(2)
    call mem_eq
    test ax, ax
    jz .loop
    mov ax, di
    LEAVE 4
    ret
.none:
    xor ax, ax
    LEAVE 4
    ret

; AX = class desc, BX = 0 instance / 1 static, CX = name ptr, DX = name len.
; Returns AX = handler or 0.
find_method:
    ENTER 8
    mov NL(0), cx
    mov NL(2), dx
    mov NL(4), bx
    mov NL(6), ax
.class_loop:
    mov di, NL(6)
    test di, di
    jz .none
    cmp word NL(4), 0
    jne .static_table
    mov si, [di + CD_IMETH]
    jmp .have_table
.static_table:
    mov si, [di + CD_SMETH]
.have_table:
    test si, si
    jz .parent
.entry:
    mov ax, [si + ME_NAME]
    test ax, ax
    jz .parent
    mov bx, [si + ME_LEN]
    cmp bx, NL(2)
    jne .next
    mov bx, NL(0)
    mov cx, NL(2)
    call mem_eq
    test ax, ax
    jz .next
    mov ax, [si + ME_FUNC]
    LEAVE 8
    ret
.next:
    add si, ME_SIZE
    jmp .entry
.parent:
    mov di, NL(6)
    mov ax, [di + CD_PARENT]
    mov NL(6), ax
    jmp .class_loop
.none:
    xor ax, ax
    LEAVE 8
    ret

; AX = object. Returns AX = String or Error.
call_tostring:
    ENTER 4
    mov NL(0), ax
    mov bx, ax
    mov ax, [bx + OBJ_CLASS]
    xor bx, bx
    mov cx, n_ToString
    mov dx, 8
    call find_method
    test ax, ax
    jz .no_method
    mov si, ax
    mov ax, NL(0)
    xor bx, bx
    xor cx, cx
    call si
    LEAVE 4
    ret
.no_method:
    mov bx, NL(0)
    mov ax, [bx + OBJ_CLASS]
    mov bx, n_ToString
    mov cx, 8
    call error_no_method
    LEAVE 4
    ret

; ---------------------------------------------------------------
; Evaluator.
evaluate_line:
    mov word [parse_ptr], line_buf
    mov word [eval_depth], 0
    call skip_spaces
    call peek
    test ax, ax
    jz .empty
    call eval_chain
    ret
.empty:
    call error_syntax
    ret

skip_spaces:
.loop:
    call peek
    cmp al, ' '
    jne .done
    inc word [parse_ptr]
    jmp .loop
.done:
    ret

; Returns AL = next character (0 at end).
peek:
    mov bx, [parse_ptr]
    mov al, [bx]
    xor ah, ah
    ret

; Returns AX = start ptr, BX = len, DX = 1 if a name was read.
parse_name:
    mov di, [parse_ptr]
    mov si, di
    xor bx, bx
.loop:
    mov al, [si]
    cmp al, '0'
    jb .not_digit
    cmp al, '9'
    jbe .accept
.not_digit:
    cmp al, 'A'
    jb .not_upper
    cmp al, 'Z'
    jbe .accept
.not_upper:
    cmp al, 'a'
    jb .done
    cmp al, 'z'
    ja .done
.accept:
    inc si
    inc bx
    jmp .loop
.done:
    mov [parse_ptr], si
    mov ax, di
    xor dx, dx
    test bx, bx
    jz .ret
    mov dx, 1
.ret:
    ret

; AX = args base. Returns AX = argc, DX = error object or 0.
parse_arglist:
    ENTER 8
    mov NL(0), ax
    mov word NL(2), 0      ; count
    call skip_spaces
    call peek
    cmp al, '('
    jne .done
    inc word [parse_ptr]
.loop:
    call skip_spaces
    call peek
    cmp al, ')'
    je .close
    test al, al
    jz .syntax
    cmp word NL(2), 8
    jae .deep
    call eval_chain
    mov NL(4), ax
    call is_error
    test ax, ax
    jnz .err_result
    mov bx, NL(2)
    shl bx, 1
    add bx, NL(0)
    mov ax, NL(4)
    mov [bx], ax
    inc word NL(2)
    call skip_spaces
    call peek
    cmp al, ','
    je .comma
    cmp al, ')'
    je .close
    jmp .syntax
.comma:
    inc word [parse_ptr]
    jmp .loop
.close:
    inc word [parse_ptr]
.done:
    mov ax, NL(2)
    xor dx, dx
    LEAVE_DX 8
    ret
.err_result:
    mov ax, NL(2)
    mov dx, NL(4)
    LEAVE_DX 8
    ret
.syntax:
    call error_syntax
    mov dx, ax
    xor ax, ax
    LEAVE_DX 8
    ret
.deep:
    call error_too_deep
    mov dx, ax
    xor ax, ax
    LEAVE_DX 8
    ret

; Evaluate one literal or chain expression. Returns AX = object.
; Locals: NL(0..14) args[8], NL(16) name ptr, NL(18) name len,
; NL(20) argc, NL(22) class desc, NL(24) chain obj, NL(26) temp.
eval_chain:
    ENTER 28
    mov ax, [eval_depth]
    cmp ax, 16
    jae .deep
    inc word [eval_depth]
    call skip_spaces
    call peek
    cmp al, '"'
    je .string
    cmp al, '-'
    je .number
    cmp al, '0'
    jb .name_start
    cmp al, '9'
    jbe .number
.name_start:
    call parse_name
    test dx, dx
    jz .syntax
    mov NL(16), ax
    mov NL(18), bx
    cmp bx, 4
    jne .try_false
    mov ax, NL(16)
    mov bx, kw_null
    mov cx, 4
    call mem_eq
    test ax, ax
    jz .try_true
    mov ax, [null_obj]
    mov NL(24), ax
    jmp .chain_loop
.try_true:
    mov ax, NL(16)
    mov bx, kw_true
    mov cx, 4
    call mem_eq
    test ax, ax
    jz .class_start
    mov ax, [bool_true_obj]
    mov NL(24), ax
    jmp .chain_loop
.try_false:
    cmp bx, 5
    jne .class_start
    mov ax, NL(16)
    mov bx, kw_false
    mov cx, 5
    call mem_eq
    test ax, ax
    jz .class_start
    mov ax, [bool_false_obj]
    mov NL(24), ax
    jmp .chain_loop
.class_start:
    mov ax, NL(16)
    mov bx, NL(18)
    call class_find
    test ax, ax
    jz .unknown_class
    mov NL(22), ax
    call skip_spaces
    call peek
    cmp al, '.'
    jne .syntax
    inc word [parse_ptr]
    call skip_spaces
    call parse_name
    test dx, dx
    jz .syntax
    mov NL(16), ax
    mov NL(18), bx
    mov ax, bp
    sub ax, 28
    call parse_arglist
    test dx, dx
    jnz .return_error_rdx
    mov NL(20), ax
    mov ax, NL(22)
    mov bx, 1
    mov cx, NL(16)
    mov dx, NL(18)
    call find_method
    test ax, ax
    jz .no_method_class
    mov si, ax
    mov ax, NL(16)
    mov [cur_m_name], ax
    mov ax, NL(18)
    mov [cur_m_len], ax
    mov ax, NL(22)
    call class_object
    mov bx, NL(20)
    mov cx, bp
    sub cx, 28
    call si
    mov NL(24), ax
    jmp .chain_loop
.unknown_class:
    mov ax, NL(16)
    mov bx, NL(18)
    call error_unknown_class
    mov NL(24), ax
    jmp .done
.no_method_class:
    mov ax, NL(22)
    mov bx, NL(16)
    mov cx, NL(18)
    call error_no_method
    mov NL(24), ax
    jmp .done
.string:
    call parse_string_literal
    mov NL(24), ax
    jmp .chain_loop
.number:
    call parse_number
    test dx, dx
    jnz .number_done
    mov NL(24), ax
    jmp .chain_loop
.number_done:
    mov NL(24), ax
    jmp .done
.syntax:
    call error_syntax
    mov NL(24), ax
    jmp .done
.deep:
    call error_too_deep
    mov NL(24), ax
    jmp .done_nodec
.chain_loop:
    call skip_spaces
    call peek
    test al, al
    jz .done
    cmp al, ','
    je .done
    cmp al, ')'
    je .done
    cmp al, '.'
    jne .syntax
    inc word [parse_ptr]
    call skip_spaces
    call parse_name
    test dx, dx
    jz .syntax
    mov NL(16), ax
    mov NL(18), bx
    mov ax, bp
    sub ax, 28
    call parse_arglist
    test dx, dx
    jnz .return_error_rdx
    mov NL(20), ax
    mov bx, NL(24)
    mov ax, [bx + OBJ_CLASS]
    xor bx, bx
    mov cx, NL(16)
    mov dx, NL(18)
    call find_method
    test ax, ax
    jz .no_method_inst
    mov si, ax
    mov ax, NL(16)
    mov [cur_m_name], ax
    mov ax, NL(18)
    mov [cur_m_len], ax
    mov ax, NL(24)
    mov bx, NL(20)
    mov cx, bp
    sub cx, 28
    call si
    mov NL(24), ax
    call is_error
    test ax, ax
    jnz .done
    jmp .chain_loop
.no_method_inst:
    mov bx, NL(24)
    mov ax, [bx + OBJ_CLASS]
    mov bx, NL(16)
    mov cx, NL(18)
    call error_no_method
    mov NL(24), ax
    jmp .done
.return_error_rdx:
    mov NL(24), dx
.done:
    dec word [eval_depth]
    mov ax, NL(24)
    LEAVE 28
    ret
.done_nodec:
    mov ax, NL(24)
    LEAVE 28
    ret

parse_string_literal:
    mov si, [parse_ptr]
    inc si
    mov di, si
    xor bx, bx
.loop:
    mov al, [si]
    cmp al, '"'
    je .close
    test al, al
    jz .syntax
    inc si
    inc bx
    jmp .loop
.close:
    inc si
    mov [parse_ptr], si
    mov ax, di
    call make_string
    ret
.syntax:
    call error_syntax
    ret

; Returns AX = Integer16 (or error), DX = 0 normal, 1 error.
parse_number:
    ENTER 4
    mov si, [parse_ptr]
    mov di, si
.loop:
    mov al, [si]
    cmp al, '-'
    je .accept
    cmp al, '0'
    jb .stop
    cmp al, '9'
    ja .stop
.accept:
    inc si
    jmp .loop
.stop:
    mov ax, si
    sub ax, di          ; len
    mov [parse_ptr], si
    test ax, ax
    jz .syntax
    mov bx, ax          ; len
    mov NL(0), bx
    mov si, di
    cmp byte [si], '-'
    jne .parse
    cmp bx, 1
    je .syntax
.parse:
    mov ax, di
    call str_to_int16
    test dx, dx
    jz .overflow
    call make_int16
    xor dx, dx
    LEAVE_DX 4
    ret
.syntax:
    call error_syntax
    mov dx, 1
    LEAVE_DX 4
    ret
.overflow:
    call error_literal_overflow
    mov dx, 1
    LEAVE_DX 4
    ret

; ---------------------------------------------------------------
; Shell and line editor.
shell_run:
    call new_prompt
shell_loop:
    call platform_keyboard_poll
    cmp ax, KEY_NONE
    je shell_loop
    cmp ax, 13
    je shell_enter
    cmp ax, 0x7f
    je shell_delete
    cmp ax, 8
    je shell_delete
    cmp ax, KEY_UP
    je shell_up
    cmp ax, KEY_UP_FWD
    je shell_down
    cmp ax, KEY_STOP
    je shell_stop
    cmp ax, 9
    jne shell_not_tab
    call shell_tab
    jmp shell_loop
shell_not_tab:
    cmp ax, 0x20
    jb shell_loop
    cmp ax, 0x7e
    ja shell_loop
    mov di, [line_len]
    cmp di, LINEMAX
    jae shell_loop
    mov bx, line_buf
    add bx, di
    mov [bx], al
    inc di
    mov [line_len], di
    mov byte [bx + 1], 0
    mov word [hist_sel], 0
    mov word [m_tab_len], 0
    mov word [c_tab_len], 0
    call console_write
    jmp shell_loop
shell_delete:
    mov di, [line_len]
    test di, di
    jz shell_loop
    dec di
    mov [line_len], di
    mov bx, line_buf
    add bx, di
    mov byte [bx], 0
    mov word [hist_sel], 0
    mov word [m_tab_len], 0
    mov word [c_tab_len], 0
    call console_backspace
    jmp shell_loop
shell_stop:
    call gfx_disable
    jmp shell_loop
shell_up:
    mov word [m_tab_len], 0
    mov word [c_tab_len], 0
    call history_older
    jmp shell_loop
shell_down:
    mov word [m_tab_len], 0
    mov word [c_tab_len], 0
    call history_newer
    jmp shell_loop
shell_enter:
    mov ax, 13
    call console_write
    call history_add
    mov si, line_buf
    add si, [line_len]
    mov byte [si], 0
    call evaluate_line
    call print_result
    test ax, ax
    jz .no_cr
    mov ax, 13
    call console_write
.no_cr:
    call new_prompt
    jmp shell_loop

new_prompt:
    mov word [line_len], 0
    mov word [hist_sel], 0
    mov word [m_tab_len], 0
    mov word [c_tab_len], 0
    mov byte [line_buf], 0
    mov ax, '>'
    call console_write
    ret

; AX = result object. Returns AX = 1 if shell should write CR,
; 0 if array elements already end in CR.
print_result:
    ENTER 12
    mov NL(0), ax     ; object
    call is_array_obj
    test ax, ax
    jz .scalar
    mov bx, NL(0)
    cmp word [bx + OBJ_CLASS], bytearray_class
    jne .array
    mov si, [bx + OBJ_DATA]
    mov di, [bx + OBJ_LEN]
    mov NL(2), si
    mov NL(4), di
    mov word NL(6), 0
.byte_loop:
    mov ax, NL(6)
    cmp ax, NL(4)
    jae .array_done
    mov bx, NL(2)
    add bx, ax
    mov al, [bx]
    xor ah, ah
    call int_to_dec
    call print_bytes_raw  ; AX=ptr, BX=len
    mov ax, 13
    call console_write
    inc word NL(6)
    jmp .byte_loop
.array:
    mov si, [bx + OBJ_DATA]
    mov di, [bx + OBJ_LEN]
    shr di, 1
    mov NL(2), si
    mov NL(4), di      ; count
    mov word NL(6), 0
.elem_loop:
    mov ax, NL(6)
    cmp ax, NL(4)
    jae .array_done
    mov bx, NL(2)
    shl ax, 1
    add bx, ax
    mov ax, [bx]
    test ax, ax
    jnz .have_elem
    mov ax, [null_obj]
.have_elem:
    call call_tostring
    mov NL(8), ax
    call is_error
    test ax, ax
    jnz .elem_cr
    mov bx, NL(8)
    mov ax, [bx + OBJ_DATA]
    mov bx, [bx + OBJ_LEN]
    call print_bytes_raw
.elem_cr:
    mov ax, 13
    call console_write
    inc word NL(6)
    jmp .elem_loop
.array_done:
    xor ax, ax
    LEAVE 12
    ret
.scalar:
    mov ax, NL(0)
    call call_tostring
    mov bx, ax
    mov ax, [bx + OBJ_DATA]
    mov bx, [bx + OBJ_LEN]
    call print_bytes_raw
    mov ax, 1
    LEAVE 12
    ret

; AX = ptr, BX = len.
print_bytes_raw:
    push bx
    push cx
    push si
    mov si, ax
    mov cx, bx
.loop:
    test cx, cx
    jz .done
    mov al, [si]
    xor ah, ah
    call console_write
    inc si
    dec cx
    jmp .loop
.done:
    pop si
    pop cx
    pop bx
    ret

; AX = object. Returns AX = 1 when its class is Array or a child.
is_array_obj:
    mov bx, ax
    mov bx, [bx + OBJ_CLASS]
.loop:
    test bx, bx
    jz .no
    cmp bx, array_class
    je .yes
    mov bx, [bx + CD_PARENT]
    jmp .loop
.yes:
    mov ax, 1
    ret
.no:
    xor ax, ax
    ret

; ---------------------------------------------------------------
; History (8 entries of 128 bytes: length byte + text).
; AX = slot index. Returns AX = slot pointer.
history_slot:
    mov cl, 7
    shl ax, cl
    add ax, hist_buf
    ret

history_add:
    ENTER 4
    cmp word [line_len], 0
    je .done
    mov ax, [hist_count]
    cmp ax, 8
    jb .store
    ; Shift 7 entries down by 128 bytes.
    push es
    mov ax, ds
    mov es, ax
    mov si, hist_buf + 128
    mov di, hist_buf
    mov cx, 896
    cld
    rep movsb
    pop es
    mov word [hist_count], 7
.store:
    mov ax, [hist_count]
    call history_slot
    mov di, ax
    mov cx, [line_len]
    mov [di], cl
    inc di
    mov si, line_buf
    push es
    mov ax, ds
    mov es, ax
    cld
    rep movsb
    pop es
    inc word [hist_count]
.done:
    mov word [hist_sel], 0
    LEAVE 4
    ret

history_older:
    mov ax, [hist_sel]
    cmp ax, [hist_count]
    jae .done
    inc ax
    mov [hist_sel], ax
    call history_show
.done:
    ret

history_newer:
    mov ax, [hist_sel]
    test ax, ax
    jz .done
    dec ax
    mov [hist_sel], ax
    call history_show
.done:
    ret

history_show:
    ENTER 8
    mov ax, [line_len]
    inc ax
    mov NL(0), ax     ; erase count
    mov ax, [hist_sel]
    test ax, ax
    jnz .entry
    mov word [line_len], 0
    mov byte [line_buf], 0
    jmp .redraw
.entry:
    mov ax, [hist_count]
    sub ax, [hist_sel]
    call history_slot
    mov si, ax
    xor cx, cx
    mov cl, [si]
    inc si
    mov [line_len], cx
    mov di, line_buf
    push es
    mov ax, ds
    mov es, ax
    cld
    rep movsb
    pop es
    mov bx, [line_len]
    add bx, line_buf
    mov byte [bx], 0
.redraw:
    mov cx, NL(0)
.erase:
    test cx, cx
    jz .prompt
    push cx
    call console_backspace
    pop cx
    dec cx
    jmp .erase
.prompt:
    mov ax, '>'
    call console_write
    mov ax, line_buf
    mov bx, [line_len]
    call print_bytes_raw
    LEAVE 8
    ret

; ---------------------------------------------------------------
; Tab completion.
; AX = old line length.
tab_redraw_inline:
    ENTER 4
    mov NL(0), ax
    inc ax
    mov NL(2), ax
.erase:
    cmp word NL(2), 0
    je .prompt
    dec word NL(2)
    call console_backspace
    jmp .erase
.prompt:
    mov ax, '>'
    call console_write
    mov ax, line_buf
    mov bx, [line_len]
    call print_bytes_raw
    LEAVE 4
    ret

; AX = character. Returns AX = folded character.
tab_fold:
    cmp al, 'a'
    jb .done
    cmp al, 'z'
    ja .done
    sub al, 32
.done:
    xor ah, ah
    ret

; AX = character. Returns AX = 1 if name char.
tab_is_name_char:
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
    jb .no
    cmp al, 'z'
    ja .no
.yes:
    mov ax, 1
    ret
.no:
    xor ax, ax
    ret

; AX = bytes ptr, BX = len. Returns AX = class desc or 0, DX = index.
tab_find_class_exact:
    ENTER 8
    mov NL(0), ax
    mov NL(2), bx
    mov word NL(4), class_list
    mov word NL(6), 0
.loop:
    mov si, NL(4)
    mov di, [si]
    test di, di
    jz .none
    add word NL(4), 2
    mov ax, [di + CD_NAMELEN]
    cmp ax, NL(2)
    jne .next
    ; compare chars case-insensitive
    push di
    xor cx, cx
.cmp:
    cmp cx, NL(2)
    jae .found
    mov bx, NL(0)
    add bx, cx
    mov al, [bx]
    push cx
    call tab_fold
    pop cx
    mov dl, al
    mov bx, [di + CD_NAME]
    add bx, cx
    mov al, [bx]
    push cx
    push dx
    call tab_fold
    pop dx
    pop cx
    cmp al, dl
    jne .next_pop
    inc cx
    jmp .cmp
.next_pop:
    pop di
.next:
    inc word NL(6)
    jmp .loop
.found:
    pop di
    mov ax, di
    mov dx, NL(6)
    LEAVE_DX 8
    ret
.none:
    xor ax, ax
    xor dx, dx
    LEAVE_DX 8
    ret

; Returns AX = class count.
tab_class_count:
    mov si, class_list
    xor ax, ax
.loop:
    mov bx, [si]
    test bx, bx
    jz .done
    add si, 2
    inc ax
    jmp .loop
.done:
    ret

; AX = method name ptr, BX = len, CX = prefix ptr, DX = prefix len.
; Returns AX = 1 when name starts with prefix, case-insensitive.
tab_method_match:
    ENTER 12
    mov NL(0), ax
    mov NL(2), bx
    mov NL(4), cx
    mov NL(6), dx
    cmp bx, dx
    jb .no
    mov word NL(8), 0
.loop:
    mov ax, NL(8)
    cmp ax, NL(6)
    jae .yes
    mov bx, NL(4)
    add bx, ax
    mov al, [bx]
    call tab_fold
    mov NL(10), ax
    mov bx, NL(8)
    mov si, NL(0)
    add si, bx
    mov al, [si]
    call tab_fold
    cmp ax, NL(10)
    jne .no
    inc word NL(8)
    jmp .loop
.yes:
    mov ax, 1
    LEAVE 12
    ret
.no:
    xor ax, ax
    LEAVE 12
    ret

; AX = method table, BX = prefix ptr, CX = prefix len, DX = target ordinal,
; SI = pointer to match count. Returns AX = matching entry or 0.
tab_scan_table:
    ENTER 10
    mov NL(0), bx     ; prefix ptr
    mov NL(2), cx     ; prefix len
    mov NL(4), dx     ; target
    mov NL(6), si     ; count ptr
    mov di, ax          ; table pointer
    test di, di
    jz .none
.loop:
    mov bx, [di + ME_NAME]
    test bx, bx
    jz .none
    mov ax, bx
    mov bx, [di + ME_LEN]
    mov cx, NL(0)
    mov dx, NL(2)
    call tab_method_match
    test ax, ax
    jz .next
    mov si, NL(6)
    mov ax, [si]
    cmp ax, NL(4)
    je .found
    inc ax
    mov [si], ax
.next:
    add di, ME_SIZE
    jmp .loop
.found:
    mov si, NL(6)
    mov ax, [si]
    inc ax
    mov [si], ax
    mov ax, di
    LEAVE 10
    ret
.none:
    xor ax, ax
    LEAVE 10
    ret

; Tab handling.
shell_tab:
    ENTER 16
    mov ax, [line_len]
    mov NL(14), ax    ; old line length
    test ax, ax
    jnz .member_check
    mov ax, 13
    call console_write
    mov si, class_list
    mov word NL(0), 0
.list_loop:
    mov bx, [si]
    add si, 2
    test bx, bx
    jz .list_done
    cmp word NL(0), 0
    je .list_nospace
    mov ax, ' '
    call console_write
.list_nospace:
    mov word NL(0), 1
    mov ax, [bx + CD_NAME]
    mov bx, [bx + CD_NAMELEN]
    call print_bytes_raw
    jmp .list_loop
.list_done:
    mov ax, 13
    call console_write
    call new_prompt
    LEAVE 16
    ret
.member_check:
    cmp ax, 2
    jb .class_complete
    mov si, line_buf
    mov di, ax
    dec di
    mov bx, si
    add bx, di
    mov al, [bx]
    cmp al, '.'
    jne .member_complete
    mov ax, line_buf
    mov bx, di
    call tab_find_class_exact
    test ax, ax
    jz .member_complete
    mov NL(2), ax
    mov ax, 13
    call console_write
    mov di, NL(2)
    mov bx, [di + CD_SMETH]
    test bx, bx
    jz .smeth_done
.smeth_loop:
    mov ax, [bx + ME_NAME]
    test ax, ax
    jz .smeth_done
    push bx
    mov ax, ' '
    call console_write
    pop bx
    push bx
    mov ax, [bx + ME_NAME]
    mov bx, [bx + ME_LEN]
    call print_bytes_raw
    pop bx
    add bx, ME_SIZE
    jmp .smeth_loop
.smeth_done:
    mov ax, 13
    call console_write
    mov ax, '>'
    call console_write
    mov ax, line_buf
    mov bx, [line_len]
    call print_bytes_raw
    LEAVE 16
    ret
.member_complete:
    cmp word [m_tab_len], 0
    jne .sm_have_state
    mov si, line_buf
    xor di, di
    mov bx, [line_len]
.find_dot:
    cmp di, bx
    jae .class_complete
    push bx
    mov bx, si
    add bx, di
    mov al, [bx]
    pop bx
    cmp al, '.'
    je .got_dot
    inc di
    jmp .find_dot
.got_dot:
    mov ax, bx
    sub ax, di
    dec ax
    test ax, ax
    jz .class_complete
    mov NL(4), ax     ; prefix len
    mov NL(0), di     ; dot index
    xor cx, cx
.check_chars:
    cmp cx, NL(4)
    jae .chars_ok
    mov bx, di
    add bx, cx
    inc bx
    mov al, [si + bx]
    push cx
    call tab_is_name_char
    pop cx
    test ax, ax
    jz .class_complete
    inc cx
    jmp .check_chars
.chars_ok:
    mov ax, NL(0)
    mov [m_tab_dot], ax
    mov ax, NL(4)
    mov [m_tab_plen], ax
    mov ax, line_buf
    mov bx, NL(0)
    call tab_find_class_exact
    test ax, ax
    jnz .sm_got_class
    mov si, line_buf
    mov bx, NL(0)
    mov al, [si]
    cmp al, '"'
    jne .sm_num
    dec bx
    mov al, [si + bx]
    cmp al, '"'
    jne .sm_num
    mov ax, string_class
    jmp .sm_got_cls
.sm_num:
    mov al, [si]
    cmp al, '-'
    je .sm_int
    sub al, '0'
    cmp al, 9
    ja .sm_unknown
.sm_int:
    mov ax, integer16_class
.sm_got_cls:
    mov [m_tab_cls], ax
    mov word [m_tab_mode], 2
    jmp .sm_start
.sm_got_class:
    mov [m_tab_cls], ax
    mov word [m_tab_mode], 1
.sm_start:
    mov ax, NL(4)
    mov [m_tab_len], ax
    mov word [m_tab_pos], 0
.sm_have_state:
    mov ax, [m_tab_dot]
    mov NL(0), ax     ; dot index
    mov ax, [m_tab_plen]
    mov NL(4), ax     ; prefix len
    mov bx, line_buf
    add bx, NL(0)
    inc bx
    mov NL(6), bx     ; prefix ptr
    mov ax, [m_tab_pos]
    mov NL(10), ax    ; target ordinal
    mov ax, [m_tab_cls]
    mov NL(2), ax     ; class desc
    mov word NL(8), 0 ; count
    mov ax, [m_tab_mode]
    cmp ax, 3
    je .sm_unknown
    cmp ax, 1
    jne .sm_try_inst
    mov di, NL(2)
    mov ax, [di + CD_SMETH]
    mov bx, NL(6)
    mov cx, NL(4)
    mov dx, NL(10)
    mov si, bp
    sub si, 22
    call tab_scan_table
    test ax, ax
    jnz .sm_found
.sm_try_inst:
    mov di, NL(2)
    mov ax, [di + CD_IMETH]
    mov bx, NL(6)
    mov cx, NL(4)
    mov dx, NL(10)
    mov si, bp
    sub si, 22
    call tab_scan_table
    test ax, ax
    jnz .sm_found
    cmp word NL(10), 0
    je .sm_unknown
    mov word NL(8), 0
    cmp word [m_tab_mode], 1
    jne .sm_retry_inst
    mov di, NL(2)
    mov ax, [di + CD_SMETH]
    mov bx, NL(6)
    mov cx, NL(4)
    xor dx, dx
    mov si, bp
    sub si, 22
    call tab_scan_table
    test ax, ax
    jnz .sm_found
.sm_retry_inst:
    mov di, NL(2)
    mov ax, [di + CD_IMETH]
    mov bx, NL(6)
    mov cx, NL(4)
    xor dx, dx
    mov si, bp
    sub si, 22
    call tab_scan_table
    test ax, ax
    jz .sm_unknown
.sm_found:
    mov NL(12), ax
    mov ax, NL(8)
    mov [m_tab_pos], ax
    mov bx, NL(12)
    mov si, [bx + ME_NAME]
    mov cx, [bx + ME_LEN]
    mov di, line_buf
    add di, NL(0)
    inc di
    push es
    mov ax, ds
    mov es, ax
    cld
    rep movsb
    pop es
    mov byte [di], 0
    mov bx, NL(12)
    mov ax, [bx + ME_LEN]
    add ax, NL(0)
    inc ax
    mov [line_len], ax
    mov ax, NL(14)
    call tab_redraw_inline
    LEAVE 16
    ret
.sm_unknown:
    LEAVE 16
    ret
.class_complete:
    mov ax, [line_len]
    mov NL(0), ax     ; old line length
    call tab_class_count
    mov NL(2), ax     ; count
    cmp word [c_tab_len], 0
    jz .cc_first
    mov ax, [c_tab_len]
    jmp .cc_set
.cc_first:
    mov ax, NL(0)
    mov [c_tab_len], ax
    mov ax, NL(2)
    dec ax
    mov [c_tab_pos], ax
.cc_set:
    mov ax, NL(2)
    mov NL(4), ax     ; tries
.cc_try:
    mov ax, [c_tab_pos]
    inc ax
    cmp ax, NL(2)
    jb .cc_ok
    xor ax, ax
.cc_ok:
    mov [c_tab_pos], ax
    mov bx, ax
    shl bx, 1
    mov si, class_list
    add si, bx
    mov di, [si]
    test di, di
    jz .cc_done
    mov ax, [di + CD_NAMELEN]
    cmp ax, NL(0)
    jb .cc_next
    mov cx, NL(0)
    test cx, cx
    jz .cc_found
    mov si, line_buf
    xor cx, cx
.cc_cmp:
    cmp cx, NL(0)
    jae .cc_found
    push cx
    mov bx, [di + CD_NAME]
    add bx, cx
    mov al, [bx]
    call tab_fold
    mov NL(6), ax
    pop cx
    push cx
    mov bx, si
    add bx, cx
    mov al, [bx]
    call tab_fold
    pop cx
    cmp ax, NL(6)
    jne .cc_next
    inc cx
    jmp .cc_cmp
.cc_next:
    dec word NL(4)
    jnz .cc_try
    jmp .cc_done
.cc_found:
    mov ax, [di + CD_NAME]
    mov NL(6), ax
    mov cx, [di + CD_NAMELEN]
    mov si, NL(6)
    mov di, line_buf
    push es
    mov ax, ds
    mov es, ax
    cld
    rep movsb
    mov byte [di], 0
    pop es
    mov bx, line_buf
    mov ax, di
    sub ax, bx
    mov [line_len], ax
    mov ax, NL(0)
    call tab_redraw_inline
.cc_done:
    LEAVE 16
    ret
