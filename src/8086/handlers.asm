; OZone4 - 8086 core class method handlers.
; Calling convention for handlers: AX = this, BX = argc, CX = args pointer.
; Return AX = result object.

%include "defs.inc"

; ---------------------------------------------------------------
; Shared argument and string helpers.

; AX = index, BX = argc, CX = args. Returns AX = value, DX = status:
; 1 valid, 2 missing, 0 wrong type.
arg_int:
    call get_arg
    test ax, ax
    jz .missing
    call int16_value
    test dx, dx
    jz .bad
    mov dx, 1
    ret
.missing:
    xor ax, ax
    mov dx, 2
    ret
.bad:
    xor ax, ax
    xor dx, dx
    ret

; AX = index. Uses current handler arguments. Returns AX = value, DX = status.
arg_int_g:
    push bx
    push cx
    mov bx, [h_argc]
    mov cx, [h_args]
    call arg_int
    pop cx
    pop bx
    ret

; AX = index. Uses current handler arguments. Returns AX = object or 0.
arg_obj_g:
    mov bx, [h_argc]
    mov cx, [h_args]
    jmp get_arg

; AX = p1, BX = l1, CX = p2, DX = l2. Returns AX = new String object.
concat_strings:
    ENTER 8
    mov NL(0), ax
    mov NL(2), bx
    mov NL(4), cx
    mov NL(6), dx
    mov ax, bx
    add ax, dx
    call data_alloc
    push ax                 ; destination
    push es
    mov bx, ds
    mov es, bx
    mov di, ax
    mov si, NL(0)
    mov cx, NL(2)
    cld
    rep movsb
    mov si, NL(4)
    mov cx, NL(6)
    rep movsb
    pop es
    pop bx                  ; data pointer
    mov cx, NL(2)
    add cx, NL(6)
    mov ax, string_class
    call make_object_span
    LEAVE 8
    ret

; AX = value. Returns AX = 1 if outside signed 16-bit range, else 0.
range_check16:
    cmp ax, 0x8000
    jl .out
    cmp ax, 0x7fff
    jg .out
    xor ax, ax
    ret
.out:
    mov ax, 1
    ret

; AX = value. Appends decimal text to the message buffer.
append_int_msg:
    call int_to_dec
    ; AX = ptr, BX = len
    jmp msg_append_bytes

; AX = renderer, BX = x, CX = y, DX = colour. Returns AX = 0 or -1.
plot_target:
    ENTER 8
    mov NL(0), ax
    mov NL(2), bx
    mov NL(4), cx
    mov NL(6), dx
    call renderer_target
    ; AX = width, BX = height, CX = buffer or 0
    mov dx, NL(2)
    cmp dx, ax
    jae .fail
    mov dx, NL(4)
    cmp dx, bx
    jae .fail
    test cx, cx
    jz .screen
    mov di, cx              ; buffer
    mov si, ax              ; width
    mov ax, NL(4)         ; y
    mul si                  ; DX:AX = y * width
    add ax, NL(2)         ; + x
    mov bx, ax
    mov al, NL(6)
    mov [di + bx], al
    xor ax, ax
    LEAVE 8
    ret
.fail:
    mov ax, -1
    LEAVE 8
    ret
.screen:
    mov ax, NL(2)
    mov bx, NL(4)
    mov cx, NL(6)
    call gfx_plot
    LEAVE 8
    ret

; AX = renderer. Returns AX = width, BX = height, CX = pixel buffer or 0.
renderer_target:
    mov si, ax
    cmp word [si + OBJ_CLASS], imagerenderer_class
    jne .screen
    mov si, [si + OBJ_AUX]  ; Image object
    mov si, [si + OBJ_DATA]
    mov cx, [si + 4]        ; buffer
    mov bx, [si + 2]        ; height
    mov ax, [si + 0]        ; width
    ret
.screen:
    cmp word [gfx_mode], 2
    jne .checkq
    mov ax, 640
    mov bx, 480
    xor cx, cx
    ret
.checkq:
    cmp word [gfx_mode], 3
    jne .screen13
    mov ax, 256
    mov bx, 256
    xor cx, cx
    ret
.screen13:
    mov ax, 320
    mov bx, 200
    xor cx, cx
    ret

; AX = list, BX = name ptr, CX = len. Returns AX = 1 if name is in list.
method_name_exists:
    ENTER 8
    mov NL(0), ax
    mov NL(2), bx
    mov NL(4), cx
    mov si, ax
    mov di, [si + OBJ_LEN]
    shr di, 1               ; count
    mov word NL(6), 0
.loop:
    mov ax, NL(6)
    cmp ax, di
    jae .no
    mov si, NL(0)
    mov bx, [si + OBJ_DATA]
    mov ax, NL(6)
    shl ax, 1
    add bx, ax
    mov si, [bx]            ; Method object
    test si, si
    jz .next
    mov si, [si + OBJ_DATA] ; method table entry
    mov ax, [si + ME_LEN]
    cmp ax, NL(4)
    jne .next
    mov ax, [si + ME_NAME]
    mov bx, NL(2)
    mov cx, NL(4)
    call mem_eq
    test ax, ax
    jnz .yes
.next:
    inc word NL(6)
    jmp .loop
.yes:
    mov ax, 1
    LEAVE 8
    ret
.no:
    xor ax, ax
    LEAVE 8
    ret

; AX = class descriptor, BX = 0 instance / 1 static. Returns AX = ObjectList.
class_collect_methods:
    ENTER 12
    mov NL(0), ax         ; class desc
    mov NL(2), bx         ; static flag
    mov ax, 8
    call make_list
    mov NL(4), ax         ; list
.class_loop:
    mov di, NL(0)
    test di, di
    jz .done
    cmp word NL(2), 0
    jne .static_tbl
    mov si, [di + CD_IMETH]
    jmp .have_tbl
.static_tbl:
    mov si, [di + CD_SMETH]
.have_tbl:
    mov NL(6), si
    test si, si
    jz .next_class
.entry_loop:
    mov si, NL(6)
    mov ax, [si + ME_NAME]
    test ax, ax
    jz .next_class
    ; check duplicate
    mov NL(8), si
    mov ax, NL(4)
    mov bx, [si + ME_NAME]
    mov cx, [si + ME_LEN]
    call method_name_exists
    test ax, ax
    jnz .next_entry
    mov ax, NL(8)
    call make_method_obj
    mov bx, ax
    mov ax, NL(4)
    call list_add
.next_entry:
    add word NL(6), ME_SIZE
    jmp .entry_loop
.next_class:
    cmp word NL(2), 0
    jne .done
    mov di, NL(0)
    mov ax, [di + CD_PARENT]
    mov NL(0), ax
    jmp .class_loop
.done:
    mov ax, NL(4)
    LEAVE 12
    ret

; ---------------------------------------------------------------
; Generic handlers.
h_get_class:
    mov bx, ax
    mov bx, [bx + OBJ_CLASS]
    mov ax, [bx + CD_OBJ]
    ret

h_get_this:
    ret

h_remove_this:
    ret

h_not_supported:
    mov ax, txt_not_supported
    jmp make_error_z

h_object_class_tostring:
    mov bx, ax
    mov bx, [bx + OBJ_CLASS]
    mov ax, [bx + CD_NAME]
    mov bx, [bx + CD_NAMELEN]
    jmp make_string

h_empty_list:
    mov ax, 8
    jmp make_list

; ---------------------------------------------------------------
; String.
h_string_create:
    HP_N 2
    xor ax, ax
    call arg_obj_g
    test ax, ax
    jz .missing
    mov si, ax
    mov bx, [si + OBJ_CLASS]
    cmp bx, string_class
    je .is_string
    cmp bx, integer16_class
    je .is_int
    call error_arg_type
    HR_N 2
.is_string:
    mov ax, [si + OBJ_DATA]
    mov bx, [si + OBJ_LEN]
    call make_string
    HR_N 2
.is_int:
    mov ax, si
    call int16_value
    call int_to_dec
    call make_string
    HR_N 2
.missing:
    call error_arg_missing
    HR_N 2

h_string_upper:
    HP_N 2
    mov bx, [h_this]
    mov ax, [bx + OBJ_DATA]
    mov bx, [bx + OBJ_LEN]
    call make_string
    mov L(0), ax
    mov si, ax
    mov cx, [si + OBJ_LEN]
    mov bx, [si + OBJ_DATA]
    xor di, di
.loop:
    cmp di, cx
    jae .done
    mov al, [bx + di]
    cmp al, 'a'
    jb .next
    cmp al, 'z'
    ja .next
    sub al, 32
    mov [bx + di], al
.next:
    inc di
    jmp .loop
.done:
    mov ax, L(0)
    HR_N 2

h_string_lower:
    HP_N 2
    mov bx, [h_this]
    mov ax, [bx + OBJ_DATA]
    mov bx, [bx + OBJ_LEN]
    call make_string
    mov L(0), ax
    mov si, ax
    mov cx, [si + OBJ_LEN]
    mov bx, [si + OBJ_DATA]
    xor di, di
.loop:
    cmp di, cx
    jae .done
    mov al, [bx + di]
    cmp al, 'A'
    jb .next
    cmp al, 'Z'
    ja .next
    add al, 32
    mov [bx + di], al
.next:
    inc di
    jmp .loop
.done:
    mov ax, L(0)
    HR_N 2

h_string_reverse:
    HP_N 2
    mov bx, [h_this]
    mov ax, [bx + OBJ_DATA]
    mov bx, [bx + OBJ_LEN]
    call make_string
    mov L(0), ax
    mov si, ax
    mov cx, [si + OBJ_LEN]
    mov bx, [si + OBJ_DATA]
    test cx, cx
    jz .done
    xor di, di
    mov dx, cx
    dec dx
.loop:
    cmp di, dx
    jge .done
    mov al, [bx + di]
    mov si, bx
    add si, dx
    mov ah, [si]
    mov [bx + di], ah
    mov [si], al
    inc di
    dec dx
    jmp .loop
.done:
    mov ax, L(0)
    HR_N 2

h_string_length:
    HP
    mov bx, [h_this]
    mov ax, [bx + OBJ_LEN]
    call make_int16
    HR

h_string_get:
    HP
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov bx, [h_this]
    test ax, ax
    js .range
    cmp ax, [bx + OBJ_LEN]
    jae .range
    mov si, [bx + OBJ_DATA]
    add si, ax
    mov al, [si]
    xor ah, ah
    call make_int16
    HR
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR
.range:
    call error_index_range
    HR

h_string_concat:
    HP
    xor ax, ax
    call arg_obj_g
    test ax, ax
    jz .missing
    call string_value
    test dx, dx
    jz .type
    mov cx, ax              ; arg ptr
    mov dx, bx              ; arg len
    mov si, dx
    mov bx, [h_this]
    mov ax, [bx + OBJ_DATA]
    mov bx, [bx + OBJ_LEN]
    call concat_strings
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR

h_string_compare:
    HP_N 4
    xor ax, ax
    call arg_obj_g
    test ax, ax
    jz .missing
    call string_value
    test dx, dx
    jz .type
    mov L(0), ax            ; other ptr
    mov L(2), bx            ; other len
    mov si, [h_this]
    mov di, [si + OBJ_DATA] ; this ptr
    mov cx, [si + OBJ_LEN]  ; this len
    mov dx, cx
    cmp dx, L(2)
    jbe .min_ok
    mov dx, L(2)
.min_ok:
    xor bx, bx
.loop:
    cmp bx, dx
    jae .lengths
    mov si, di
    add si, bx
    mov al, [si]
    mov si, L(0)
    add si, bx
    mov ah, [si]
    cmp al, ah
    jb .less
    ja .greater
    inc bx
    jmp .loop
.lengths:
    cmp cx, L(2)
    jb .less
    ja .greater
    xor ax, ax
    jmp .ret
.less:
    mov ax, -1
    jmp .ret
.greater:
    mov ax, 1
.ret:
    call make_int16
    HR_N 4
.missing:
    call error_arg_missing
    HR_N 4
.type:
    call error_arg_type
    HR_N 4

; ---------------------------------------------------------------
; Integer16.
h_int_create:
    HP
    xor ax, ax
    call arg_obj_g
    test ax, ax
    jz .missing
    mov si, ax
    mov bx, [si + OBJ_CLASS]
    cmp bx, integer16_class
    je .is_int
    cmp bx, string_class
    je .is_string
    call error_arg_type
    HR
.is_int:
    mov ax, si
    call int16_value
    call make_int16
    HR
.is_string:
    mov ax, [si + OBJ_DATA]
    mov bx, [si + OBJ_LEN]
    call str_to_int16
    test dx, dx
    jz .type
    call make_int16
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR

h_int_add:
    HP
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov si, ax
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx]
    add ax, si
    jo .overflow
    call make_int16
    HR
.fail:
    cmp dx, 2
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
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov si, ax
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx]
    sub ax, si
    jo .overflow
    call make_int16
    HR
.fail:
    cmp dx, 2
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
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov si, ax
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx]
    imul si                 ; DX:AX = AX * SI signed
    test ax, 0x8000
    jz .pos
    cmp dx, 0xFFFF
    jne .overflow
    jmp .ok
.pos:
    test dx, dx
    jnz .overflow
.ok:
    call make_int16
    HR
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR
.overflow:
    call error_overflow
    HR

h_int_divide:
    HP_N 2
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(0), ax            ; divisor
    test ax, ax
    jz .zero
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx]
    cmp ax, 0x8000
    jne .do_div
    cmp word L(0), 0xFFFF
    je .overflow
.do_div:
    cwd
    idiv word L(0)
    call make_int16
    HR_N 2
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 2
.missing:
    call error_arg_missing
    HR_N 2
.zero:
    call error_divide_zero
    HR_N 2
.overflow:
    call error_overflow
    HR_N 2

h_int_remainder:
    HP_N 2
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(0), ax
    test ax, ax
    jz .zero
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx]
    cmp ax, 0x8000
    jne .do_div
    cmp word L(0), 0xFFFF
    jne .do_div
    xor ax, ax
    call make_int16
    HR_N 2
.do_div:
    cwd
    idiv word L(0)
    mov ax, dx
    call make_int16
    HR_N 2
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 2
.missing:
    call error_arg_missing
    HR_N 2
.zero:
    call error_divide_zero
    HR_N 2

h_int_compare:
    HP
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov si, ax
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx]
    cmp ax, si
    jl .less
    jg .greater
    xor ax, ax
    jmp .ret
.less:
    mov ax, -1
    jmp .ret
.greater:
    mov ax, 1
.ret:
    call make_int16
    HR
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR

h_int_tostring:
    HP
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx]
    call int_to_dec
    call make_string
    HR

; ---------------------------------------------------------------
; Class.
h_class_getname:
    HP
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + CD_NAME]
    mov bx, [bx + CD_NAMELEN]
    call make_string
    HR

h_class_getparent:
    HP
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov bx, [bx + CD_PARENT]
    test bx, bx
    jz .none
    mov ax, [bx + CD_OBJ]
    HR
.none:
    mov ax, [null_obj]
    HR

h_class_getsize:
    HP
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + CD_SIZE]
    call make_int16
    HR

h_class_getmethods:
    HP
    mov bx, [h_this]
    mov ax, [bx + OBJ_DATA]
    xor bx, bx
    call class_collect_methods
    HR

h_class_getsmethods:
    HP
    mov bx, [h_this]
    mov ax, [bx + OBJ_DATA]
    mov bx, 1
    call class_collect_methods
    HR

; ---------------------------------------------------------------
; Console.
h_console_print:
    HP
    mov word [tmp0], 0
    jmp console_print_common
h_console_printline:
    HP
    mov word [tmp0], 1
console_print_common:
    xor ax, ax
    call arg_obj_g
    test ax, ax
    jz .missing
    mov si, ax
    call is_array_obj
    test ax, ax
    jnz .array
    mov ax, si
    call string_value
    test dx, dx
    jz .type
    call print_bytes_raw      ; AX=ptr, BX=len
    cmp word [tmp0], 0
    je .ret_console
    mov ax, 13
    call console_write
    jmp .ret_console
.array:
    mov ax, si
    call print_result
    jmp .ret_console
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.ret_console:
    mov ax, [console_class + CD_OBJ]
    HR

h_console_readline:
    HP_N 2
    mov word L(0), 0
.loop:
    call platform_keyboard_poll
    cmp ax, KEY_NONE
    je .loop
    cmp ax, 13
    je .done
    cmp ax, 0x7f
    je .del
    cmp ax, 8
    je .del
    cmp ax, 0x20
    jb .loop
    cmp ax, 0x7e
    ja .loop
    cmp word L(0), 127
    jae .loop
    mov bx, L(0)
    add bx, readline_buf
    mov [bx], al
    inc word L(0)
    call console_write
    jmp .loop
.del:
    cmp word L(0), 0
    je .loop
    dec word L(0)
    call console_backspace
    jmp .loop
.done:
    mov ax, 13
    call console_write
    mov ax, readline_buf
    mov bx, L(0)
    call make_string
    HR_N 2

h_console_getrenderer:
    mov ax, [dev_console_renderer_obj]
    ret

; ---------------------------------------------------------------
; Error.
h_error_getmessage:
    HP
    mov bx, [h_this]
    mov ax, [bx + OBJ_DATA]
    mov bx, [bx + OBJ_LEN]
    call make_string
    HR

h_error_tostring:
    HP
    mov si, [h_this]
    mov dx, [si + OBJ_LEN]
    mov cx, [si + OBJ_DATA]
    mov ax, txt_error_prefix
    mov bx, 7
    call concat_strings
    HR

; ---------------------------------------------------------------
; Boolean, Null, Method.
h_boolean_tostring:
    HP
    mov bx, [h_this]
    cmp word [bx + OBJ_AUX], 0
    je .false
    mov ax, txt_true
    mov bx, 4
    call make_string
    HR
.false:
    mov ax, txt_false
    mov bx, 5
    call make_string
    HR

h_boolean_true:
    mov ax, [bool_true_obj]
    ret

h_boolean_false:
    mov ax, [bool_false_obj]
    ret

h_null_tostring:
    mov ax, txt_null
    mov bx, 4
    jmp make_string

h_null_value:
    mov ax, [null_obj]
    ret

h_method_getname:
    HP
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + ME_NAME]
    mov bx, [bx + ME_LEN]
    call make_string
    HR

h_method_getargs:
    mov ax, 8
    jmp make_list

; ---------------------------------------------------------------
; Array / ObjectArray.
h_array_getsize:
    HP
    mov bx, [h_this]
    mov ax, [bx + OBJ_LEN]
    shr ax, 1
    call make_int16
    HR

h_array_get:
    HP
    jmp h_array_get_common
h_array_get_common:
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov bx, [h_this]
    test ax, ax
    js .range
    mov cx, [bx + OBJ_LEN]
    shr cx, 1
    cmp ax, cx
    jae .range
    mov si, [bx + OBJ_DATA]
    shl ax, 1
    add si, ax
    mov ax, [si]
    HR
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR
.range:
    call error_index_range
    HR

h_array_set:
    HP
    jmp h_array_set_common
h_array_set_common:
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov si, ax              ; index
    mov ax, 1
    call arg_obj_g
    test ax, ax
    jz .missing
    mov di, ax              ; value
    mov bx, [h_this]
    test si, si
    js .range
    mov cx, [bx + OBJ_LEN]
    shr cx, 1
    cmp si, cx
    jae .range
    mov ax, [bx + OBJ_DATA]
    mov bx, si
    shl bx, 1
    add ax, bx
    mov bx, ax
    mov [bx], di
    mov ax, [h_this]
    HR
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR
.range:
    call error_index_range
    HR

h_array_first:
    HP
    mov bx, [h_this]
    mov cx, [bx + OBJ_LEN]
    shr cx, 1
    test cx, cx
    jz .range
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx]
    HR
.range:
    call error_index_range
    HR

h_array_last:
    HP
    mov bx, [h_this]
    mov cx, [bx + OBJ_LEN]
    shr cx, 1
    test cx, cx
    jz .range
    dec cx
    shl cx, 1
    mov bx, [bx + OBJ_DATA]
    add bx, cx
    mov ax, [bx]
    HR
.range:
    call error_index_range
    HR

h_objectarray_create:
    HP_N 2
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    test ax, ax
    js .range
    mov L(0), ax            ; count
    inc ax
    shl ax, 1
    call data_alloc
    mov si, ax              ; buffer
    mov ax, L(0)
    mov bx, 2
    mul bx                  ; DX:AX = count*2
    mov cx, ax              ; length
    mov ax, objectarray_class
    mov bx, si
    call make_object_span
    mov bx, ax
    mov ax, L(0)
    mov [bx + OBJ_AUX], ax
    mov ax, bx
    HR_N 2
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 2
.missing:
    call error_arg_missing
    HR_N 2
.range:
    call error_index_range
    HR_N 2

; ---------------------------------------------------------------
; List and ObjectList.
h_list_getsize:
    HP
    mov bx, [h_this]
    mov ax, [bx + OBJ_LEN]
    shr ax, 1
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
    xor ax, ax
    call arg_obj_g
    test ax, ax
    jz .missing
    mov bx, ax
    mov ax, [h_this]
    call list_add
    HR
.missing:
    call error_arg_missing
    HR

h_list_remove:
    HP_N 4
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(0), ax            ; index
    mov si, [h_this]
    mov L(2), si
    test ax, ax
    js .range
    mov cx, [si + OBJ_LEN]
    shr cx, 1
    cmp ax, cx
    jae .range
    mov bx, [si + OBJ_DATA]
    mov si, ax
    shl si, 1
    mov dx, cx
    dec dx
    shl dx, 1
.shift:
    cmp si, dx
    jae .shifted
    mov ax, [bx + si + 2]
    mov [bx + si], ax
    add si, 2
    jmp .shift
.shifted:
    dec cx
    shl cx, 1
    mov si, L(2)
    mov [si + OBJ_LEN], cx
    mov ax, si
    HR_N 4
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 4
.missing:
    call error_arg_missing
    HR_N 4
.range:
    call error_index_range
    HR_N 4

h_list_getcapacity:
    HP
    mov bx, [h_this]
    mov ax, [bx + OBJ_AUX]
    call make_int16
    HR

h_list_first:
    jmp h_array_first
h_list_last:
    jmp h_array_last

h_list_create:
    HP_N 2
    cmp word [h_argc], 0
    je .default
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    test ax, ax
    js .type
    mov L(0), ax
    call make_list
    HR_N 2
.default:
    mov ax, 8
    call make_list
    HR_N 2
.fail:
    cmp dx, 2
    je .default
.type:
    call error_arg_type
    HR_N 2

; ---------------------------------------------------------------
; ByteArray.
h_bytearray_create:
    HP_N 2
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    test ax, ax
    js .range
    mov L(0), ax
    call data_alloc
    mov bx, ax
    mov cx, L(0)
    mov ax, bytearray_class
    call make_object_span
    HR_N 2
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 2
.missing:
    call error_arg_missing
    HR_N 2
.range:
    call error_index_range
    HR_N 2

h_bytearray_getsize:
    HP
    mov bx, [h_this]
    mov ax, [bx + OBJ_LEN]
    call make_int16
    HR

h_bytearray_first:
    HP
    mov bx, [h_this]
    cmp word [bx + OBJ_LEN], 0
    je .range
    mov bx, [bx + OBJ_DATA]
    mov al, [bx]
    xor ah, ah
    call make_int16
    HR
.range:
    call error_index_range
    HR

h_bytearray_last:
    HP
    mov bx, [h_this]
    mov cx, [bx + OBJ_LEN]
    test cx, cx
    jz .range
    dec cx
    mov bx, [bx + OBJ_DATA]
    add bx, cx
    mov al, [bx]
    xor ah, ah
    call make_int16
    HR
.range:
    call error_index_range
    HR

h_bytearray_get:
    HP_N 2
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(0), ax
    mov bx, [h_this]
    cmp ax, [bx + OBJ_LEN]
    jae .range
    mov si, [bx + OBJ_DATA]
    add si, ax
    mov al, [si]
    xor ah, ah
    call make_int16
    HR_N 2
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 2
.missing:
    call error_arg_missing
    HR_N 2
.range:
    call error_index_range
    HR_N 2

h_bytearray_set:
    HP_N 4
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(0), ax
    mov ax, 1
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(2), ax
    mov bx, [h_this]
    mov ax, L(0)
    cmp ax, [bx + OBJ_LEN]
    jae .range
    mov si, [bx + OBJ_DATA]
    add si, ax
    mov al, L(2)
    mov [si], al
    mov ax, [h_this]
    HR_N 4
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 4
.missing:
    call error_arg_missing
    HR_N 4
.range:
    call error_index_range
    HR_N 4

; Array/List/ByteArray ToString: "[a, b, c]".
h_array_tostring:
    HP_N 20
    mov ax, 2048
    call data_alloc
    mov L(0), ax            ; out buffer
    mov bx, ax
    mov byte [bx], '['
    mov word L(2), 1        ; out length
    mov bx, [h_this]
    cmp word [bx + OBJ_CLASS], bytearray_class
    jne .objects
    mov ax, [bx + OBJ_DATA]
    mov L(4), ax            ; data ptr
    mov ax, [bx + OBJ_LEN]
    mov L(6), ax            ; count
    mov word L(8), 0        ; index
.byte_loop:
    mov ax, L(8)
    cmp ax, L(6)
    jae .close
    test ax, ax
    jz .byte_nosep
    call .append_sep
.byte_nosep:
    mov bx, L(4)
    add bx, L(8)
    mov al, [bx]
    xor ah, ah
    call int_to_dec
    mov L(10), ax           ; dec ptr
    mov L(12), bx           ; dec len
    call .append_dec
    inc word L(8)
    jmp .byte_loop
.objects:
    mov ax, [bx + OBJ_DATA]
    mov L(4), ax
    mov ax, [bx + OBJ_LEN]
    shr ax, 1
    mov L(6), ax
    mov word L(8), 0
.obj_loop:
    mov ax, L(8)
    cmp ax, L(6)
    jae .close
    test ax, ax
    jz .obj_nosep
    call .append_sep
.obj_nosep:
    mov bx, L(4)
    mov ax, L(8)
    shl ax, 1
    add bx, ax
    mov ax, [bx]
    test ax, ax
    jnz .have_elem
    mov ax, [null_obj]
.have_elem:
    mov L(14), ax           ; element object
    mov si, ax
    mov bx, [si + OBJ_CLASS]
    cmp bx, string_class
    jne .object_elem
    call .append_quote
    mov bx, L(14)
    mov ax, [bx + OBJ_DATA]
    mov L(10), ax
    mov ax, [bx + OBJ_LEN]
    mov L(12), ax
    call .append_dec
    call .append_quote
    jmp .obj_next
.object_elem:
    mov ax, L(14)
    call call_tostring
    mov bx, ax
    mov ax, [bx + OBJ_DATA]
    mov L(10), ax
    mov ax, [bx + OBJ_LEN]
    mov L(12), ax
    call .append_dec
.obj_next:
    inc word L(8)
    jmp .obj_loop
.close:
    mov bx, L(0)
    mov di, L(2)
    add bx, di
    mov byte [bx], ']'
    inc di
    mov L(2), di
    mov ax, L(0)
    mov bx, di
    call make_string
    HR_N 20

; Local helpers (call/ret near, share h_array_tostring frame via bp).
.append_sep:
    mov bx, L(0)
    mov di, L(2)
    add bx, di
    mov byte [bx], ','
    inc di
    mov byte [bx + 1], ' '
    inc di
    mov L(2), di
    ret
.append_quote:
    mov bx, L(0)
    mov di, L(2)
    add bx, di
    mov byte [bx], '"'
    inc di
    mov L(2), di
    ret
.append_dec:
    ; L(10)=ptr, L(12)=len
    mov cx, L(12)
    test cx, cx
    jz .done
    mov bx, L(0)
    mov di, L(2)
    add bx, di
    mov si, L(10)
.copy:
    mov al, [si]
    mov [bx], al
    inc si
    inc bx
    inc di
    dec cx
    jnz .copy
    mov L(2), di
.done:
    ret

; ---------------------------------------------------------------
; Device.
h_device_getname:
    HP
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + 0]
    mov bx, [bx + 2]
    call make_string
    HR

h_device_getkind:
    HP
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + 4]
    mov bx, [bx + 6]
    call make_string
    HR

h_device_tostring:
    jmp h_device_getname

; Storage devices.
h_storage_getremovable:
    mov ax, [bool_true_obj]
    ret
h_storage_getblocksize:
    mov ax, 512
    jmp make_int16
h_storage_readblock:
    mov ax, txt_no_sd
    jmp make_error_z
h_storage_writeblock:
    mov ax, txt_no_sd
    jmp make_error_z
h_storage_getpartitions:
    mov ax, 8
    jmp make_list
h_storage_getfilesystem:
    mov ax, txt_no_fs
    jmp make_error_z

h_clock_ticks:
    call platform_ticks
    jmp make_int16

; ---------------------------------------------------------------
; System.
h_system_shutdown:
    HP
    call platform_shutdown
    mov ax, txt_not_supported
    call make_error_z
    HR

h_system_reset:
    HP
    call platform_reset
    mov ax, txt_not_supported
    call make_error_z
    HR

h_system_getplatform:
    mov ax, txt_platform
    mov bx, 7
    jmp make_string

h_system_getavailablememory:
    mov ax, CELLEND
    sub ax, [cell_heap]
    mov bx, DATAEND
    sub bx, [data_heap]
    add ax, bx
    cmp ax, 32767
    jbe .ok
    mov ax, 32767
.ok:
    jmp make_int16

h_system_getdevices:
    xor ax, ax
    xor bx, bx
    jmp build_device_list

h_system_getprocessors:
    HP_N 2
    mov ax, 8
    call make_list
    mov L(0), ax
    mov word L(2), 0
.loop:
    cmp word L(2), 4
    jae .done
    mov ax, L(2)
    call make_processor_obj
    mov bx, ax
    mov ax, L(0)
    call list_add
    inc word L(2)
    jmp .loop
.done:
    mov ax, L(0)
    HR_N 2

h_processor_getindex:
    mov bx, ax
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx]
    jmp make_int16

h_processor_tostring:
    mov ax, txt_processor_name
    mov bx, 8
    jmp make_string

h_system_getconsole:
    mov ax, kd_console
    mov bx, 7
    jmp build_device_list
h_system_getkeyboard:
    mov ax, kd_keyboard
    mov bx, 8
    jmp build_device_list
h_system_getclock:
    mov ax, kd_clock_k
    mov bx, 5
    jmp build_device_list
h_system_getstorage:
    mov ax, kd_storage
    mov bx, 7
    jmp build_device_list
h_system_getgraphics:
    mov ax, kd_graphics
    mov bx, 8
    jmp build_device_list
h_system_getaudio:
    mov ax, kd_audio
    mov bx, 5
    jmp build_device_list
h_system_getnetwork:
    mov ax, kd_network
    mov bx, 7
    jmp build_device_list
