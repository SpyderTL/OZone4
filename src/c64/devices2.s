; OZone4 - device classes, lists, graphics (extra segment at $C000).

.include "zero.inc"

; device scratch in zero page (unused by the main OS)
PX       = $80
PXH      = $81
PY       = $82
PYH      = $83
PLEN     = $84
PLENH    = $85
PC       = $86

DLX2     = $88
DLX2H   = $89
DLY2     = $8a
DLY2H   = $8b
DDX      = $8c
DDXH    = $8d
DDY      = $8e
DDYH    = $8f
DSX      = $90
DSXH    = $91
DSY      = $92
DSYH    = $93
DERR     = $94
DERRH   = $95
DE2      = $96
DE2H    = $97
D0       = $68
D0H      = $69
D1       = $6a
D1H      = $6b
D2       = $6c
D2H      = $6d
D3       = $6e
D3H      = $6f
D4       = $70
D4H      = $71
D5       = $72
D5H      = $73
D6       = $74
D6H      = $75
D7       = $76
D7H      = $77
D8       = $78
D8H      = $79
D9       = $7a
D9H      = $7b
D10      = $7c
D10H     = $7d

; renderer target and scratch in free zero page
TGT      = $a0
TW       = $a1
TWH      = $a2
TH       = $a3
THH      = $a4
TPTR     = $a5
TPTRH    = $a6
V0       = $a7
V1       = $a8
V2       = $a9
V3       = $aa
V4       = $ab
V5       = $ac
V6       = $ad
V7       = $ae

.export list_class, objectlist_class, boolean_class, bytearray_class, array_instance_methods
.export device_class, storagedevice_class, removablestorage_class, partition_class
.export filesystem_class, commodorefilesystem_class, folder_class, file_class
.export graphicsdevice_class, vic2graphicsdevice_class, displaymode_class
.export renderer_class, vic2renderer_class, consolerenderer_class
.export image_class, imagerenderer_class
.export networkdevice_class, network_class, networkconnection_class
.export internetconnection_class, internetpacket_class, tcppacket_class
.export udppacket_class, ipaddress_class
.export audio_device_class, sidaudiodevice_class
.export handler_system_get_devices, handler_system_get_console_devices, handler_system_get_keyboard_devices, handler_system_get_clock_devices
.export handler_system_get_storage_devices, handler_system_get_graphics_devices, handler_system_get_audio_devices, handler_system_get_network_devices
.export devices_initialize
.export iec_send_command_byte, iec_release_bus, iec_delay_short, iec_wait_ack, iec_wait_clock_low, return_this
.export string_argument, integer_argument, integer_this_value, integer_result, print_bytes
.import make_string, make_integer16, integer16_to_string, integer16_to_decimal, memory_copy, multiply_unsigned16
.import text_to_string, text_get_class, text_create, text_get_name
.import span_get_this, span_get_result, set_span, allocate_bytes, object_new, is_error
.import string_class, integer16_class, console_write
.import argument_zero, argument_at, object_to_string, call_instance, call_static
.import class_object_of, error_message, error_argument_missing, error_argument_type
.import error_index_range, error_overflow, error_out_of_memory
.import message_clear, message_add_zero_terminated, message_add_memory, message_add_character, message_finish, message_buffer, message_pointer
.import array_class, objectarray_class, method_class, handler_class_get_methods
.import this_is_array, print_object
.import handler_get_class, handler_string_length
.import handler_file_open, handler_file_read, handler_file_close, handler_file_to_string
.import handler_storage_read_block

.segment "EXTRA"

; ---------------------------------------------------------------
; helpers
return_this:
        lda zpThis
        sta zpResult
        lda zpThis+1
        sta zpResult+1
        rts

object_class_name_string:
        ldy #OBJ_CLASS
        lda (zpThis),y
        sta zpB
        iny
        lda (zpThis),y
        sta zpB+1
        ldy #CLS_NAME
        lda (zpB),y
        sta zpA
        iny
        lda (zpB),y
        sta zpA+1
        ldy #CLS_NAMELEN
        lda (zpB),y
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string

; A/X = class, zpPtr = data, zpE = length. Out: zpResult.
new_object_span:
        sta zpClass
        stx zpClass+1
        lda zpPtr
        sta D2
        lda zpPtr+1
        sta D2H
        lda zpE
        sta D3
        lda zpE+1
        sta D3H
        lda zpClass
        ldx zpClass+1
        jsr object_new
        bcs new_object_span_fail
        lda D2
        sta zpC
        lda D2H
        sta zpC+1
        lda D3
        sta zpCount
        lda D3H
        sta zpCount+1
        jsr set_span
        clc
        rts
new_object_span_fail:
        jmp error_out_of_memory

; zpE = capacity. Out: zpResult = ObjectList, carry clear on success.
make_object_list:
        lda zpE
        sta D0
        lda zpE+1
        sta D0H
        lda zpE
        asl
        sta zpCount
        lda zpE+1
        rol
        sta zpCount+1
        lda zpCount
        ora zpCount+1
        bne :+
        lda #2
        sta zpCount
:
        jsr allocate_bytes
        bcc :+
        jmp error_out_of_memory
:
        lda zpC
        sta D1
        lda zpC+1
        sta D1H
        lda #<objectlist_class
        ldx #>objectlist_class
        jsr object_new
        bcc :+
        jmp error_out_of_memory
:
        lda D1
        sta zpC
        lda D1H
        sta zpC+1
        lda #0
        sta zpCount
        sta zpCount+1
        jsr set_span
        ldy #6
        lda D0
        sta (zpResult),y
        iny
        lda D0H
        sta (zpResult),y
        clc
        rts

; zpE = cap, data at zpPtr? build list from zero-terminated pointer table in zpPtr.
; Out: zpResult.
build_list:
        lda zpPtr
        sta D2
        lda zpPtr+1
        sta D2H
        lda #0
        sta D3
        lda #0
        sta D3H
        lda D2
        sta zpC
        lda D2H
        sta zpC+1
build_list_count:
        ldy #0
        lda (zpC),y
        iny
        ora (zpC),y
        beq build_list_count_done
        inc D3
        lda zpC
        clc
        adc #2
        sta zpC
        bcc build_list_count
        inc zpC+1
        jmp build_list_count
build_list_count_done:
        lda #8
        sta zpE
        lda #0
        sta zpE+1
        jsr make_object_list
        jsr is_error
        bcc :+
        jmp build_list_done
        :
        ldy #OBJ_START
        lda (zpResult),y
        sta D4
        iny
        lda (zpResult),y
        sta D4H
        lda D2
        sta zpC
        lda D2H
        sta zpC+1
        lda D4
        sta zpPtr
        lda D4H
        sta zpPtr+1
        ldx D3
build_list_copy:
        cpx #0
        beq build_list_done
        ldy #0
        lda (zpC),y
        sta (zpPtr),y
        iny
        lda (zpC),y
        sta (zpPtr),y
        lda zpC
        clc
        adc #2
        sta zpC
        bcc :+
        inc zpC+1
:
        lda zpPtr
        clc
        adc #2
        sta zpPtr
        bcc :+
        inc zpPtr+1
:
        dex
        jmp build_list_copy
build_list_done:
        lda D3
        asl
        sta D5
        lda #0
        sta D5H
        ldy #OBJ_LEN
        lda D5
        sta (zpResult),y
        iny
        lda D5H
        sta (zpResult),y
        rts

; ---------------------------------------------------------------
; class list for lists and booleans
array_instance_methods:
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word text_get_size
        .byte 7
        .word handler_list_get_size
        .word 0
instance_methods_empty:
        .word 0

list_class:
        .word text_list
        .byte 4, 0
        .word array_class
        .word array_instance_methods
        .word 0
        .word 0, 0, 0
objectlist_class:
        .word text_object_list
        .byte 10, 0
        .word list_class
        .word object_list_instance_methods
        .word object_list_static_methods
        .word 0, 0, 0
boolean_class:
        .word text_boolean
        .byte 7, 0
        .word 0
        .word boolean_instance_methods
        .word boolean_static_methods
        .word 0, 0, 0
bytearray_instance_methods:
        .word text_get_size
        .byte 7
        .word handler_string_length
        .word 0
bytearray_class:
        .word text_byte_array
        .byte 9, 0
        .word array_class
        .word bytearray_instance_methods
        .word 0
        .word 0, 0, 0

object_list_instance_methods:
        .word text_get
        .byte 3
        .word handler_list_get
        .word text_set
        .byte 3
        .word handler_list_set
        .word text_add
        .byte 3
        .word handler_list_add
        .word text_remove
        .byte 6
        .word handler_list_remove
        .word text_get_capacity
        .byte 11
        .word handler_list_get_capacity
        .word text_first
        .byte 5
        .word handler_list_first
        .word text_last
        .byte 4
        .word handler_list_last
        .word 0
object_list_static_methods:
        .word text_create
        .byte 6
        .word handler_list_create
        .word 0
boolean_instance_methods:
        .word text_to_string
        .byte 8
        .word handler_boolean_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
boolean_static_methods:
        .word text_true
        .byte 4
        .word handler_boolean_true
        .word text_false
        .byte 5
        .word handler_boolean_false
        .word 0

text_object_list:  .byte "ObjectList"
text_list = text_object_list + 6
text_device:      .byte "Device"
text_get_writer:   .byte "GetWriter"
text_set_graphics_mode: .byte "SetGraphicsMode"
text_ip_address:   .byte "IPAddress"

text_boolean:     .byte "Boolean"
text_byte_array:   .byte "ByteArray"
text_get_size:     .byte "GetSize"
text_get = text_get_writer + 0
text_set = text_set_graphics_mode + 0
text_add = text_ip_address + 2
text_remove:      .byte "Remove"
text_get_capacity: .byte "GetCapacity"
text_first:       .byte "First"
text_last:        .byte "Last"
text_true:        .byte "True"
text_false:       .byte "False"

; ---------------------------------------------------------------
; ObjectList methods
handler_list_create:
        ldx #0
        jsr argument_at
        bcs handler_list_create_default
        jsr integer_convert
        bcc :+
        jmp handler_list_create_done
        :
        lda zpF+1
        bmi handler_list_create_bad
        lda zpF
        sta zpE
        lda zpF+1
        sta zpE+1
        jmp make_object_list
handler_list_create_default:
        lda #8
        sta zpE
        lda #0
        sta zpE+1
        jmp make_object_list
handler_list_create_bad:
        jmp error_argument_type
handler_list_create_done:
        rts

handler_list_get_size:
        jsr span_get_this
        lsr zpCount+1
        ror zpCount
        lda zpCount
        sta zpE
        lda zpCount+1
        sta zpE+1
        jmp integer_result

handler_list_get_capacity:
        ldy #6
        lda (zpThis),y
        sta zpE
        iny
        lda (zpThis),y
        sta zpE+1
        jmp integer_result

handler_list_get:
        jsr integer_argument
        bcc :+
        jmp handler_list_get_done
        :
        jsr span_get_this
        lsr zpCount+1
        ror zpCount
        lda zpF+1
        bne handler_list_get_range
        lda zpF
        cmp zpCount
        bcs handler_list_get_range
        asl zpF
        rol zpF+1
        lda zpA
        clc
        adc zpF
        sta zpPtr
        lda zpA+1
        adc zpF+1
        sta zpPtr+1
        ldy #0
        lda (zpPtr),y
        sta zpResult
        iny
        lda (zpPtr),y
        sta zpResult+1
        rts
handler_list_get_range:
        jmp error_index_range
handler_list_get_done:
        rts

handler_list_set:
        ldx #1
        jsr argument_at
        bcc :+
        jmp handler_list_set_missing
        :
        lda zpArg
        sta D2
        lda zpArg+1
        sta D2H
        jsr integer_argument
        bcc :+
        jmp handler_list_set_done
        :
        jsr span_get_this
        lsr zpCount+1
        ror zpCount
        lda zpF+1
        bne handler_list_set_range
        lda zpF
        cmp zpCount
        bcs handler_list_set_range
        asl zpF
        rol zpF+1
        lda zpA
        clc
        adc zpF
        sta zpPtr
        lda zpA+1
        adc zpF+1
        sta zpPtr+1
        ldy #0
        lda D2
        sta (zpPtr),y
        iny
        lda D2H
        sta (zpPtr),y
        jmp return_this
handler_list_set_missing:
        jmp error_argument_missing
handler_list_set_range:
        jmp error_index_range
handler_list_set_done:
        rts

handler_list_first:
        jsr span_get_this
        lda zpCount
        ora zpCount+1
        beq handler_list_first_range
        ldy #0
        lda (zpA),y
        sta zpResult
        iny
        lda (zpA),y
        sta zpResult+1
        rts
handler_list_first_range:
        jmp error_index_range

handler_list_last:
        jsr span_get_this
        lda zpCount
        ora zpCount+1
        beq handler_list_last_range
        lda zpA
        clc
        adc zpCount
        sta zpPtr
        lda zpA+1
        adc zpCount+1
        sta zpPtr+1
        lda zpPtr
        bne :+
        dec zpPtr+1
:
        dec zpPtr
        lda zpPtr
        bne :+
        dec zpPtr+1
:
        dec zpPtr
        ldy #0
        lda (zpPtr),y
        sta zpResult
        iny
        lda (zpPtr),y
        sta zpResult+1
        rts
handler_list_last_range:
        jmp error_index_range

handler_list_add:
        ldx #0
        jsr argument_at
        bcc :+
        jmp handler_list_add_missing
        :
        lda zpArg
        sta D2
        lda zpArg+1
        sta D2H
        jsr span_get_this
        lda zpA
        sta D5
        lda zpA+1
        sta D5H
        lda zpCount
        sta D6
        lda zpCount+1
        sta D6H
        lda zpCount
        lsr zpCount+1
        ror zpCount
        lda zpCount
        sta D3
        ldy #6
        lda (zpThis),y
        sta D4
        iny
        lda (zpThis),y
        sta D4H
        lda D4H
        bne handler_list_add_append
        lda D3
        cmp D4
        bcs handler_list_add_grow
handler_list_add_append:
        lda D5
        clc
        adc D6
        sta zpC
        lda D5H
        adc D6H
        sta zpC+1
        ldy #0
        lda D2
        sta (zpC),y
        iny
        lda D2H
        sta (zpC),y
        ldy #OBJ_LEN
        lda (zpThis),y
        clc
        adc #2
        sta (zpThis),y
        iny
        lda (zpThis),y
        adc #0
        sta (zpThis),y
        jmp return_this
handler_list_add_grow:
        lda D4
        ora D4H
        bne handler_list_add_double
        lda #1
        sta D7
        lda #0
        sta D7H
        jmp handler_list_add_allocate
handler_list_add_double:
        lda D4
        asl
        sta D7
        lda D4H
        rol
        sta D7H
        bcc handler_list_add_allocate
        jmp error_overflow
handler_list_add_allocate:
        lda D7
        asl
        sta zpCount
        lda D7H
        rol
        sta zpCount+1
        bcc :+
        jmp error_out_of_memory
:
        jsr allocate_bytes
        bcc :+
        jmp error_out_of_memory
:
        lda zpC
        sta D8
        lda zpC+1
        sta D8H
        lda D5
        sta zpA
        lda D5H
        sta zpA+1
        lda D8
        sta zpPtr
        lda D8H
        sta zpPtr+1
        lda D6
        sta zpCount
        lda D6H
        sta zpCount+1
        jsr memory_copy
        lda D8
        sta D5
        lda D8H
        sta D5H
        ldy #OBJ_START
        lda D8
        sta (zpThis),y
        iny
        lda D8H
        sta (zpThis),y
        ldy #6
        lda D7
        sta (zpThis),y
        iny
        lda D7H
        sta (zpThis),y
        jmp handler_list_add_append
handler_list_add_missing:
        jmp error_argument_missing

handler_list_remove:
        jsr integer_argument
        bcc :+
        jmp handler_list_remove_done
        :
        jsr span_get_this
        lsr zpCount+1
        ror zpCount
        lda zpF+1
        bne handler_list_remove_range
        lda zpF
        cmp zpCount
        bcs handler_list_remove_range
        asl zpF
        rol zpF+1
        lda zpA
        clc
        adc zpF
        sta zpPtr
        lda zpA+1
        adc zpF+1
        sta zpPtr+1
        lda zpCount
        sta D2
        lda zpF
        lsr
        sta D3
handler_list_remove_loop:
        inc D3
        lda D3
        cmp D2
        bcc :+
        jmp handler_list_remove_shift_done
        :
        lda zpPtr
        clc
        adc #2
        sta zpC
        lda zpPtr+1
        adc #0
        sta zpC+1
        ldy #0
        lda (zpC),y
        sta (zpPtr),y
        iny
        lda (zpC),y
        sta (zpPtr),y
        lda zpPtr
        clc
        adc #2
        sta zpPtr
        bcc handler_list_remove_loop
        inc zpPtr+1
        jmp handler_list_remove_loop
handler_list_remove_shift_done:
        ldy #OBJ_LEN
        lda (zpThis),y
        sec
        sbc #2
        sta (zpThis),y
        iny
        lda (zpThis),y
        sbc #0
        sta (zpThis),y
        jmp return_this
handler_list_remove_range:
        jmp error_index_range
handler_list_remove_done:
        rts

; ---------------------------------------------------------------
; Boolean
boolean_true_data:  .byte 1
boolean_false_data: .byte 0

handler_boolean_true:
        jsr devices_initialize
        lda boolean_true_object
        sta zpResult
        lda boolean_true_object+1
        sta zpResult+1
        rts
handler_boolean_false:
        jsr devices_initialize
        lda boolean_false_object
        sta zpResult
        lda boolean_false_object+1
        sta zpResult+1
        rts
handler_boolean_to_string:
        jsr span_get_this
        ldy #0
        lda (zpA),y
        beq handler_boolean_to_string_false
        lda #<string_true
        sta zpA
        lda #>string_true
        sta zpA+1
        lda #4
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string
handler_boolean_to_string_false:
        lda #<string_false
        sta zpA
        lda #>string_false
        sta zpA+1
        lda #5
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string
string_true:  .byte "true"
string_false: .byte "false"

; ---------------------------------------------------------------
; Device base
device_instance_methods:
        .word text_get_name
        .byte 7
        .word handler_device_get_name
        .word text_get_kind
        .byte 7
        .word handler_device_get_kind
        .word text_to_string
        .byte 8
        .word handler_device_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0

device_class:
        .word text_device
        .byte 6, 0
        .word 0
        .word device_instance_methods
        .word 0
        .word 0, 0, 0

handler_device_get_name:
        jsr span_get_this
        ldy #0
        lda (zpA),y
        sta zpC
        iny
        lda (zpA),y
        sta zpC+1
        ldy #2
        lda (zpA),y
        sta zpCount
        lda #0
        sta zpCount+1
        lda zpC
        sta zpA
        lda zpC+1
        sta zpA+1
        jmp make_string

handler_device_get_kind:
        jsr span_get_this
        ldy #4
        lda (zpA),y
        sta zpC
        iny
        lda (zpA),y
        sta zpC+1
        ldy #6
        lda (zpA),y
        sta zpCount
        lda #0
        sta zpCount+1
        lda zpC
        sta zpA
        lda zpC+1
        sta zpA+1
        jmp make_string

handler_device_to_string:
        jsr message_clear
        ldy #OBJ_CLASS
        lda (zpThis),y
        sta zpB
        iny
        lda (zpThis),y
        sta zpB+1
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
        lda #<string_colon
        ldx #>string_colon
        jsr message_add_zero_terminated
        jsr span_get_this
        ldy #0
        lda (zpA),y
        sta zpC
        iny
        lda (zpA),y
        sta zpC+1
        ldy #2
        lda (zpA),y
        sta zpD
        lda zpC
        sta zpA
        lda zpC+1
        sta zpA+1
        jsr message_add_memory
        lda #<message_buffer
        sta zpA
        lda #>message_buffer
        sta zpA+1
        lda message_pointer
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string
string_colon: .byte ": ", 0

; ---------------------------------------------------------------
; storage classes
storagedevice_class:
        .word text_storage_device
        .byte 13, 0
        .word device_class
        .word storage_device_instance_methods
        .word 0
        .word 0, 0, 0
removablestorage_class:
        .word text_removable_storage
        .byte 16, 0
        .word storagedevice_class
        .word removable_storage_instance_methods
        .word 0
        .word 0, 0, 0
partition_class:
        .word text_partition
        .byte 9, 0
        .word 0
        .word partition_instance_methods
        .word 0
        .word 0, 0, 0
filesystem_class:
        .word text_file_system
        .byte 10, 0
        .word 0
        .word filesystem_instance_methods
        .word 0
        .word 0, 0, 0
commodorefilesystem_class:
        .word text_commodore_file_system
        .byte 19, 0
        .word filesystem_class
        .word instance_methods_empty
        .word 0
        .word 0, 0, 0
folder_class:
        .word text_folder
        .byte 6, 0
        .word 0
        .word folder_instance_methods
        .word 0
        .word 0, 0, 0
file_class:
        .word text_file
        .byte 4, 0
        .word 0
        .word file_instance_methods
        .word file_static_methods
        .word 0, 0, 0

storage_device_instance_methods:
        .word text_get_removable
        .byte 12
        .word handler_storage_get_removable
        .word text_get_block_size
        .byte 12
        .word handler_storage_get_block_size
        .word text_read_block
        .byte 9
        .word handler_storage_read_block
        .word text_write_block
        .byte 10
        .word handler_storage_write_block
        .word text_get_reader
        .byte 9
        .word handler_no_disk
        .word text_get_partitions
        .byte 13
        .word handler_storage_get_partitions
        .word text_get_file_system
        .byte 13
        .word handler_storage_get_file_system
        .word 0
removable_storage_instance_methods:
        .word text_eject
        .byte 5
        .word handler_removable_eject
        .word 0
partition_instance_methods:
        .word text_get_block_size
        .byte 12
        .word handler_storage_get_block_size
        .word text_read_block
        .byte 9
        .word handler_storage_read_block
        .word text_write_block
        .byte 10
        .word handler_storage_write_block
        .word text_get_reader
        .byte 9
        .word handler_no_disk
        .word text_get_file_system
        .byte 13
        .word handler_storage_get_file_system
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
filesystem_instance_methods:
        .word text_get_reader
        .byte 9
        .word handler_no_disk
        .word text_get_files
        .byte 8
        .word handler_empty_list
        .word text_get_all_files
        .byte 11
        .word handler_empty_list
        .word text_get_folders
        .byte 10
        .word handler_empty_list
        .word text_get_all_folders
        .byte 13
        .word handler_empty_list
        .word text_to_string
        .byte 8
        .word handler_object_class_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
folder_instance_methods:
        .word text_get_name
        .byte 7
        .word handler_device_get_name
        .word text_get_files
        .byte 8
        .word handler_empty_list
        .word text_get_all_files
        .byte 11
        .word handler_empty_list
        .word text_get_folders
        .byte 10
        .word handler_empty_list
        .word text_get_all_folders
        .byte 13
        .word handler_empty_list
        .word text_to_string
        .byte 8
        .word handler_object_class_to_string
        .word 0
file_instance_methods:
        .word text_read
        .byte 4
        .word handler_file_read
        .word text_write
        .byte 5
        .word handler_no_disk
        .word text_close
        .byte 5
        .word handler_file_close
        .word text_lines
        .byte 5
        .word handler_empty_list
        .word text_get_reader
        .byte 9
        .word handler_no_disk
        .word text_get_writer
        .byte 9
        .word handler_no_disk
        .word text_to_string
        .byte 8
        .word handler_file_to_string
        .word 0
file_static_methods:
        .word text_open
        .byte 4
        .word handler_file_open
        .word 0

text_storage_device: .byte "StorageDevice"
text_removable_storage: .byte "RemovableStorage"
text_commodore_file_system: .byte "CommodoreFileSystem"
text_file_system = text_commodore_file_system + 9
text_get_partitions: .byte "GetPartitions"
text_partition = text_get_partitions + 3
text_get_folders: .byte "GetFolders"
text_folder = text_get_folders + 3
text_file = text_file_system + 0
text_get_removable: .byte "GetRemovable"
text_get_block_size: .byte "GetBlockSize"
text_read_block: .byte "ReadBlock"
text_write_block: .byte "WriteBlock"
text_get_reader: .byte "GetReader"
text_get_file_system: .byte "GetFileSystem"
text_eject: .byte "Eject"
text_get_files: .byte "GetFiles"
text_get_all_files: .byte "GetAllFiles"
text_get_all_folders: .byte "GetAllFolders"
text_get_kind: .byte "GetKind"
text_read = text_read_block + 0
text_write = text_get_writer + 3
text_close: .byte "Close"
text_lines: .byte "Lines"
text_open: .byte "Open"

string_no_disk: .byte "No disk in drive", 0
handler_no_disk:
        lda #<string_no_disk
        ldx #>string_no_disk
        jmp error_message

handler_object_class_to_string:
        jmp object_class_name_string

handler_empty_list:
        lda #0
        sta zpE
        sta zpE+1
        jmp make_object_list

handler_storage_get_removable:
        jsr devices_initialize
        lda boolean_true_object
        sta zpResult
        lda boolean_true_object+1
        sta zpResult+1
        rts

handler_storage_get_block_size:
        lda #0
        sta zpE
        lda #1
        sta zpE+1
        jmp integer_result

handler_storage_write_block:
        ldx #1
        jsr argument_at
        bcs :+
        jmp handler_no_disk
:
        jmp error_argument_missing

handler_removable_eject:
        jmp return_this

handler_storage_get_partitions:
        jsr devices_initialize
        lda #<partitions_table
        sta zpPtr
        lda #>partitions_table
        sta zpPtr+1
        jmp build_list

handler_storage_get_file_system:
        jsr devices_initialize
        lda device_file_system_object
        sta zpResult
        lda device_file_system_object+1
        sta zpResult+1
        rts

; descriptors (name ptr, len, kind ptr, len)
storage_device_descriptor:
        .word name_drive8
        .byte 12, 0
        .word name_kind_storage
        .byte 7, 0
graphics_device_descriptor:
        .word name_vic
        .byte 6, 0
        .word name_kind_graphics
        .byte 8, 0
console_device_descriptor:
        .word name_screen
        .byte 6, 0
        .word name_kind_console
        .byte 7, 0
keyboard_device_descriptor:
        .word name_keyboard
        .byte 8, 0
        .word name_kind_keyboard
        .byte 8, 0
clock_device_descriptor:
        .word name_clock
        .byte 5, 0
        .word name_kind_clock
        .byte 5, 0
partition_descriptor:
        .byte 0,0,0,0,0,0,0,0
file_system_descriptor:
        .byte 0,0,0,0,0,0,0,0
display_mode_descriptor:
        .word 0, 320, 200, 16
renderer_descriptor:
        .byte 0,0,0,0,0,0,0,0
name_drive8: .byte "Disk Drive 8"
name_vic:    .byte "VIC-II"
name_screen:    .byte "Screen"
name_keyboard:    .byte "Keyboard"
name_clock:  .byte "Clock"
name_kind_storage:  .byte "storage"
name_kind_graphics: .byte "graphics"
name_kind_console:  .byte "console"
name_kind_keyboard: .byte "keyboard"
name_kind_clock:    .byte "clock"

; ---------------------------------------------------------------
; graphics classes
graphicsdevice_class:
        .word text_graphics_device
        .byte 14, 0
        .word device_class
        .word graphics_device_instance_methods
        .word 0
        .word 0, 0, 0
vic2graphicsdevice_class:
        .word text_vic2_device
        .byte 18, 0
        .word graphicsdevice_class
        .word instance_methods_empty
        .word 0
        .word 0, 0, 0
displaymode_class:
        .word text_display_mode
        .byte 11, 0
        .word 0
        .word display_mode_instance_methods
        .word 0
        .word 0, 0, 0
renderer_class:
        .word text_renderer
        .byte 8, 0
        .word 0
        .word renderer_instance_methods
        .word 0
        .word 0, 0, 0
vic2renderer_class:
        .word text_vic2_renderer
        .byte 12, 0
        .word renderer_class
        .word instance_methods_empty
        .word 0
        .word 0, 0, 0
consolerenderer_class:
        .word text_console_renderer
        .byte 15, 0
        .word renderer_class
        .word instance_methods_empty
        .word 0
        .word 0, 0, 0
image_class:
        .word text_image
        .byte 5, 0
        .word 0
        .word image_instance_methods
        .word image_static_methods
        .word 0
        .word 0, 0, 0
imagerenderer_class:
        .word text_image_renderer
        .byte 13, 0
        .word renderer_class
        .word instance_methods_empty
        .word 0
        .word 0, 0, 0

graphics_device_instance_methods:
        .word text_set_graphics_mode
        .byte 15
        .word handler_graphics_set_graphics_mode
        .word text_get_modes
        .byte 8
        .word handler_graphics_get_modes
        .word text_set_mode
        .byte 7
        .word handler_graphics_set_mode
        .word text_clear
        .byte 5
        .word handler_graphics_clear
        .word text_set_pixel
        .byte 8
        .word handler_set_pixel_common
        .word text_get_renderer
        .byte 11
        .word handler_graphics_get_renderer
        .word 0
display_mode_instance_methods:
        .word text_get_index
        .byte 8
        .word handler_display_mode_get_index
        .word text_get_width
        .byte 8
        .word handler_display_mode_get_width
        .word text_get_height
        .byte 9
        .word handler_display_mode_get_height
        .word text_get_color_count
        .byte 13
        .word handler_display_mode_get_colors
        .word text_to_string
        .byte 8
        .word handler_display_mode_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
renderer_instance_methods:
        .word text_set_pixel
        .byte 8
        .word handler_set_pixel_common
        .word text_draw_line
        .byte 8
        .word handler_draw_line
        .word text_draw_horizontal_line
        .byte 18
        .word handler_draw_horizontal_line
        .word text_draw_vertical_line
        .byte 16
        .word handler_draw_vertical_line
        .word text_draw_rectangle
        .byte 13
        .word handler_draw_rectangle
        .word text_fill_rectangle
        .byte 13
        .word handler_fill_rectangle
        .word text_draw_image
        .byte 9
        .word handler_draw_image
        .word text_to_string
        .byte 8
        .word handler_object_class_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0

text_vic2_device: .byte "Vic2GraphicsDevice"
text_graphics_device = text_vic2_device + 4
text_display_mode: .byte "DisplayMode"
text_vic2_renderer: .byte "Vic2Renderer"
text_renderer = text_vic2_renderer + 4
text_console_renderer: .byte "ConsoleRenderer"
text_get_modes: .byte "GetModes"
text_set_mode: .byte "SetMode"
text_clear: .byte "Clear"
text_set_pixel: .byte "SetPixel"
text_get_renderer: .byte "GetRenderer"
text_get_index: .byte "GetIndex"
text_get_width: .byte "GetWidth"
text_get_height: .byte "GetHeight"
text_get_color_count: .byte "GetColorCount"
text_draw_line: .byte "DrawLine"
text_draw_horizontal_line: .byte "DrawHorizontalLine"
text_draw_vertical_line: .byte "DrawVerticalLine"
text_draw_rectangle: .byte "DrawRectangle"
text_fill_rectangle: .byte "FillRectangle"
text_draw_image: .byte "DrawImage"
image_instance_methods:
        .word text_get_width
        .byte 8
        .word handler_image_get_width
        .word text_get_height
        .byte 9
        .word handler_image_get_height
        .word text_get_renderer
        .byte 11
        .word handler_image_get_renderer
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
image_static_methods:
        .word text_create
        .byte 6
        .word handler_image_create
        .word 0
text_image_renderer: .byte "ImageRenderer"
text_image = text_image_renderer
string_mode_text: .byte "320x200, 16 colors"
string_mode_error_1: .byte "Graphics mode ", 0
string_mode_error_2: .byte "x", 0
string_mode_error_3: .byte " with ", 0
string_mode_error_4: .byte " colors is not available", 0

; ---------------------------------------------------------------
; network classes (C64 has no network hardware; methods still exist)
networkdevice_class:
        .word text_network_device
        .byte 13, 0
        .word device_class
        .word network_device_instance_methods
        .word 0
        .word 0, 0, 0
network_class:
        .word text_network
        .byte 7, 0
        .word 0
        .word network_instance_methods
        .word 0
        .word 0, 0, 0
networkconnection_class:
        .word text_network_connection
        .byte 17, 0
        .word 0
        .word network_connection_instance_methods
        .word 0
        .word 0, 0, 0
internetconnection_class:
        .word text_internet_connection
        .byte 18, 0
        .word networkconnection_class
        .word internet_connection_instance_methods
        .word 0
        .word 0, 0, 0
internetpacket_class:
        .word text_internet_packet
        .byte 14, 0
        .word 0
        .word internet_packet_instance_methods
        .word internet_packet_static_methods
        .word 0, 0, 0
tcppacket_class:
        .word text_tcp_packet
        .byte 9, 0
        .word internetpacket_class
        .word tcp_packet_instance_methods
        .word tcp_packet_static_methods
        .word 0, 0, 0
udppacket_class:
        .word text_udp_packet
        .byte 9, 0
        .word internetpacket_class
        .word udp_packet_instance_methods
        .word udp_packet_static_methods
        .word 0, 0, 0
ipaddress_class:
        .word text_ip_address
        .byte 9, 0
        .word 0
        .word ip_address_instance_methods
        .word ip_address_static_methods
        .word 0, 0, 0

network_device_instance_methods:
        .word text_get_hardware_address
        .byte 18
        .word handler_not_supported
        .word text_get_networks
        .byte 11
        .word handler_not_supported
        .word text_connect
        .byte 7
        .word handler_not_supported
        .word text_enable_promiscuous
        .byte 21
        .word handler_not_supported
        .word text_disable_promiscuous
        .byte 22
        .word handler_not_supported
        .word 0
network_instance_methods:
        .word text_get_name
        .byte 7
        .word handler_no_disk
        .word text_get_signal
        .byte 17
        .word handler_not_supported
        .word text_get_virtual_network
        .byte 19
        .word handler_not_supported
        .word text_to_string
        .byte 8
        .word handler_object_class_to_string
        .word 0
network_connection_instance_methods:
        .word text_send
        .byte 4
        .word handler_not_supported
        .word text_receive
        .byte 7
        .word handler_not_supported
        .word text_close
        .byte 5
        .word return_this
        .word text_get_internet_connection
        .byte 21
        .word handler_not_supported
        .word 0
internet_connection_instance_methods:
        .word text_get_ip4
        .byte 13
        .word handler_not_supported
        .word text_get_ip6
        .byte 13
        .word handler_not_supported
        .word text_get_gateway4
        .byte 18
        .word handler_not_supported
        .word text_get_gateway6
        .byte 18
        .word handler_not_supported
        .word text_send
        .byte 4
        .word handler_not_supported
        .word text_receive
        .byte 7
        .word handler_not_supported
        .word text_get_address
        .byte 10
        .word handler_not_supported
        .word 0
internet_packet_instance_methods:
        .word text_get_source
        .byte 16
        .word handler_not_supported
        .word text_get_destination
        .byte 21
        .word handler_not_supported
        .word text_get_data
        .byte 7
        .word handler_not_supported
        .word 0
internet_packet_static_methods:
        .word text_create
        .byte 6
        .word handler_not_supported
        .word 0
tcp_packet_instance_methods:
        .word text_get_source_port
        .byte 13
        .word handler_not_supported
        .word text_get_destination_port
        .byte 18
        .word handler_not_supported
        .word 0
tcp_packet_static_methods:
        .word text_create
        .byte 6
        .word handler_not_supported
        .word 0
udp_packet_instance_methods:
        .word text_get_source_port
        .byte 12
        .word handler_not_supported
        .word text_get_destination_port
        .byte 15
        .word handler_not_supported
        .word 0
udp_packet_static_methods:
        .word text_create
        .byte 6
        .word handler_not_supported
        .word 0
ip_address_instance_methods:
        .word text_to_string
        .byte 8
        .word handler_not_supported
        .word text_get_bytes
        .byte 8
        .word handler_not_supported
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
ip_address_static_methods:
        .word text_create
        .byte 6
        .word handler_not_supported
        .word 0

text_network_device: .byte "NetworkDevice"
text_network = text_network_device + 0
text_network_connection: .byte "NetworkConnection"
text_connect = text_network_connection + 7
text_internet_packet: .byte "InternetPacket"
text_tcp_packet: .byte "TcpPacket"
text_udp_packet: .byte "UdpPacket"
text_get_internet_connection: .byte "GetInternetConnection"
text_internet_connection = text_get_internet_connection + 3
text_get_ip4: .byte "GetIPAddress4"
text_get_hardware_address: .byte "GetHardwareAddress"
text_get_networks: .byte "GetNetworks"
text_enable_promiscuous: .byte "EnablePromiscuousMode"
text_disable_promiscuous: .byte "DisablePromiscuousMode"
text_get_signal: .byte "GetSignalStrength"
text_get_virtual_network: .byte "GetVirtualNetworkId"
text_send: .byte "Send"
text_receive: .byte "Receive"
text_get_ip6: .byte "GetIPAddress6"
text_get_gateway4: .byte "GetGatewayAddress4"
text_get_gateway6: .byte "GetGatewayAddress6"
text_get_address: .byte "GetAddress"
text_get_source: .byte "GetSourceAddress"
text_get_destination: .byte "GetDestinationAddress"
text_get_data: .byte "GetData"
text_get_source_port: .byte "GetSourcePort"
text_get_destination_port: .byte "GetDestinationPort"
text_get_bytes: .byte "GetBytes"
string_not_supported: .byte "Not supported on this platform", 0
handler_not_supported:
        lda #<string_not_supported
        ldx #>string_not_supported
        jmp error_message

; ---------------------------------------------------------------
; graphics implementation
.segment "EXTRA2"
enable_graphics:
        lda $dd00
        and #$fc
        ora #GRAPH_BANK
        sta $dd00
        lda $d011
        ora #$20
        sta $d011
        lda #$08                ; screen at bank start, bitmap at bank+$2000
        sta $d018
        rts

handler_graphics_set_graphics_mode:
        jsr enable_graphics
        jmp return_this

handler_graphics_clear:
        jsr integer_argument
        bcc :+
        rts
:
        jsr enable_graphics
        lda zpF
        and #$0f
        sta D0
        asl
        asl
        asl
        asl
        ora D0
        sta D1
        lda #<BITMAP
        sta zpPtr
        lda #>BITMAP
        sta zpPtr+1
        lda #$40
        sta zpCount
        lda #$1f
        sta zpCount+1
        lda #0
        jsr fill_memory
        lda #<GRAPH_SCREEN
        sta zpPtr
        lda #>GRAPH_SCREEN
        sta zpPtr+1
        lda #$e8
        sta zpCount
        lda #$03
        sta zpCount+1
        lda D1
        jsr fill_memory
        jmp return_this
fill_memory:
        sta V2
fill_memory_loop:
        ldy #0
        lda V2
        sta (zpPtr),y
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne fill_memory_loop
        rts

handler_graphics_get_modes:
        jsr devices_initialize
        lda #<modes_table
        sta zpPtr
        lda #>modes_table
        sta zpPtr+1
        jmp build_list

handler_graphics_set_mode:
        lda #<D0
        sta zpSave1
        lda #>D0
        sta zpSave1+1
        ldx #0
        ldy #3
        jsr get_int_args
        bcs handler_graphics_set_mode_done
        ; match 320, 200, 16
        lda D0
        cmp #$40
        bne handler_graphics_set_mode_bad
        lda D0H
        cmp #$01
        bne handler_graphics_set_mode_bad
        lda D1
        cmp #$c8
        bne handler_graphics_set_mode_bad
        lda D1H
        bne handler_graphics_set_mode_bad
        lda D2
        cmp #16
        bne handler_graphics_set_mode_bad
        lda D2H
        bne handler_graphics_set_mode_bad
        jsr enable_graphics
        jmp return_this
handler_graphics_set_mode_bad:
        jsr message_clear
        lda #<string_mode_error_1
        ldx #>string_mode_error_1
        jsr message_add_zero_terminated
        lda #0
        sta V5
bad_loop:
        ldy V5
        lda D0,y
        sta zpA
        iny
        lda D0,y
        sta zpA+1
        jsr integer16_to_decimal
        lda zpCount
        sta zpD
        jsr message_add_memory
        ldy V5
        cpy #4
        beq bad_suffix
        lda #<string_mode_error_2
        ldx #>string_mode_error_2
        cpy #0
        beq :+
        lda #<string_mode_error_3
        ldx #>string_mode_error_3
:
        jsr message_add_zero_terminated
        inc V5
        inc V5
        jmp bad_loop
bad_suffix:
        lda #<string_mode_error_4
        ldx #>string_mode_error_4
        jsr message_add_zero_terminated
        jmp message_finish
handler_graphics_set_mode_done:
        rts

handler_graphics_get_renderer:
        jsr devices_initialize
        lda device_renderer_object
        sta zpResult
        lda device_renderer_object+1
        sta zpResult+1
        rts

; DisplayMode getters: data words at offsets 0,2,4,6
handler_display_mode_get_index:
        lda #0
        sta zpF
        sta zpF+1
        jmp display_mode_value
handler_display_mode_get_width:
        lda #2
        sta zpF
        lda #0
        sta zpF+1
        jmp display_mode_value
handler_display_mode_get_height:
        lda #4
        sta zpF
        lda #0
        sta zpF+1
        jmp display_mode_value
handler_display_mode_get_colors:
        lda #6
        sta zpF
        lda #0
        sta zpF+1
display_mode_value:
        jsr span_get_this
        ldy zpF
        lda (zpA),y
        sta zpE
        iny
        lda (zpA),y
        sta zpE+1
        jmp integer_result
handler_display_mode_to_string:
        lda #<string_mode_text
        sta zpA
        lda #>string_mode_text
        sta zpA+1
        lda #18
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string

; ---------------------------------------------------------------
; Renderer helpers
; Set the drawing target from zpThis (the renderer object).
renderer_setup:
        ldy #OBJ_CLASS
        lda (zpThis),y
        cmp #<imagerenderer_class
        bne renderer_screen
        iny
        lda (zpThis),y
        cmp #>imagerenderer_class
        bne renderer_screen
        ; ImageRenderer data: width, height, pixel data pointer.
        jsr span_get_this
        ldy #0
        lda (zpA),y
        sta TW
        iny
        lda (zpA),y
        sta TWH
        iny
        lda (zpA),y
        sta TH
        iny
        lda (zpA),y
        sta THH
        iny
        lda (zpA),y
        sta TPTR
        iny
        lda (zpA),y
        sta TPTRH
        lda #1
        sta TGT
        rts
renderer_screen:
        lda #0
        sta TGT
        lda #$40
        sta TW
        lda #$01
        sta TWH
        lda #200
        sta TH
        lda #0
        sta THH
        rts

; X = argument index. Out: zpF = Integer16 value; carry set on error.
get_int_arg:
        jsr argument_at
        bcc get_int_arg_ok
        jsr error_argument_missing
        sec
        rts
get_int_arg_ok:
        jmp integer_convert

; X = first arg index, Y = count, zpSave1 = destination.
; Store Integer16 values at consecutive addresses. Carry set on error.
; X is left at the next argument index.
get_int_args:
        sty V5
gi_loop:
        jsr argument_at
        bcc gi_have
        jsr error_argument_missing
        sec
        rts
gi_have:
        jsr integer_convert
        bcs gi_fail
        ldy #0
        lda zpF
        sta (zpSave1),y
        iny
        lda zpF+1
        sta (zpSave1),y
        inc zpSave1
        inc zpSave1
        inx
        dec V5
        bne gi_loop
        clc
gi_fail:
        rts

; zpF = color value -> PC (0..15 on the VIC-II, 0..255 on an image).
set_color:
        lda zpF
        ldx TGT
        beq set_color_screen
        sta PC
        rts
set_color_screen:
        and #$0f
        sta PC
        rts

; Carry set when PX/PY is outside the current target.
check_xy:
        lda PXH
        bmi check_xy_bad
        cmp TWH
        bcc check_xy_x_ok
        bne check_xy_bad
        lda PX
        cmp TW
        bcs check_xy_bad
check_xy_x_ok:
        lda PYH
        bmi check_xy_bad
        cmp THH
        bcc check_xy_y_ok
        bne check_xy_bad
        lda PY
        cmp TH
        bcs check_xy_bad
check_xy_y_ok:
        clc
        rts
check_xy_bad:
        sec
        rts

; V0/V1 <= TW or TH? Carry set when greater.
check_le_width:
        lda V1
        cmp TWH
        bcc check_le_ok
        bne check_le_bad
        lda V0
        cmp TW
        bcc check_le_ok
        beq check_le_ok
check_le_bad:
        sec
        rts
check_le_height:
        lda V1
        cmp THH
        bcc check_le_ok
        bne check_le_bad
        lda V0
        cmp TH
        bcc check_le_ok
        beq check_le_ok
        sec
        rts
check_le_ok:
        clc
        rts

; Plot one pixel at PX/PY with color PC on the current target.
plot_pixel:
        lda TGT
        beq :+
        jmp plot_pixel_image
:
        ; VIC-II hires bitmap, 320x200.
        lda PY
        lsr a
        lsr a
        lsr a
        sta V0
        asl a
        asl a
        clc
        adc V0                  ; row * 5
        sta V0
        lda #0
        sta V1
        asl V0
        rol V1
        asl V0
        rol V1
        asl V0
        rol V1                  ; row * 40
        lda PX
        lsr a
        lsr a
        lsr a
        sta V3
        lda PXH
        beq :+
        lda V3
        ora #$20                ; x >= 256: add 32 cells
        sta V3
:
        lda V0
        clc
        adc V3
        sta V0
        lda V1
        adc #0
        sta V1
        ; screen byte: high nibble = foreground, low nibble = background
        lda V0
        clc
        adc #<GRAPH_SCREEN
        sta V3
        lda V1
        adc #>GRAPH_SCREEN
        sta V4
        ldy #0
        lda (V3),y
        and #$0f
        sta V5
        lda PC
        asl a
        asl a
        asl a
        asl a
        ora V5
        sta (V3),y
        ; bitmap byte: cell * 8 + (y & 7)
        asl V0
        rol V1
        asl V0
        rol V1
        asl V0
        rol V1
        lda PY
        and #$07
        clc
        adc V0
        sta V3
        lda V1
        adc #>BITMAP
        sta V4
        lda PX
        and #$07
        tax
        lda pixel_bit_mask,x
        ldy #0
        ora (V3),y
        sta (V3),y
        rts
plot_pixel_image:
        ; offset = y * width + x
        lda PY
        sta zpA
        lda PYH
        sta zpA+1
        lda TW
        sta zpB
        lda TWH
        sta zpB+1
        jsr multiply_unsigned16
        lda PX
        clc
        adc zpC
        sta V3
        lda PXH
        adc zpC+1
        sta V4
        lda V3
        clc
        adc TPTR
        sta V3
        lda V4
        adc TPTRH
        sta V4
        ldy #0
        lda PC
        sta (V3),y
        rts
pixel_bit_mask: .byte $80, $40, $20, $10, $08, $04, $02, $01

handler_out_of_bounds:
        jmp error_index_range

; SetPixel(x,y,color)
handler_set_pixel_common:
        jsr renderer_setup
        lda #<PX
        sta zpSave1
        lda #>PX
        sta zpSave1+1
        ldx #0
        ldy #2
        jsr get_int_args
        bcs set_pixel_done
        jsr get_int_arg
        bcs set_pixel_done
        jsr set_color
        jsr check_xy
        bcs set_pixel_bounds
        jsr plot_pixel
        jmp return_this
set_pixel_bounds:
        jmp handler_out_of_bounds
set_pixel_done:
        rts

; DrawHorizontalLine(x,y,len,color)
handler_draw_horizontal_line:
        jsr renderer_setup
        lda #<PX
        sta zpSave1
        lda #>PX
        sta zpSave1+1
        ldx #0
        ldy #3
        jsr get_int_args
        bcs hline_done
        jsr get_int_arg
        bcs hline_done
        jsr set_color
        jsr check_xy
        bcs hline_bounds
        lda PLENH
        bmi hline_bounds
        lda PX
        clc
        adc PLEN
        sta V0
        lda PXH
        adc PLENH
        bcs hline_bounds
        sta V1
        jsr check_le_width
        bcs hline_bounds
        jsr draw_horizontal_line_raw
        jmp return_this
hline_bounds:
        jmp handler_out_of_bounds
hline_done:
        rts
draw_horizontal_line_raw:
        lda PLEN
        ora PLENH
        beq draw_hline_done
draw_hline_loop:
        jsr plot_pixel
        inc PX
        bne :+
        inc PXH
:
        lda PLEN
        bne :+
        dec PLENH
:
        dec PLEN
        lda PLEN
        ora PLENH
        bne draw_hline_loop
draw_hline_done:
        rts

; DrawVerticalLine(x,y,len,color)
handler_draw_vertical_line:
        jsr renderer_setup
        lda #<PX
        sta zpSave1
        lda #>PX
        sta zpSave1+1
        ldx #0
        ldy #3
        jsr get_int_args
        bcs vline_done
        jsr get_int_arg
        bcs vline_done
        jsr set_color
        jsr check_xy
        bcs vline_bounds
        lda PLENH
        bmi vline_bounds
        lda PY
        clc
        adc PLEN
        sta V0
        lda PYH
        adc PLENH
        bcs vline_bounds
        sta V1
        jsr check_le_height
        bcs vline_bounds
        jsr draw_vertical_line_raw
        jmp return_this
vline_bounds:
        jmp handler_out_of_bounds
vline_done:
        rts
draw_vertical_line_raw:
        lda PLEN
        ora PLENH
        beq draw_vline_done
draw_vline_loop:
        jsr plot_pixel
        inc PY
        bne :+
        inc PYH
:
        lda PLEN
        bne :+
        dec PLENH
:
        dec PLEN
        lda PLEN
        ora PLENH
        bne draw_vline_loop
draw_vline_done:
        rts

; Parse x,y,w,h,color into D0..D3, PC. Carry set on error.
rectangle_arguments:
        lda #<D0
        sta zpSave1
        lda #>D0
        sta zpSave1+1
        ldx #0
        ldy #4
        jsr get_int_args
        bcs rectangle_arguments_fail
        jsr get_int_arg
        bcs rectangle_arguments_fail
        jsr set_color
        clc
        rts
rectangle_arguments_fail:
        sec
        rts

; Carry set when the rectangle D0..D3 is invalid for the target.
check_rectangle:
        lda D0H
        ora D1H
        ora D2H
        ora D3H
        bmi check_rectangle_bad
        lda D2
        ora D2H
        beq check_rectangle_bad
        lda D3
        ora D3H
        beq check_rectangle_bad
        lda D0
        clc
        adc D2
        sta V0
        lda D0H
        adc D2H
        bcs check_rectangle_bad
        sta V1
        jsr check_le_width
        bcs check_rectangle_bad
        lda D1
        clc
        adc D3
        sta V0
        lda D1H
        adc D3H
        bcs check_rectangle_bad
        sta V1
        jsr check_le_height
        bcs check_rectangle_bad
        clc
        rts
check_rectangle_bad:
        sec
        rts

; DrawRectangle(x,y,w,h,color)
load_h_rect:
        lda D0
        sta PX
        lda D0H
        sta PXH
        lda D1
        sta PY
        lda D1H
        sta PYH
        lda D2
        sta PLEN
        lda D2H
        sta PLENH
        rts
load_v_rect:
        lda D0
        sta PX
        lda D0H
        sta PXH
        lda D1
        sta PY
        lda D1H
        sta PYH
        lda D3
        sta PLEN
        lda D3H
        sta PLENH
        rts

handler_draw_rectangle:
        jsr renderer_setup
        jsr rectangle_arguments
        bcc :+
        jmp draw_rectangle_done
:
        jsr check_rectangle
        bcc :+
        jmp draw_rectangle_bounds
:
        ; top edge
        jsr load_h_rect
        jsr draw_horizontal_line_raw
        ; bottom edge at y + h - 1
        jsr load_h_rect
        lda PY
        clc
        adc D3
        sta PY
        lda PYH
        adc D3H
        sta PYH
        lda PY
        bne :+
        dec PYH
:
        dec PY
        jsr draw_horizontal_line_raw
        ; left edge
        jsr load_v_rect
        jsr draw_vertical_line_raw
        ; right edge at x + w - 1
        jsr load_v_rect
        lda PX
        clc
        adc D2
        sta PX
        lda PXH
        adc D2H
        sta PXH
        lda PX
        bne :+
        dec PXH
:
        dec PX
        jsr draw_vertical_line_raw
        jmp return_this
draw_rectangle_bounds:
        jmp handler_out_of_bounds
draw_rectangle_done:
        rts

; FillRectangle(x,y,w,h,color)
handler_fill_rectangle:
        jsr renderer_setup
        jsr rectangle_arguments
        bcs fill_rectangle_done
        jsr check_rectangle
        bcs fill_rectangle_bounds
fill_rectangle_row:
        jsr load_h_rect
        jsr draw_horizontal_line_raw
        inc D1
        bne :+
        inc D1H
:
        lda D3
        bne :+
        dec D3H
:
        dec D3
        lda D3
        ora D3H
        bne fill_rectangle_row
        jmp return_this
fill_rectangle_bounds:
        jmp handler_out_of_bounds
fill_rectangle_done:
        rts

; DrawLine(x1,y1,x2,y2,color)
handler_draw_line:
        jsr renderer_setup
        lda #<D0
        sta zpSave1
        lda #>D0
        sta zpSave1+1
        ldx #0
        ldy #4
        jsr get_int_args
        bcc :+
        jmp draw_line_done
:
        jsr get_int_arg
        bcc :+
        jmp draw_line_done
:
        jsr set_color
        ; check both end points
        lda D0
        sta PX
        lda D0H
        sta PXH
        lda D1
        sta PY
        lda D1H
        sta PYH
        jsr check_xy
        bcc :+
        jmp draw_line_bounds
:
        lda D2
        sta PX
        lda D2H
        sta PXH
        lda D3
        sta PY
        lda D3H
        sta PYH
        jsr check_xy
        bcc :+
        jmp draw_line_bounds
:
        ; restore start point
        lda D0
        sta PX
        lda D0H
        sta PXH
        lda D1
        sta PY
        lda D1H
        sta PYH
        ; dx = abs(x2 - x1)
        lda D2
        sec
        sbc PX
        sta DDX
        lda D2H
        sbc PXH
        sta DDXH
        bmi draw_line_dx_negative
        lda #1
        sta DSX
        lda #0
        sta DSXH
        jmp draw_line_dy
draw_line_dx_negative:
        sec
        lda #0
        sbc DDX
        sta DDX
        lda #0
        sbc DDXH
        sta DDXH
        lda #$ff
        sta DSX
        sta DSXH
draw_line_dy:
        ; dy = y2 - y1; use DDY = -abs(dy)
        lda D3
        sec
        sbc PY
        sta DDY
        lda D3H
        sbc PYH
        sta DDYH
        bmi draw_line_dy_negative
        lda #1
        sta DSY
        lda #0
        sta DSYH
        sec
        lda #0
        sbc DDY
        sta DDY
        lda #0
        sbc DDYH
        sta DDYH
        jmp draw_line_err
draw_line_dy_negative:
        lda #$ff
        sta DSY
        sta DSYH
draw_line_err:
        lda DDX
        clc
        adc DDY
        sta DERR
        lda DDXH
        adc DDYH
        sta DERRH
draw_line_loop:
        jsr plot_pixel
        lda PX
        cmp D2
        bne draw_line_step
        lda PXH
        cmp D2H
        bne draw_line_step
        lda PY
        cmp D3
        bne draw_line_step
        lda PYH
        cmp D3H
        bne draw_line_step
        jmp return_this
draw_line_step:
        lda DERR
        asl
        sta DE2
        lda DERRH
        rol
        sta DE2H
        lda DE2
        sec
        sbc DDY
        lda DE2H
        sbc DDYH
        bmi draw_line_no_x
        lda DERR
        clc
        adc DDY
        sta DERR
        lda DERRH
        adc DDYH
        sta DERRH
        lda PX
        clc
        adc DSX
        sta PX
        lda PXH
        adc DSXH
        sta PXH
draw_line_no_x:
        lda DE2
        sec
        sbc DDX
        tax
        lda DE2H
        sbc DDXH
        bmi draw_line_y_step
        bne draw_line_loop
        txa
        bne draw_line_loop
draw_line_y_step:
        lda DERR
        clc
        adc DDX
        sta DERR
        lda DERRH
        adc DDXH
        sta DERRH
        lda PY
        clc
        adc DSY
        sta PY
        lda PYH
        adc DSYH
        sta PYH
        jmp draw_line_loop
draw_line_bounds:
        jmp handler_out_of_bounds
draw_line_done:
        rts

; DrawImage(image, x, y)
handler_draw_image:
        jsr renderer_setup
        ldx #0
        jsr argument_at
        bcc :+
        jmp draw_image_missing
:
        ldy #OBJ_START
        lda (zpArg),y
        sta zpB
        iny
        lda (zpArg),y
        sta zpB+1
        ldy #0
:
        lda (zpB),y
        sta D4,y
        iny
        cpy #4
        bne :-
        lda zpB
        clc
        adc #4
        sta D9
        lda zpB+1
        adc #0
        sta D9H
        lda #<D0
        sta zpSave1
        lda #>D0
        sta zpSave1+1
        ldx #1
        ldy #2
        jsr get_int_args
        bcs draw_image_done
        lda D4
        ora D4H
        beq draw_image_done
        lda D5
        ora D5H
        beq draw_image_done
        lda D1
        sta PY
        lda D1H
        sta PYH
draw_image_row:
        lda D0
        sta PX
        lda D0H
        sta PXH
        lda D4
        sta D8
        lda D4H
        sta D8H
draw_image_col:
        ldy #0
        lda (D9),y
        inc D9
        bne :+
        inc D9H
:
        ldx TGT
        bne :+
        and #$0f
:
        sta PC
        jsr check_xy
        bcs draw_image_skip
        jsr plot_pixel
draw_image_skip:
        inc PX
        bne :+
        inc PXH
:
        lda D8
        bne :+
        dec D8H
:
        dec D8
        lda D8
        ora D8H
        bne draw_image_col
        inc PY
        bne :+
        inc PYH
:
        lda D5
        bne :+
        dec D5H
:
        dec D5
        lda D5
        ora D5H
        bne draw_image_row
draw_image_done:
        jmp return_this
draw_image_missing:
        jmp error_argument_missing

; ---------------------------------------------------------------
; Image class methods
; Image.Create(width, height)
handler_image_create:
        lda #<D0
        sta zpSave1
        lda #>D0
        sta zpSave1+1
        ldx #0
        ldy #2
        jsr get_int_args
        bcc :+
        jmp image_create_done
:
        lda D0H
        ora D1H
        bpl :+
        jmp image_create_bad
:
        lda D0
        sta zpA
        lda D0H
        sta zpA+1
        lda D1
        sta zpB
        lda D1H
        sta zpB+1
        jsr multiply_unsigned16
        lda zpD
        ora zpD+1
        bne image_create_oom
        lda zpC
        clc
        adc #4
        sta zpCount
        lda zpC+1
        adc #0
        sta zpCount+1
        bcs image_create_oom
        jsr allocate_bytes
        bcs image_create_oom
        lda zpCount
        sta zpSave2
        lda zpCount+1
        sta zpSave2+1
        lda zpC
        sta zpPtr
        lda zpC+1
        sta zpPtr+1
        ldy #0
image_create_zero:
        lda #0
        sta (zpPtr),y
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne image_create_zero
        lda #<image_class
        ldx #>image_class
        jsr object_new
        bcs image_create_oom
        lda zpSave2
        sta zpCount
        lda zpSave2+1
        sta zpCount+1
        jsr set_span
        ldy #0
:
        lda D0,y
        sta (zpC),y
        iny
        cpy #4
        bne :-
image_create_done:
        rts
image_create_bad:
        jmp error_argument_type
image_create_oom:
        jmp error_out_of_memory

handler_image_get_width:
        lda #0
        sta zpF
        sta zpF+1
        jmp display_mode_value
handler_image_get_height:
        lda #2
        sta zpF
        lda #0
        sta zpF+1
        jmp display_mode_value

handler_image_get_renderer:
        jsr span_get_this
        lda zpA
        sta zpB
        lda zpA+1
        sta zpB+1
        lda #6
        sta zpCount
        lda #0
        sta zpCount+1
        jsr allocate_bytes
        bcs image_renderer_fail
        lda #<imagerenderer_class
        ldx #>imagerenderer_class
        jsr object_new
        bcs image_renderer_fail
        ldy #0
:
        lda (zpB),y
        sta (zpC),y
        iny
        cpy #4
        bne :-
        lda zpB
        clc
        adc #4
        sta (zpC),y
        iny
        lda zpB+1
        adc #0
        sta (zpC),y
        lda #6
        sta zpCount
        lda #0
        sta zpCount+1
        jsr set_span
        rts
image_renderer_fail:
        jmp error_out_of_memory

; audio classes
.segment "EXTRA2"
audio_device_class:
        .word text_audio_device
        .byte 11, 0
        .word device_class
        .word audio_device_instance_methods
        .word 0
        .word 0, 0, 0
sidaudiodevice_class:
        .word text_sid_audio
        .byte 14, 0
        .word audio_device_class
        .word instance_methods_empty
        .word 0
        .word 0, 0, 0
audio_device_instance_methods:
        .word text_play
        .byte 4
        .word handler_not_supported
        .word text_stop
        .byte 4
        .word handler_not_supported
        .word 0
audio_device_descriptor:
        .word name_sid
        .byte 8, 0
        .word name_kind_audio
        .byte 5, 0
text_sid_audio: .byte "SidAudioDevice"
text_audio_device = text_sid_audio + 3
text_play: .byte "Play"
text_stop: .byte "Stop"
name_sid: .byte "MOS 6581"
name_kind_audio: .byte "audio"

; ---------------------------------------------------------------
; device objects and System.Get*Devices
.segment "BSS"
device_ready:     .res 1
device_graphics_object:  .res 2
device_console_object:   .res 2
device_keyboard_object:  .res 2
device_clock_object:     .res 2
device_partition_object:      .res 2
device_file_system_object:        .res 2
device_mode_object:      .res 2
device_renderer_object:    .res 2
device_audio_object:     .res 2
boolean_true_object: .res 2
boolean_false_object:.res 2
all_devices_table:       .res 20
graphics_devices_table:  .res 4
console_devices_table:   .res 4
keyboard_devices_table:  .res 4
clock_devices_table:     .res 4
network_devices_table:   .res 2
audio_devices_table:     .res 4
partitions_table:     .res 4
modes_table:     .res 4
.segment "EXTRA2"

; storage descriptors and scan list: drives 8, 9, 10, 11
drive_descriptor_table:
        .word storage_device_descriptor
        .word storage_device_descriptor_9
        .word storage_device_descriptor_10
        .word storage_device_descriptor_11
storage_device_descriptor_9:
        .word name_drive9
        .byte 12, 0
        .word name_kind_storage
        .byte 7, 0
storage_device_descriptor_10:
        .word name_drive10
        .byte 13, 0
        .word name_kind_storage
        .byte 7, 0
storage_device_descriptor_11:
        .word name_drive11
        .byte 13, 0
        .word name_kind_storage
        .byte 7, 0
name_drive9:  .byte "Disk Drive 9"
name_drive10: .byte "Disk Drive 10"
name_drive11: .byte "Disk Drive 11"

devices_initialize:
        lda device_ready
        beq :+
        jmp devices_initialize_done
        :
        lda #1
        sta device_ready
        ; booleans
        lda #<boolean_true_data
        sta zpPtr
        lda #>boolean_true_data
        sta zpPtr+1
        lda #1
        sta zpE
        lda #0
        sta zpE+1
        lda #<boolean_class
        ldx #>boolean_class
        jsr new_object_span
        lda zpResult
        sta boolean_true_object
        lda zpResult+1
        sta boolean_true_object+1
        lda #<boolean_false_data
        sta zpPtr
        lda #>boolean_false_data
        sta zpPtr+1
        lda #1
        sta zpE
        lda #0
        sta zpE+1
        lda #<boolean_class
        ldx #>boolean_class
        jsr new_object_span
        lda zpResult
        sta boolean_false_object
        lda zpResult+1
        sta boolean_false_object+1
        ; graphics
        lda #<graphics_device_descriptor
        sta zpPtr
        lda #>graphics_device_descriptor
        sta zpPtr+1
        lda #<vic2graphicsdevice_class
        ldx #>vic2graphicsdevice_class
        jsr new_device
        lda zpResult
        sta device_graphics_object
        lda zpResult+1
        sta device_graphics_object+1
        ; console
        lda #<console_device_descriptor
        sta zpPtr
        lda #>console_device_descriptor
        sta zpPtr+1
        lda #<device_class
        ldx #>device_class
        jsr new_device
        lda zpResult
        sta device_console_object
        lda zpResult+1
        sta device_console_object+1
        ; keyboard
        lda #<keyboard_device_descriptor
        sta zpPtr
        lda #>keyboard_device_descriptor
        sta zpPtr+1
        lda #<device_class
        ldx #>device_class
        jsr new_device
        lda zpResult
        sta device_keyboard_object
        lda zpResult+1
        sta device_keyboard_object+1
        ; clock
        lda #<clock_device_descriptor
        sta zpPtr
        lda #>clock_device_descriptor
        sta zpPtr+1
        lda #<device_class
        ldx #>device_class
        jsr new_device
        lda zpResult
        sta device_clock_object
        lda zpResult+1
        sta device_clock_object+1
        ; partition, filesystem, mode, renderer
        lda #<partition_descriptor
        sta zpPtr
        lda #>partition_descriptor
        sta zpPtr+1
        lda #<partition_class
        ldx #>partition_class
        jsr new_device
        lda zpResult
        sta device_partition_object
        lda zpResult+1
        sta device_partition_object+1
        lda #<file_system_descriptor
        sta zpPtr
        lda #>file_system_descriptor
        sta zpPtr+1
        lda #<commodorefilesystem_class
        ldx #>commodorefilesystem_class
        jsr new_device
        lda zpResult
        sta device_file_system_object
        lda zpResult+1
        sta device_file_system_object+1
        lda #<display_mode_descriptor
        sta zpPtr
        lda #>display_mode_descriptor
        sta zpPtr+1
        lda #<displaymode_class
        ldx #>displaymode_class
        jsr new_device
        lda zpResult
        sta device_mode_object
        lda zpResult+1
        sta device_mode_object+1
        lda #<renderer_descriptor
        sta zpPtr
        lda #>renderer_descriptor
        sta zpPtr+1
        lda #<vic2renderer_class
        ldx #>vic2renderer_class
        jsr new_device
        lda zpResult
        sta device_renderer_object
        lda zpResult+1
        sta device_renderer_object+1
        lda #<audio_device_descriptor
        sta zpPtr
        lda #>audio_device_descriptor
        sta zpPtr+1
        lda #<sidaudiodevice_class
        ldx #>sidaudiodevice_class
        jsr new_device
        lda zpResult
        sta device_audio_object
        lda zpResult+1
        sta device_audio_object+1
        ; tables (storage slots are filled by storage_scan_bus)
        lda device_graphics_object
        sta all_devices_table
        lda device_graphics_object+1
        sta all_devices_table+1
        lda device_console_object
        sta all_devices_table+2
        lda device_console_object+1
        sta all_devices_table+3
        lda device_keyboard_object
        sta all_devices_table+4
        lda device_keyboard_object+1
        sta all_devices_table+5
        lda device_clock_object
        sta all_devices_table+6
        lda device_clock_object+1
        sta all_devices_table+7
        lda device_audio_object
        sta all_devices_table+8
        lda device_audio_object+1
        sta all_devices_table+9
        lda device_graphics_object
        sta graphics_devices_table
        lda device_graphics_object+1
        sta graphics_devices_table+1
        lda #0
        sta graphics_devices_table+2
        sta graphics_devices_table+3
        lda device_console_object
        sta console_devices_table
        lda device_console_object+1
        sta console_devices_table+1
        lda #0
        sta console_devices_table+2
        sta console_devices_table+3
        lda device_keyboard_object
        sta keyboard_devices_table
        lda device_keyboard_object+1
        sta keyboard_devices_table+1
        lda #0
        sta keyboard_devices_table+2
        sta keyboard_devices_table+3
        lda device_clock_object
        sta clock_devices_table
        lda device_clock_object+1
        sta clock_devices_table+1
        lda #0
        sta clock_devices_table+2
        sta clock_devices_table+3
        lda #0
        sta network_devices_table
        sta network_devices_table+1
        lda device_audio_object
        sta audio_devices_table
        lda device_audio_object+1
        sta audio_devices_table+1
        lda #0
        sta audio_devices_table+2
        sta audio_devices_table+3
        lda device_partition_object
        sta partitions_table
        lda device_partition_object+1
        sta partitions_table+1
        lda #0
        sta partitions_table+2
        sta partitions_table+3
        lda device_mode_object
        sta modes_table
        lda device_mode_object+1
        sta modes_table+1
        lda #0
        sta modes_table+2
        sta modes_table+3
        jsr storage_initialize_drives
devices_initialize_done:
        rts

new_device:
        sta D0
        lda #8
        sta zpE
        lda #0
        sta zpE+1
        lda D0
        jmp new_object_span

handler_system_get_devices:
        jsr devices_initialize
        jsr storage_scan_bus
        lda #<all_devices_table
        sta zpPtr
        lda #>all_devices_table
        sta zpPtr+1
        jmp build_list
handler_system_get_console_devices:
        jsr devices_initialize
        lda #<console_devices_table
        sta zpPtr
        lda #>console_devices_table
        sta zpPtr+1
        jmp build_list
handler_system_get_keyboard_devices:
        jsr devices_initialize
        lda #<keyboard_devices_table
        sta zpPtr
        lda #>keyboard_devices_table
        sta zpPtr+1
        jmp build_list
handler_system_get_clock_devices:
        jsr devices_initialize
        lda #<clock_devices_table
        sta zpPtr
        lda #>clock_devices_table
        sta zpPtr+1
        jmp build_list
handler_system_get_storage_devices:
        jsr devices_initialize
        jsr storage_scan_bus
        lda #<(all_devices_table+10)
        sta zpPtr
        lda #>(all_devices_table+10)
        sta zpPtr+1
        jmp build_list
handler_system_get_graphics_devices:
        jsr devices_initialize
        lda #<graphics_devices_table
        sta zpPtr
        lda #>graphics_devices_table
        sta zpPtr+1
        jmp build_list
handler_system_get_audio_devices:
        jsr devices_initialize
        lda #<audio_devices_table
        sta zpPtr
        lda #>audio_devices_table
        sta zpPtr+1
        jmp build_list
handler_system_get_network_devices:
        jsr devices_initialize
        lda #<network_devices_table
        sta zpPtr
        lda #>network_devices_table
        sta zpPtr+1
        jmp build_list


.segment "EXTRA2"
; ---------------------------------------------------------------
; arg 0 must be a String.  Out: zpA = bytes, zpCount = length.
string_argument:
        jsr argument_zero
        bcs string_argument_missing
        ldy #OBJ_CLASS
        lda (zpArg),y
        sta zpC
        iny
        lda (zpArg),y
        sta zpC+1
        lda zpC
        cmp #<string_class
        bne string_argument_type_error
        lda zpC+1
        cmp #>string_class
        bne string_argument_type_error
        ldy #OBJ_START
        lda (zpArg),y
        sta zpA
        iny
        lda (zpArg),y
        sta zpA+1
        ldy #OBJ_LEN
        lda (zpArg),y
        sta zpCount
        iny
        lda (zpArg),y
        sta zpCount+1
        clc
        rts
string_argument_missing:
        jsr error_argument_missing
        sec
        rts
string_argument_type_error:
        jsr error_argument_type
        sec
        rts

; ---------------------------------------------------------------
; arg 0 must be an Integer16.  Out: zpF = value.
integer_argument:
        jsr argument_zero
        bcs integer_argument_missing
integer_convert:
        ldy #OBJ_CLASS
        lda (zpArg),y
        sta zpC
        iny
        lda (zpArg),y
        sta zpC+1
        lda zpC
        cmp #<integer16_class
        bne integer_argument_type_error
        lda zpC+1
        cmp #>integer16_class
        bne integer_argument_type_error
        ldy #OBJ_START
        lda (zpArg),y
        sta zpPtr
        iny
        lda (zpArg),y
        sta zpPtr+1
        ldy #0
        lda (zpPtr),y
        sta zpF
        iny
        lda (zpPtr),y
        sta zpF+1
        clc
        rts
integer_argument_missing:
        jsr error_argument_missing
        sec
        rts
integer_argument_type_error:
        jsr error_argument_type
        sec
        rts

; ---------------------------------------------------------------
; Receiver Integer16 value into zpE.
integer_this_value:
        jsr span_get_this
        lda zpA
        sta zpPtr
        lda zpA+1
        sta zpPtr+1
        ldy #0
        lda (zpPtr),y
        sta zpE
        iny
        lda (zpPtr),y
        sta zpE+1
        rts

; Integer16 result from the value in zpE.
integer_result:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        jmp make_integer16

; ---------------------------------------------------------------
; Write zpA/zpCount bytes with the console.
print_bytes:
        lda zpCount
        ora zpCount+1
        beq print_bytes_done
        lda zpA
        sta zpPtr
        lda zpA+1
        sta zpPtr+1
print_bytes_loop:
        ldy #0
        lda (zpPtr),y
        jsr console_write
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne print_bytes_loop
print_bytes_done:
        rts

; ---------------------------------------------------------------
; IEC serial bus scan for disk drives 8 to 11.
.segment "CODE"

IEC_DD00 = $dd00
IEC_DDRA = $dd02

; Create one RemovableStorage object for each drive number once.  The
; scan code below reuses these objects, so repeated scans do not create
; duplicate objects or use more memory.
storage_initialize_drives:
        ldy #0
storage_initialize_drives_loop:
        lda drive_descriptor_table,y
        sta zpPtr
        lda drive_descriptor_table+1,y
        sta zpPtr+1
        tya
        pha
        lda #<removablestorage_class
        ldx #>removablestorage_class
        jsr new_device
        pla
        tay
        lda zpResult
        sta zpDriveObjects,y
        lda zpResult+1
        sta zpDriveObjects+1,y
        iny
        iny
        cpy #8
        bne storage_initialize_drives_loop
        rts

; Scan the IEC bus for drives 8 to 11 and fill the storage part of
; all_devices_table with the objects of the drives that answer.
storage_scan_bus:
        lda #0
        sta zpIecCount
        lda #8
        sta zpIecDevice
storage_scan_loop:
        jsr iec_device_present
        bcs storage_scan_next
        lda zpIecDevice
        and #3
        asl
        tax
        ldy zpIecCount
        lda zpDriveObjects,x
        sta all_devices_table+10,y
        iny
        lda zpDriveObjects+1,x
        sta all_devices_table+10,y
        iny
        sty zpIecCount
storage_scan_next:
        inc zpIecDevice
        lda zpIecDevice
        cmp #12
        bne storage_scan_loop
        ldy zpIecCount
        lda #0
        sta all_devices_table+10,y
        iny
        sta all_devices_table+10,y
        rts

; Check whether the device in zpIecDevice answers as a talker.  Carry
; clear when it is present.  Leaves the bus released.
iec_device_present:
        lda zpIecDevice
        ora #$40                ; TALK to this device
        jsr iec_send_command_byte
        bcs iec_device_absent
        lda #$6f                ; secondary address 15
        jsr iec_send_command_byte
        bcs iec_device_absent
        lda IEC_DD00
        ora #$20                ; pull DATA low
        sta IEC_DD00
        lda IEC_DD00
        and #$e7                ; release ATN and CLK
        sta IEC_DD00
        jsr iec_wait_clock_low
        bcs iec_device_absent
        lda #$5f                ; UNTALK
        jsr iec_send_command_byte
        clc
iec_device_absent:
        jsr iec_release_bus
        rts

; Release ATN first, wait a little, then release CLK and DATA.
iec_release_bus:
        lda IEC_DD00
        and #$f7
        sta IEC_DD00
        jsr iec_delay_short
        lda IEC_DD00
        and #$c7
        sta IEC_DD00
        rts

; Short delay, about 60 microseconds.  Clobbers X.
iec_delay_short:
        ldx #4
iec_delay_short_loop:
        dex
        bne iec_delay_short_loop
        rts

; Long delay, about 1 millisecond.  Clobbers Y.
iec_delay_long:
        ldy #200
iec_delay_long_loop:
        dey
        bne iec_delay_long_loop
        rts

; Wait for DATA IN (bit 7) to be high.  Carry clear on success.
iec_wait_data_high:
        lda IEC_DD00
        and #$80
        beq iec_wait_data_high
        clc
        rts

; Wait for CLK IN (bit 6) to be low.  Carry clear on success.
iec_wait_clock_low:
        ldx #0
iec_wait_clock_low_loop:
        lda IEC_DD00
        and #$40
        beq iec_wait_clock_low_done
        dex
        bne iec_wait_clock_low_loop
        sec
        rts
iec_wait_clock_low_done:
        clc
        rts

; Wait for DATA IN (bit 7) to be low (acknowledge).  Carry clear on success.
iec_wait_ack:
        ldx #0
iec_wait_ack_loop:
        lda IEC_DD00
        and #$80
        beq iec_wait_ack_done
        dex
        bne iec_wait_ack_loop
        sec
        rts
iec_wait_ack_done:
        clc
        rts

; Send byte in A as an IEC command under ATN.  Carry clear if a device
; acknowledges the byte.  Leaves ATN and CLK low, DATA released.
iec_send_command_byte:
        sta zpIecByte
        lda #$3f
        sta IEC_DDRA
        lda #$0f                ; ATN low, CLK and DATA high (VIC bank 3)
        ldx #6
:
        dex
        bne :-
        lda #$1f                ; ATN and CLK low, DATA released
        sta IEC_DD00
        jsr iec_delay_long
        lda IEC_DD00
        and #$80                ; any device holding DATA low?
        bne iec_send_failed
        lda IEC_DD00
        and #$ef                ; release CLK
        sta IEC_DD00
        jsr iec_wait_data_high
        bcs iec_send_failed
        lda IEC_DD00
        ora #$10                ; CLK low: byte starts
        sta IEC_DD00
        ldy #8
iec_send_bit_loop:
        lsr zpIecByte
        lda IEC_DD00
        bcs iec_send_bit_one
        ora #$20                ; 0 bit pulls DATA low
        bne iec_send_bit_store
iec_send_bit_one:
        and #$df                ; 1 bit releases DATA
iec_send_bit_store:
        sta IEC_DD00
        jsr iec_delay_short
        lda IEC_DD00
        and #$ef                ; release CLK: bit is valid
        sta IEC_DD00
        jsr iec_delay_short
        lda IEC_DD00
        ora #$10                ; CLK low
        and #$df                ; release DATA
        sta IEC_DD00
        jsr iec_delay_short
        dey
        bne iec_send_bit_loop
        jmp iec_wait_ack
iec_send_failed:
        sec
        rts
