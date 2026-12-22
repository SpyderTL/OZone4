; OZone4 - shared x86-64 constants and register save macros.

%ifndef OZ4_DEFS_INC
%define OZ4_DEFS_INC

%define OBJ_CLASS       0
%define OBJ_DATA        8
%define OBJ_LEN         16
%define OBJ_AUX         24
%define OBJ_SIZE        32

%define CD_NAME         0
%define CD_NAMELEN      8
%define CD_PARENT       16
%define CD_IMETH        24
%define CD_SMETH        32
%define CD_SIZE         40
%define CD_OBJ          48
%define CD_TOTAL        56

%define ME_NAME         0
%define ME_LEN          8
%define ME_FUNC         16
%define ME_SIZE         24

%define CELLBASE        0x02000000
%define CELLEND         0x02800000
%define DATABASE        0x03000000
%define DATAEND         0x05000000
%define STACK_TOP       0x08000000

%define KEY_NONE        0xff
%define KEY_UP          0x80
%define KEY_UP_FWD      0x81
%define KEY_STOP        0x82

%define LINEMAX         127

; Save callee-saved registers used by our functions.
%macro PROLOG 0
    push rbx
    push rbp
    push r12
    push r13
    push r14
    push r15
%endmacro

%macro EPILOG 0
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
%endmacro

; Method handler prologue: r12 = this, r13 = argc, r14 = args.
%macro HP 0
    PROLOG
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
%endmacro

%macro HR 0
    EPILOG
%endmacro

; Method handler prologue with N bytes of local stack space.
%macro HP_N 1
    PROLOG
    sub rsp, %1
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
%endmacro

%macro HR_N 1
    add rsp, %1
    EPILOG
%endmacro

%macro FUNC 0
    PROLOG
%endmacro

%endif
