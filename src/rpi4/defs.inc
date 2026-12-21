// OZone4 - shared Raspberry Pi 4 AArch64 constants and register save macros.

.equ OBJ_CLASS,     0
.equ OBJ_DATA,      8
.equ OBJ_LEN,       16
.equ OBJ_AUX,       24
.equ OBJ_SIZE,      32

.equ CD_NAME,       0
.equ CD_NAMELEN,    8
.equ CD_PARENT,     16
.equ CD_IMETH,      24
.equ CD_SMETH,      32
.equ CD_SIZE,       40
.equ CD_OBJ,        48
.equ CD_TOTAL,      56

.equ ME_NAME,       0
.equ ME_LEN,        8
.equ ME_FUNC,       16
.equ ME_SIZE,       24

.equ CELLBASE,      0x01000000
.equ CELLEND,       0x01800000
.equ DATABASE,      0x02000000
.equ DATAEND,       0x04000000
.equ STACK_TOP,     0x08000000

.equ KEY_NONE,      0xff
.equ KEY_UP,        0x80
.equ KEY_UP_FWD,    0x81
.equ KEY_STOP,      0x82

.equ LINEMAX,       127

.macro PROLOG
        stp     x29, x30, [sp, #-32]!
        stp     x19, x20, [sp, #16]
        mov     x29, sp
.endm

.macro EPILOG
        ldp     x19, x20, [sp, #16]
        ldp     x29, x30, [sp], #32
        ret
.endm

.macro SAVE_ALL
        stp     x29, x30, [sp, #-112]!
        stp     x19, x20, [sp, #16]
        stp     x21, x22, [sp, #32]
        stp     x23, x24, [sp, #48]
        stp     x25, x26, [sp, #64]
        stp     x27, x28, [sp, #80]
        mov     x29, sp
.endm

.macro RESTORE_ALL
        ldp     x19, x20, [sp, #16]
        ldp     x21, x22, [sp, #32]
        ldp     x23, x24, [sp, #48]
        ldp     x25, x26, [sp, #64]
        ldp     x27, x28, [sp, #80]
        ldp     x29, x30, [sp], #112
        ret
.endm

.macro HP
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, x2
.endm

.macro HR
        RESTORE_ALL
.endm
