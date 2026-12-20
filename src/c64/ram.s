; OZone4 - C64 entry of the operating system image (runs at $4000).

.include "zero.inc"

.export start

.import screen_init, keyboard_init, classes_init, shell_run, console_write
.import eval_line, obj_tostring

.segment "CODE"

start:
        lda #$34                ; BASIC and KERNAL read-only memories off
        sta $01
        lda #5
        sta $d020               ; debug marker: green
        sei
        cld
        ldx #$ff
        txs

        ; own interrupt vectors in RAM
        lda #<irq_null
        sta $fffe
        lda #>irq_null
        sta $ffff
        lda #<irq_null
        sta $fffa
        lda #>irq_null
        sta $fffb

        ; no interrupt sources
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #0
        sta $d01a
        lda #$ff
        sta $d019

        ; VIC-II: bank 0, screen $0400, characters from the lowercase ROM set at $1800
        lda $dd00
        and #$fc
        ora #$03
        sta $dd00
        lda #$16
        sta $d018
        lda #$1b
        sta $d011
        lda #$08
        sta $d016

        ; clear the variables
        ldx #2
        lda #0
clr:
        sta $00,x
        inx
        cpx #$80
        bne clr

        jsr screen_init
        jsr keyboard_init
        jsr classes_init
        cli
.ifdef DEBUG_SELFTEST
        jsr selftest
.endif
        jmp shell_run

.ifdef DEBUG_SELFTEST
; Evaluate one fixed line and print the result.  For emulator tests only.
selftest:
        ldx #0
        stx st_idx
st_loop:
        ldx st_idx
        cpx #7
        bcs stl_done
        inx
        stx st_idx
        dex
        txa
        asl
        tax
        lda st_tab,x
        sta zpPtr
        lda st_tab+1,x
        sta zpPtr+1
        ldy #0
st_copy:
        lda (zpPtr),y
        sta LINEBUF,y
        beq st_eval
        iny
        bne st_copy
st_eval:
        sty zpLineLen
        jsr eval_line
        lda zpResult
        sta zpThis
        lda zpResult+1
        sta zpThis+1
        jsr obj_tostring
        jsr st_print
        lda #$0d
        jsr console_write
        jmp st_loop
stl_done:
        rts
st_print:
        ldy #OBJ_START
        lda (zpResult),y
        sta zpA
        iny
        lda (zpResult),y
        sta zpA+1
        ldy #OBJ_LEN
        lda (zpResult),y
        sta zpCount
        iny
        lda (zpResult),y
        sta zpCount+1
stp_loop:
        lda zpCount
        ora zpCount+1
        beq stp_done
        ldy #0
        lda (zpA),y
        jsr console_write
        PTR_INC zpA
        COUNT_DEC
        jmp stp_loop
stp_done:
        rts
st1:    .byte "7.Subtract(9)", 0
st2:    .byte "10.Divide(3)", 0
st3:    .byte "5.Divide(0)", 0
st4:    .byte "12", 0
st5:    .byte "12345", 0
st6:    .byte "40000", 0
st7:    .byte "9.Add(3)", 0
st_tab: .word st1, st2, st3, st4, st5, st6, st7, 0
st_idx: .byte 0
.endif

irq_null:
        rti
