; OZone4 - shared x86 (32-bit protected mode) constants and macros.

%ifndef OZ4_DEFS_INC
%define OZ4_DEFS_INC

%define OBJ_CLASS       0
%define OBJ_DATA        4
%define OBJ_LEN         8
%define OBJ_AUX         12
%define OBJ_SIZE        16

%define CD_NAME         0
%define CD_NAMELEN      4
%define CD_PARENT       8
%define CD_IMETH        12
%define CD_SMETH        16
%define CD_SIZE         20
%define CD_OBJ          24
%define CD_TOTAL        28

%define ME_NAME         0
%define ME_LEN          4
%define ME_FUNC         8
%define ME_SIZE         12

%define CELLBASE        0x00400000
%define CELLEND         0x00800000
%define DATABASE        0x00800000
%define DATAEND         0x01000000
%define STACK_TOP       0x0007F000

%define KEY_NONE        0xff
%define KEY_UP          0x80
%define KEY_UP_FWD      0x81
%define KEY_STOP        0x82

%define LINEMAX         127

; Save callee-saved registers used by our functions.
%macro PROLOG 0
    push ebx
    push ebp
    push esi
    push edi
%endmacro

%macro EPILOG 0
    pop edi
    pop esi
    pop ebp
    pop ebx
    ret
%endmacro

; Method handler prologue: eax = this, edx = argc, ecx = args.
; After HP: esi = this, edi = argc, ebp = args.
%macro HP 0
    PROLOG
    mov esi, eax
    mov edi, edx
    mov ebp, ecx
%endmacro

%macro HR 0
    EPILOG
%endmacro

; Method handler prologue with N bytes of local stack space.
%macro HP_N 1
    PROLOG
    sub esp, %1
    mov esi, eax
    mov edi, edx
    mov ebp, ecx
%endmacro

%macro HR_N 1
    add esp, %1
    EPILOG
%endmacro

%macro FUNC 0
    PROLOG
%endmacro

%endif
