; OZone4 - 8086 shared constants, memory layout and register save macros.

%ifndef OZ4_8086_DEFS_INC
%define OZ4_8086_DEFS_INC

; Object layout (all pointers are 16-bit offsets in the data segment DS).
%define OBJ_CLASS       0
%define OBJ_DATA        2
%define OBJ_LEN         4
%define OBJ_AUX         6
%define OBJ_SIZE        8

; Class descriptor layout.
%define CD_NAME         0
%define CD_NAMELEN      2
%define CD_PARENT       4
%define CD_IMETH        6
%define CD_SMETH        8
%define CD_SIZE         10
%define CD_OBJ          12
%define CD_TOTAL        14

; Method table entry layout.
%define ME_NAME         0
%define ME_LEN          2
%define ME_FUNC         4
%define ME_SIZE         6

; Segment layout: kernel image is loaded at 1000:0000 (CS=1000).
; Data segment DS=ES=2000 contains fixed data, heap and all object data.
; Stack segment SS=3000 is separate.
%define CELLBASE        0x5000
%define CELLEND         0x7000
%define DATABASE        0x8000
%define DATAEND         0xFFFF

%define KEY_NONE        0xFF
%define KEY_UP          0x80
%define KEY_UP_FWD      0x81
%define KEY_STOP        0x82

%define LINEMAX         127

; Handler context globals are saved and restored around each handler.
; HP: AX = this, BX = argc, CX = args pointer.
; HR: returns AX from handler.
%macro HP 0
    push bp
    mov bp, sp
    push bx
    push cx
    push dx
    push si
    push di
    push word [h_this]
    push word [h_argc]
    push word [h_args]
    mov [h_this], ax
    mov [h_argc], bx
    mov [h_args], cx
%endmacro

%macro HR 0
    pop word [h_args]
    pop word [h_argc]
    pop word [h_this]
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop bp
    ret
%endmacro

; HP_N/HR_N reserve N bytes of local space. Locals start at [bp-18].
; Use L(off) to address a local word.
%macro HP_N 1
    push bp
    mov bp, sp
    push bx
    push cx
    push dx
    push si
    push di
    push word [h_this]
    push word [h_argc]
    push word [h_args]
    mov [h_this], ax
    mov [h_argc], bx
    mov [h_args], cx
    sub sp, %1
%endmacro

%macro HR_N 1
    add sp, %1
    pop word [h_args]
    pop word [h_argc]
    pop word [h_this]
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop bp
    ret
%endmacro

%define L(off) [bp - 18 - (off)]

; General function frame with six saved registers. Locals start at bp-14.
%macro ENTER 1
    push bp
    mov bp, sp
    push bx
    push cx
    push dx
    push si
    push di
    push es
    sub sp, %1
%endmacro

%macro LEAVE 1
    add sp, %1
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop bp
    ret
%endmacro

; Restore frame but keep DX (multi-value return).
%macro LEAVE_DX 1
    add sp, %1
    pop es
    pop di
    pop si
    add sp, 2
    pop cx
    pop bx
    pop bp
    ret
%endmacro

%define NL(off) [bp - 14 - (off)]

%endif
