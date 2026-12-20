; OZone4 - C64 entry of the operating system image (runs at $4000).

.include "zero.inc"

.export start

.import screen_initialize, keyboard_initialize, classes_initialize, shell_run, console_write
.import devices_initialize
.import evaluate_line, object_to_string

.segment "CODE"

start:
        lda #$2f                ; CPU port bits 0-2 are outputs
        sta $00
        lda #$35                ; BASIC and KERNAL read-only memories off, I/O on
        sta $01
        sei
        cld
        ldx #$ff
        txs

        ; own interrupt vectors in RAM
        lda #<null_interrupt_handler
        sta $fffe
        sta $fffa
        lda #>null_interrupt_handler
        sta $ffff
        sta $fffb

        ; no interrupt sources
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
.ifdef PRG_BUILD
        ; The PRG starts from BASIC, so stop the KERNAL CIA timers.
        lda #0
        sta $dc0e
        sta $dc0f
        sta $dd0e
        sta $dd0f
.endif
        lda #0
        sta $d01a
        lda #$ff
        sta $d019

        ; VIC-II: bank 0, screen $0400, characters from the lowercase ROM set at $1800
        lda #$3f                ; CIA2 port A bits 0-5 are outputs
        sta $dd02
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
clear_memory:
        sta $00,x
        inx
        cpx #$c0
        bne clear_memory
        ldx #0
clear_bss:
        sta BSSBUF,x
        inx
        bne clear_bss

        jsr screen_initialize
        jsr keyboard_initialize
        jsr classes_initialize
        jsr devices_initialize
.ifndef PRG_BUILD
        ; The PRG build starts from BASIC with interrupts already set up;
        ; keep them masked until the port owns a timer interrupt.
        cli
.endif
.ifdef DEBUG_SELFTEST
        jsr self_test
.endif
        jmp shell_run

.ifdef DEBUG_SELFTEST
; Evaluate one fixed line and print the result.  For emulator tests only.
self_test:
        ldx #0
        stx self_test_index
self_test_loop:
        ldx self_test_index
        cpx #7
        bcs self_test_done
        inx
        stx self_test_index
        dex
        txa
        asl
        tax
        lda self_test_table,x
        sta zpPtr
        lda self_test_table+1,x
        sta zpPtr+1
        ldy #0
self_test_copy_line:
        lda (zpPtr),y
        sta LINEBUF,y
        beq self_test_evaluate
        iny
        bne self_test_copy_line
self_test_evaluate:
        sty zpLineLen
        jsr evaluate_line
        lda zpResult
        sta zpThis
        lda zpResult+1
        sta zpThis+1
        jsr object_to_string
        jsr self_test_print
        lda #$0d
        jsr console_write
        jmp self_test_loop
self_test_done:
        rts
self_test_print:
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
self_test_print_loop:
        lda zpCount
        ora zpCount+1
        beq self_test_print_done
        ldy #0
        lda (zpA),y
        jsr console_write
        PTR_INC zpA
        COUNT_DEC
        jmp self_test_print_loop
self_test_print_done:
        rts
self_test_line_1:    .byte "7.Subtract(9)", 0
self_test_line_2:    .byte "10.Divide(3)", 0
self_test_line_3:    .byte "5.Divide(0)", 0
self_test_line_4:    .byte "12", 0
self_test_line_5:    .byte "12345", 0
self_test_line_6:    .byte "40000", 0
self_test_line_7:    .byte "9.Add(3)", 0
self_test_table: .word self_test_line_1, self_test_line_2, self_test_line_3, self_test_line_4, self_test_line_5, self_test_line_6, self_test_line_7, 0
self_test_index: .byte 0
.endif

null_interrupt_handler:
        rti
