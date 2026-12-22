; OZone4 - 8086 class initialization, device objects and device lists.

%include "defs.inc"

classes_initialize:
    mov di, class_list
.loop:
    mov si, [di]
    test si, si
    jz .done
    add di, 2
    mov bx, si
    mov cx, CD_TOTAL
    mov ax, class_class
    call make_object_span
    mov [si + CD_OBJ], ax
    jmp .loop
.done:
    mov ax, null_class
    call obj_new
    mov [null_obj], ax
    mov ax, boolean_class
    call obj_new
    mov bx, ax
    mov word [bx + OBJ_AUX], 1
    mov [bool_true_obj], ax
    mov ax, boolean_class
    call obj_new
    mov bx, ax
    mov word [bx + OBJ_AUX], 0
    mov [bool_false_obj], ax
    ret

; AX = method table entry. Returns AX = Method object.
make_method_obj:
    mov bx, ax
    mov cx, ME_SIZE
    mov ax, method_class
    jmp make_object_span

; AX = index. Returns AX = Processor object.
make_processor_obj:
    push ax
    mov ax, 2
    call data_alloc
    pop dx
    mov bx, ax
    mov [bx], dx
    mov cx, 2
    mov ax, processor_class
    jmp make_object_span

; AX = class, BX = name ptr, CX = name len, DX = kind ptr, SI = kind len.
; Returns AX = new device object.
make_device_obj:
    ENTER 12
    mov NL(0), ax
    mov NL(2), bx
    mov NL(4), cx
    mov NL(6), dx
    mov NL(8), si
    mov ax, 8
    call data_alloc
    mov di, ax
    mov bx, NL(2)
    mov [di + 0], bx
    mov bx, NL(4)
    mov [di + 2], bx
    mov bx, NL(6)
    mov [di + 4], bx
    mov bx, NL(8)
    mov [di + 6], bx
    mov bx, di
    mov cx, 8
    mov ax, NL(0)
    call make_object_span
    LEAVE 12
    ret

; AX = kind ptr or 0, BX = kind len. Returns AX = ObjectList of devices.
build_device_list:
    ENTER 16
    mov NL(0), ax
    mov NL(2), bx
    mov ax, 8
    call make_list
    mov NL(4), ax
    mov word NL(8), static_devices
.loop:
    mov si, NL(8)
    mov di, [si]
    add si, 2
    mov NL(8), si
    test di, di
    jz .done
    mov di, [di]
    test di, di
    jz .loop
    mov NL(6), di
    mov ax, di
    mov bx, NL(0)
    mov cx, NL(2)
    call device_matches_filter
    test ax, ax
    jz .loop
    mov ax, NL(4)
    mov bx, NL(6)
    call list_add
    jmp .loop
.done:
    mov ax, NL(4)
    LEAVE 16
    ret

; AX = device object, BX = filter ptr or 0, CX = filter len. Returns AX = 1/0.
device_matches_filter:
    test bx, bx
    jnz .check
    mov ax, 1
    ret
.check:
    mov si, ax
    mov si, [si + OBJ_DATA]
    mov di, [si + 6]
    cmp di, cx
    jne .no
    mov ax, [si + 4]
    mov cx, di
    call mem_eq
    ret
.no:
    xor ax, ax
    ret

; Device objects of the 8086 PC.
platform_devices_init:
    mov ax, pc8086_consoledevice_class
    mov bx, pdev_console_name
    mov cx, 11
    mov dx, pdev_console_kind
    mov si, 7
    call make_device_obj
    mov [dev_console_obj], ax

    mov ax, pc8086_clockdevice_class
    mov bx, pdev_clock_name
    mov cx, 12
    mov dx, pdev_clock_kind
    mov si, 5
    call make_device_obj
    mov [dev_clock_obj], ax

    mov ax, pc8086_keyboarddevice_class
    mov bx, pdev_kbd_name
    mov cx, 13
    mov dx, pdev_kbd_kind
    mov si, 8
    call make_device_obj
    mov [dev_kbd_obj], ax

    mov ax, vga_graphicsdevice_class
    mov bx, pdev_gfx_name
    mov cx, 12
    mov dx, pdev_gfx_kind
    mov si, 8
    call make_device_obj
    mov [dev_gfx_obj], ax

    mov ax, vga_renderer_class
    call obj_new
    mov [dev_gfx_renderer_obj], ax

    mov ax, consolerenderer_class
    call obj_new
    mov [dev_console_renderer_obj], ax
    ret
