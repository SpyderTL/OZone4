; OZone4 - x86 (32-bit) specific classes: graphics device, display modes,
; renderers and images.

%include "defs.inc"


; eax = value.  Appends decimal text to the message buffer.
append_int_msg:
    call int_to_dec
    jmp msg_append_bytes

; eax = renderer, edx = x, ecx = y, ebx = colour.  Returns eax = 0 or -1.
plot_target:
    PROLOG
    sub esp, 20
    mov [esp + 0], eax      ; renderer
    mov [esp + 4], edx      ; x
    mov [esp + 8], ecx      ; y
    mov [esp + 12], ebx     ; colour
    call renderer_target
    mov [esp + 16], eax     ; width
    cmp dword [esp + 4], eax
    jae .fail
    cmp dword [esp + 8], edx
    jae .fail
    test ecx, ecx
    jz .screen
    ; Image target: ecx = pixel buffer.
    mov eax, [esp + 8]
    imul eax, [esp + 16]
    add eax, [esp + 4]
    mov edx, [esp + 12]
    mov [ecx + eax], dl
    xor eax, eax
    add esp, 20
    EPILOG
.screen:
    mov eax, [esp + 4]
    mov edx, [esp + 8]
    mov ecx, [esp + 12]
    call gfx_plot
    add esp, 20
    EPILOG
.fail:
    mov eax, -1
    add esp, 20
    EPILOG

; eax = renderer.  Returns eax = width, edx = height, ecx = pixel buffer or 0.
renderer_target:
    mov ecx, [eax + OBJ_CLASS]
    cmp ecx, imagerenderer_class
    jne .screen
    mov eax, [eax + OBJ_AUX] ; image object
    mov eax, [eax + OBJ_DATA]
    mov ecx, [eax + 8]      ; pixel buffer
    mov edx, [eax + 4]      ; height
    mov eax, [eax + 0]      ; width
    ret
.screen:
    cmp dword [gfx_mode], 2
    jne .checkq
    mov eax, 640
    mov edx, 480
    xor ecx, ecx
    ret
.checkq:
    cmp dword [gfx_mode], 3
    jne .checkbochs
    mov eax, 256
    mov edx, 256
    xor ecx, ecx
    ret
.checkbochs:
    cmp dword [gfx_mode], 4
    jne .screen13
    mov eax, [bochs_w]
    mov edx, [bochs_h]
    xor ecx, ecx
    ret
.screen13:
    mov eax, 320
    mov edx, 200
    xor ecx, ecx
    ret

; ---------------------------------------------------------------
; GraphicsDevice.
h_gfx_enable:
    HP
    call gfx_enable
    mov eax, esi
    HR

h_gfx_disable:
    HP
    call gfx_disable
    mov eax, esi
    HR

h_bochs_enable:
    HP
    call bochs_gfx_enable
    test eax, eax
    js .fail
    mov eax, esi
    HR
.fail:
    call msg_clear
    mov eax, txt_bochs_unavailable
    call msg_append_z
    call msg_finish
    HR

h_bochs_getmodes:
    mov eax, [null_obj]
    ret

h_gfx_clear:
    HP
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    call gfx_clear
    mov eax, esi
    HR
.fail:
    cmp edx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR

h_gfx_setpixel:
    HP_N 16
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 0], eax      ; x
    mov eax, 1
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 4], eax      ; y
    mov eax, 2
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 8], eax      ; colour
    cmp dword [gfx_mode], 2
    jne .boundq
    cmp dword [esp + 0], 640
    jae .range
    cmp dword [esp + 4], 480
    jae .range
    jmp .draw
.boundq:
    cmp dword [gfx_mode], 3
    jne .boundbochs
    cmp dword [esp + 0], 256
    jae .range
    cmp dword [esp + 4], 256
    jae .range
    jmp .draw
.boundbochs:
    cmp dword [gfx_mode], 4
    jne .bound13
    mov eax, [esp + 0]
    cmp eax, [bochs_w]
    jae .range
    mov eax, [esp + 4]
    cmp eax, [bochs_h]
    jae .range
    jmp .draw
.bound13:
    cmp dword [esp + 0], 320
    jae .range
    cmp dword [esp + 4], 200
    jae .range
.draw:
    mov eax, [esp + 0]
    mov edx, [esp + 4]
    mov ecx, [esp + 8]
    call gfx_plot
    mov eax, esi
    HR_N 16
.fail:
    cmp edx, 2
    je .missing
    add esp, 16
    call error_arg_type
    EPILOG
.missing:
    add esp, 16
    call error_arg_missing
    EPILOG
.range:
    add esp, 16
    call error_index_range
    EPILOG

h_gfx_getrenderer:
    mov eax, [dev_gfx_renderer_obj]
    ret

; Add one DisplayMode object to list eax (index edx, width ecx, height ebx,
; colours on stack [esp+4]).  Returns nothing useful.
make_displaymode:
    PROLOG
    sub esp, 16
    mov [esp + 0], eax      ; list
    mov [esp + 4], edx      ; index
    mov [esp + 8], ecx      ; width
    mov [esp + 12], ebx     ; height
    ; colours was at entry [esp+4]; now at [esp+16+16+4] = [esp+36]
    mov eax, [esp + 36]
    push eax
    mov eax, 16
    call data_alloc
    pop edx                 ; colour count
    mov ecx, [esp + 4]
    mov [eax + 0], ecx
    mov ecx, [esp + 8]
    mov [eax + 4], ecx
    mov ecx, [esp + 12]
    mov [eax + 8], ecx
    mov [eax + 12], edx
    mov edx, eax
    mov eax, displaymode_class
    mov ecx, 16
    call make_object_span
    mov edx, eax
    mov eax, [esp + 0]
    call list_add
    add esp, 16
    EPILOG

h_gfx_getmodes:
    HP
    mov eax, 8
    call make_list
    mov esi, eax            ; list (this no longer needed)
    xor edx, edx
    mov ecx, 320
    mov ebx, 200
    push 256
    mov eax, esi
    call make_displaymode
    add esp, 4
    mov eax, esi
    mov edx, 1
    mov ecx, 640
    mov ebx, 480
    push 16
    call make_displaymode
    add esp, 4
    mov eax, esi
    mov edx, 2
    mov ecx, 256
    mov ebx, 256
    push 256
    call make_displaymode
    add esp, 4
    mov eax, esi
    HR

h_gfx_setmode:
    HP_N 16
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 0], eax      ; width
    mov eax, 1
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 4], eax      ; height
    mov eax, 2
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 8], eax      ; colors
    cmp dword [esp + 0], 320
    jne .try12
    cmp dword [esp + 4], 200
    jne .bad
    cmp dword [esp + 8], 256
    jne .bad
    call gfx_enable
    mov eax, esi
    HR_N 16
.try12:
    cmp dword [esp + 0], 640
    jne .tryq
    cmp dword [esp + 4], 480
    jne .bad
    cmp dword [esp + 8], 16
    jne .bad
    call gfx_enter_mode12
    mov eax, esi
    HR_N 16
.tryq:
    cmp dword [esp + 0], 256
    jne .bad
    cmp dword [esp + 4], 256
    jne .bad
    cmp dword [esp + 8], 256
    jne .bad
    call gfx_enter_modeq
    mov eax, esi
    HR_N 16
.fail:
    cmp edx, 2
    je .missing
    add esp, 16
    call error_arg_type
    EPILOG
.missing:
    add esp, 16
    call error_arg_missing
    EPILOG
.bad:
    call msg_clear
    mov eax, txt_gfx_mode_1
    call msg_append_z
    mov eax, [esp + 0]
    call append_int_msg
    mov eax, txt_x
    call msg_append_z
    mov eax, [esp + 4]
    call append_int_msg
    mov eax, txt_gfx_mode_3
    call msg_append_z
    mov eax, [esp + 8]
    call append_int_msg
    mov eax, txt_gfx_mode_4
    call msg_append_z
    call msg_finish
    HR_N 16

; ---------------------------------------------------------------
; DisplayMode.
h_dm_getindex:
    HP
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax + 0]
    call make_int16
    HR
h_dm_getwidth:
    HP
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax + 4]
    call make_int16
    HR
h_dm_getheight:
    HP
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax + 8]
    call make_int16
    HR
h_dm_getcolors:
    HP
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax + 12]
    call make_int16
    HR
h_dm_tostring:
    HP
    call msg_clear
    mov ebx, [esi + OBJ_DATA]
    mov eax, [ebx + 4]
    call append_int_msg
    mov eax, txt_x
    call msg_append_z
    mov eax, [ebx + 8]
    call append_int_msg
    mov eax, txt_comma_space
    call msg_append_z
    mov eax, [ebx + 12]
    call append_int_msg
    mov eax, txt_mode_suffix
    call msg_append_z
    mov eax, msg_buf
    mov edx, [msg_len]
    call make_string
    HR

; ---------------------------------------------------------------
; Image.
h_image_create:
    HP_N 16
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 0], eax      ; width
    mov eax, 1
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 4], eax      ; height
    cmp dword [esp + 0], 0
    jl .range
    cmp dword [esp + 4], 0
    jl .range
    cmp dword [esp + 0], 1024
    ja .range
    cmp dword [esp + 4], 1024
    ja .range
    mov eax, 12
    call data_alloc
    mov ebx, eax            ; image data
    mov eax, [esp + 0]
    mov [ebx + 0], eax
    mov eax, [esp + 4]
    mov [ebx + 4], eax
    mov eax, [esp + 0]
    imul eax, [esp + 4]
    test eax, eax
    jnz .alloc_buf
    mov eax, 8
.alloc_buf:
    call data_alloc
    mov [ebx + 8], eax
    mov eax, image_class
    mov edx, ebx
    mov ecx, 12
    call make_object_span
    HR_N 16
.fail:
    cmp edx, 2
    je .missing
    add esp, 16
    call error_arg_type
    EPILOG
.missing:
    add esp, 16
    call error_arg_missing
    EPILOG
.range:
    add esp, 16
    call error_index_range
    EPILOG

h_image_getwidth:
    HP
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax + 0]
    call make_int16
    HR
h_image_getheight:
    HP
    mov eax, [esi + OBJ_DATA]
    mov eax, [eax + 4]
    call make_int16
    HR
h_image_getrenderer:
    HP
    mov eax, imagerenderer_class
    call obj_new
    mov [eax + OBJ_AUX], esi
    HR
h_image_tostring:
    HP
    call msg_clear
    mov ebx, [esi + OBJ_DATA]
    mov eax, [ebx + 0]
    call append_int_msg
    mov eax, txt_x
    call msg_append_z
    mov eax, [ebx + 4]
    call append_int_msg
    mov eax, txt_img_suffix
    call msg_append_z
    mov eax, msg_buf
    mov edx, [msg_len]
    call make_string
    HR

; ---------------------------------------------------------------
; Renderer.
h_rend_setpixel:
    HP_N 16
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 0], eax
    mov eax, 1
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 4], eax
    mov eax, 2
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 8], eax
    mov eax, esi
    mov edx, [esp + 0]
    mov ecx, [esp + 4]
    mov ebx, [esp + 8]
    call plot_target
    test eax, eax
    jnz .range
    mov eax, esi
    HR_N 16
.fail:
    cmp edx, 2
    je .missing
    add esp, 16
    call error_arg_type
    EPILOG
.missing:
    add esp, 16
    call error_arg_missing
    EPILOG
.range:
    add esp, 16
    call error_index_range
    EPILOG

h_rend_drawline:
    HP_N 64
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 0], eax      ; x0
    mov eax, 1
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 4], eax      ; y0
    mov eax, 2
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 8], eax      ; x1
    mov eax, 3
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 12], eax     ; y1
    mov eax, 4
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 16], eax     ; colour
    mov eax, esi
    call renderer_target
    mov ecx, eax            ; width
    mov eax, [esp + 0]
    cmp eax, ecx
    jae .range
    mov eax, [esp + 4]
    cmp eax, edx
    jae .range
    mov eax, [esp + 8]
    cmp eax, ecx
    jae .range
    mov eax, [esp + 12]
    cmp eax, edx
    jae .range
    ; dx = abs(x1 - x0)
    mov eax, [esp + 8]
    sub eax, [esp + 0]
    mov ecx, eax
    test ecx, ecx
    jns .dx_ok
    neg ecx
.dx_ok:
    mov [esp + 20], ecx
    mov dword [esp + 24], 1
    mov eax, [esp + 0]
    cmp eax, [esp + 8]
    jl .sx_ok
    mov dword [esp + 24], -1
.sx_ok:
    mov eax, [esp + 12]
    sub eax, [esp + 4]
    mov ecx, eax
    test ecx, ecx
    jns .dy_ok
    neg ecx
.dy_ok:
    neg ecx
    mov [esp + 28], ecx
    mov dword [esp + 32], 1
    mov eax, [esp + 4]
    cmp eax, [esp + 12]
    jl .sy_ok
    mov dword [esp + 32], -1
.sy_ok:
    mov eax, [esp + 20]
    add eax, [esp + 28]
    mov [esp + 36], eax
    mov eax, [esp + 0]
    mov [esp + 40], eax     ; x
    mov eax, [esp + 4]
    mov [esp + 44], eax     ; y
.loop:
    mov eax, esi
    mov edx, [esp + 40]
    mov ecx, [esp + 44]
    mov ebx, [esp + 16]
    call plot_target
    mov eax, [esp + 40]
    cmp eax, [esp + 8]
    jne .step
    mov eax, [esp + 44]
    cmp eax, [esp + 12]
    je .ok
.step:
    mov eax, [esp + 36]
    add eax, eax
    mov ecx, eax            ; e2
    cmp ecx, [esp + 28]
    jl .check2
    mov eax, [esp + 28]
    add [esp + 36], eax
    mov eax, [esp + 24]
    add [esp + 40], eax
.check2:
    cmp ecx, [esp + 20]
    jg .loop
    mov eax, [esp + 20]
    add [esp + 36], eax
    mov eax, [esp + 32]
    add [esp + 44], eax
    jmp .loop
.ok:
    mov eax, esi
    HR_N 64
.fail:
    cmp edx, 2
    je .missing
    add esp, 64
    call error_arg_type
    EPILOG
.missing:
    add esp, 64
    call error_arg_missing
    EPILOG
.range:
    add esp, 64
    call error_index_range
    EPILOG

h_rend_drawhline:
    HP_N 32
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 0], eax      ; x
    mov eax, 1
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 4], eax      ; y
    mov eax, 2
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 8], eax      ; length
    mov eax, 3
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 12], eax     ; colour
    cmp dword [esp + 8], 0
    jl .range
    mov eax, esi
    call renderer_target
    mov ecx, eax            ; width
    mov eax, [esp + 0]
    cmp eax, ecx
    jae .range
    mov eax, [esp + 4]
    cmp eax, edx
    jae .range
    mov eax, [esp + 0]
    add eax, [esp + 8]
    cmp eax, ecx
    ja .range
    mov eax, [esp + 0]
    mov [esp + 16], eax     ; cx
.loop:
    cmp dword [esp + 8], 0
    jle .ok
    mov eax, esi
    mov edx, [esp + 16]
    mov ecx, [esp + 4]
    mov ebx, [esp + 12]
    call plot_target
    inc dword [esp + 16]
    dec dword [esp + 8]
    jmp .loop
.ok:
    mov eax, esi
    HR_N 32
.fail:
    cmp edx, 2
    je .missing
    add esp, 32
    call error_arg_type
    EPILOG
.missing:
    add esp, 32
    call error_arg_missing
    EPILOG
.range:
    add esp, 32
    call error_index_range
    EPILOG

h_rend_drawvline:
    HP_N 32
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 0], eax
    mov eax, 1
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 4], eax
    mov eax, 2
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 8], eax
    mov eax, 3
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 12], eax
    cmp dword [esp + 8], 0
    jl .range
    mov eax, esi
    call renderer_target
    mov ecx, eax
    mov eax, [esp + 0]
    cmp eax, ecx
    jae .range
    mov eax, [esp + 4]
    cmp eax, edx
    jae .range
    mov eax, [esp + 4]
    add eax, [esp + 8]
    cmp eax, edx
    ja .range
    mov eax, [esp + 4]
    mov [esp + 16], eax
.loop:
    cmp dword [esp + 8], 0
    jle .ok
    mov eax, esi
    mov edx, [esp + 0]
    mov ecx, [esp + 16]
    mov ebx, [esp + 12]
    call plot_target
    inc dword [esp + 16]
    dec dword [esp + 8]
    jmp .loop
.ok:
    mov eax, esi
    HR_N 32
.fail:
    cmp edx, 2
    je .missing
    add esp, 32
    call error_arg_type
    EPILOG
.missing:
    add esp, 32
    call error_arg_missing
    EPILOG
.range:
    add esp, 32
    call error_index_range
    EPILOG

h_rend_drawrect:
    HP_N 48
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 0], eax
    mov eax, 1
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 4], eax
    mov eax, 2
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 8], eax
    mov eax, 3
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 12], eax
    mov eax, 4
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 16], eax
    cmp dword [esp + 8], 0
    jl .range
    cmp dword [esp + 12], 0
    jl .range
    mov eax, esi
    call renderer_target
    mov ecx, eax
    mov eax, [esp + 0]
    cmp eax, ecx
    jae .range
    mov eax, [esp + 4]
    cmp eax, edx
    jae .range
    mov eax, [esp + 0]
    add eax, [esp + 8]
    cmp eax, ecx
    ja .range
    mov eax, [esp + 4]
    add eax, [esp + 12]
    cmp eax, edx
    ja .range
    cmp dword [esp + 8], 0
    je .ok
    cmp dword [esp + 12], 0
    je .ok
    mov dword [esp + 20], 0
.top_bottom:
    mov eax, [esp + 20]
    cmp eax, [esp + 8]
    jae .sides_start
    mov eax, esi
    mov edx, [esp + 0]
    add edx, [esp + 20]
    mov ecx, [esp + 4]
    mov ebx, [esp + 16]
    call plot_target
    mov eax, esi
    mov edx, [esp + 0]
    add edx, [esp + 20]
    mov ecx, [esp + 4]
    add ecx, [esp + 12]
    dec ecx
    mov ebx, [esp + 16]
    call plot_target
    inc dword [esp + 20]
    jmp .top_bottom
.sides_start:
    mov dword [esp + 20], 0
.sides:
    mov eax, [esp + 20]
    cmp eax, [esp + 12]
    jae .ok
    mov eax, esi
    mov edx, [esp + 0]
    mov ecx, [esp + 4]
    add ecx, [esp + 20]
    mov ebx, [esp + 16]
    call plot_target
    mov eax, esi
    mov edx, [esp + 0]
    add edx, [esp + 8]
    dec edx
    mov ecx, [esp + 4]
    add ecx, [esp + 20]
    mov ebx, [esp + 16]
    call plot_target
    inc dword [esp + 20]
    jmp .sides
.ok:
    mov eax, esi
    HR_N 48
.fail:
    cmp edx, 2
    je .missing
    add esp, 48
    call error_arg_type
    EPILOG
.missing:
    add esp, 48
    call error_arg_missing
    EPILOG
.range:
    add esp, 48
    call error_index_range
    EPILOG

h_rend_fillrect:
    HP_N 48
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 0], eax
    mov eax, 1
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 4], eax
    mov eax, 2
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 8], eax
    mov eax, 3
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 12], eax
    mov eax, 4
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 16], eax
    cmp dword [esp + 8], 0
    jl .range
    cmp dword [esp + 12], 0
    jl .range
    mov eax, esi
    call renderer_target
    mov ecx, eax
    mov eax, [esp + 0]
    cmp eax, ecx
    jae .range
    mov eax, [esp + 4]
    cmp eax, edx
    jae .range
    mov eax, [esp + 0]
    add eax, [esp + 8]
    cmp eax, ecx
    ja .range
    mov eax, [esp + 4]
    add eax, [esp + 12]
    cmp eax, edx
    ja .range
    mov dword [esp + 20], 0
.sy:
    mov eax, [esp + 20]
    cmp eax, [esp + 12]
    jae .ok
    mov dword [esp + 24], 0
.sx:
    mov eax, [esp + 24]
    cmp eax, [esp + 8]
    jae .next_sy
    mov eax, esi
    mov edx, [esp + 0]
    add edx, [esp + 24]
    mov ecx, [esp + 4]
    add ecx, [esp + 20]
    mov ebx, [esp + 16]
    call plot_target
    inc dword [esp + 24]
    jmp .sx
.next_sy:
    inc dword [esp + 20]
    jmp .sy
.ok:
    mov eax, esi
    HR_N 48
.fail:
    cmp edx, 2
    je .missing
    add esp, 48
    call error_arg_type
    EPILOG
.missing:
    add esp, 48
    call error_arg_missing
    EPILOG
.range:
    add esp, 48
    call error_index_range
    EPILOG

h_rend_drawimage:
    HP_N 64
    mov eax, 0
    mov edx, edi
    mov ecx, ebp
    call get_arg
    test eax, eax
    jz .missing
    mov ebx, eax
    mov eax, [ebx + OBJ_CLASS]
    cmp eax, image_class
    jne .type
    mov eax, 1
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 0], eax      ; x
    mov eax, 2
    mov edx, edi
    mov ecx, ebp
    call arg_int
    cmp edx, 1
    jne .fail
    mov [esp + 4], eax      ; y
    mov edx, [ebx + OBJ_DATA]
    mov eax, [edx + 0]
    mov [esp + 8], eax      ; width
    mov eax, [edx + 4]
    mov [esp + 12], eax     ; height
    mov eax, [edx + 8]
    mov [esp + 16], eax     ; pixels
    mov eax, esi
    call renderer_target
    mov [esp + 20], eax     ; target width
    mov [esp + 24], edx     ; target height
    mov dword [esp + 28], 0 ; row
.sy:
    mov eax, [esp + 28]
    cmp eax, [esp + 12]
    jae .ok
    mov dword [esp + 32], 0 ; col
.sx:
    mov eax, [esp + 32]
    cmp eax, [esp + 8]
    jae .next_sy
    mov edx, [esp + 0]
    add edx, [esp + 32]
    mov ecx, [esp + 4]
    add ecx, [esp + 28]
    test edx, edx
    js .next_sx
    test ecx, ecx
    js .next_sx
    cmp edx, [esp + 20]
    jae .next_sx
    cmp ecx, [esp + 24]
    jae .next_sx
    mov eax, [esp + 28]
    imul eax, [esp + 8]
    add eax, [esp + 32]
    mov ebx, [esp + 16]
    movzx ebx, byte [ebx + eax]
    mov eax, esi
    call plot_target
.next_sx:
    inc dword [esp + 32]
    jmp .sx
.next_sy:
    inc dword [esp + 28]
    jmp .sy
.ok:
    mov eax, esi
    HR_N 64
.fail:
    cmp edx, 2
    je .missing
    add esp, 64
    call error_arg_type
    EPILOG
.missing:
    add esp, 64
    call error_arg_missing
    EPILOG
.type:
    add esp, 64
    call error_arg_type
    EPILOG

align 8
txt_gfx_mode_1:     db "Graphics mode ", 0
txt_x:              db "x", 0
txt_gfx_mode_3:     db " with ", 0
txt_gfx_mode_4:     db " colors is not available", 0
txt_img_suffix:     db " image", 0
txt_mode_suffix:    db " colors", 0
txt_comma_space:    db ", ", 0
txt_bochs_unavailable: db "Bochs graphics device is not available", 0
