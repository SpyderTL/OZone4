; OZone4 - x86-64 specific classes: graphics device, display modes,
; renderers and images.

%include "defs.inc"


; rdi = value.  Appends decimal text to the message buffer.
append_int_msg:
    call int_to_dec
    mov rdi, rax
    mov rsi, rdx
    jmp msg_append_bytes

; rdi = renderer, rsi = x, rdx = y, rcx = colour.  Returns rax = 0 or -1.
plot_target:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    mov r15, rcx
    mov rdi, r12
    call renderer_target
    mov rbx, rax            ; width
    mov rbp, rdx            ; height
    ; rcx = pixel buffer or 0
    cmp r13, rbx
    jae .fail
    cmp r14, rbp
    jae .fail
    test rcx, rcx
    jz .screen
    mov rax, r14
    imul rax, rbx
    add rax, r13
    mov [rcx + rax], r15b
    xor eax, eax
    EPILOG
.screen:
    mov rdi, r13
    mov rsi, r14
    mov rdx, r15
    call gfx_plot
    EPILOG
.fail:
    mov rax, -1
    EPILOG

; rdi = renderer.  Returns rax = width, rdx = height, rcx = pixel buffer or 0.
renderer_target:
    mov rax, [rdi + OBJ_CLASS]
    lea r8, [imagerenderer_class]
    cmp rax, r8
    jne .screen
    mov rax, [rdi + OBJ_AUX]
    mov rax, [rax + OBJ_DATA]
    mov rcx, [rax + 16]
    mov rdx, [rax + 8]
    mov rax, [rax + 0]
    ret
.screen:
    cmp qword [gfx_mode], 2
    jne .checkq
    mov eax, 640
    mov edx, 480
    xor ecx, ecx
    ret
.checkq:
    cmp qword [gfx_mode], 3
    jne .checkbochs
    mov eax, 256
    mov edx, 256
    xor ecx, ecx
    ret
.checkbochs:
    cmp qword [gfx_mode], 4
    jne .screen13
    mov rax, [bochs_w]
    mov rdx, [bochs_h]
    xor ecx, ecx
    ret
.screen13:
    mov eax, 320
    mov edx, 200
    xor ecx, ecx
    ret

; rdi = index, rsi = argc, rdx = args.
; Returns rax = value, rdx = 1 valid, 2 missing, 0 wrong type.
arg_int:
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .bad
    mov edx, 1
    ret
.missing:
    xor eax, eax
    mov edx, 2
    ret
.bad:
    xor eax, eax
    xor edx, edx
    ret

; ---------------------------------------------------------------
; GraphicsDevice.
h_gfx_enable:
    HP
    call gfx_enable
    mov rax, r12
    HR

h_gfx_disable:
    HP
    call gfx_disable
    mov rax, r12
    HR

h_bochs_enable:
    HP
    call bochs_gfx_enable
    test rax, rax
    js .fail
    mov rax, r12
    HR
.fail:
    call msg_clear
    lea rdi, [txt_bochs_unavailable]
    call msg_append_z
    call msg_finish
    HR

h_bochs_getmodes:
    mov rax, [null_obj]
    ret

h_gfx_clear:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov rdi, rax
    call gfx_clear
    mov rax, r12
    HR
.fail:
    cmp rdx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR

h_gfx_setpixel:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov r15, rax
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov rbx, rax
    mov rdi, 2
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov rcx, rax
    cmp qword [gfx_mode], 2
    jne .boundq
    cmp r15, 640
    jae .range
    cmp rbx, 480
    jae .range
    jmp .draw
.boundq:
    cmp qword [gfx_mode], 3
    jne .boundbochs
    cmp r15, 256
    jae .range
    cmp rbx, 256
    jae .range
    jmp .draw
.boundbochs:
    cmp qword [gfx_mode], 4
    jne .bound13
    cmp r15, [bochs_w]
    jae .range
    cmp rbx, [bochs_h]
    jae .range
    jmp .draw
.bound13:
    cmp r15, 320
    jae .range
    cmp rbx, 200
    jae .range
.draw:
    mov rdi, r15
    mov rsi, rbx
    mov rdx, rcx
    call gfx_plot
    mov rax, r12
    HR
.fail:
    cmp rdx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR
.range:
    call error_index_range
    HR

h_gfx_getrenderer:
    mov rax, [dev_gfx_renderer_obj]
    ret

h_gfx_getmodes:
    HP
    mov rdi, 8
    call make_list
    mov r15, rax
    mov rdi, 32
    call data_alloc
    mov rbx, rax
    mov qword [rbx + 0], 0
    mov qword [rbx + 8], 320
    mov qword [rbx + 16], 200
    mov qword [rbx + 24], 256
    lea rdi, [displaymode_class]
    mov rsi, rbx
    mov rdx, 32
    call make_object_span
    mov rsi, rax
    mov rdi, r15
    call list_add
    mov rdi, 32
    call data_alloc
    mov rbx, rax
    mov qword [rbx + 0], 1
    mov qword [rbx + 8], 640
    mov qword [rbx + 16], 480
    mov qword [rbx + 24], 16
    lea rdi, [displaymode_class]
    mov rsi, rbx
    mov rdx, 32
    call make_object_span
    mov rsi, rax
    mov rdi, r15
    call list_add
    mov rdi, 32
    call data_alloc
    mov rbx, rax
    mov qword [rbx + 0], 2
    mov qword [rbx + 8], 256
    mov qword [rbx + 16], 256
    mov qword [rbx + 24], 256
    lea rdi, [displaymode_class]
    mov rsi, rbx
    mov rdx, 32
    call make_object_span
    mov rsi, rax
    mov rdi, r15
    call list_add
    HR

h_gfx_setmode:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov r15, rax
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov rbx, rax
    mov rdi, 2
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov rbp, rax
    cmp r15, 320
    jne .try12
    cmp rbx, 200
    jne .bad
    cmp rbp, 256
    jne .bad
    call gfx_enable
    mov rax, r12
    HR
.try12:
    cmp r15, 640
    jne .tryq
    cmp rbx, 480
    jne .bad
    cmp rbp, 16
    jne .bad
    call gfx_enter_mode12
    mov rax, r12
    HR
.tryq:
    cmp r15, 256
    jne .bad
    cmp rbx, 256
    jne .bad
    cmp rbp, 256
    jne .bad
    call gfx_enter_modeq
    mov rax, r12
    HR
.fail:
    cmp rdx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR
.bad:
    call msg_clear
    lea rdi, [txt_gfx_mode_1]
    call msg_append_z
    mov rdi, r15
    call append_int_msg
    lea rdi, [txt_x]
    call msg_append_z
    mov rdi, rbx
    call append_int_msg
    lea rdi, [txt_gfx_mode_3]
    call msg_append_z
    mov rdi, rbp
    call append_int_msg
    lea rdi, [txt_gfx_mode_4]
    call msg_append_z
    call msg_finish
    HR

; ---------------------------------------------------------------
; DisplayMode.
h_dm_getindex:
    HP
    mov rbx, [r12 + OBJ_DATA]
    mov rdi, [rbx + 0]
    call make_int16
    HR
h_dm_getwidth:
    HP
    mov rbx, [r12 + OBJ_DATA]
    mov rdi, [rbx + 8]
    call make_int16
    HR
h_dm_getheight:
    HP
    mov rbx, [r12 + OBJ_DATA]
    mov rdi, [rbx + 16]
    call make_int16
    HR
h_dm_getcolors:
    HP
    mov rbx, [r12 + OBJ_DATA]
    mov rdi, [rbx + 24]
    call make_int16
    HR
h_dm_tostring:
    HP
    call msg_clear
    mov rbx, [r12 + OBJ_DATA]
    mov rdi, [rbx + 8]
    call append_int_msg
    lea rdi, [txt_x]
    call msg_append_z
    mov rdi, [rbx + 16]
    call append_int_msg
    lea rdi, [txt_comma_space]
    call msg_append_z
    mov rdi, [rbx + 24]
    call append_int_msg
    lea rdi, [txt_mode_suffix]
    call msg_append_z
    lea rdi, [msg_buf]
    mov rsi, [msg_len]
    call make_string
    HR

; ---------------------------------------------------------------
; Image.
h_image_create:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov r15, rax
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov rbx, rax
    test r15, r15
    js .fail
    test rbx, rbx
    js .fail
    cmp r15, 1024
    ja .fail
    cmp rbx, 1024
    ja .fail
    mov rdi, 24
    call data_alloc
    mov rbp, rax
    mov [rbp + 0], r15
    mov [rbp + 8], rbx
    mov rax, r15
    imul rax, rbx
    test rax, rax
    jnz .alloc_buf
    mov eax, 8
.alloc_buf:
    mov rdi, rax
    call data_alloc
    mov [rbp + 16], rax
    lea rdi, [image_class]
    mov rsi, rbp
    mov rdx, 24
    call make_object_span
    HR
.fail:
    cmp rdx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR

h_image_getwidth:
    HP
    mov rbx, [r12 + OBJ_DATA]
    mov rdi, [rbx + 0]
    call make_int16
    HR
h_image_getheight:
    HP
    mov rbx, [r12 + OBJ_DATA]
    mov rdi, [rbx + 8]
    call make_int16
    HR
h_image_getrenderer:
    HP
    lea rdi, [imagerenderer_class]
    call obj_new
    mov [rax + OBJ_AUX], r12
    HR
h_image_tostring:
    HP
    call msg_clear
    mov rbx, [r12 + OBJ_DATA]
    mov rdi, [rbx + 0]
    call append_int_msg
    lea rdi, [txt_x]
    call msg_append_z
    mov rdi, [rbx + 8]
    call append_int_msg
    lea rdi, [txt_img_suffix]
    call msg_append_z
    lea rdi, [msg_buf]
    mov rsi, [msg_len]
    call make_string
    HR

; ---------------------------------------------------------------
; Renderer.
h_rend_setpixel:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov r15, rax
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov rbx, rax
    mov rdi, 2
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov rcx, rax
    mov rdi, r12
    mov rsi, r15
    mov rdx, rbx
    call plot_target
    test rax, rax
    jnz .range
    mov rax, r12
    HR
.fail:
    cmp rdx, 2
    je .missing
    call error_arg_type
    HR
.missing:
    call error_arg_missing
    HR
.range:
    call error_index_range
    HR

h_rend_drawline:
    HP_N 112
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 0], rax
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 8], rax
    mov rdi, 2
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 16], rax
    mov rdi, 3
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 24], rax
    mov rdi, 4
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 32], rax
    mov rdi, r12
    call renderer_target
    mov rcx, [rsp + 0]
    cmp rcx, rax
    jae .range
    mov rcx, [rsp + 8]
    cmp rcx, rdx
    jae .range
    mov rcx, [rsp + 16]
    cmp rcx, rax
    jae .range
    mov rcx, [rsp + 24]
    cmp rcx, rdx
    jae .range
    mov rcx, [rsp + 16]
    sub rcx, [rsp + 0]
    test rcx, rcx
    jns .dx_ok
    neg rcx
.dx_ok:
    mov [rsp + 40], rcx
    mov qword [rsp + 48], 1
    mov rcx, [rsp + 0]
    cmp rcx, [rsp + 16]
    jl .sx_ok
    mov qword [rsp + 48], -1
.sx_ok:
    mov rcx, [rsp + 24]
    sub rcx, [rsp + 8]
    test rcx, rcx
    jns .dy_ok
    neg rcx
.dy_ok:
    neg rcx
    mov [rsp + 56], rcx
    mov qword [rsp + 64], 1
    mov rcx, [rsp + 8]
    cmp rcx, [rsp + 24]
    jl .sy_ok
    mov qword [rsp + 64], -1
.sy_ok:
    mov rcx, [rsp + 40]
    add rcx, [rsp + 56]
    mov [rsp + 72], rcx
    mov r15, [rsp + 0]
    mov rbx, [rsp + 8]
.loop:
    mov rdi, r12
    mov rsi, r15
    mov rdx, rbx
    mov rcx, [rsp + 32]
    call plot_target
    cmp r15, [rsp + 16]
    jne .step
    cmp rbx, [rsp + 24]
    je .ok
.step:
    mov rax, [rsp + 72]
    add rax, rax
    mov r10, rax
    cmp r10, [rsp + 56]
    jl .check2
    mov rcx, [rsp + 56]
    add [rsp + 72], rcx
    mov rcx, [rsp + 48]
    add r15, rcx
.check2:
    cmp r10, [rsp + 40]
    jg .loop
    mov rcx, [rsp + 40]
    add [rsp + 72], rcx
    mov rcx, [rsp + 64]
    add rbx, rcx
    jmp .loop
.ok:
    mov rax, r12
    HR_N 112
.fail:
    cmp rdx, 2
    je .missing
    add rsp, 112
    call error_arg_type
    EPILOG
.missing:
    add rsp, 112
    call error_arg_missing
    EPILOG
.range:
    add rsp, 112
    call error_index_range
    EPILOG

h_rend_drawhline:
    HP_N 40
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 0], rax
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 8], rax
    mov rdi, 2
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 16], rax
    mov rdi, 3
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 24], rax
    cmp qword [rsp + 16], 0
    jl .range
    mov rdi, r12
    call renderer_target
    mov rcx, [rsp + 0]
    cmp rcx, rax
    jae .range
    mov rcx, [rsp + 8]
    cmp rcx, rdx
    jae .range
    mov rcx, [rsp + 0]
    add rcx, [rsp + 16]
    cmp rcx, rax
    ja .range
    mov r15, [rsp + 0]
    mov rbx, [rsp + 16]
    mov rbp, [rsp + 24]
.loop:
    test rbx, rbx
    jz .ok
    mov rdi, r12
    mov rsi, r15
    mov rdx, [rsp + 8]
    mov rcx, rbp
    call plot_target
    inc r15
    dec rbx
    jmp .loop
.ok:
    mov rax, r12
    HR_N 40
.fail:
    cmp rdx, 2
    je .missing
    add rsp, 40
    call error_arg_type
    EPILOG
.missing:
    add rsp, 40
    call error_arg_missing
    EPILOG
.range:
    add rsp, 40
    call error_index_range
    EPILOG

h_rend_drawvline:
    HP_N 40
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 0], rax
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 8], rax
    mov rdi, 2
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 16], rax
    mov rdi, 3
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 24], rax
    cmp qword [rsp + 16], 0
    jl .range
    mov rdi, r12
    call renderer_target
    mov rcx, [rsp + 0]
    cmp rcx, rax
    jae .range
    mov rcx, [rsp + 8]
    cmp rcx, rdx
    jae .range
    mov rcx, [rsp + 8]
    add rcx, [rsp + 16]
    cmp rcx, rdx
    ja .range
    mov r15, [rsp + 8]
    mov rbx, [rsp + 16]
    mov rbp, [rsp + 24]
.loop:
    test rbx, rbx
    jz .ok
    mov rdi, r12
    mov rsi, [rsp + 0]
    mov rdx, r15
    mov rcx, rbp
    call plot_target
    inc r15
    dec rbx
    jmp .loop
.ok:
    mov rax, r12
    HR_N 40
.fail:
    cmp rdx, 2
    je .missing
    add rsp, 40
    call error_arg_type
    EPILOG
.missing:
    add rsp, 40
    call error_arg_missing
    EPILOG
.range:
    add rsp, 40
    call error_index_range
    EPILOG

h_rend_drawrect:
    HP_N 72
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 0], rax
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 8], rax
    mov rdi, 2
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 16], rax
    mov rdi, 3
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 24], rax
    mov rdi, 4
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 32], rax
    cmp qword [rsp + 16], 0
    jl .range
    cmp qword [rsp + 24], 0
    jl .range
    mov rdi, r12
    call renderer_target
    mov rcx, [rsp + 0]
    cmp rcx, rax
    jae .range
    mov rcx, [rsp + 8]
    cmp rcx, rdx
    jae .range
    mov rcx, [rsp + 0]
    add rcx, [rsp + 16]
    cmp rcx, rax
    ja .range
    mov rcx, [rsp + 8]
    add rcx, [rsp + 24]
    cmp rcx, rdx
    ja .range
    cmp qword [rsp + 16], 0
    je .ok
    cmp qword [rsp + 24], 0
    je .ok
    xor r15, r15
.top_bottom:
    cmp r15, [rsp + 16]
    jae .sides_start
    mov rdi, r12
    mov rsi, [rsp + 0]
    add rsi, r15
    mov rdx, [rsp + 8]
    mov rcx, [rsp + 32]
    call plot_target
    mov rdi, r12
    mov rsi, [rsp + 0]
    add rsi, r15
    mov rdx, [rsp + 8]
    add rdx, [rsp + 24]
    dec rdx
    mov rcx, [rsp + 32]
    call plot_target
    inc r15
    jmp .top_bottom
.sides_start:
    xor r15, r15
.sides:
    cmp r15, [rsp + 24]
    jae .ok
    mov rdi, r12
    mov rsi, [rsp + 0]
    mov rdx, [rsp + 8]
    add rdx, r15
    mov rcx, [rsp + 32]
    call plot_target
    mov rdi, r12
    mov rsi, [rsp + 0]
    add rsi, [rsp + 16]
    dec rsi
    mov rdx, [rsp + 8]
    add rdx, r15
    mov rcx, [rsp + 32]
    call plot_target
    inc r15
    jmp .sides
.ok:
    mov rax, r12
    HR_N 72
.fail:
    cmp rdx, 2
    je .missing
    add rsp, 72
    call error_arg_type
    EPILOG
.missing:
    add rsp, 72
    call error_arg_missing
    EPILOG
.range:
    add rsp, 72
    call error_index_range
    EPILOG

h_rend_fillrect:
    HP_N 72
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 0], rax
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 8], rax
    mov rdi, 2
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 16], rax
    mov rdi, 3
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 24], rax
    mov rdi, 4
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 32], rax
    cmp qword [rsp + 16], 0
    jl .range
    cmp qword [rsp + 24], 0
    jl .range
    mov rdi, r12
    call renderer_target
    mov rcx, [rsp + 0]
    cmp rcx, rax
    jae .range
    mov rcx, [rsp + 8]
    cmp rcx, rdx
    jae .range
    mov rcx, [rsp + 0]
    add rcx, [rsp + 16]
    cmp rcx, rax
    ja .range
    mov rcx, [rsp + 8]
    add rcx, [rsp + 24]
    cmp rcx, rdx
    ja .range
    xor r15, r15
.sy:
    cmp r15, [rsp + 24]
    jae .ok
    xor rbp, rbp
.sx:
    cmp rbp, [rsp + 16]
    jae .next_sy
    mov rdi, r12
    mov rsi, [rsp + 0]
    add rsi, rbp
    mov rdx, [rsp + 8]
    add rdx, r15
    mov rcx, [rsp + 32]
    call plot_target
    inc rbp
    jmp .sx
.next_sy:
    inc r15
    jmp .sy
.ok:
    mov rax, r12
    HR_N 72
.fail:
    cmp rdx, 2
    je .missing
    add rsp, 72
    call error_arg_type
    EPILOG
.missing:
    add rsp, 72
    call error_arg_missing
    EPILOG
.range:
    add rsp, 72
    call error_index_range
    EPILOG

h_rend_drawimage:
    HP_N 112
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rbx, rax
    mov rax, [rbx + OBJ_CLASS]
    lea rcx, [image_class]
    cmp rax, rcx
    jne .type
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 24], rax
    mov rdi, 2
    mov rsi, r13
    mov rdx, r14
    call arg_int
    cmp rdx, 1
    jne .fail
    mov [rsp + 32], rax
    mov rdx, [rbx + OBJ_DATA]
    mov rax, [rdx + 0]
    mov [rsp + 0], rax
    mov rax, [rdx + 8]
    mov [rsp + 8], rax
    mov rax, [rdx + 16]
    mov [rsp + 16], rax
    mov rdi, r12
    call renderer_target
    mov [rsp + 40], rax
    mov [rsp + 48], rdx
    xor r15, r15
.sy:
    cmp r15, [rsp + 8]
    jae .ok
    xor rbp, rbp
.sx:
    cmp rbp, [rsp + 0]
    jae .next_sy
    mov r8, [rsp + 24]
    add r8, rbp
    mov r9, [rsp + 32]
    add r9, r15
    test r8, r8
    js .next_sx
    test r9, r9
    js .next_sx
    cmp r8, [rsp + 40]
    jae .next_sx
    cmp r9, [rsp + 48]
    jae .next_sx
    mov rax, r15
    imul rax, [rsp + 0]
    add rax, rbp
    mov rdx, [rsp + 16]
    movzx ecx, byte [rdx + rax]
    mov rdi, r12
    mov rsi, r8
    mov rdx, r9
    call plot_target
.next_sx:
    inc rbp
    jmp .sx
.next_sy:
    inc r15
    jmp .sy
.ok:
    mov rax, r12
    HR_N 112
.fail:
    cmp rdx, 2
    je .missing
    add rsp, 112
    call error_arg_type
    EPILOG
.missing:
    add rsp, 112
    call error_arg_missing
    EPILOG
.type:
    add rsp, 112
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
