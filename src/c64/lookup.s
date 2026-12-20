; OZone4 - class and method lookup, error objects and messages.

.include "zero.inc"

.export class_find, find_method, name_matches, class_object_of, make_error
.export message_buffer, message_pointer, message_clear, message_add_zero_terminated, message_add_name, message_add_character, message_finish
.export message_add_memory
.export error_message, error_out_of_memory, error_argument_missing, error_argument_type, error_syntax
.export error_too_deep, error_unknown_class, error_no_method, error_overflow
.export error_literal_overflow, error_divide_by_zero, error_index_range

.import object_new, set_span, string_length, out_of_memory_object
.import class_list, error_class

message_buffer:     .res MSGSIZE
message_pointer:       .byte 0

; ---------------------------------------------------------------
; Compare zpName/zpNameLen with zpB/zpD.  Carry clear on a match.
name_matches:
        lda zpNameLen
        cmp zpD
        bne name_matches_no
        ldy #0
        cpy zpD
        beq name_matches_yes
name_matches_loop:
        lda (zpName),y
        cmp (zpB),y
        bne name_matches_no
        iny
        cpy zpD
        bne name_matches_loop
name_matches_yes:
        clc
        rts
name_matches_no:
        sec
        rts

; ---------------------------------------------------------------
; zpName/zpNameLen -> A/X class pointer, carry set when not found.
class_find:
        lda #<class_list
        sta zpPtr
        lda #>class_list
        sta zpPtr+1
class_find_loop:
        ldy #0
        lda (zpPtr),y
        sta zpB
        iny
        lda (zpPtr),y
        sta zpB+1
        ora zpB
        beq class_find_none
        ldy #CLS_NAMELEN
        lda (zpB),y
        sta zpD
        ldy #CLS_NAME
        lda (zpB),y
        sta zpC
        iny
        lda (zpB),y
        sta zpC+1
        lda zpB
        pha
        lda zpB+1
        pha
        lda zpC
        sta zpB
        lda zpC+1
        sta zpB+1
        jsr name_matches
        pla
        sta zpB+1
        pla
        sta zpB
        bcc class_find_found
        lda zpPtr
        clc
        adc #2
        sta zpPtr
        bcc class_find_loop
        inc zpPtr+1
        jmp class_find_loop
class_find_found:
        lda zpB
        ldx zpB+1
        clc
        rts
class_find_none:
        sec
        rts

; ---------------------------------------------------------------
; A/X = class, zpMode = CLS_IMETH or CLS_SMETH, zpName/zpNameLen.
; Out: A/X = handler, carry set when not found.
find_method:
        sta zpB
        stx zpB+1
find_method_class:
        ldy zpMode
        lda (zpB),y
        sta zpPtr
        iny
        lda (zpB),y
        sta zpPtr+1
        ora zpPtr
        beq find_method_none             ; no method table of this kind
find_method_entry:
        ldy #ME_NAME
        lda (zpPtr),y
        sta zpC
        iny
        lda (zpPtr),y
        ora zpC
        beq find_method_parent
        ldy #ME_LEN
        lda (zpPtr),y
        sta zpD
        lda zpB
        pha
        lda zpB+1
        pha
        lda zpC
        sta zpB
        ldy #ME_NAME+1
        lda (zpPtr),y
        sta zpB+1
        jsr name_matches
        pla
        sta zpB+1
        pla
        sta zpB
        bcc find_method_found
        lda zpPtr
        clc
        adc #ME_SIZE
        sta zpPtr
        bcc find_method_entry
        inc zpPtr+1
        jmp find_method_entry
find_method_found:
        ldy #ME_FUNC
        lda (zpPtr),y
        sta zpE
        iny
        lda (zpPtr),y
        sta zpE+1
        lda zpE
        ldx zpE+1
        clc
        rts
find_method_parent:
        ldy #CLS_PARENT
        lda (zpB),y
        sta zpC
        iny
        lda (zpB),y
        sta zpC+1
        ora zpC
        beq find_method_none
        lda zpC
        sta zpB
        lda zpC+1
        sta zpB+1
        jmp find_method_class
find_method_none:
        sec
        rts

; ---------------------------------------------------------------
; A/X = class pointer.  Out: zpResult = the Class object.
class_object_of:
        sta zpC
        stx zpC+1
        ldy #CLS_OBJ
        lda (zpC),y
        sta zpResult
        iny
        lda (zpC),y
        sta zpResult+1
        rts

; ---------------------------------------------------------------
; Build an Error object from the text in A/X.
make_error:
        sta zpA
        stx zpA+1
        jsr string_length
        sta zpCount
        lda #0
        sta zpCount+1
        lda zpA
        sta zpC
        lda zpA+1
        sta zpC+1
        lda #<error_class
        ldx #>error_class
        jsr object_new
        bcs make_error_done
        jmp set_span
make_error_done:
        sec
        rts

; ---------------------------------------------------------------
message_clear:
        lda #0
        sta message_pointer
        rts

message_add_character:
        ldx message_pointer
        sta message_buffer,x
        inc message_pointer
        rts

; zpA = bytes, zpD = length
message_add_memory:
        ldy #0
message_add_memory_loop:
        cpy zpD
        beq message_add_memory_done
        lda (zpA),y
        ldx message_pointer
        sta message_buffer,x
        inc message_pointer
        iny
        jmp message_add_memory_loop
message_add_memory_done:
        rts

message_add_zero_terminated:
        sta zpA
        stx zpA+1
        jsr string_length
        sta zpD
        jmp message_add_memory

message_add_name:
        lda zpName
        sta zpA
        lda zpName+1
        sta zpA+1
        lda zpNameLen
        sta zpD
        jmp message_add_memory

message_finish:
        ldx message_pointer
        lda #0
        sta message_buffer,x
        lda #<message_buffer
        ldx #>message_buffer
        jmp make_error

; ---------------------------------------------------------------
error_message:
        jmp make_error

error_out_of_memory:
        lda #<out_of_memory_object
        sta zpResult
        lda #>out_of_memory_object
        sta zpResult+1
        rts

error_argument_missing:
        lda #<error_text_argument_missing
        ldx #>error_text_argument_missing
        jmp make_error

error_argument_type:
        lda #<error_text_argument_type
        ldx #>error_text_argument_type
        jmp make_error

error_syntax:
        lda #<error_text_syntax
        ldx #>error_text_syntax
        jmp make_error

error_too_deep:
        lda #<error_text_too_deep
        ldx #>error_text_too_deep
        jmp make_error

error_divide_by_zero:
        lda #<error_text_divide_by_zero
        ldx #>error_text_divide_by_zero
        jmp make_error

error_index_range:
        lda #<error_text_index_range
        ldx #>error_text_index_range
        jmp make_error

error_literal_overflow:
        lda #<error_text_literal_overflow
        ldx #>error_text_literal_overflow
        jmp make_error

; Unknown class "Name"
error_unknown_class:
        jsr message_clear
        lda #<error_text_unknown_class
        ldx #>error_text_unknown_class
        jsr message_add_zero_terminated
        lda #'"'
        jsr message_add_character
        jsr message_add_name
        lda #'"'
        jsr message_add_character
        jmp message_finish

; ClassName has no function "Method"
error_no_method:
        jsr message_clear
        ldy #CLS_NAME
        lda (zpB),y
        sta zpA
        iny
        lda (zpB),y
        sta zpA+1
        ldy #CLS_NAMELEN
        lda (zpB),y
        sta zpD
        jsr message_add_memory
        lda #<error_text_no_method
        ldx #>error_text_no_method
        jsr message_add_zero_terminated
        lda #'"'
        jsr message_add_character
        jsr message_add_name
        lda #'"'
        jsr message_add_character
        jmp message_finish

; Integer16 overflow in Method
error_overflow:
        jsr message_clear
        lda #<error_text_overflow
        ldx #>error_text_overflow
        jsr message_add_zero_terminated
        jsr message_add_name
        jmp message_finish

error_text_out_of_memory:             .byte "Out of memory", 0
error_text_argument_missing:     .byte "Argument expected", 0
error_text_argument_type:        .byte "Wrong argument type", 0
error_text_syntax:          .byte "Syntax error", 0
error_text_too_deep:            .byte "Expression too deep", 0
error_text_divide_by_zero:        .byte "Divide by zero", 0
error_text_index_range:           .byte "Index out of range", 0
error_text_literal_overflow:    .byte "Integer16 overflow in literal", 0
error_text_unknown_class:         .byte "Unknown class ", 0
error_text_no_method:        .byte " has no function ", 0
error_text_overflow:        .byte "Integer16 overflow in ", 0
