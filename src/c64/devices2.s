; OZone4 - device classes, lists, graphics (extra segment at $C000).

.include "zero.inc"

; device scratch in zero page (unused by the main OS)
PX       = $80
PXH      = $81
PY       = $82
PYH     = $83
PC       = $84
PLEN     = $86
PLENH   = $87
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

.export list_class, objectlist_class, boolean_class, bytearray_class, array_instance_methods
.export device_class, storagedevice_class, removablestorage_class, partition_class
.export filesystem_class, commodorefilesystem_class, folder_class, file_class
.export graphicsdevice_class, vic2graphicsdevice_class, displaymode_class
.export renderer_class, vic2renderer_class, consolerenderer_class
.export networkdevice_class, network_class, networkconnection_class
.export internetconnection_class, internetpacket_class, tcppacket_class
.export udppacket_class, ipaddress_class
.export audio_device_class, sidaudiodevice_class
.export handler_system_get_devices, handler_system_get_console_devices, handler_system_get_keyboard_devices, handler_system_get_clock_devices
.export handler_system_get_storage_devices, handler_system_get_graphics_devices, handler_system_get_audio_devices, handler_system_get_network_devices
.export devices_initialize
.export iec_send_command_byte, iec_release_bus, iec_delay_short, iec_wait_ack, iec_wait_clock_low, return_this
.export string_argument, integer_argument, integer_this_value, integer_result, print_bytes
.import make_string, make_integer16, integer16_to_string, integer16_to_decimal, memory_copy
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
        .word return_this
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
        ora #$03
        sta $dd00
        lda $d011
        ora #$20
        sta $d011
        lda #$1e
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
graphics_clear_bitmap:
        ldy #0
        lda #0
        sta (zpPtr),y
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne graphics_clear_bitmap
        lda #<$0400
        sta zpPtr
        lda #>$0400
        sta zpPtr+1
        lda #$e8
        sta zpCount
        lda #$03
        sta zpCount+1
graphics_clear_screen:
        ldy #0
        lda D1
        sta (zpPtr),y
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne graphics_clear_screen
        jmp return_this

handler_graphics_get_modes:
        jsr devices_initialize
        lda #<modes_table
        sta zpPtr
        lda #>modes_table
        sta zpPtr+1
        jmp build_list

handler_graphics_set_mode:
        ldx #0
        jsr argument_at
        bcc :+
        jmp handler_graphics_set_mode_missing
        :
        jsr integer_convert
        bcc :+
        jmp handler_graphics_set_mode_done
        :
        lda zpF
        sta D0
        lda zpF+1
        sta D0H
        ldx #1
        jsr argument_at
        bcc :+
        jmp handler_graphics_set_mode_missing
        :
        jsr integer_convert
        bcc :+
        jmp handler_graphics_set_mode_done
        :
        lda zpF
        sta D1
        lda zpF+1
        sta D1H
        ldx #2
        jsr argument_at
        bcc :+
        jmp handler_graphics_set_mode_missing
        :
        jsr integer_convert
        bcc :+
        jmp handler_graphics_set_mode_done
        :
        lda zpF
        sta D2
        lda zpF+1
        sta D2H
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
        lda D0
        sta zpA
        lda D0H
        sta zpA+1
        jsr integer16_to_decimal
        lda zpCount
        sta zpD
        jsr message_add_memory
        lda #<string_mode_error_2
        ldx #>string_mode_error_2
        jsr message_add_zero_terminated
        lda D1
        sta zpA
        lda D1H
        sta zpA+1
        jsr integer16_to_decimal
        lda zpCount
        sta zpD
        jsr message_add_memory
        lda #<string_mode_error_3
        ldx #>string_mode_error_3
        jsr message_add_zero_terminated
        lda D2
        sta zpA
        lda D2H
        sta zpA+1
        jsr integer16_to_decimal
        lda zpCount
        sta zpD
        jsr message_add_memory
        lda #<string_mode_error_4
        ldx #>string_mode_error_4
        jsr message_add_zero_terminated
        jmp message_finish
handler_graphics_set_mode_missing:
        jmp error_argument_missing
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

; plot one pixel: PX,PY word, PC = color 0..15
plot_pixel:
        lda PY
        lsr
        lsr
        lsr
        sta D0
        lda D0
        asl
        asl
        asl
        sta D1
        lda #0
        sta D3H
        lda D1
        asl
        rol D3H
        asl
        rol D3H
        sta D3
        lda D3
        clc
        adc D1
        sta D3
        lda D3H
        adc #0
        sta D3H
        lda PX
        sta D4
        lda PXH
        sta D4H
        lsr D4H
        ror D4
        lsr D4H
        ror D4
        lsr D4H
        ror D4
        lda D3
        clc
        adc D4
        sta D5
        lda D3H
        adc D4H
        sta D5H
        ; attribute byte at $0400 + D5
        lda D5
        clc
        adc #$00
        sta zpC
        lda D5H
        adc #$04
        sta zpC+1
        ldy #0
        lda (zpC),y
        and #$0f
        sta D6
        lda PC
        asl
        asl
        asl
        asl
        ora D6
        sta (zpC),y
        ; bitmap byte at BITMAP + D5*8 + (PY&7)
        lda D5
        asl
        rol D5H
        asl
        rol D5H
        asl
        rol D5H
        lda PY
        and #$07
        clc
        adc D5
        sta zpPtr
        lda D5H
        adc #>BITMAP
        sta zpPtr+1
        lda PX
        and #$07
        tax
        lda pixel_bit_mask,x
        sta D6
        ldy #0
        lda (zpPtr),y
        ora D6
        sta (zpPtr),y
        rts
pixel_bit_mask: .byte $80, $40, $20, $10, $08, $04, $02, $01

; Check x in A/D? helpers for coords
; out_of_range helper
handler_out_of_bounds:
        jmp error_index_range

; SetPixel(x, y, color)
handler_set_pixel_common:
        ldx #0
        jsr argument_at
        bcc :+
        jmp handler_set_pixel_missing
        :
        jsr integer_convert
        bcc :+
        jmp handler_set_pixel_done
        :
        lda zpF
        sta PX
        lda zpF+1
        sta PXH
        ldx #1
        jsr argument_at
        bcc :+
        jmp handler_set_pixel_missing
        :
        jsr integer_convert
        bcc :+
        jmp handler_set_pixel_done
        :
        lda zpF
        sta PY
        lda zpF+1
        sta PYH
        ldx #2
        jsr argument_at
        bcc :+
        jmp handler_set_pixel_missing
        :
        jsr integer_convert
        bcc :+
        jmp handler_set_pixel_done
        :
        lda zpF
        and #$0f
        sta PC
        jsr check_coordinates
        bcc :+
        jmp handler_out_of_bounds
        :
        jsr plot_pixel
        jmp return_this
handler_set_pixel_missing:
        jmp error_argument_missing
handler_set_pixel_done:
        rts

; carry set when PX/PY outside 320x200
check_coordinates:
        lda PXH
        bmi check_coordinates_bad
        cmp #1
        bcc check_coordinates_x_ok
        bne check_coordinates_bad
        lda PX
        cmp #$40
        bcs check_coordinates_bad
check_coordinates_x_ok:
        lda PYH
        bne check_coordinates_bad
        lda PY
        cmp #200
        bcs check_coordinates_bad
        clc
        rts
check_coordinates_bad:
        sec
        rts

; DrawHorizontalLine(x,y,len,color)
handler_draw_horizontal_line:
        ldx #0
        jsr argument_at
        bcc :+
        jmp draw_horizontal_line_missing
        :
        jsr integer_convert
        bcc :+
        jmp draw_horizontal_line_done
        :
        lda zpF
        sta PX
        lda zpF+1
        sta PXH
        ldx #1
        jsr argument_at
        bcc :+
        jmp draw_horizontal_line_missing
        :
        jsr integer_convert
        bcc :+
        jmp draw_horizontal_line_done
        :
        lda zpF
        sta PY
        lda zpF+1
        sta PYH
        ldx #2
        jsr argument_at
        bcc :+
        jmp draw_horizontal_line_missing
        :
        jsr integer_convert
        bcc :+
        jmp draw_horizontal_line_done
        :
        lda zpF
        sta PLEN
        lda zpF+1
        sta PLENH
        ldx #3
        jsr argument_at
        bcc :+
        jmp draw_horizontal_line_missing
        :
        jsr integer_convert
        bcc :+
        jmp draw_horizontal_line_done
        :
        lda zpF
        and #$0f
        sta PC
        jsr check_coordinates
        bcc :+
        jmp handler_out_of_bounds
        :
        lda PLENH
        bpl :+
        jmp handler_out_of_bounds
        :
        lda PX
        clc
        adc PLEN
        sta D0
        lda PXH
        adc PLENH
        sta D0H
        lda D0H
        bpl :+
        jmp handler_out_of_bounds
        :
        cmp #1
        bcc draw_horizontal_line_ok
        beq :+
        jmp handler_out_of_bounds
        :
        lda D0
        cmp #$40
        bcc :+
        jmp handler_out_of_bounds
        :
draw_horizontal_line_ok:
        jsr draw_horizontal_line_raw
        jmp return_this
draw_horizontal_line_missing:
        jmp error_argument_missing
draw_horizontal_line_done:
        rts

draw_horizontal_line_raw:
        lda PLEN
        ora PLENH
        beq draw_horizontal_line_raw_done
draw_horizontal_line_raw_loop:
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
        bne draw_horizontal_line_raw_loop
draw_horizontal_line_raw_done:
        rts

handler_draw_vertical_line:
        ldx #0
        jsr argument_at
        bcc :+
        jmp draw_vertical_line_missing
        :
        jsr integer_convert
        bcc :+
        jmp draw_vertical_line_done
        :
        lda zpF
        sta PX
        lda zpF+1
        sta PXH
        ldx #1
        jsr argument_at
        bcc :+
        jmp draw_vertical_line_missing
        :
        jsr integer_convert
        bcc :+
        jmp draw_vertical_line_done
        :
        lda zpF
        sta PY
        lda zpF+1
        sta PYH
        ldx #2
        jsr argument_at
        bcc :+
        jmp draw_vertical_line_missing
        :
        jsr integer_convert
        bcc :+
        jmp draw_vertical_line_done
        :
        lda zpF
        sta PLEN
        lda zpF+1
        sta PLENH
        ldx #3
        jsr argument_at
        bcc :+
        jmp draw_vertical_line_missing
        :
        jsr integer_convert
        bcc :+
        jmp draw_vertical_line_done
        :
        lda zpF
        and #$0f
        sta PC
        jsr check_coordinates
        bcc :+
        jmp handler_out_of_bounds
        :
        lda PLENH
        bpl :+
        jmp handler_out_of_bounds
        :
        lda PY
        clc
        adc PLEN
        sta D0
        lda PYH
        adc PLENH
        sta D0H
        beq :+
        jmp handler_out_of_bounds
        :
        lda D0
        cmp #200
        bcc :+
        jmp handler_out_of_bounds
        :
draw_vertical_line_ok:
        jsr draw_vertical_line_raw
        jmp return_this
draw_vertical_line_missing:
        jmp error_argument_missing
draw_vertical_line_done:
        rts

draw_vertical_line_raw:
        lda PLEN
        ora PLENH
        beq draw_vertical_line_raw_done
draw_vertical_line_raw_loop:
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
        bne draw_vertical_line_raw_loop
draw_vertical_line_raw_done:
        rts

; DrawRectangle(x,y,w,h,color)
handler_draw_rectangle:
        jsr rectangle_arguments
        bcc :+
        jmp handler_draw_rectangle_done
        :
        jsr check_rectangle
        bcc :+
        jmp handler_out_of_bounds
        :
        ; top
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
        jsr draw_horizontal_line_raw
        ; bottom
        lda D0
        sta PX
        lda D0H
        sta PXH
        lda D1
        clc
        adc D3
        sta PY
        lda D1H
        adc D3H
        sta PYH
        lda PY
        bne :+
        dec PYH
:
        dec PY
        lda D2
        sta PLEN
        lda D2H
        sta PLENH
        jsr draw_horizontal_line_raw
        ; left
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
        jsr draw_vertical_line_raw
        ; right
        lda D0
        clc
        adc D2
        sta PX
        lda D0H
        adc D2H
        sta PXH
        lda PX
        bne :+
        dec PXH
:
        dec PX
        lda D1
        sta PY
        lda D1H
        sta PYH
        lda D3
        sta PLEN
        lda D3H
        sta PLENH
        jsr draw_vertical_line_raw
        jmp return_this
handler_draw_rectangle_done:
        rts

; FillRectangle(x,y,w,h,color)
handler_fill_rectangle:
        jsr rectangle_arguments
        bcc :+
        jmp handler_fill_rectangle_done
        :
        jsr check_rectangle
        bcc :+
        jmp handler_out_of_bounds
        :
handler_fill_rectangle_row:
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
        bne handler_fill_rectangle_row
        jmp return_this
handler_fill_rectangle_done:
        rts

; args x,y,w,h,color -> D0=x,D1=y,D2=w,D3=h,PC=color; carry set on missing
rectangle_arguments:
        ldx #0
        jsr argument_at
        bcc :+
        jmp rectangle_arguments_missing
        :
        jsr integer_convert
        bcs rectangle_arguments_error
        lda zpF
        sta D0
        lda zpF+1
        sta D0H
        ldx #1
        jsr argument_at
        bcc :+
        jmp rectangle_arguments_missing
        :
        jsr integer_convert
        bcs rectangle_arguments_error
        lda zpF
        sta D1
        lda zpF+1
        sta D1H
        ldx #2
        jsr argument_at
        bcc :+
        jmp rectangle_arguments_missing
        :
        jsr integer_convert
        bcs rectangle_arguments_error
        lda zpF
        sta D2
        lda zpF+1
        sta D2H
        ldx #3
        jsr argument_at
        bcc :+
        jmp rectangle_arguments_missing
        :
        jsr integer_convert
        bcs rectangle_arguments_error
        lda zpF
        sta D3
        lda zpF+1
        sta D3H
        ldx #11
        jsr argument_at
        bcc :+
        jmp rectangle_arguments_missing
        :
        jsr integer_convert
        bcs rectangle_arguments_error
        lda zpF
        and #$0f
        sta PC
        clc
        rts
rectangle_arguments_missing:
        jmp error_argument_missing
rectangle_arguments_error:
        sec
        rts

; carry set when rectangle invalid
check_rectangle:
        lda D0H
        bmi check_rectangle_bad
        lda D1H
        bmi check_rectangle_bad
        lda D2H
        bmi check_rectangle_bad
        lda D3H
        bmi check_rectangle_bad
        lda D2
        ora D2H
        beq check_rectangle_bad
        lda D3
        ora D3H
        beq check_rectangle_bad
        ; x+w <= 320
        lda D0
        clc
        adc D2
        sta zpC
        lda D0H
        adc D2H
        sta zpC+1
        lda zpC+1
        bmi check_rectangle_bad
        cmp #1
        bcc :+
        bne check_rectangle_bad
        lda zpC
        cmp #$40
        bcs check_rectangle_bad
:
        ; y+h <= 200
        lda D1
        clc
        adc D3
        sta zpC
        lda D1H
        adc D3H
        sta zpC+1
        bne check_rectangle_bad
        lda zpC
        cmp #200
        bcs check_rectangle_bad
        clc
        rts
check_rectangle_bad:
        sec
        rts

; DrawLine(x1,y1,x2,y2,color)
handler_draw_line:
        ldx #0
        jsr argument_at
        bcc :+
        jmp draw_line_missing
        :
        jsr integer_convert
        bcc :+
        jmp draw_line_done
        :
        lda zpF
        sta PX
        lda zpF+1
        sta PXH
        ldx #1
        jsr argument_at
        bcc :+
        jmp draw_line_missing
        :
        jsr integer_convert
        bcc :+
        jmp draw_line_done
        :
        lda zpF
        sta PY
        lda zpF+1
        sta PYH
        ldx #2
        jsr argument_at
        bcc :+
        jmp draw_line_missing
        :
        jsr integer_convert
        bcc :+
        jmp draw_line_done
        :
        lda zpF
        sta DLX2
        lda zpF+1
        sta DLX2H
        ldx #3
        jsr argument_at
        bcc :+
        jmp draw_line_missing
        :
        jsr integer_convert
        bcc :+
        jmp draw_line_done
        :
        lda zpF
        sta DLY2
        lda zpF+1
        sta DLY2H
        ldx #4
        jsr argument_at
        bcc :+
        jmp draw_line_missing
        :
        jsr integer_convert
        bcc :+
        jmp draw_line_done
        :
        lda zpF
        and #$0f
        sta PC
        jsr check_coordinates
        bcc :+
        jmp handler_out_of_bounds
        :
        lda DLX2
        sta PX
        lda DLX2H
        sta PXH
        lda DLY2
        sta PY
        lda DLY2H
        sta PYH
        jsr check_coordinates
        bcc :+
        jmp handler_out_of_bounds
        :
        ; restore start
        ldx #0
        jsr argument_at
        jsr integer_convert
        lda zpF
        sta PX
        lda zpF+1
        sta PXH
        ldx #1
        jsr argument_at
        jsr integer_convert
        lda zpF
        sta PY
        lda zpF+1
        sta PYH
        ; dx = abs(x2-x1)
        lda DLX2
        sec
        sbc PX
        sta DDX
        lda DLX2H
        sbc PXH
        sta DDXH
        bpl draw_line_delta_x_positive
        ; negate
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
        jmp draw_line_delta_y
draw_line_delta_x_positive:
        lda #1
        sta DSX
        lda #0
        sta DSXH
draw_line_delta_y:
        ; dy = -abs(y2-y1) in DDY
        lda DLY2
        sec
        sbc PY
        sta DDY
        lda DLY2H
        sbc PYH
        sta DDYH
        bpl draw_line_delta_y_positive
        ; y2<y1 -> negate to abs, sy=-1
        sec
        lda #0
        sbc DDY
        sta DDY
        lda #0
        sbc DDYH
        sta DDYH
        lda #$ff
        sta DSY
        sta DSYH
        jmp draw_line_delta_y_negative
draw_line_delta_y_positive:
        lda #1
        sta DSY
        lda #0
        sta DSYH
draw_line_delta_y_negative:
        ; DDY = -abs
        sec
        lda #0
        sbc DDY
        sta DDY
        lda #0
        sbc DDYH
        sta DDYH
        ; err = dx + dy
        lda DDX
        clc
        adc DDY
        sta DERR
        lda DDXH
        adc DDYH
        sta DERRH
draw_line_loop:
        jsr plot_pixel
        ; compare PX==DLX2 && PY==DLY2
        lda PX
        cmp DLX2
        bne draw_line_step
        lda PXH
        cmp DLX2H
        bne draw_line_step
        lda PY
        cmp DLY2
        bne draw_line_step
        lda PYH
        cmp DLY2H
        bne draw_line_step
        jmp return_this
draw_line_step:
        lda DERR
        asl
        sta DE2
        lda DERRH
        rol
        sta DE2H
        ; if e2 >= dy (signed): compare DE2 - DDY >= 0
        sec
        lda DE2
        sbc DDY
        lda DE2H
        sbc DDYH
        bmi draw_line_no_y_step
        ; err += dy
        lda DERR
        clc
        adc DDY
        sta DERR
        lda DERRH
        adc DDYH
        sta DERRH
        ; x += sx
        lda PX
        clc
        adc DSX
        sta PX
        lda PXH
        adc DSXH
        sta PXH
draw_line_no_y_step:
        ; if e2 <= dx (signed): DE2 - DDX <= 0 => DE2 - DDX has sign or zero
        sec
        lda DE2
        sbc DDX
        lda DE2H
        sbc DDXH
        bmi draw_line_no_x_step
        beq draw_line_no_x_step
        jmp draw_line_loop
draw_line_no_x_step:
        ; careful: condition e2 <= dx -> subtract gives <=0 => if result positive then skip
        ; above bmi/draw_line_no_x_step reversed; fix: check positive
        jmp draw_line_y_up
draw_line_y_up:
        ; err += dx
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
draw_line_missing:
        jmp error_argument_missing
draw_line_done:
        rts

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
device_ready:     .byte 0
device_graphics_object:  .word 0
device_console_object:   .word 0
device_keyboard_object:  .word 0
device_clock_object:     .word 0
device_partition_object:      .word 0
device_file_system_object:        .word 0
device_mode_object:      .word 0
device_renderer_object:    .word 0
device_audio_object:     .word 0
boolean_true_object: .word 0
boolean_false_object:.word 0
all_devices_table:       .res 20
graphics_devices_table:  .res 4
console_devices_table:   .res 4
keyboard_devices_table:  .res 4
clock_devices_table:     .res 4
network_devices_table:   .res 2
audio_devices_table:     .res 4
partitions_table:     .res 4
modes_table:     .res 4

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
