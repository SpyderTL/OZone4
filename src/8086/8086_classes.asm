; OZone4 - 8086 graphics classes: GraphicsDevice, DisplayMode, Image,
; Renderer and drawing methods.

%include "defs.inc"

; AX = index, BX = width, CX = height, DX = colors.
; Returns AX = new DisplayMode object.
make_display_mode:
    ENTER 8
    mov NL(0), ax
    mov NL(2), bx
    mov NL(4), cx
    mov NL(6), dx
    mov ax, 8
    call data_alloc
    mov di, ax
    mov ax, NL(0)
    mov [di + 0], ax
    mov ax, NL(2)
    mov [di + 2], ax
    mov ax, NL(4)
    mov [di + 4], ax
    mov ax, NL(6)
    mov [di + 6], ax
    mov bx, di
    mov cx, 8
    mov ax, displaymode_class
    call make_object_span
    LEAVE 8
    ret

; ---------------------------------------------------------------
; GraphicsDevice.
h_gfx_enable:
    HP
    call gfx_enable
    mov ax, [h_this]
    HR

h_gfx_disable:
    HP
    call gfx_disable
    mov ax, [h_this]
    HR

h_bochs_enable:
    HP
    call msg_clear
    mov ax, txt_bochs_unavailable
    call msg_append_z
    call msg_finish
    HR

h_bochs_getmodes:
    mov ax, [null_obj]
    ret

h_gfx_getrenderer:
    mov ax, [dev_gfx_renderer_obj]
    ret

h_gfx_clear:
    HP_N 2
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(0), ax
    call gfx_clear
    mov ax, [h_this]
    HR_N 2
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 2
.missing:
    call error_arg_missing
    HR_N 2

h_gfx_setpixel:
    HP_N 8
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
    mov ax, 2
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(4), ax
    cmp word [gfx_mode], 2
    je .b640
    cmp word [gfx_mode], 3
    je .b256
    cmp word L(0), 320
    jae .range
    cmp word L(2), 200
    jae .range
    jmp .draw
.b640:
    cmp word L(0), 640
    jae .range
    cmp word L(2), 480
    jae .range
    jmp .draw
.b256:
    cmp word L(0), 256
    jae .range
    cmp word L(2), 256
    jae .range
.draw:
    mov ax, L(0)
    mov bx, L(2)
    mov cx, L(4)
    call gfx_plot
    mov ax, [h_this]
    HR_N 8
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 8
.missing:
    call error_arg_missing
    HR_N 8
.range:
    call error_index_range
    HR_N 8

h_gfx_getmodes:
    HP_N 2
    mov ax, 8
    call make_list
    mov L(0), ax
    xor ax, ax
    mov bx, 320
    mov cx, 200
    mov dx, 256
    call make_display_mode
    mov bx, ax
    mov ax, L(0)
    call list_add
    mov ax, 1
    mov bx, 640
    mov cx, 480
    mov dx, 16
    call make_display_mode
    mov bx, ax
    mov ax, L(0)
    call list_add
    mov ax, 2
    mov bx, 256
    mov cx, 256
    mov dx, 256
    call make_display_mode
    mov bx, ax
    mov ax, L(0)
    call list_add
    mov ax, L(0)
    HR_N 2

h_gfx_setmode:
    HP_N 12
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
    mov ax, 2
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(4), ax
    cmp word L(0), 320
    jne .try12
    cmp word L(2), 200
    jne .bad
    cmp word L(4), 256
    jne .bad
    call gfx_enable
    mov ax, [h_this]
    HR_N 12
.try12:
    cmp word L(0), 640
    jne .tryq
    cmp word L(2), 480
    jne .bad
    cmp word L(4), 16
    jne .bad
    call gfx_enter_mode12
    mov ax, [h_this]
    HR_N 12
.tryq:
    cmp word L(0), 256
    jne .bad
    cmp word L(2), 256
    jne .bad
    cmp word L(4), 256
    jne .bad
    call gfx_enter_modeq
    mov ax, [h_this]
    HR_N 12
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 12
.missing:
    call error_arg_missing
    HR_N 12
.bad:
    call msg_clear
    mov ax, txt_gfx_mode_1
    call msg_append_z
    mov ax, L(0)
    call append_int_msg
    mov ax, txt_x
    call msg_append_z
    mov ax, L(2)
    call append_int_msg
    mov ax, txt_gfx_mode_3
    call msg_append_z
    mov ax, L(4)
    call append_int_msg
    mov ax, txt_gfx_mode_4
    call msg_append_z
    call msg_finish
    HR_N 12

; ---------------------------------------------------------------
; DisplayMode.
h_dm_getindex:
    HP
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + 0]
    call make_int16
    HR
h_dm_getwidth:
    HP
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + 2]
    call make_int16
    HR
h_dm_getheight:
    HP
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + 4]
    call make_int16
    HR
h_dm_getcolors:
    HP
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + 6]
    call make_int16
    HR
h_dm_tostring:
    HP
    call msg_clear
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + 2]
    call append_int_msg
    mov ax, txt_x
    call msg_append_z
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + 4]
    call append_int_msg
    mov ax, txt_comma_space
    call msg_append_z
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + 6]
    call append_int_msg
    mov ax, txt_mode_suffix
    call msg_append_z
    mov ax, msg_buf
    mov bx, [msg_len]
    call make_string
    HR

; ---------------------------------------------------------------
; Image.
h_image_create:
    HP_N 12
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(0), ax            ; width
    mov ax, 1
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(2), ax            ; height
    test ax, ax
    js .type
    cmp word L(0), 0
    jl .type
    cmp word L(0), 1024
    ja .type
    cmp word L(2), 1024
    ja .type
    mov ax, L(0)
    mov bx, L(2)
    mul bx                  ; DX:AX
    test dx, dx
    jnz .oom
    mov L(4), ax            ; pixel count
    test ax, ax
    jnz .alloc
    mov word L(4), 8
.alloc:
    mov ax, 6
    call data_alloc
    mov L(6), ax            ; image data
    mov ax, L(4)
    call data_alloc
    mov bx, L(6)
    mov [bx + 4], ax
    mov ax, L(0)
    mov [bx + 0], ax
    mov ax, L(2)
    mov [bx + 2], ax
    mov ax, image_class
    mov bx, L(6)
    mov cx, 6
    call make_object_span
    HR_N 12
.fail:
    cmp dx, 2
    je .missing
.type:
    call error_arg_type
    HR_N 12
.missing:
    call error_arg_missing
    HR_N 12
.oom:
    call error_out_of_memory
    HR_N 12

h_image_getwidth:
    HP
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + 0]
    call make_int16
    HR
h_image_getheight:
    HP
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + 2]
    call make_int16
    HR
h_image_getrenderer:
    HP
    mov ax, imagerenderer_class
    call obj_new
    mov bx, ax
    mov cx, [h_this]
    mov [bx + OBJ_AUX], cx
    mov ax, bx
    HR
h_image_tostring:
    HP
    call msg_clear
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + 0]
    call append_int_msg
    mov ax, txt_x
    call msg_append_z
    mov bx, [h_this]
    mov bx, [bx + OBJ_DATA]
    mov ax, [bx + 2]
    call append_int_msg
    mov ax, txt_img_suffix
    call msg_append_z
    mov ax, msg_buf
    mov bx, [msg_len]
    call make_string
    HR

; ---------------------------------------------------------------
; Renderer.
h_rend_setpixel:
    HP_N 8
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
    mov ax, 2
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(4), ax
    mov ax, [h_this]
    mov bx, L(0)
    mov cx, L(2)
    mov dx, L(4)
    call plot_target
    cmp ax, -1
    je .range
    mov ax, [h_this]
    HR_N 8
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 8
.missing:
    call error_arg_missing
    HR_N 8
.range:
    call error_index_range
    HR_N 8

h_rend_drawline:
    HP_N 20
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(0), ax            ; x0
    mov ax, 1
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(2), ax            ; y0
    mov ax, 2
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(4), ax            ; x1
    mov ax, 3
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(6), ax            ; y1
    mov ax, 4
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(8), ax            ; color
    mov ax, [h_this]
    call renderer_target
    mov si, ax              ; width
    mov di, bx              ; height
    mov cx, L(0)
    cmp cx, si
    jae .range
    mov cx, L(2)
    cmp cx, di
    jae .range
    mov cx, L(4)
    cmp cx, si
    jae .range
    mov cx, L(6)
    cmp cx, di
    jae .range
    ; dx = abs(x1 - x0)
    mov ax, L(4)
    sub ax, L(0)
    jns .dx_ok
    neg ax
.dx_ok:
    mov L(10), ax
    mov word L(14), 1       ; sx
    mov ax, L(0)
    cmp ax, L(4)
    jl .sx_ok
    mov word L(14), -1
.sx_ok:
    ; dy = -abs(y1 - y0)
    mov ax, L(6)
    sub ax, L(2)
    jns .dy_ok
    neg ax
.dy_ok:
    neg ax
    mov L(12), ax
    mov word L(16), 1       ; sy
    mov ax, L(2)
    cmp ax, L(6)
    jl .sy_ok
    mov word L(16), -1
.sy_ok:
    mov ax, L(10)
    add ax, L(12)
    mov L(18), ax           ; err
    mov si, L(0)
    mov di, L(2)
.loop:
    mov ax, [h_this]
    mov bx, si
    mov cx, di
    mov dx, L(8)
    call plot_target
    cmp si, L(4)
    jne .step
    cmp di, L(6)
    je .ok
.step:
    mov ax, L(18)
    add ax, ax
    mov bx, ax              ; e2
    cmp bx, L(12)
    jl .check2
    mov ax, L(18)
    add ax, L(12)
    mov L(18), ax
    add si, L(14)
.check2:
    cmp bx, L(10)
    jg .loop
    mov ax, L(18)
    add ax, L(10)
    mov L(18), ax
    add di, L(16)
    jmp .loop
.ok:
    mov ax, [h_this]
    HR_N 20
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 20
.missing:
    call error_arg_missing
    HR_N 20
.range:
    call error_index_range
    HR_N 20

h_rend_drawhline:
    HP_N 8
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(0), ax            ; x
    mov ax, 1
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(2), ax            ; y
    mov ax, 2
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(4), ax            ; length
    mov ax, 3
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(6), ax            ; color
    cmp word L(4), 0
    jl .range
    mov ax, [h_this]
    call renderer_target
    mov cx, L(0)
    cmp cx, ax
    jae .range
    mov cx, L(2)
    cmp cx, bx
    jae .range
    mov cx, L(0)
    add cx, L(4)
    jc .range
    cmp cx, ax
    ja .range
    mov si, L(0)
    mov di, L(4)
.loop:
    test di, di
    jz .ok
    mov ax, [h_this]
    mov bx, si
    mov cx, L(2)
    mov dx, L(6)
    call plot_target
    inc si
    dec di
    jmp .loop
.ok:
    mov ax, [h_this]
    HR_N 8
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 8
.missing:
    call error_arg_missing
    HR_N 8
.range:
    call error_index_range
    HR_N 8

h_rend_drawvline:
    HP_N 8
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(0), ax            ; x
    mov ax, 1
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(2), ax            ; y
    mov ax, 2
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(4), ax            ; length
    mov ax, 3
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(6), ax            ; color
    cmp word L(4), 0
    jl .range
    mov ax, [h_this]
    call renderer_target
    mov cx, L(0)
    cmp cx, ax
    jae .range
    mov cx, L(2)
    cmp cx, bx
    jae .range
    mov cx, L(2)
    add cx, L(4)
    jc .range
    cmp cx, bx
    ja .range
    mov si, L(2)
    mov di, L(4)
.loop:
    test di, di
    jz .ok
    mov ax, [h_this]
    mov bx, L(0)
    mov cx, si
    mov dx, L(6)
    call plot_target
    inc si
    dec di
    jmp .loop
.ok:
    mov ax, [h_this]
    HR_N 8
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 8
.missing:
    call error_arg_missing
    HR_N 8
.range:
    call error_index_range
    HR_N 8

h_rend_drawrect:
    HP_N 12
    xor ax, ax
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(0), ax            ; x
    mov ax, 1
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(2), ax            ; y
    mov ax, 2
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(4), ax            ; width
    mov ax, 3
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(6), ax            ; height
    mov ax, 4
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(8), ax            ; color
    cmp word L(4), 0
    jl .range
    cmp word L(6), 0
    jl .range
    mov ax, [h_this]
    call renderer_target
    mov cx, L(0)
    cmp cx, ax
    jae .range
    mov cx, L(2)
    cmp cx, bx
    jae .range
    mov cx, L(0)
    add cx, L(4)
    jc .range
    cmp cx, ax
    ja .range
    mov cx, L(2)
    add cx, L(6)
    jc .range
    cmp cx, bx
    ja .range
    cmp word L(4), 0
    je .ok
    cmp word L(6), 0
    je .ok
    xor di, di
.top_bottom:
    cmp di, L(4)
    jae .sides_start
    mov bx, L(0)
    add bx, di
    mov ax, [h_this]
    mov cx, L(2)
    mov dx, L(8)
    call plot_target
    mov bx, L(0)
    add bx, di
    mov ax, [h_this]
    mov cx, L(2)
    add cx, L(6)
    dec cx
    mov dx, L(8)
    call plot_target
    inc di
    jmp .top_bottom
.sides_start:
    xor di, di
.sides:
    cmp di, L(6)
    jae .ok
    mov ax, [h_this]
    mov bx, L(0)
    mov cx, L(2)
    add cx, di
    mov dx, L(8)
    call plot_target
    mov ax, [h_this]
    mov bx, L(0)
    add bx, L(4)
    dec bx
    mov cx, L(2)
    add cx, di
    mov dx, L(8)
    call plot_target
    inc di
    jmp .sides
.ok:
    mov ax, [h_this]
    HR_N 12
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 12
.missing:
    call error_arg_missing
    HR_N 12
.range:
    call error_index_range
    HR_N 12

h_rend_fillrect:
    HP_N 12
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
    mov ax, 2
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(4), ax
    mov ax, 3
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(6), ax
    mov ax, 4
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(8), ax
    cmp word L(4), 0
    jl .range
    cmp word L(6), 0
    jl .range
    mov ax, [h_this]
    call renderer_target
    mov cx, L(0)
    cmp cx, ax
    jae .range
    mov cx, L(2)
    cmp cx, bx
    jae .range
    mov cx, L(0)
    add cx, L(4)
    jc .range
    cmp cx, ax
    ja .range
    mov cx, L(2)
    add cx, L(6)
    jc .range
    cmp cx, bx
    ja .range
    xor di, di
.sy:
    cmp di, L(6)
    jae .ok
    xor si, si
.sx:
    cmp si, L(4)
    jae .next_sy
    mov ax, [h_this]
    mov bx, L(0)
    add bx, si
    mov cx, L(2)
    add cx, di
    mov dx, L(8)
    call plot_target
    inc si
    jmp .sx
.next_sy:
    inc di
    jmp .sy
.ok:
    mov ax, [h_this]
    HR_N 12
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 12
.missing:
    call error_arg_missing
    HR_N 12
.range:
    call error_index_range
    HR_N 12

h_rend_drawimage:
    HP_N 26
    xor ax, ax
    call arg_obj_g
    test ax, ax
    jz .missing
    mov L(0), ax            ; image object
    mov si, ax
    cmp word [si + OBJ_CLASS], image_class
    jne .type
    mov ax, 1
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(8), ax            ; dest x
    mov ax, 2
    call arg_int_g
    cmp dx, 1
    jne .fail
    mov L(10), ax           ; dest y
    mov si, L(0)
    mov si, [si + OBJ_DATA]
    mov ax, [si + 0]
    mov L(2), ax            ; width
    mov ax, [si + 2]
    mov L(4), ax            ; height
    mov ax, [si + 4]
    mov L(6), ax            ; buffer
    mov ax, [h_this]
    call renderer_target
    mov L(12), ax           ; target width
    mov L(14), bx           ; target height
    mov word L(16), 0       ; sy
.sy:
    mov ax, L(16)
    cmp ax, L(4)
    jae .ok
    mov word L(18), 0       ; sx
.sx:
    mov ax, L(18)
    cmp ax, L(2)
    jae .next_sy
    ; dest x = L8 + sx, dest y = L10 + sy
    mov ax, L(8)
    add ax, L(18)
    mov L(22), ax
    test ax, ax
    js .next_sx
    cmp ax, L(12)
    jae .next_sx
    mov ax, L(10)
    add ax, L(16)
    mov L(24), ax
    test ax, ax
    js .next_sx
    cmp ax, L(14)
    jae .next_sx
    ; color = buffer[sy * width + sx]
    mov ax, L(16)
    mov bx, L(2)
    mul bx
    add ax, L(18)
    mov bx, L(6)
    add bx, ax
    mov al, [bx]
    xor ah, ah
    mov dx, ax
    mov ax, [h_this]
    mov bx, L(22)
    mov cx, L(24)
    call plot_target
.next_sx:
    inc word L(18)
    jmp .sx
.next_sy:
    inc word L(16)
    jmp .sy
.ok:
    mov ax, [h_this]
    HR_N 26
.fail:
    cmp dx, 2
    je .missing
    call error_arg_type
    HR_N 26
.missing:
    call error_arg_missing
    HR_N 26
.type:
    call error_arg_type
    HR_N 26
