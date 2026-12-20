; OZone4 - line editor and read/evaluate/print loop.

.include "zero.inc"

.export shell_run, shell_loop

.import console_write, eval_line, obj_tostring, kb_poll

shell_run:
        jsr new_prompt

shell_loop:
        jsr kb_get
        cmp #$ff
        beq shell_loop
        cmp #$0d
        beq do_enter
        cmp #$7f
        beq do_delete
        cmp #$09
        beq shell_loop
        cmp #$20
        bcc shell_loop
        sta zpTmp
        lda zpLineLen
        cmp #LINEMAX
        bcs shell_loop
        tay
        lda zpTmp
        sta LINEBUF,y
        iny
        lda #0
        sta LINEBUF,y          ; zero byte after the line
        inc zpLineLen
        lda zpTmp
        jsr console_write
        jmp shell_loop

do_enter:
        lda #$0d
        jsr console_write
        jsr eval_line
        lda zpResult
        sta zpThis
        lda zpResult+1
        sta zpThis+1
        jsr obj_tostring
        jsr print_result
        lda #$0d
        jsr console_write
        jmp new_prompt

do_delete:
        lda zpLineLen
        beq shell_loop
        dec zpLineLen
        ldy zpLineLen
        lda #0
        sta LINEBUF,y          ; zero byte after the shorter line
        lda zpX
        beq shell_loop
        dec zpX
        lda #' '
        jsr console_write
        dec zpX
        jmp shell_loop

new_prompt:
        lda #0
        sta zpLineLen
        tay
        sta LINEBUF,y          ; empty line
        lda #'>'
        jsr console_write
        lda #' '
        jsr console_write
        jmp shell_loop

; Write the result object as text.
print_result:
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
pl_loop:
        lda zpCount
        ora zpCount+1
        beq pl_done
        ldy #0
        lda (zpA),y
        jsr console_write
        PTR_INC zpA
        COUNT_DEC
        jmp pl_loop
pl_done:
        rts

; Input character; with DEBUG_INPUT a fixed script is used for testing.
kb_get:
.ifdef DEBUG_INPUT
        ldx dbgpos
        lda dbgtext,x
        beq kb_real
        inc dbgpos
        rts
kb_real:
.endif
        jmp kb_poll

.ifdef DEBUG_INPUT
dbgpos:  .byte 0
dbgtext: .byte "2.Add(3)", $0d, $22, "HELLO", $22, ".Reverse()", $0d, 0
.endif
