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
.export filesystem_class, cbmfilesystem_class, folder_class, file_class, cbmfile_class, cbmfilereader_class
.export graphicsdevice_class, vic2graphicsdevice_class, displaymode_class
.export renderer_class, vic2renderer_class, consolerenderer_class
.export image_class, imagerenderer_class
.export networkdevice_class, rrnetdevice_class, network_class, networkconnection_class
.export internetconnection_class, internetpacket_class, tcppacket_class
.export udppacket_class, ipaddress_class, macaddress_class, null_class, null_object
.export audio_device_class, sidaudiodevice_class, processor_class
.export handler_system_get_devices, handler_system_get_console_devices, handler_system_get_keyboard_devices, handler_system_get_clock_devices
.export handler_system_get_storage_devices, handler_system_get_graphics_devices, handler_system_get_audio_devices, handler_system_get_network_devices
.export handler_system_get_processors, handler_system_get_available_memory
.export devices_initialize, make_object_list, disable_graphics
.export iec_send_command_byte, iec_release_bus, iec_delay_short, iec_wait_ack, iec_wait_clock_low, return_this
.export string_argument, integer_argument, integer_this_value, integer_result, print_bytes
.import make_string, make_integer16, integer16_to_string, integer16_to_decimal, memory_copy, multiply_unsigned16
.import text_to_string, text_get_class, text_create, text_get_name, text_get_devices, text_get_network_devices
.import span_get_this, span_get_result, set_span, allocate_bytes, object_new, is_error
.import string_class, integer16_class, console_write
.import argument_zero, argument_at, object_to_string, call_instance, call_static
.import class_object_of, error_message, error_argument_missing, error_argument_type
.import error_index_range, error_overflow, error_out_of_memory
.import message_clear, message_add_zero_terminated, message_add_memory, message_add_character, message_finish, message_buffer, message_pointer
.import array_class, objectarray_class, method_class, handler_class_get_methods
.import this_is_array, print_object
.import handler_get_class, handler_string_length
.import handler_file_read_bytes, handler_file_get_reader, handler_file_to_string
.import handler_cbmfilereader_get_position, handler_cbmfilereader_set_position
.import handler_cbmfilereader_skip, handler_cbmfilereader_read_byte
.import handler_cbmfilereader_read_array, handler_cbmfilereader_to_string
.import handler_filesystem_get_files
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
        lda D3
        cmp #8
        bcs :+
        lda #8
:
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
        .word text_get
        .byte 3
        .word handler_list_get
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
        .word text_get
        .byte 3
        .word handler_bytearray_get
        .word text_set
        .byte 3
        .word handler_bytearray_set
        .word 0
bytearray_class:
        .word text_byte_array
        .byte 9, 0
        .word array_class
        .word bytearray_instance_methods
        .word bytearray_static_methods
        .word 0, 0, 0
bytearray_static_methods:
        .word text_create
        .byte 6
        .word handler_bytearray_create
        .word 0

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
text_device = text_get_devices + 3
text_get_writer:   .byte "GetWriter"
text_enable:       .byte "Enable"
text_ip_address = text_get_ip4 + 3
text_mac_address: .byte "MacAddress"

text_boolean:     .byte "Boolean"
text_byte_array:   .byte "ByteArray"
text_get_size:     .byte "GetSize"
text_get = text_get_writer + 0
text_set:          .byte "Set"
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
        jmp handler_device_get_name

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
cbmfilesystem_class:
        .word text_cbm_file_system
        .byte 13, 0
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
        .word 0
        .word 0, 0, 0
cbmfile_class:
        .word text_cbm_file
        .byte 7, 0
        .word file_class
        .word instance_methods_empty
        .word 0
        .word 0, 0, 0
cbmfilereader_class:
        .word text_cbm_file_reader
        .byte 13, 0
        .word 0
        .word cbmfilereader_instance_methods
        .word 0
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
        .word handler_filesystem_get_files
        .word text_get_all_files
        .byte 11
        .word handler_filesystem_get_files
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
        .word handler_device_get_name
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
file_instance_methods:
        .word text_read_bytes
        .byte 9
        .word handler_file_read_bytes
        .word text_write
        .byte 5
        .word handler_no_disk
        .word text_lines
        .byte 5
        .word handler_empty_list
        .word text_get_reader
        .byte 9
        .word handler_file_get_reader
        .word text_get_writer
        .byte 9
        .word handler_no_disk
        .word text_to_string
        .byte 8
        .word handler_file_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
cbmfilereader_instance_methods:
        .word text_get_position
        .byte 11
        .word handler_cbmfilereader_get_position
        .word text_set_position
        .byte 11
        .word handler_cbmfilereader_set_position
        .word text_skip
        .byte 4
        .word handler_cbmfilereader_skip
        .word text_read_byte
        .byte 8
        .word handler_cbmfilereader_read_byte
        .word text_read_array
        .byte 9
        .word handler_cbmfilereader_read_array
        .word text_to_string
        .byte 8
        .word handler_cbmfilereader_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0

text_storage_device: .byte "StorageDevice"
text_removable_storage: .byte "RemovableStorage"
text_cbm_file_system: .byte "CbmFileSystem"
text_file_system = text_cbm_file_system + 3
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
text_read_bytes: .byte "ReadBytes"
text_cbm_file: .byte "CbmFile"
text_cbm_file_reader: .byte "CbmFileReader"
text_get_position: .byte "GetPosition"
text_set_position: .byte "SetPosition"
text_skip: .byte "Skip"
text_read_byte: .byte "ReadByte"
text_read_array: .byte "ReadArray"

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
        .word 0, 320, 200, 2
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
        .word text_enable
        .byte 6
        .word handler_graphics_enable
        .word text_disable
        .byte 7
        .word handler_graphics_disable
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
text_disable: .byte "Disable"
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
string_mode_text: .byte "320x200, 2 colors"
string_mode_error_1: .byte "Graphics mode ", 0
string_mode_error_2: .byte "x", 0
string_mode_error_3: .byte " with ", 0
string_mode_error_4: .byte " colors is not available", 0

.segment "EXTRA2"
; ---------------------------------------------------------------
; network classes and RR-Net CS8900A driver
null_class:
        .word text_null
        .byte 4, 0
        .word 0
        .word null_instance_methods
        .word null_static_methods
        .word 0, 0, 0
null_object:
        .word null_class
        .word 0, 0
        .res 10, 0
null_instance_methods:
        .word text_to_string
        .byte 8
        .word handler_null_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
null_static_methods:
        .word text_value
        .byte 5
        .word handler_null_value
        .word 0
handler_null_to_string:
        lda #<string_null_text
        sta zpA
        lda #>string_null_text
        sta zpA+1
        lda #4
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string
handler_null_value:
        lda #<null_object
        sta zpResult
        lda #>null_object
        sta zpResult+1
        rts

rrnetdevice_class:
        .word text_rrnet_device
        .byte 18, 0
        .word networkdevice_class
        .word instance_methods_empty
        .word 0
        .word 0, 0, 0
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
        .word 0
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
macaddress_class:
        .word text_mac_address
        .byte 10, 0
        .word 0
        .word mac_address_instance_methods
        .word mac_address_static_methods
        .word 0, 0, 0

network_device_instance_methods:
        .word text_enable
        .byte 6
        .word handler_networkdevice_enable
        .word text_get_hardware_address
        .byte 18
        .word handler_networkdevice_get_hardware_address
        .word text_get_networks
        .byte 11
        .word handler_networkdevice_get_networks
        .word text_connect
        .byte 7
        .word handler_networkdevice_connect
        .word text_enable_promiscuous
        .byte 21
        .word handler_networkdevice_enable_promisc
        .word text_disable_promiscuous
        .byte 22
        .word handler_networkdevice_disable_promisc
        .word 0
network_instance_methods:
        .word text_get_name
        .byte 7
        .word handler_device_get_name
        .word text_get_signal
        .byte 17
        .word handler_network_get_signal
        .word text_get_virtual_network
        .byte 19
        .word handler_network_get_virtual_id
        .word text_to_string
        .byte 8
        .word handler_device_get_name
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
network_connection_instance_methods:
        .word text_send
        .byte 4
        .word handler_network_connection_send
        .word text_receive
        .byte 7
        .word handler_network_connection_receive
        .word text_close
        .byte 5
        .word handler_network_connection_close
        .word text_get_internet_connection
        .byte 21
        .word handler_network_connection_get_internet
        .word text_to_string
        .byte 8
        .word handler_network_connection_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
internet_connection_instance_methods:
        .word text_get_network_connection
        .byte 20
        .word handler_internetconnection_get_network_connection
        .word text_get_ip4
        .byte 13
        .word handler_internetconnection_get_ip4
        .word text_get_ip6
        .byte 13
        .word handler_not_supported
        .word text_get_gateway4
        .byte 18
        .word handler_internetconnection_get_gateway4
        .word text_get_gateway6
        .byte 18
        .word handler_not_supported
        .word text_get_dns_address
        .byte 13
        .word handler_internetconnection_get_dns_address
        .word text_send
        .byte 4
        .word handler_not_supported
        .word text_receive
        .byte 7
        .word handler_not_supported
        .word text_get_address
        .byte 10
        .word handler_internetconnection_get_address
        .word text_to_string
        .byte 8
        .word handler_internetconnection_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
internet_packet_instance_methods:
        .word text_get_source
        .byte 16
        .word handler_packet_get_source
        .word text_get_destination
        .byte 21
        .word handler_packet_get_destination
        .word text_get_data
        .byte 7
        .word handler_packet_get_data
        .word text_to_string
        .byte 8
        .word handler_internet_packet_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
internet_packet_static_methods:
        .word text_create
        .byte 6
        .word handler_internet_packet_create
        .word 0
tcp_packet_instance_methods:
        .word text_get_source_port
        .byte 13
        .word handler_packet_get_source_port
        .word text_get_destination_port
        .byte 18
        .word handler_packet_get_destination_port
        .word 0
tcp_packet_static_methods:
        .word text_create
        .byte 6
        .word handler_tcp_packet_create
        .word 0
udp_packet_instance_methods:
        .word text_get_source_port
        .byte 13
        .word handler_packet_get_source_port
        .word text_get_destination_port
        .byte 18
        .word handler_packet_get_destination_port
        .word 0
udp_packet_static_methods:
        .word text_create
        .byte 6
        .word handler_udp_packet_create
        .word 0
ip_address_instance_methods:
        .word text_to_string
        .byte 8
        .word handler_ipaddress_to_string
        .word text_get_bytes
        .byte 8
        .word handler_ipaddress_get_bytes
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
ip_address_static_methods:
        .word text_create
        .byte 6
        .word handler_ipaddress_create
        .word 0
mac_address_instance_methods:
        .word text_to_string
        .byte 8
        .word handler_macaddress_to_string
        .word text_get_bytes
        .byte 8
        .word handler_macaddress_get_bytes
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
mac_address_static_methods:
        .word text_create
        .byte 6
        .word handler_macaddress_create
        .word 0

text_network_device = text_get_network_devices + 3
text_network = text_network_device + 0
text_network_connection: .byte "NetworkConnection"
text_connect = text_network_connection + 7
text_internet_packet: .byte "InternetPacket"
text_tcp_packet: .byte "TcpPacket"
text_udp_packet: .byte "UdpPacket"
text_get_internet_connection: .byte "GetInternetConnection"
text_get_network_connection: .byte "GetNetworkConnection"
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
text_get_dns_address: .byte "GetDnsAddress"
text_get_source: .byte "GetSourceAddress"
text_get_destination: .byte "GetDestinationAddress"
text_get_data: .byte "GetData"
text_get_source_port: .byte "GetSourcePort"
text_get_destination_port: .byte "GetDestinationPort"
text_get_bytes: .byte "GetBytes"
text_rrnet_device: .byte "RrNetNetworkDevice"
text_null: .byte "Null"
text_value: .byte "Value"
string_null_text: .byte "null"
string_network_connection_text: .byte "network connection"
string_internet_connection_text: .byte "internet connection"
string_ip_len: .byte "IP address must be 4 or 6 bytes", 0
string_mac_len: .byte "MAC address must be 6 bytes", 0
string_data_big: .byte "Packet data is too large", 0
string_unknown_network: .byte "Network is not available", 0
string_bad_password: .byte "Invalid password", 0
string_connection_closed: .byte "Connection is closed", 0
string_send_failed: .byte "Network send failed", 0
string_no_internet: .byte "No internet connection", 0
string_no_dns: .byte "No DNS server", 0
string_host_not_found: .byte "Host not found", 0
hex_digits: .byte "0123456789ABCDEF"
default_mac: .byte $28, $cd, $4c, $ff, $fb, $ff
name_kind_network: .byte "network"
name_rrnet: .byte "RR-Net Ethernet"
network_device_descriptor:
        .word name_rrnet
        .byte 15, 0
        .word name_kind_network
        .byte 7, 0
name_network: .byte "Ethernet"
network_data:
        .word name_network
        .byte 8, 100
        .word 0

; ---------------------------------------------------------------
; network helpers
argument_object:
        jsr argument_at
        bcc argument_object_ok
        jsr error_argument_missing
        sec
        rts
argument_object_ok:
        clc
        rts

arg_has_class:
        sta zpC
        stx zpC+1
        ldy #OBJ_CLASS
        lda (zpArg),y
        cmp zpC
        bne arg_has_class_no
        iny
        lda (zpArg),y
        cmp zpC+1
        bne arg_has_class_no
        clc
        rts
arg_has_class_no:
        sec
        rts

check_ip_arg:
        jsr argument_object
        bcs check_ip_arg_ret
        lda #<ipaddress_class
        ldx #>ipaddress_class
        jsr arg_has_class
        bcs check_ip_arg_bad
        ldy #OBJ_LEN
        lda (zpArg),y
        cmp #4
        beq check_ip_arg_ok
        cmp #6
        beq check_ip_arg_ok
check_ip_arg_bad:
        jsr error_argument_type
        sec
        rts
check_ip_arg_ok:
        clc
check_ip_arg_ret:
        rts

check_bytearray_arg:
        jsr argument_object
        bcs check_bytearray_ret
        lda #<bytearray_class
        ldx #>bytearray_class
        jsr arg_has_class
        bcs check_bytearray_bad
        ldy #OBJ_LEN
        lda (zpArg),y
        sta D3
        iny
        lda (zpArg),y
        sta D3H
        cmp #$ff
        bcc check_bytearray_ok
        lda D3
        cmp #$e4
        bcc check_bytearray_ok
check_bytearray_big:
        lda #<string_data_big
        ldx #>string_data_big
        jsr error_message
        sec
        rts
check_bytearray_bad:
        jsr error_argument_type
        sec
        rts
check_bytearray_ok:
        clc
check_bytearray_ret:
        rts

check_port_arg:
        jsr argument_object
        bcs check_port_ret
        jsr integer_convert
        bcs check_port_ret
        lda zpF+1
        bmi check_port_bad
        clc
        rts
check_port_bad:
        jsr error_index_range
        sec
check_port_ret:
        rts

make_bytearray_copy:
        lda zpA
        sta D2
        lda zpA+1
        sta D2H
        lda zpCount
        sta D3
        lda zpCount+1
        sta D3H
        jsr allocate_bytes
        bcs make_bytearray_oom
        lda zpC
        sta D4
        lda zpC+1
        sta D4H
        lda D2
        sta zpA
        lda D2H
        sta zpA+1
        lda D4
        sta zpPtr
        lda D4H
        sta zpPtr+1
        lda D3
        sta zpCount
        lda D3H
        sta zpCount+1
        jsr memory_copy
        lda D4
        sta zpPtr
        lda D4H
        sta zpPtr+1
        lda D3
        sta zpE
        lda D3H
        sta zpE+1
        lda #<bytearray_class
        ldx #>bytearray_class
        jmp new_object_span
make_bytearray_oom:
        jmp error_out_of_memory

make_macaddress_copy:
        lda zpA
        sta D2
        lda zpA+1
        sta D2H
        lda zpCount
        sta D3
        lda zpCount+1
        sta D3H
        jsr allocate_bytes
        bcs make_macaddress_oom
        lda zpC
        sta D4
        lda zpC+1
        sta D4H
        lda D2
        sta zpA
        lda D2H
        sta zpA+1
        lda D4
        sta zpPtr
        lda D4H
        sta zpPtr+1
        lda D3
        sta zpCount
        lda D3H
        sta zpCount+1
        jsr memory_copy
        lda D4
        sta zpPtr
        lda D4H
        sta zpPtr+1
        lda D3
        sta zpE
        lda D3H
        sta zpE+1
        lda #<macaddress_class
        ldx #>macaddress_class
        jmp new_object_span
make_macaddress_oom:
        jmp error_out_of_memory

; D2/D2H = address bytes, D3 = length (4 or 6), appends text to message buffer.
append_ip_bytes:
        lda D3
        cmp #4
        beq append_ip_v4
        cmp #6
        beq append_ip_v6
        rts
append_ip_v4:
        lda D2
        sta D4
        lda D2H
        sta D4H
        lda #4
        sta D5
append_ip_v4_loop:
        lda D4
        sta zpPtr
        lda D4H
        sta zpPtr+1
        ldy #0
        lda (zpPtr),y
        sta zpA
        lda #0
        sta zpA+1
        jsr integer16_to_decimal
        lda zpCount
        sta zpD
        jsr message_add_memory
        inc D4
        bne :+
        inc D4H
:
        dec D5
        beq append_ip_ret
        lda #'.'
        jsr message_add_character
        jmp append_ip_v4_loop
append_ip_v6:
        lda D2
        sta D4
        lda D2H
        sta D4H
        lda #6
        sta D5
append_ip_v6_loop:
        lda D4
        sta zpPtr
        lda D4H
        sta zpPtr+1
        ldy #0
        lda (zpPtr),y
        pha
        lsr a
        lsr a
        lsr a
        lsr a
        tax
        lda hex_digits,x
        jsr message_add_character
        pla
        and #$0f
        tax
        lda hex_digits,x
        jsr message_add_character
        inc D4
        bne :+
        inc D4H
:
        dec D5
        beq append_ip_ret
        lda #':'
        jsr message_add_character
        jmp append_ip_v6_loop
append_ip_ret:
        rts

; D6/D6H = IPAddress object pointer.
append_ipaddress_object:
        ldy #OBJ_START
        lda (D6),y
        sta D2
        iny
        lda (D6),y
        sta D2H
        ldy #OBJ_LEN
        lda (D6),y
        sta D3
        jmp append_ip_bytes

; zpE = unsigned 16-bit value, appends decimal text to message buffer.
append_uint16_message:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        jsr integer16_to_decimal
        lda zpCount
        sta zpD
        jmp message_add_memory

; ---------------------------------------------------------------
; IPAddress
handler_ipaddress_create:
        ldx #0
        jsr argument_object
        bcs ipaddress_create_ret
        lda #<bytearray_class
        ldx #>bytearray_class
        jsr arg_has_class
        bcs ipaddress_type_error
        ldy #OBJ_LEN
        lda (zpArg),y
        sta D5
        iny
        lda (zpArg),y
        sta D5H
        bne ipaddress_bad_len
        lda D5
        cmp #4
        beq ipaddress_len_ok
        cmp #6
        bne ipaddress_bad_len
ipaddress_len_ok:
        ldy #OBJ_START
        lda (zpArg),y
        sta zpA
        iny
        lda (zpArg),y
        sta zpA+1
        lda D5
        sta zpCount
        lda D5H
        sta zpCount+1
        jsr allocate_bytes
        bcs ipaddress_oom
        lda zpC
        sta D4
        lda zpC+1
        sta D4H
        lda D4
        sta zpPtr
        lda D4H
        sta zpPtr+1
        jsr memory_copy
        lda D4
        sta zpPtr
        lda D4H
        sta zpPtr+1
        lda D5
        sta zpE
        lda D5H
        sta zpE+1
        lda #<ipaddress_class
        ldx #>ipaddress_class
        jmp new_object_span
ipaddress_type_error:
        jmp error_argument_type
ipaddress_bad_len:
        lda #<string_ip_len
        ldx #>string_ip_len
        jmp error_message
ipaddress_oom:
        jmp error_out_of_memory
ipaddress_create_ret:
        rts

handler_ipaddress_to_string:
        jsr span_get_this
        lda zpA
        sta D2
        lda zpA+1
        sta D2H
        lda zpCount
        sta D3
        jsr message_clear
        jsr append_ip_bytes
        lda #<message_buffer
        sta zpA
        lda #>message_buffer
        sta zpA+1
        lda message_pointer
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string

handler_ipaddress_get_bytes:
        jsr span_get_this
        jmp make_bytearray_copy

; ---------------------------------------------------------------
; MacAddress
handler_macaddress_create:
        ldx #0
        jsr argument_object
        bcs macaddress_create_ret
        lda #<bytearray_class
        ldx #>bytearray_class
        jsr arg_has_class
        bcs macaddress_type_error
        ldy #OBJ_LEN
        lda (zpArg),y
        sta D5
        iny
        lda (zpArg),y
        sta D5H
        bne macaddress_bad_len
        lda D5
        cmp #6
        bne macaddress_bad_len
        ldy #OBJ_START
        lda (zpArg),y
        sta zpA
        iny
        lda (zpArg),y
        sta zpA+1
        lda D5
        sta zpCount
        lda D5H
        sta zpCount+1
        jsr allocate_bytes
        bcs macaddress_oom
        lda zpC
        sta D4
        lda zpC+1
        sta D4H
        lda D4
        sta zpPtr
        lda D4H
        sta zpPtr+1
        jsr memory_copy
        lda D4
        sta zpPtr
        lda D4H
        sta zpPtr+1
        lda D5
        sta zpE
        lda D5H
        sta zpE+1
        lda #<macaddress_class
        ldx #>macaddress_class
        jmp new_object_span
macaddress_type_error:
        jmp error_argument_type
macaddress_bad_len:
        lda #<string_mac_len
        ldx #>string_mac_len
        jmp error_message
macaddress_oom:
        jmp error_out_of_memory
macaddress_create_ret:
        rts

handler_macaddress_get_bytes:
        jsr span_get_this
        jmp make_bytearray_copy

handler_macaddress_to_string:
        jsr span_get_this
        lda zpA
        sta D2
        lda zpA+1
        sta D2H
        lda zpCount
        sta D3
        jsr message_clear
        jsr append_ip_bytes
        lda #<message_buffer
        sta zpA
        lda #>message_buffer
        sta zpA+1
        lda message_pointer
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string

handler_bytearray_get:
        ldx #0
        jsr get_int_arg
        bcs bytearray_get_ret
        jsr span_get_this
        lda zpF+1
        bmi bytearray_get_range
        cmp zpCount+1
        bcc bytearray_get_ok
        bne bytearray_get_range
        lda zpF
        cmp zpCount
        bcs bytearray_get_range
bytearray_get_ok:
        lda zpA
        clc
        adc zpF
        sta zpPtr
        lda zpA+1
        adc zpF+1
        sta zpPtr+1
        ldy #0
        lda (zpPtr),y
        sta zpE
        lda #0
        sta zpE+1
        jmp integer_result
bytearray_get_range:
        jmp error_index_range
bytearray_get_ret:
        rts

handler_bytearray_set:
        ldx #0
        jsr get_int_arg
        bcs bytearray_set_ret
        lda zpF
        sta D2
        lda zpF+1
        sta D3
        ldx #1
        jsr get_int_arg
        bcs bytearray_set_ret
        lda zpF+1
        bne bytearray_set_range
        lda zpF
        sta D4
        jsr span_get_this
        lda D3
        bmi bytearray_set_range
        cmp zpCount+1
        bcc bytearray_set_ok
        bne bytearray_set_range
        lda D2
        cmp zpCount
        bcs bytearray_set_range
bytearray_set_ok:
        lda zpA
        clc
        adc D2
        sta zpPtr
        lda zpA+1
        adc D3
        sta zpPtr+1
        ldy #0
        lda D4
        sta (zpPtr),y
        jmp return_this
bytearray_set_range:
        jmp error_index_range
bytearray_set_ret:
        rts

handler_bytearray_create:
        ldx #0
        jsr get_int_arg
        bcs bytearray_create_ret
        lda zpF+1
        bmi bytearray_create_range
        lda zpF
        sta D3
        lda zpF+1
        sta D3H
        sta zpCount+1
        lda zpF
        sta zpCount
        jsr allocate_bytes
        bcs bytearray_create_oom
        lda zpC
        sta D2
        lda zpC+1
        sta D2H
        lda D3
        ora D3H
        beq bytearray_create_zero
        lda D2
        sta zpPtr
        lda D2H
        sta zpPtr+1
        lda D3
        sta zpCount
        lda D3H
        sta zpCount+1
        lda #0
        jsr fill_memory
bytearray_create_zero:
        lda D2
        sta zpPtr
        lda D2H
        sta zpPtr+1
        lda D3
        sta zpE
        lda D3H
        sta zpE+1
        lda #<bytearray_class
        ldx #>bytearray_class
        jmp new_object_span
bytearray_create_range:
        jmp error_argument_type
bytearray_create_oom:
        jmp error_out_of_memory
bytearray_create_ret:
        rts

; ---------------------------------------------------------------
; InternetPacket, TcpPacket, UdpPacket
handler_internet_packet_create:
        ldx #0
        jsr check_ip_arg
        bcs packet_create_ret
        lda zpArg
        sta D4
        lda zpArg+1
        sta D4H
        ldx #1
        jsr check_ip_arg
        bcs packet_create_ret
        lda zpArg
        sta D5
        lda zpArg+1
        sta D5H
        ldx #2
        jsr check_bytearray_arg
        bcs packet_create_ret
        lda zpArg
        sta D6
        lda zpArg+1
        sta D6H
        lda #<internetpacket_class
        sta zpClass
        lda #>internetpacket_class
        sta zpClass+1
        lda #6
        jmp packet_build
packet_create_ret:
        rts

handler_tcp_packet_create:
        lda #<tcppacket_class
        sta zpClass
        lda #>tcppacket_class
        sta zpClass+1
        jmp handler_port_packet_create
handler_udp_packet_create:
        lda #<udppacket_class
        sta zpClass
        lda #>udppacket_class
        sta zpClass+1
handler_port_packet_create:
        ldx #0
        jsr check_ip_arg
        bcs packet_create_ret
        lda zpArg
        sta D4
        lda zpArg+1
        sta D4H
        ldx #1
        jsr check_port_arg
        bcs packet_create_ret
        lda zpF
        sta D7
        lda zpF+1
        sta D7H
        ldx #2
        jsr check_ip_arg
        bcs packet_create_ret
        lda zpArg
        sta D5
        lda zpArg+1
        sta D5H
        ldx #3
        jsr check_port_arg
        bcs packet_create_ret
        lda zpF
        sta D8
        lda zpF+1
        sta D8H
        ldx #4
        jsr check_bytearray_arg
        bcs packet_create_ret
        lda zpArg
        sta D6
        lda zpArg+1
        sta D6H
        lda #10
        jmp packet_build

; Builds a packet object. zpClass = class pointer, A = 6 or 10, D4/D5/D6 = object pointers.
packet_build:
        sta D10
        sta zpCount
        lda #0
        sta zpCount+1
        jsr allocate_bytes
        bcs packet_build_oom
        lda zpC
        sta D9
        lda zpC+1
        sta D9H
        ldy #0
        lda D4
        sta (D9),y
        iny
        lda D4H
        sta (D9),y
        iny
        lda D5
        sta (D9),y
        iny
        lda D5H
        sta (D9),y
        iny
        lda D6
        sta (D9),y
        iny
        lda D6H
        sta (D9),y
        lda D10
        cmp #10
        bne packet_build_span
        ldy #8
        lda D7
        sta (D9),y
        iny
        lda D7H
        sta (D9),y
        iny
        lda D8
        sta (D9),y
        iny
        lda D8H
        sta (D9),y
packet_build_span:
        lda D9
        sta zpPtr
        lda D9H
        sta zpPtr+1
        lda D10
        sta zpE
        lda #0
        sta zpE+1
        lda zpClass
        ldx zpClass+1
        jmp new_object_span
packet_build_oom:
        jmp error_out_of_memory

handler_packet_get_source:
        jsr span_get_this
        ldy #0
        lda (zpA),y
        sta zpResult
        iny
        lda (zpA),y
        sta zpResult+1
        rts
handler_packet_get_destination:
        jsr span_get_this
        ldy #2
        lda (zpA),y
        sta zpResult
        iny
        lda (zpA),y
        sta zpResult+1
        rts
handler_packet_get_data:
        jsr span_get_this
        ldy #4
        lda (zpA),y
        sta zpResult
        iny
        lda (zpA),y
        sta zpResult+1
        rts
handler_packet_get_source_port:
        jsr span_get_this
        ldy #8
        lda (zpA),y
        sta zpE
        iny
        lda (zpA),y
        sta zpE+1
        jmp integer_result
handler_packet_get_destination_port:
        jsr span_get_this
        ldy #10
        lda (zpA),y
        sta zpE
        iny
        lda (zpA),y
        sta zpE+1
        jmp integer_result

handler_internet_packet_to_string:
        jsr message_clear
        ldy #OBJ_START
        lda (zpThis),y
        sta D9
        iny
        lda (zpThis),y
        sta D9H
        ldy #OBJ_LEN
        lda (zpThis),y
        sta D10
        ldy #0
        lda (D9),y
        sta D6
        iny
        lda (D9),y
        sta D6H
        jsr append_ipaddress_object
        lda D10
        cmp #10
        bne internet_packet_no_src_port
        lda #':'
        jsr message_add_character
        ldy #8
        lda (D9),y
        sta zpE
        iny
        lda (D9),y
        sta zpE+1
        jsr append_uint16_message
internet_packet_no_src_port:
        lda #' '
        jsr message_add_character
        lda #'-'
        jsr message_add_character
        lda #'>'
        jsr message_add_character
        lda #' '
        jsr message_add_character
        ldy #2
        lda (D9),y
        sta D6
        iny
        lda (D9),y
        sta D6H
        jsr append_ipaddress_object
        lda D10
        cmp #10
        bne internet_packet_finish
        lda #':'
        jsr message_add_character
        ldy #10
        lda (D9),y
        sta zpE
        iny
        lda (D9),y
        sta zpE+1
        jsr append_uint16_message
internet_packet_finish:
        lda #<message_buffer
        sta zpA
        lda #>message_buffer
        sta zpA+1
        lda message_pointer
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string

; ---------------------------------------------------------------
; NetworkDevice, Network, NetworkConnection
handler_networkdevice_get_hardware_address:
        lda #<rrnet_mac
        sta zpA
        lda #>rrnet_mac
        sta zpA+1
        lda #6
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_macaddress_copy

handler_networkdevice_get_networks:
        lda #<network_data
        sta zpPtr
        lda #>network_data
        sta zpPtr+1
        lda #6
        sta zpE
        lda #0
        sta zpE+1
        lda #<network_class
        ldx #>network_class
        jsr new_object_span
        lda zpResult
        sta D8
        lda zpResult+1
        sta D8H
        lda #1
        sta zpE
        lda #0
        sta zpE+1
        jsr make_object_list
        ldy #OBJ_START
        lda (zpResult),y
        sta zpPtr
        iny
        lda (zpResult),y
        sta zpPtr+1
        ldy #0
        lda D8
        sta (zpPtr),y
        iny
        lda D8H
        sta (zpPtr),y
        ldy #OBJ_LEN
        lda #2
        sta (zpResult),y
        iny
        lda #0
        sta (zpResult),y
        rts

handler_networkdevice_connect:
        ldx #0
        jsr argument_object
        bcs networkdevice_connect_ret
        lda #<network_class
        ldx #>network_class
        jsr arg_has_class
        bcs networkdevice_connect_bad_network
        ldx #1
        jsr argument_object
        bcs networkdevice_connect_ret
        lda #<null_class
        ldx #>null_class
        jsr arg_has_class
        bcc networkdevice_connect_password_ok
        lda #<string_class
        ldx #>string_class
        jsr arg_has_class
        bcc networkdevice_connect_bad_password
        jsr error_argument_type
        rts
networkdevice_connect_bad_password:
        lda #<string_bad_password
        ldx #>string_bad_password
        jmp error_message
networkdevice_connect_bad_network:
        lda #<string_unknown_network
        ldx #>string_unknown_network
        jmp error_message
networkdevice_connect_password_ok:
        jmp networkdevice_make_connection
networkdevice_connect_ret:
        rts
networkdevice_connect_oom:
        jmp error_out_of_memory

; Connect to the default wired network and return a NetworkConnection.
handler_networkdevice_enable:
networkdevice_make_connection:
        lda #1
        sta zpCount
        lda #0
        sta zpCount+1
        jsr allocate_bytes
        bcs networkdevice_connect_oom
        ldy #0
        lda #1
        sta (zpC),y
        lda zpC
        sta zpPtr
        lda zpC+1
        sta zpPtr+1
        lda #1
        sta zpE
        lda #0
        sta zpE+1
        lda #<networkconnection_class
        ldx #>networkconnection_class
        jmp new_object_span

handler_networkdevice_enable_promisc:
        lda rrnet_promisc
        bne networkdevice_promisc_done
        lda #1
        sta rrnet_promisc
        lda #$85
        jsr rrnet_set_rxctl
networkdevice_promisc_done:
        jmp return_this
handler_networkdevice_disable_promisc:
        lda rrnet_promisc
        beq networkdevice_promisc_done
        lda #0
        sta rrnet_promisc
        lda #$05
        jsr rrnet_set_rxctl
        jmp return_this

handler_network_get_signal:
        jsr span_get_this
        ldy #3
        lda (zpA),y
        sta zpE
        lda #0
        sta zpE+1
        jmp integer_result
handler_network_get_virtual_id:
        jsr span_get_this
        ldy #4
        lda (zpA),y
        sta zpE
        iny
        lda (zpA),y
        sta zpE+1
        jmp integer_result

network_connection_check_open:
        jsr span_get_this
        ldy #0
        lda (zpA),y
        bne network_connection_open
        lda #<string_connection_closed
        ldx #>string_connection_closed
        jsr error_message
        sec
        rts
network_connection_open:
        clc
        rts

handler_network_connection_send:
        jsr network_connection_check_open
        bcs network_connection_send_ret
        ldx #0
        jsr argument_object
        bcs network_connection_send_ret
        lda #<bytearray_class
        ldx #>bytearray_class
        jsr arg_has_class
        bcs network_connection_send_type
        ldy #OBJ_LEN
        lda (zpArg),y
        sta D3
        iny
        lda (zpArg),y
        sta D3H
        lda D3
        ora D3H
        beq network_connection_send_bad
        lda D3H
        cmp #5
        bcc network_connection_send_len_ok
        bne network_connection_send_bad
        lda D3
        cmp #$ef
        bcs network_connection_send_bad
network_connection_send_len_ok:
        ldy #OBJ_START
        lda (zpArg),y
        sta D2
        iny
        lda (zpArg),y
        sta D2H
        jsr rrnet_send
        bcs network_connection_send_fail
        jmp return_this
network_connection_send_bad:
        lda #<string_send_failed
        ldx #>string_send_failed
        jmp error_message
network_connection_send_type:
        jmp error_argument_type
network_connection_send_fail:
        lda #<string_send_failed
        ldx #>string_send_failed
        jmp error_message
network_connection_send_ret:
        rts

handler_network_connection_receive:
        jsr network_connection_check_open
        bcs network_connection_receive_ret
        jsr rrnet_receive
        bcs network_connection_receive_none
        rts
network_connection_receive_none:
        lda #<null_object
        sta zpResult
        lda #>null_object
        sta zpResult+1
network_connection_receive_ret:
        rts

handler_network_connection_close:
        jsr span_get_this
        ldy #0
        lda #0
        sta (zpA),y
        jmp return_this

handler_network_connection_get_internet:
        jsr network_connection_check_open
        bcs network_connection_internet_ret
        lda zpThis
        pha
        lda zpThis+1
        pha
        jsr dhcp_acquire
        bcs network_connection_internet_fail_pop
        lda #2
        sta zpCount
        lda #0
        sta zpCount+1
        jsr allocate_bytes
        bcs network_connection_internet_oom
        ldy #1
        pla
        sta (zpC),y
        ldy #0
        pla
        sta (zpC),y
        lda zpC
        sta zpPtr
        lda zpC+1
        sta zpPtr+1
        lda #2
        sta zpE
        lda #0
        sta zpE+1
        lda #<internetconnection_class
        ldx #>internetconnection_class
        jmp new_object_span
network_connection_internet_fail_pop:
        pla
        pla
network_connection_internet_fail:
        lda #<string_no_internet
        ldx #>string_no_internet
        jmp error_message
network_connection_internet_oom:
        pla
        pla
        jmp error_out_of_memory
network_connection_internet_ret:
        rts

handler_internetconnection_get_network_connection:
        jsr span_get_this
        ldy #0
        lda (zpA),y
        sta zpResult
        iny
        lda (zpA),y
        sta zpResult+1
        rts

handler_internetconnection_get_ip4:
        lda #<rrnet_ip
        ldx #>rrnet_ip
        jmp make_ipaddress_from_ptr
handler_internetconnection_get_gateway4:
        lda #<rrnet_gateway
        ldx #>rrnet_gateway
        jmp make_ipaddress_from_ptr
; InternetConnection.GetDnsAddress(): DNS server address from DHCP.
handler_internetconnection_get_dns_address:
        lda rrnet_dns
        ora rrnet_dns+1
        ora rrnet_dns+2
        ora rrnet_dns+3
        bne internetconnection_dns_ok
        lda #<string_no_dns
        ldx #>string_no_dns
        jmp error_message
internetconnection_dns_ok:
        lda #<rrnet_dns
        ldx #>rrnet_dns
make_ipaddress_from_ptr:
        sta zpA
        stx zpA+1
        lda #4
        sta zpCount
        lda #0
        sta zpCount+1
        jsr allocate_bytes
        bcs make_ipaddress_oom
        lda zpC
        sta D4
        lda zpC+1
        sta D4H
        lda zpC
        sta zpPtr
        lda zpC+1
        sta zpPtr+1
        ldy #0
make_ipaddress_copy:
        lda (zpA),y
        sta (zpPtr),y
        iny
        cpy #4
        bne make_ipaddress_copy
        lda D4
        sta zpPtr
        lda D4H
        sta zpPtr+1
        lda #4
        sta zpE
        lda #0
        sta zpE+1
        lda #<ipaddress_class
        ldx #>ipaddress_class
        jmp new_object_span
make_ipaddress_oom:
        jmp error_out_of_memory

handler_network_connection_to_string:
        lda #<string_network_connection_text
        sta zpA
        lda #>string_network_connection_text
        sta zpA+1
        lda #18
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string
handler_internetconnection_to_string:
        lda #<string_internet_connection_text
        sta zpA
        lda #>string_internet_connection_text
        sta zpA+1
        lda #19
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string

; InternetConnection.GetAddress(name): resolve a host name with the DHCP DNS server.
handler_internetconnection_get_address:
        jsr string_argument
        bcc ga_arg_ok
        rts
ga_arg_ok:
        lda zpA
        sta rrnet_dns_name_ptr
        lda zpA+1
        sta rrnet_dns_name_ptr+1
        lda zpCount
        sta rrnet_dns_name_len
        lda zpCount+1
        sta rrnet_dns_name_len+1
        lda zpCount+1
        bne ga_name_bad
        lda zpCount
        beq ga_name_bad
        cmp #254
        bcc ga_name_ok
ga_name_bad:
        jmp ga_not_found
ga_name_ok:
        lda rrnet_dns
        ora rrnet_dns+1
        ora rrnet_dns+2
        ora rrnet_dns+3
        bne ga_have_dns
        lda #<string_no_dns
        ldx #>string_no_dns
        jmp error_message
ga_have_dns:
        lda #<DNS_FRAME_MAX
        sta zpCount
        lda #>DNS_FRAME_MAX
        sta zpCount+1
        jsr allocate_bytes
        bcc :+
        jmp ga_oom
:
        lda zpC
        sta rrnet_dns_buf
        lda zpC+1
        sta rrnet_dns_buf+1
        ldy #0
ga_nh_same:
        lda rrnet_dns,y
        eor rrnet_ip,y
        and rrnet_mask,y
        bne ga_nh_gateway
        iny
        cpy #4
        bne ga_nh_same
        ldy #0
ga_nh_dns_copy:
        lda rrnet_dns,y
        sta rrnet_dns_next_hop,y
        iny
        cpy #4
        bne ga_nh_dns_copy
        jmp ga_nh_done
ga_nh_gateway:
        lda rrnet_gateway
        ora rrnet_gateway+1
        ora rrnet_gateway+2
        ora rrnet_gateway+3
        beq ga_nh_dns_copy
        ldy #0
ga_nh_gw_copy:
        lda rrnet_gateway,y
        sta rrnet_dns_next_hop,y
        iny
        cpy #4
        bne ga_nh_gw_copy
ga_nh_done:
        lda rrnet_arp_valid
        beq ga_need_arp
        ldy #0
ga_arp_cache:
        lda rrnet_arp_ip,y
        cmp rrnet_dns_next_hop,y
        bne ga_need_arp
        iny
        cpy #4
        bne ga_arp_cache
        jmp ga_have_mac
ga_need_arp:
        jsr dns_arp_resolve
        bcc ga_have_mac
        jmp ga_not_found
ga_have_mac:
        jsr dns_send_query
        bcc ga_query_sent
        jmp ga_not_found
ga_query_sent:
        lda #0
        sta rrnet_dns_timer
        lda #$40
        sta rrnet_dns_timer+1
ga_wait_loop:
        jsr rrnet_receive
        bcs ga_wait_tick
        jsr dns_parse_reply
        cmp #1
        beq ga_found
        cmp #2
        beq ga_not_found
ga_wait_tick:
        lda rrnet_dns_timer
        bne ga_timer_tick
        lda rrnet_dns_timer+1
        beq ga_not_found
        dec rrnet_dns_timer+1
ga_timer_tick:
        dec rrnet_dns_timer
        jmp ga_wait_loop
ga_found:
        lda #<rrnet_dns_answer
        ldx #>rrnet_dns_answer
        jmp make_ipaddress_from_ptr
ga_not_found:
        lda #<string_host_not_found
        ldx #>string_host_not_found
        jmp error_message
ga_oom:
        jmp error_out_of_memory

; ---------------------------------------------------------------
; RR-Net CS8900A hardware access
RRNET_PAGE  = $de02
RRNET_DATA  = $de04
RRNET_RXTX  = $de08
RRNET_TXCMD = $de0c
RRNET_TXLEN = $de0e

rr_set_ptr:
        lda D0
        sta RRNET_PAGE
        lda D1
        sta RRNET_PAGE+1
        rts
rr_read_word:
        jsr rr_set_ptr
        lda RRNET_DATA
        sta D2
        lda RRNET_DATA+1
        sta D3
        rts
rr_write_word:
        jsr rr_set_ptr
        lda D2
        sta RRNET_DATA
        lda D3
        sta RRNET_DATA+1
        rts
rrnet_set_rxctl:
        sta D2
        lda #$0d
        sta D3
        lda #$04
        sta D0
        lda #$01
        sta D1
        jmp rr_write_word

rr_delay:
        ldy #8
rr_delay_y:
        ldx #0
rr_delay_x:
        dex
        bne rr_delay_x
        dey
        bne rr_delay_y
        rts

network_initialize_object:
        lda device_network_object
        ora device_network_object+1
        bne network_initialize_object_done
        lda #<network_device_descriptor
        sta zpPtr
        lda #>network_device_descriptor
        sta zpPtr+1
        lda #8
        sta zpE
        lda #0
        sta zpE+1
        lda #<rrnetdevice_class
        ldx #>rrnetdevice_class
        jsr new_object_span
        lda zpResult
        sta device_network_object
        lda zpResult+1
        sta device_network_object+1
network_initialize_object_done:
        rts

rrnet_initialize:
        lda #0
        sta rrnet_arp_valid
        lda $de01
        ora #1
        sta $de01
        lda #0
        sta D0
        sta D1
        jsr rr_read_word
        lda D2
        cmp #$0e
        beq :+
        jmp rrnet_init_absent
:
        lda D3
        cmp #$63
        beq :+
        jmp rrnet_init_absent
:
        lda rrnet_present
        beq :+
        jmp rrnet_init_present
:
        lda #0
        sta rrnet_promisc
        lda #$14
        sta D0
        lda #$01
        sta D1
        lda #$55
        sta D2
        lda #0
        sta D3
        jsr rr_write_word
        jsr rr_delay
        lda #$58
        sta D0
        lda #$01
        sta D1
        jsr rr_read_word
        lda D2
        sta rrnet_mac
        lda D3
        sta rrnet_mac+1
        lda #$5a
        sta D0
        lda #$01
        sta D1
        jsr rr_read_word
        lda D2
        sta rrnet_mac+2
        lda D3
        sta rrnet_mac+3
        lda #$5c
        sta D0
        lda #$01
        sta D1
        jsr rr_read_word
        lda D2
        sta rrnet_mac+4
        lda D3
        sta rrnet_mac+5
        lda rrnet_mac
        ora rrnet_mac+1
        ora rrnet_mac+2
        ora rrnet_mac+3
        ora rrnet_mac+4
        ora rrnet_mac+5
        bne rrnet_init_mac_ready
        ldx #5
rrnet_init_mac_copy:
        lda default_mac,x
        sta rrnet_mac,x
        dex
        bpl rrnet_init_mac_copy
rrnet_init_mac_ready:
        lda #$58
        sta D0
        lda #$01
        sta D1
        lda rrnet_mac
        sta D2
        lda rrnet_mac+1
        sta D3
        jsr rr_write_word
        lda #$5a
        sta D0
        lda #$01
        sta D1
        lda rrnet_mac+2
        sta D2
        lda rrnet_mac+3
        sta D3
        jsr rr_write_word
        lda #$5c
        sta D0
        lda #$01
        sta D1
        lda rrnet_mac+4
        sta D2
        lda rrnet_mac+5
        sta D3
        jsr rr_write_word
        lda #$05
        jsr rrnet_set_rxctl
        lda #$12
        sta D0
        lda #$01
        sta D1
        lda #$d3
        sta D2
        lda #0
        sta D3
        jsr rr_write_word
        lda #1
        sta rrnet_present
rrnet_init_present:
        jsr rrnet_set_network_table
        rts
rrnet_set_network_table:
        lda device_network_object
        sta network_devices_table
        lda device_network_object+1
        sta network_devices_table+1
        lda #0
        sta network_devices_table+2
        sta network_devices_table+3
        rts
rrnet_init_absent:
        lda #0
        sta rrnet_present
        sta network_devices_table
        sta network_devices_table+1
        sta network_devices_table+2
        sta network_devices_table+3
        rts

; D2/D2H = frame bytes, D3/D3H = length. Carry set on failure.
rrnet_send:
        lda #$c9
        sta RRNET_TXCMD
        lda #0
        sta RRNET_TXCMD+1
        lda D3
        sta RRNET_TXLEN
        lda D3H
        sta RRNET_TXLEN+1
        lda #$38
        sta RRNET_PAGE
        lda #$01
        sta RRNET_PAGE+1
        lda #0
        sta D5
        lda #$20
        sta D6
rrnet_send_wait:
        lda RRNET_DATA+1
        ldx RRNET_DATA
        lsr a
        bcs rrnet_send_ready
        lda D5
        bne rrnet_send_dec
        lda D6
        beq rrnet_send_fail
        dec D6
rrnet_send_dec:
        dec D5
        jmp rrnet_send_wait
rrnet_send_ready:
        lda D2
        sta D9
        lda D2H
        sta D9H
rrnet_send_loop:
        lda D3
        ora D3H
        beq rrnet_send_done
        ldy #0
        lda (D9),y
        sta RRNET_RXTX
        inc D9
        bne :+
        inc D9H
:
        lda D3
        bne :+
        dec D3H
:
        dec D3
        lda D3
        ora D3H
        beq rrnet_send_done
        ldy #0
        lda (D9),y
        sta RRNET_RXTX+1
        inc D9
        bne :+
        inc D9H
:
        lda D3
        bne :+
        dec D3H
:
        dec D3
        jmp rrnet_send_loop
rrnet_send_done:
        clc
        rts
rrnet_send_fail:
        sec
        rts

; Receive one frame as ByteArray in zpResult. Carry set when none is waiting.
rrnet_receive:
        lda #$24
        sta RRNET_PAGE
        lda #$01
        sta RRNET_PAGE+1
        lda RRNET_DATA+1
        and #$0d
        bne rrnet_receive_ready
        sec
        rts
rrnet_receive_ready:
        lda RRNET_RXTX+1
        lda RRNET_RXTX
        lda RRNET_RXTX+1
        sta D3H
        lda RRNET_RXTX
        sta D3
        lda D3H
        cmp #5
        bcc rrnet_receive_check_zero
        beq rrnet_receive_high_five
        jmp rrnet_receive_no_packet
rrnet_receive_high_five:
        lda D3
        cmp #$ef
        bcc rrnet_receive_len_ok
        jmp rrnet_receive_no_packet
rrnet_receive_check_zero:
        lda D3
        bne rrnet_receive_len_ok
        jmp rrnet_receive_no_packet
rrnet_receive_len_ok:
        lda D3
        sta zpCount
        lda D3H
        sta zpCount+1
        jsr allocate_bytes
        bcs rrnet_receive_oom
        lda zpC
        sta D5
        sta D4
        lda zpC+1
        sta D5H
        sta D4H
        lda D3
        sta D6
        lda D3H
        sta D6H
rrnet_receive_copy:
        lda RRNET_RXTX
        ldy #0
        sta (D4),y
        inc D4
        bne :+
        inc D4H
:
        lda D3
        bne :+
        dec D3H
:
        dec D3
        lda D3
        ora D3H
        beq rrnet_receive_odd
        lda RRNET_RXTX+1
        ldy #0
        sta (D4),y
        inc D4
        bne :+
        inc D4H
:
        lda D3
        bne :+
        dec D3H
:
        dec D3
        lda D3
        ora D3H
        bne rrnet_receive_copy
        jmp rrnet_receive_copied
rrnet_receive_odd:
        lda RRNET_RXTX+1
rrnet_receive_copied:
        lda #<bytearray_class
        ldx #>bytearray_class
        jsr object_new
        bcs rrnet_receive_oom
        lda D5
        sta zpC
        lda D5H
        sta zpC+1
        lda D6
        sta zpCount
        lda D6H
        sta zpCount+1
        jsr set_span
        clc
        rts
rrnet_receive_oom:
        jsr error_out_of_memory
        clc
        rts
rrnet_receive_no_packet:
        sec
        rts

; ---------------------------------------------------------------
; DHCP client over RR-Net
DHCP_FRAME_LEN = 342
DNS_FRAME_MAX = 320
DNS_PORT_SRC_HI = $9c
DNS_PORT_SRC_LO = $40

dhcp_acquire:
        lda rrnet_dhcp_buf
        ora rrnet_dhcp_buf+1
        bne dhcp_have_buf
        lda #<DHCP_FRAME_LEN
        sta zpCount
        lda #>DHCP_FRAME_LEN
        sta zpCount+1
        jsr allocate_bytes
        bcs dhcp_acquire_fail
        lda zpC
        sta rrnet_dhcp_buf
        lda zpC+1
        sta rrnet_dhcp_buf+1
dhcp_have_buf:
        lda #0
        sta rrnet_has_ip
        lda rrnet_dhcp_xid
        ora rrnet_dhcp_xid+1
        ora rrnet_dhcp_xid+2
        ora rrnet_dhcp_xid+3
        bne dhcp_xid_inc
        lda #$4f
        sta rrnet_dhcp_xid
        lda #$5a
        sta rrnet_dhcp_xid+1
        lda #$31
        sta rrnet_dhcp_xid+2
        lda #0
        sta rrnet_dhcp_xid+3
dhcp_xid_inc:
        inc rrnet_dhcp_xid+3
        lda #3
        sta rrnet_dhcp_retry
dhcp_discover_retry:
        jsr dhcp_build_discover
        jsr dhcp_send_frame
        bcs dhcp_acquire_fail
        lda #2
        jsr dhcp_wait_reply
        bcc dhcp_got_offer
        dec rrnet_dhcp_retry
        bne dhcp_discover_retry
        jmp dhcp_acquire_fail
dhcp_got_offer:
        lda #3
        sta rrnet_dhcp_retry
dhcp_request_retry:
        jsr dhcp_build_request
        jsr dhcp_send_frame
        bcs dhcp_acquire_fail
        lda #5
        jsr dhcp_wait_reply
        bcc dhcp_got_ack
        dec rrnet_dhcp_retry
        bne dhcp_request_retry
dhcp_acquire_fail:
        sec
        rts
dhcp_got_ack:
        lda #0
        sta rrnet_arp_valid
        ldy #0
dhcp_copy_ip:
        lda rrnet_dhcp_offer,y
        sta rrnet_ip,y
        iny
        cpy #4
        bne dhcp_copy_ip
        ldy #0
dhcp_copy_mask:
        lda rrnet_dhcp_mask,y
        sta rrnet_mask,y
        iny
        cpy #4
        bne dhcp_copy_mask
        ldy #0
dhcp_copy_gateway:
        lda rrnet_dhcp_router,y
        sta rrnet_gateway,y
        iny
        cpy #4
        bne dhcp_copy_gateway
        ldy #0
dhcp_copy_dns:
        lda rrnet_dhcp_dns,y
        sta rrnet_dns,y
        iny
        cpy #4
        bne dhcp_copy_dns
        lda #1
        sta rrnet_has_ip
        clc
        rts

dhcp_send_frame:
        lda rrnet_dhcp_buf
        sta D2
        lda rrnet_dhcp_buf+1
        sta D2H
        lda #<DHCP_FRAME_LEN
        sta D3
        lda #>DHCP_FRAME_LEN
        sta D3H
        jmp rrnet_send

; Build the common Ethernet, IP, UDP and BOOTP header in the frame buffer.
; Out: D0/D0H = frame buffer.
dhcp_frame_init:
        lda rrnet_dhcp_buf
        sta D0
        sta zpPtr
        lda rrnet_dhcp_buf+1
        sta D0H
        sta zpPtr+1
        lda #<DHCP_FRAME_LEN
        sta zpCount
        lda #>DHCP_FRAME_LEN
        sta zpCount+1
        lda #0
        jsr fill_memory
        ldy #0
        lda #$ff
dhcp_eth_dst:
        sta (D0),y
        iny
        cpy #6
        bne dhcp_eth_dst
        ldy #6
        ldx #0
dhcp_eth_src:
        lda rrnet_mac,x
        sta (D0),y
        iny
        inx
        cpx #6
        bne dhcp_eth_src
        ldy #12
        lda #$08
        sta (D0),y
        iny
        lda #0
        sta (D0),y
        ldy #14
        lda #$45
        sta (D0),y
        ldy #16
        lda #$01
        sta (D0),y
        ldy #17
        lda #$48
        sta (D0),y
        ldy #22
        lda #$40
        sta (D0),y
        ldy #23
        lda #$11
        sta (D0),y
        ldy #30
        lda #$ff
        sta (D0),y
        iny
        sta (D0),y
        iny
        sta (D0),y
        iny
        sta (D0),y
        ldy #35
        lda #$44
        sta (D0),y
        ldy #37
        lda #$43
        sta (D0),y
        ldy #38
        lda #$01
        sta (D0),y
        ldy #39
        lda #$34
        sta (D0),y
        ldy #42
        lda #1
        sta (D0),y
        ldy #43
        lda #1
        sta (D0),y
        ldy #44
        lda #6
        sta (D0),y
        ldy #46
        ldx #0
dhcp_frame_xid:
        lda rrnet_dhcp_xid,x
        sta (D0),y
        iny
        inx
        cpx #4
        bne dhcp_frame_xid
        ldy #52
        lda #$80
        sta (D0),y
        ldy #70
        ldx #0
dhcp_frame_mac:
        lda rrnet_mac,x
        sta (D0),y
        iny
        inx
        cpx #6
        bne dhcp_frame_mac
        lda D0
        clc
        adc #<278
        sta D7
        lda D0H
        adc #>278
        sta D7H
        ldy #0
        lda #$63
        sta (D7),y
        iny
        lda #$82
        sta (D7),y
        iny
        lda #$53
        sta (D7),y
        iny
        lda #$63
        sta (D7),y
        jsr dhcp_ip_checksum
        clc
        rts

dhcp_ip_checksum:
        lda #0
        sta D4
        sta D5
        sta D6
        lda D0
        clc
        adc #14
        sta D7
        lda D0H
        adc #0
        sta D7H
        ldx #10
dhcp_checksum_loop:
        ldy #0
        lda (D7),y
        sta D8
        iny
        lda (D7),y
        sta D9
        clc
        lda D4
        adc D9
        sta D4
        lda D5
        adc D8
        sta D5
        lda D6
        adc #0
        sta D6
        lda D7
        clc
        adc #2
        sta D7
        bcc :+
        inc D7H
:
        dex
        bne dhcp_checksum_loop
        clc
        lda D4
        adc D6
        sta D4
        lda D5
        adc #0
        sta D5
        bcc dhcp_checksum_folded
        inc D4
        bne dhcp_checksum_folded
        inc D5
dhcp_checksum_folded:
        lda D5
        eor #$ff
        ldy #24
        sta (D0),y
        lda D4
        eor #$ff
        ldy #25
        sta (D0),y
        rts

dhcp_build_discover:
        jsr dhcp_frame_init
        lda D0
        clc
        adc #<282
        sta D7
        lda D0H
        adc #>282
        sta D7H
        ldy #0
        lda #53
        sta (D7),y
        iny
        lda #1
        sta (D7),y
        iny
        lda #1
        sta (D7),y
        iny
        lda #55
        sta (D7),y
        iny
        lda #3
        sta (D7),y
        iny
        lda #1
        sta (D7),y
        iny
        lda #3
        sta (D7),y
        iny
        lda #6
        sta (D7),y
        iny
        lda #255
        sta (D7),y
        clc
        rts

dhcp_build_request:
        jsr dhcp_frame_init
        lda D0
        clc
        adc #<282
        sta D7
        lda D0H
        adc #>282
        sta D7H
        ldy #0
        lda #53
        sta (D7),y
        iny
        lda #1
        sta (D7),y
        iny
        lda #3
        sta (D7),y
        iny
        lda #50
        sta (D7),y
        iny
        lda #4
        sta (D7),y
        iny
        ldx #0
dhcp_request_ip:
        lda rrnet_dhcp_offer,x
        sta (D7),y
        iny
        inx
        cpx #4
        bne dhcp_request_ip
        lda #54
        sta (D7),y
        iny
        lda #4
        sta (D7),y
        iny
        ldx #0
dhcp_request_server:
        lda rrnet_dhcp_server,x
        sta (D7),y
        iny
        inx
        cpx #4
        bne dhcp_request_server
        lda #55
        sta (D7),y
        iny
        lda #3
        sta (D7),y
        iny
        lda #1
        sta (D7),y
        iny
        lda #3
        sta (D7),y
        iny
        lda #6
        sta (D7),y
        iny
        lda #255
        sta (D7),y
        clc
        rts

; Wait for a DHCP reply of type A. Carry clear when one was parsed.
dhcp_wait_reply:
        sta rrnet_dhcp_want
        lda #0
        sta rrnet_dhcp_timer
        lda #$20
        sta rrnet_dhcp_timer+1
dhcp_poll_loop:
        jsr rrnet_receive
        bcs dhcp_poll_next
        jsr dhcp_parse_reply
        bcs dhcp_poll_next
        cmp rrnet_dhcp_want
        beq dhcp_poll_found
        cmp #6
        beq dhcp_poll_nak
dhcp_poll_next:
        lda rrnet_dhcp_timer
        bne dhcp_poll_dec_low
        lda rrnet_dhcp_timer+1
        beq dhcp_poll_timeout
        dec rrnet_dhcp_timer+1
dhcp_poll_dec_low:
        dec rrnet_dhcp_timer
        jmp dhcp_poll_loop
dhcp_poll_found:
        clc
        rts
dhcp_poll_nak:
        sec
        rts
dhcp_poll_timeout:
        sec
        rts

; Parse a DHCP reply in the ByteArray at zpResult.
; Carry clear and A = message type when valid; fills offer, server, mask, router.
dhcp_parse_reply:
        jsr span_get_result
        lda zpA
        sta D5
        lda zpA+1
        sta D5H
        lda zpCount
        sta D4
        lda zpCount+1
        sta D4H
        lda zpCount+1
        cmp #$01
        bcs :+
        jmp dhcp_parse_reject
:
        bne dhcp_parse_len_ok
        lda zpCount
        cmp #$1a
        bcs :+
        jmp dhcp_parse_reject
:
dhcp_parse_len_ok:
        ldy #12
        lda (D5),y
        cmp #$08
        beq :+
        jmp dhcp_parse_reject
:
        iny
        lda (D5),y
        beq :+
        jmp dhcp_parse_reject
:
        ldy #14
        lda (D5),y
        and #$0f
        cmp #5
        bcs :+
        jmp dhcp_parse_reject
:
        asl a
        asl a
        sta D6
        ldy #23
        lda (D5),y
        cmp #17
        beq :+
        jmp dhcp_parse_reject
:
        lda #14
        clc
        adc D6
        sta D7
        lda D5
        clc
        adc D7
        sta D8
        lda D5H
        adc #0
        sta D8H
        ldy #2
        lda (D8),y
        beq :+
        jmp dhcp_parse_reject
:
        iny
        lda (D8),y
        cmp #68
        beq :+
        jmp dhcp_parse_reject
:
        lda D7
        clc
        adc #8
        sta D7
        lda D7
        clc
        adc #240
        sta D8
        lda #0
        adc #0
        sta D8H
        lda D4H
        cmp D8H
        bcs :+
        jmp dhcp_parse_reject
:
        bne dhcp_parse_dhcp_ptr
        lda D4
        cmp D8
        bcs :+
        jmp dhcp_parse_reject
:
dhcp_parse_dhcp_ptr:
        lda D5
        clc
        adc D7
        sta D9
        lda D5H
        adc #0
        sta D9H
        ldy #0
        lda (D9),y
        cmp #2
        beq :+
        jmp dhcp_parse_reject
:
        ldy #1
        lda (D9),y
        cmp #1
        beq :+
        jmp dhcp_parse_reject
:
        ldy #2
        lda (D9),y
        cmp #6
        beq :+
        jmp dhcp_parse_reject
:
        ldy #4
        ldx #0
dhcp_parse_xid:
        lda (D9),y
        cmp rrnet_dhcp_xid,x
        beq :+
        jmp dhcp_parse_reject
:
        iny
        inx
        cpx #4
        bne dhcp_parse_xid
        ldy #28
        ldx #0
dhcp_parse_mac:
        lda (D9),y
        cmp rrnet_mac,x
        beq :+
        jmp dhcp_parse_reject
:
        iny
        inx
        cpx #6
        bne dhcp_parse_mac
        ldy #236
        lda (D9),y
        cmp #$63
        beq :+
        jmp dhcp_parse_reject
:
        iny
        lda (D9),y
        cmp #$82
        beq :+
        jmp dhcp_parse_reject
:
        iny
        lda (D9),y
        cmp #$53
        beq :+
        jmp dhcp_parse_reject
:
        iny
        lda (D9),y
        cmp #$63
        beq :+
        jmp dhcp_parse_reject
:
        lda #0
        sta rrnet_dhcp_type
        sta rrnet_dhcp_server
        sta rrnet_dhcp_server+1
        sta rrnet_dhcp_server+2
        sta rrnet_dhcp_server+3
        sta rrnet_dhcp_mask
        sta rrnet_dhcp_mask+1
        sta rrnet_dhcp_mask+2
        sta rrnet_dhcp_mask+3
        sta rrnet_dhcp_router
        sta rrnet_dhcp_router+1
        sta rrnet_dhcp_router+2
        sta rrnet_dhcp_router+3
        sta rrnet_dhcp_dns
        sta rrnet_dhcp_dns+1
        sta rrnet_dhcp_dns+2
        sta rrnet_dhcp_dns+3
        ldy #16
        ldx #0
dhcp_parse_yiaddr:
        lda (D9),y
        sta rrnet_dhcp_offer,x
        iny
        inx
        cpx #4
        bne dhcp_parse_yiaddr
        lda D9
        clc
        adc #240
        sta D0
        lda D9H
        adc #0
        sta D0H
        lda D5
        clc
        adc D4
        sta D1
        lda D5H
        adc D4H
        sta D1H
dhcp_option_loop:
        lda D0H
        cmp D1H
        bcc dhcp_option_inside
        beq :+
        jmp dhcp_option_done
:
        lda D0
        cmp D1
        bcc :+
        jmp dhcp_option_done
:
dhcp_option_inside:
        ldy #0
        lda (D0),y
        cmp #255
        bne :+
        jmp dhcp_option_done
:
        cmp #0
        bne dhcp_option_code
        inc D0
        bne dhcp_option_loop
        inc D0H
        jmp dhcp_option_loop
dhcp_option_code:
        sta D10
        lda D0
        clc
        adc #2
        sta D7
        lda D0H
        adc #0
        sta D7H
        lda D1H
        cmp D7H
        bcs :+
        jmp dhcp_parse_reject
:
        bne dhcp_option_len_ok
        lda D1
        cmp D7
        bcs :+
        jmp dhcp_parse_reject
:
dhcp_option_len_ok:
        ldy #1
        lda (D0),y
        sta D3
        lda #0
        sta D3H
        lda D7
        clc
        adc D3
        sta D2
        lda D7H
        adc D3H
        sta D2H
        lda D1H
        cmp D2H
        bcs :+
        jmp dhcp_parse_reject
:
        bne dhcp_option_data_ok
        lda D1
        cmp D2
        bcs :+
        jmp dhcp_parse_reject
:
dhcp_option_data_ok:
        lda D10
        cmp #53
        beq dhcp_opt_type
        cmp #54
        beq dhcp_opt_server
        cmp #1
        beq dhcp_opt_mask
        cmp #3
        beq dhcp_opt_router
        cmp #6
        bne :+
        jmp dhcp_opt_dns
:
        jmp dhcp_option_advance
dhcp_opt_type:
        lda D3
        bne :+
        jmp dhcp_option_advance
:
        ldy #0
        lda (D7),y
        sta rrnet_dhcp_type
        jmp dhcp_option_advance
dhcp_opt_server:
        lda D3
        cmp #4
        bcs :+
        jmp dhcp_option_advance
:
        ldy #0
        lda (D7),y
        sta rrnet_dhcp_server
        iny
        lda (D7),y
        sta rrnet_dhcp_server+1
        iny
        lda (D7),y
        sta rrnet_dhcp_server+2
        iny
        lda (D7),y
        sta rrnet_dhcp_server+3
        jmp dhcp_option_advance
dhcp_opt_mask:
        lda D3
        cmp #4
        bcs :+
        jmp dhcp_option_advance
:
        ldy #0
        lda (D7),y
        sta rrnet_dhcp_mask
        iny
        lda (D7),y
        sta rrnet_dhcp_mask+1
        iny
        lda (D7),y
        sta rrnet_dhcp_mask+2
        iny
        lda (D7),y
        sta rrnet_dhcp_mask+3
        jmp dhcp_option_advance
dhcp_opt_router:
        lda D3
        cmp #4
        bcs :+
        jmp dhcp_option_advance
:
        ldy #0
        lda (D7),y
        sta rrnet_dhcp_router
        iny
        lda (D7),y
        sta rrnet_dhcp_router+1
        iny
        lda (D7),y
        sta rrnet_dhcp_router+2
        iny
        lda (D7),y
        sta rrnet_dhcp_router+3
        jmp dhcp_option_advance
dhcp_opt_dns:
        lda D3
        cmp #4
        bcs :+
        jmp dhcp_option_advance
:
        ldy #0
        lda (D7),y
        sta rrnet_dhcp_dns
        iny
        lda (D7),y
        sta rrnet_dhcp_dns+1
        iny
        lda (D7),y
        sta rrnet_dhcp_dns+2
        iny
        lda (D7),y
        sta rrnet_dhcp_dns+3
dhcp_option_advance:
        lda D2
        sta D0
        lda D2H
        sta D0H
        jmp dhcp_option_loop
dhcp_option_done:
        lda rrnet_dhcp_type
        bne :+
        jmp dhcp_parse_reject
:
        clc
        rts
dhcp_parse_reject:
        sec
        rts

; ---------------------------------------------------------------
; DNS client over RR-Net
dns_arp_resolve:
        lda rrnet_dns_buf
        sta D0
        sta zpPtr
        lda rrnet_dns_buf+1
        sta D0H
        sta zpPtr+1
        lda #60
        sta zpCount
        lda #0
        sta zpCount+1
        lda #0
        jsr fill_memory
        ldy #0
        lda #$ff
dns_arp_bcast:
        sta (D0),y
        iny
        cpy #6
        bne dns_arp_bcast
        ldy #6
        ldx #0
dns_arp_src_mac:
        lda rrnet_mac,x
        sta (D0),y
        iny
        inx
        cpx #6
        bne dns_arp_src_mac
        ldy #12
        lda #$08
        sta (D0),y
        iny
        lda #$06
        sta (D0),y
        ldy #15
        lda #1
        sta (D0),y
        ldy #16
        lda #$08
        sta (D0),y
        ldy #18
        lda #6
        sta (D0),y
        iny
        lda #4
        sta (D0),y
        ldy #21
        lda #1
        sta (D0),y
        ldy #22
        ldx #0
dns_arp_sha:
        lda rrnet_mac,x
        sta (D0),y
        iny
        inx
        cpx #6
        bne dns_arp_sha
        ldy #28
        ldx #0
dns_arp_spa:
        lda rrnet_ip,x
        sta (D0),y
        iny
        inx
        cpx #4
        bne dns_arp_spa
        ldy #38
        ldx #0
dns_arp_tpa:
        lda rrnet_dns_next_hop,x
        sta (D0),y
        iny
        inx
        cpx #4
        bne dns_arp_tpa
        lda rrnet_dns_buf
        sta D2
        lda rrnet_dns_buf+1
        sta D2H
        lda #60
        sta D3
        lda #0
        sta D3H
        jsr rrnet_send
        bcc dns_arp_sent
        sec
        rts
dns_arp_sent:
        lda #0
        sta rrnet_dns_timer
        lda #$40
        sta rrnet_dns_timer+1
dns_arp_wait:
        jsr rrnet_receive
        bcs dns_arp_wait_tick
        jsr span_get_result
        lda zpCount+1
        bne dns_arp_len_ok
        lda zpCount
        cmp #42
        bcc dns_arp_wait_tick
dns_arp_len_ok:
        lda zpA
        sta D5
        lda zpA+1
        sta D5H
        ldy #12
        lda (D5),y
        cmp #$08
        bne dns_arp_wait_tick
        iny
        lda (D5),y
        cmp #$06
        bne dns_arp_wait_tick
        ldy #20
        lda (D5),y
        bne dns_arp_wait_tick
        iny
        lda (D5),y
        cmp #2
        bne dns_arp_wait_tick
        ldy #28
        ldx #0
dns_arp_check_spa:
        lda (D5),y
        cmp rrnet_dns_next_hop,x
        bne dns_arp_wait_tick
        iny
        inx
        cpx #4
        bne dns_arp_check_spa
        ldy #22
        ldx #0
dns_arp_copy_mac:
        lda (D5),y
        sta rrnet_arp_mac,x
        iny
        inx
        cpx #6
        bne dns_arp_copy_mac
        ldx #0
dns_arp_copy_ip:
        lda rrnet_dns_next_hop,x
        sta rrnet_arp_ip,x
        inx
        cpx #4
        bne dns_arp_copy_ip
        lda #1
        sta rrnet_arp_valid
        clc
        rts
dns_arp_wait_tick:
        lda rrnet_dns_timer
        bne dns_arp_tick
        lda rrnet_dns_timer+1
        beq dns_arp_fail
        dec rrnet_dns_timer+1
dns_arp_tick:
        dec rrnet_dns_timer
        jmp dns_arp_wait
dns_arp_fail:
        sec
        rts

dns_send_query:
        lda rrnet_dns_buf
        sta D0
        sta zpPtr
        lda rrnet_dns_buf+1
        sta D0H
        sta zpPtr+1
        lda #<DNS_FRAME_MAX
        sta zpCount
        lda #>DNS_FRAME_MAX
        sta zpCount+1
        lda #0
        jsr fill_memory
        ldy #0
        ldx #0
dns_q_eth_dst:
        lda rrnet_arp_mac,x
        sta (D0),y
        iny
        inx
        cpx #6
        bne dns_q_eth_dst
        ldx #0
dns_q_eth_src:
        lda rrnet_mac,x
        sta (D0),y
        iny
        inx
        cpx #6
        bne dns_q_eth_src
        ldy #12
        lda #$08
        sta (D0),y
        iny
        lda #0
        sta (D0),y
        ldy #14
        lda #$45
        sta (D0),y
        ldy #22
        lda #$40
        sta (D0),y
        ldy #23
        lda #17
        sta (D0),y
        ldy #26
        ldx #0
dns_q_ip_src:
        lda rrnet_ip,x
        sta (D0),y
        iny
        inx
        cpx #4
        bne dns_q_ip_src
        ldx #0
dns_q_ip_dst:
        lda rrnet_dns,x
        sta (D0),y
        iny
        inx
        cpx #4
        bne dns_q_ip_dst
        ldy #34
        lda #DNS_PORT_SRC_HI
        sta (D0),y
        iny
        lda #DNS_PORT_SRC_LO
        sta (D0),y
        ldy #36
        lda #0
        sta (D0),y
        iny
        lda #53
        sta (D0),y
        inc rrnet_dns_id
        bne :+
        inc rrnet_dns_id+1
:
        ldy #42
        lda rrnet_dns_id+1
        sta (D0),y
        iny
        lda rrnet_dns_id
        sta (D0),y
        ldy #44
        lda #$01
        sta (D0),y
        ldy #46
        lda #0
        sta (D0),y
        iny
        lda #1
        sta (D0),y
        lda D0
        clc
        adc #54
        sta D4
        lda D0H
        adc #0
        sta D4H
        lda rrnet_dns_name_ptr
        sta D5
        lda rrnet_dns_name_ptr+1
        sta D5H
        lda rrnet_dns_name_len
        sta D6
dns_q_name_next:
        lda D6
        beq dns_q_name_done
        lda D4
        sta D7
        lda D4H
        sta D7H
        ldy #0
        lda #0
        sta (D4),y
        PTR_INC D4
        lda #0
        sta D8
dns_q_name_char:
        lda D6
        beq dns_q_name_label_end
        ldy #0
        lda (D5),y
        cmp #'.'
        beq dns_q_name_dot
        inc D8
        lda D8
        cmp #64
        bcc :+
        jmp dns_q_name_bad
:
        lda (D5),y
        ldy #0
        sta (D4),y
        PTR_INC D4
        PTR_INC D5
        dec D6
        jmp dns_q_name_char
dns_q_name_dot:
        PTR_INC D5
        dec D6
        lda D8
        bne :+
        jmp dns_q_name_bad
:
dns_q_name_label_end:
        lda D8
        bne :+
        jmp dns_q_name_bad
:
        ldy #0
        lda D8
        sta (D7),y
        jmp dns_q_name_next
dns_q_name_done:
        ldy #0
        lda #0
        sta (D4),y
        PTR_INC D4
        lda #0
        sta (D4),y
        PTR_INC D4
        lda #1
        sta (D4),y
        PTR_INC D4
        lda #0
        sta (D4),y
        PTR_INC D4
        lda #1
        sta (D4),y
        PTR_INC D4
        lda D4
        sec
        sbc D0
        sta rrnet_dns_len
        lda D4H
        sbc D0H
        sta rrnet_dns_len+1
        lda rrnet_dns_len
        sec
        sbc #14
        sta D3
        lda rrnet_dns_len+1
        sbc #0
        sta D3H
        ldy #16
        lda D3H
        sta (D0),y
        iny
        lda D3
        sta (D0),y
        lda rrnet_dns_len
        sec
        sbc #34
        sta D3
        lda rrnet_dns_len+1
        sbc #0
        sta D3H
        ldy #38
        lda D3H
        sta (D0),y
        iny
        lda D3
        sta (D0),y
        lda rrnet_dns_len
        sta D3
        lda rrnet_dns_len+1
        sta D3H
dns_q_pad_even:
        lda D3
        and #1
        beq dns_q_pad_min
        ldy #0
        lda #0
        sta (D4),y
        PTR_INC D4
        inc D3
        bne dns_q_pad_min
        inc D3H
dns_q_pad_min:
        lda D3H
        bne dns_q_pad_done
        lda D3
        cmp #60
        bcs dns_q_pad_done
dns_q_pad_loop:
        ldy #0
        lda #0
        sta (D4),y
        PTR_INC D4
        inc D3
        lda D3
        cmp #60
        bcc dns_q_pad_loop
dns_q_pad_done:
        jsr dhcp_ip_checksum
        lda rrnet_dns_buf
        sta D2
        lda rrnet_dns_buf+1
        sta D2H
        jsr rrnet_send
        rts
dns_q_name_bad:
        sec
        rts

; D9/D9H = name pointer, D1/D1H = frame end. Advance D9 past the name.
; Carry set when the name is invalid or goes past the frame end.
dns_skip_name:
        lda D9H
        cmp D1H
        bcc dns_skip_name_loop
        bne dns_skip_name_bad
        lda D9
        cmp D1
        bcs dns_skip_name_bad
dns_skip_name_loop:
        ldy #0
        lda (D9),y
        beq dns_skip_name_term
        and #$c0
        cmp #$c0
        beq dns_skip_name_ptr
        cmp #0
        bne dns_skip_name_bad
        ldy #0
        lda (D9),y
        sta D2
        lda #0
        sta D2H
        lda D9
        clc
        adc D2
        sta D9
        lda D9H
        adc D2H
        sta D9H
        inc D9
        bne :+
        inc D9H
:
        jmp dns_skip_name
dns_skip_name_term:
        inc D9
        bne :+
        inc D9H
:
        lda D1H
        cmp D9H
        bcc dns_skip_name_bad
        bne dns_skip_name_ok
        lda D1
        cmp D9
        bcc dns_skip_name_bad
        bne dns_skip_name_ok
dns_skip_name_ok:
        clc
        rts
dns_skip_name_ptr:
        lda D9
        clc
        adc #2
        sta D9
        lda D9H
        adc #0
        sta D9H
        lda D1H
        cmp D9H
        bcc dns_skip_name_bad
        bne dns_skip_name_ok
        lda D1
        cmp D9
        bcs dns_skip_name_ok
dns_skip_name_bad:
        sec
        rts

; Parse a received frame in the ByteArray at zpResult.
; A = 0: ignore frame; 1: answer IP in rrnet_dns_answer; 2: final failure.
dns_parse_reply:
        jsr span_get_result
        lda zpA
        sta D5
        lda zpA+1
        sta D5H
        lda zpCount
        sta D4
        lda zpCount+1
        sta D4H
        lda D5
        clc
        adc D4
        sta D1
        lda D5H
        adc D4H
        sta D1H
        lda D4H
        bne dns_parse_min_ok
        lda D4
        cmp #54
        bcs :+
        jmp dns_parse_ignore
:
dns_parse_min_ok:
        ldy #12
        lda (D5),y
        cmp #$08
        beq :+
        jmp dns_parse_ignore
:
        iny
        lda (D5),y
        beq :+
        jmp dns_parse_ignore
:
        ldy #14
        lda (D5),y
        and #$f0
        cmp #$40
        beq :+
        jmp dns_parse_ignore
:
        lda (D5),y
        and #$0f
        cmp #5
        bcs :+
        jmp dns_parse_ignore
:
        asl a
        asl a
        sta D6
        ldy #23
        lda (D5),y
        cmp #17
        beq :+
        jmp dns_parse_ignore
:
        ldy #26
        ldx #0
dns_parse_src:
        lda (D5),y
        cmp rrnet_dns,x
        beq :+
        jmp dns_parse_ignore
:
        iny
        inx
        cpx #4
        bne dns_parse_src
        lda #14
        clc
        adc D6
        sta D7
        lda D5
        clc
        adc D7
        sta D8
        lda D5H
        adc #0
        sta D8H
        lda D8
        clc
        adc #8
        sta D9
        lda D8H
        adc #0
        sta D9H
        lda D1H
        cmp D9H
        bcs :+
        jmp dns_parse_ignore
:
        bne dns_parse_udp_len_ok
        lda D1
        cmp D9
        bcs :+
        jmp dns_parse_ignore
:
dns_parse_udp_len_ok:
        ldy #0
        lda (D8),y
        beq :+
        jmp dns_parse_ignore
:
        iny
        lda (D8),y
        cmp #53
        beq :+
        jmp dns_parse_ignore
:
        iny
        lda (D8),y
        cmp #DNS_PORT_SRC_HI
        beq :+
        jmp dns_parse_ignore
:
        iny
        lda (D8),y
        cmp #DNS_PORT_SRC_LO
        beq :+
        jmp dns_parse_ignore
:
        lda D8
        clc
        adc #8
        sta D8
        lda D8H
        adc #0
        sta D8H
        lda D8
        clc
        adc #12
        sta D9
        lda D8H
        adc #0
        sta D9H
        lda D1H
        cmp D9H
        bcs :+
        jmp dns_parse_ignore
:
        bne dns_parse_hdr_len_ok
        lda D1
        cmp D9
        bcs :+
        jmp dns_parse_ignore
:
dns_parse_hdr_len_ok:
        ldy #0
        lda (D8),y
        cmp rrnet_dns_id+1
        beq :+
        jmp dns_parse_ignore
:
        iny
        lda (D8),y
        cmp rrnet_dns_id
        beq :+
        jmp dns_parse_ignore
:
        iny
        lda (D8),y
        and #$80
        bne :+
        jmp dns_parse_ignore
:
        ldy #3
        lda (D8),y
        and #$0f
        beq :+
        jmp dns_parse_final_fail
:
        ldy #4
        lda (D8),y
        sta D6H
        iny
        lda (D8),y
        sta D6
        ldy #6
        lda (D8),y
        sta D10H
        iny
        lda (D8),y
        sta D10
        ora D10
        bne :+
        jmp dns_parse_final_fail
:
        lda D8
        clc
        adc #12
        sta D9
        lda D8H
        adc #0
        sta D9H
dns_parse_question_loop:
        lda D6
        ora D6H
        beq dns_parse_question_done
        jsr dns_skip_name
        bcc :+
        jmp dns_parse_ignore
:
        lda D9
        clc
        adc #4
        sta D2
        lda D9H
        adc #0
        sta D2H
        lda D1H
        cmp D2H
        bcs :+
        jmp dns_parse_ignore
:
        bne dns_parse_q_adv_ok
        lda D1
        cmp D2
        bcs :+
        jmp dns_parse_ignore
:
dns_parse_q_adv_ok:
        lda D2
        sta D9
        lda D2H
        sta D9H
        lda D6
        bne :+
        dec D6H
:
        dec D6
        jmp dns_parse_question_loop
dns_parse_question_done:
dns_parse_answer_loop:
        lda D10
        ora D10H
        bne :+
        jmp dns_parse_final_fail
:
        jsr dns_skip_name
        bcc :+
        jmp dns_parse_ignore
:
        lda D9
        clc
        adc #10
        sta D2
        lda D9H
        adc #0
        sta D2H
        lda D1H
        cmp D2H
        bcs :+
        jmp dns_parse_ignore
:
        bne dns_parse_ans_hdr_ok
        lda D1
        cmp D2
        bcs :+
        jmp dns_parse_ignore
:
dns_parse_ans_hdr_ok:
        ldy #0
        lda (D9),y
        bne dns_parse_next_answer
        iny
        lda (D9),y
        cmp #1
        bne dns_parse_next_answer
        ldy #2
        lda (D9),y
        bne dns_parse_next_answer
        iny
        lda (D9),y
        cmp #1
        bne dns_parse_next_answer
        ldy #8
        lda (D9),y
        sta D7H
        iny
        lda (D9),y
        sta D7
        lda D7H
        bne dns_parse_advance_record
        lda D7
        cmp #4
        bne dns_parse_advance_record
        lda D9
        clc
        adc #14
        sta D2
        lda D9H
        adc #0
        sta D2H
        lda D1H
        cmp D2H
        bcs :+
        jmp dns_parse_ignore
:
        bne dns_parse_copy_answer
        lda D1
        cmp D2
        bcs :+
        jmp dns_parse_ignore
:
dns_parse_copy_answer:
        ldy #10
        ldx #0
dns_parse_copy_loop:
        lda (D9),y
        sta rrnet_dns_answer,x
        iny
        inx
        cpx #4
        bne dns_parse_copy_loop
        lda #1
        rts
dns_parse_next_answer:
        ldy #8
        lda (D9),y
        sta D7H
        iny
        lda (D9),y
        sta D7
dns_parse_advance_record:
        lda D9
        clc
        adc #10
        sta D2
        lda D9H
        adc #0
        sta D2H
        lda D2
        clc
        adc D7
        sta D9
        lda D2H
        adc D7H
        sta D9H
        lda D1H
        cmp D9H
        bcs :+
        jmp dns_parse_ignore
:
        bne dns_parse_ans_adv_ok
        lda D1
        cmp D9
        bcs :+
        jmp dns_parse_ignore
:
dns_parse_ans_adv_ok:
        lda D10
        bne :+
        dec D10H
:
        dec D10
        jmp dns_parse_answer_loop
dns_parse_ignore:
        lda #0
        rts
dns_parse_final_fail:
        lda #2
        rts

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

disable_graphics:
        lda $dd00
        and #$fc
        ora #$03
        sta $dd00
        lda #$1b
        sta $d011
        lda #$16
        sta $d018
        lda #$08
        sta $d016
        rts

handler_graphics_enable:
        jsr enable_graphics
        jmp return_this

handler_graphics_disable:
        jsr disable_graphics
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
        ; match 320, 200, 2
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
        cmp #2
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
        lda #17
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
processor_class:
        .word text_processor
        .byte 9, 0
        .word 0
        .word processor_instance_methods
        .word 0
        .word 0, 0, 0
processor_instance_methods:
        .word text_get_index
        .byte 8
        .word handler_processor_get_index
        .word text_to_string
        .byte 8
        .word handler_processor_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
text_processor: .byte "Processor"
text_processor_name: .byte "MOS 6510"

; audio classes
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
processor_data: .word 0

; ---------------------------------------------------------------
; device objects and System.Get*Devices
.segment "BSS"
device_ready:     .res 1
device_graphics_object:  .res 2
device_console_object:   .res 2
device_keyboard_object:  .res 2
device_clock_object:     .res 2
device_partition_object:  .res 2
device_mode_object:      .res 2
device_file_system_object:  .res 2
device_renderer_object:    .res 2
processor_devices_table: .res 4
boolean_true_object: .res 2
boolean_false_object:.res 2
storage_devices_table:   .res 10
graphics_devices_table:  .res 4
console_devices_table:   .res 4
keyboard_devices_table:  .res 4
clock_devices_table:     .res 4
partitions_table:     .res 4
modes_table:     .res 4
network_devices_table:   .res 4
sid_objects:             .res 16
sid_present_mask:        .res 1
sid_found_count:         .res 1
sid_found_addrs:         .res 16
device_network_object:   .res 2
rrnet_present:           .res 1
rrnet_promisc:           .res 1
rrnet_mac:               .res 6
rrnet_ip:                .res 4
rrnet_mask:              .res 4
rrnet_gateway:           .res 4
rrnet_has_ip:            .res 1
rrnet_dhcp_buf:          .res 2
rrnet_dhcp_xid:          .res 4
rrnet_dhcp_offer:        .res 4
rrnet_dhcp_server:       .res 4
rrnet_dhcp_mask:         .res 4
rrnet_dhcp_router:       .res 4
rrnet_dhcp_type:         .res 1
rrnet_dhcp_want:         .res 1
rrnet_dhcp_retry:        .res 1
rrnet_dhcp_timer:        .res 2
rrnet_dhcp_dns:          .res 4
rrnet_dns:               .res 4
rrnet_dns_buf:           .res 2
rrnet_dns_len:           .res 2
rrnet_dns_id:            .res 2
rrnet_dns_next_hop:      .res 4
rrnet_dns_answer:        .res 4
rrnet_dns_name_ptr:      .res 2
rrnet_dns_name_len:      .res 2
rrnet_dns_timer:         .res 2
rrnet_arp_ip:            .res 4
rrnet_arp_mac:           .res 6
rrnet_arp_valid:         .res 1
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

init_desc_table:
        .word graphics_device_descriptor
        .word console_device_descriptor
        .word keyboard_device_descriptor
        .word clock_device_descriptor
        .word partition_descriptor
        .word display_mode_descriptor
        .word file_system_descriptor
        .word renderer_descriptor
init_class_table:
        .word vic2graphicsdevice_class
        .word device_class
        .word device_class
        .word device_class
        .word partition_class
        .word displaymode_class
        .word cbmfilesystem_class
        .word vic2renderer_class

devices_initialize:
        lda device_ready
        beq :+
        rts
:
        lda #1
        sta device_ready
        ; booleans
        lda #1
        sta zpE
        lsr a
        sta zpE+1
        lda #<boolean_true_data
        sta zpPtr
        lda #>boolean_true_data
        sta zpPtr+1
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
        lda #<boolean_class
        ldx #>boolean_class
        jsr new_object_span
        lda zpResult
        sta boolean_false_object
        lda zpResult+1
        sta boolean_false_object+1
        ; create the device objects in slot order
        ldx #0
init_device_loop:
        txa
        pha
        lda init_desc_table,x
        sta zpPtr
        lda init_desc_table+1,x
        sta zpPtr+1
        lda init_class_table,x
        sta D4
        lda init_class_table+1,x
        tax
        lda D4
        jsr new_device
        pla
        tax
        lda zpResult
        sta device_graphics_object,x
        lda zpResult+1
        sta device_graphics_object+1,x
        inx
        inx
        cpx #16
        bne init_device_loop
        ; processor object
        lda #<processor_data
        sta zpPtr
        lda #>processor_data
        sta zpPtr+1
        lda #2
        sta zpE
        lda #0
        sta zpE+1
        lda #<processor_class
        ldx #>processor_class
        jsr new_object_span
        lda zpResult
        sta processor_devices_table
        lda zpResult+1
        sta processor_devices_table+1
        lda #0
        sta processor_devices_table+2
        sta processor_devices_table+3
        ; one-device category tables, in object slot order 0..5
        ldx #0
        ldy #0
init_category_loop:
        lda device_graphics_object,x
        sta graphics_devices_table,y
        lda device_graphics_object+1,x
        sta graphics_devices_table+1,y
        inx
        inx
        tya
        clc
        adc #4
        tay
        cpx #12
        bne init_category_loop
        jsr storage_initialize_drives
        jsr sid_initialize_objects
        jsr network_initialize_object
        jsr rrnet_initialize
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

; ---------------------------------------------------------------
; SID objects and scan
sid_initialize_objects:
        lda #0
        sta D5
sid_init_loop:
        lda #<audio_device_descriptor
        sta zpPtr
        lda #>audio_device_descriptor
        sta zpPtr+1
        lda #8
        sta zpE
        lda #0
        sta zpE+1
        lda #<sidaudiodevice_class
        ldx #>sidaudiodevice_class
        jsr new_object_span
        ldx D5
        lda zpResult
        sta sid_objects,x
        lda zpResult+1
        sta sid_objects+1,x
        inc D5
        inc D5
        lda D5
        cmp #16
        bne sid_init_loop
        rts

sid_delay:
        ldx #$40
sid_delay_loop:
        dex
        bne sid_delay_loop
        rts

sid_config_noise:
        ldy #$0e
        lda #$ff
        sta (D8),y
        iny
        sta (D8),y
        ldy #$12
        lda #$81
        sta (D8),y
        rts

sid_stop_osc:
        ldy #$0e
        lda #0
        sta (D8),y
        iny
        sta (D8),y
        ldy #$12
        sta (D8),y
        rts

sid_probe_active:
        jsr sid_config_noise
        jsr sid_delay
        ldy #$1b
        lda (D8),y
        sta D6
        jsr sid_delay
        ldy #$1b
        lda (D8),y
        cmp D6
        bne sid_probe_active_yes
        jsr sid_delay
        ldy #$1b
        lda (D8),y
        cmp D6
        bne sid_probe_active_yes
        clc
        rts
sid_probe_active_yes:
        sec
        rts

sid_long_delay:
        ldy #10
sid_long_delay_outer:
        ldx #0
sid_long_delay_inner:
        dex
        bne sid_long_delay_inner
        dey
        bne sid_long_delay_outer
        rts

sid_probe_envelope:
        ldy #$13
        lda #$00
        sta (D8),y
        iny
        lda #$50
        sta (D8),y
        ldy #$12
        lda #$00
        sta (D8),y
        lda #$01
        sta (D8),y
        jsr sid_long_delay
        ldy #$1c
        lda (D8),y
        and #$f0
        cmp #$50
        bne sid_probe_envelope_bad
        ldy #$12
        lda #$00
        sta (D8),y
        jsr sid_long_delay
        ldy #$1c
        lda (D8),y
        beq sid_probe_envelope_ok
sid_probe_envelope_bad:
        clc
        rts
sid_probe_envelope_ok:
        sec
        rts

sid_osc_changing:
        jsr sid_delay
        ldy #$1b
        lda (D8),y
        sta D6
        jsr sid_delay
        ldy #$1b
        lda (D8),y
        cmp D6
        bne sid_osc_changing_yes
        jsr sid_delay
        ldy #$1b
        lda (D8),y
        cmp D6
        bne sid_osc_changing_yes
        clc
        rts
sid_osc_changing_yes:
        sec
        rts

sid_scan:
        lda #0
        sta sid_present_mask
        sta sid_found_count
        lda #$00
        sta D10
        lda #$d4
        sta D10H
sid_scan_candidate_loop:
        lda D10
        sta D8
        lda D10H
        sta D8H
        jsr sid_probe_active
        bcc sid_scan_next_candidate
        jsr sid_stop_osc
        lda #0
        sta D7
sid_scan_mirror_loop:
        ldy D7
        cpy sid_found_count
        bcs sid_scan_accept
        tya
        asl a
        tax
        lda sid_found_addrs,x
        sta D8
        lda sid_found_addrs+1,x
        sta D8H
        jsr sid_osc_changing
        bcs sid_scan_mirror_next
        jsr sid_config_noise
        jmp sid_scan_next_candidate
sid_scan_mirror_next:
        inc D7
        jmp sid_scan_mirror_loop
sid_scan_accept:
        lda D10
        sta D8
        lda D10H
        sta D8H
        jsr sid_probe_envelope
        bcs :+
        jmp sid_scan_next_candidate
:
        lda D10
        sta D8
        lda D10H
        sta D8H
        jsr sid_config_noise
        ldy sid_found_count
        tya
        asl a
        tax
        lda D10
        sta sid_found_addrs,x
        lda D10H
        sta sid_found_addrs+1,x
        inc sid_found_count
        ldx sid_found_count
        dex
        lda #1
        cpx #0
        beq sid_scan_mask_ready
sid_scan_mask_shift:
        asl a
        dex
        bne sid_scan_mask_shift
sid_scan_mask_ready:
        ora sid_present_mask
        sta sid_present_mask
        lda sid_found_count
        cmp #8
        bcs sid_scan_done
sid_scan_next_candidate:
        lda D10
        clc
        adc #$20
        sta D10
        bcc :+
        inc D10H
:
        lda D10H
        cmp #$d8
        bne :+
        lda #$00
        sta D10
        lda #$de
        sta D10H
:
        lda D10H
        cmp #$e0
        beq :+
        jmp sid_scan_candidate_loop
:
sid_scan_done:
        rts

handler_system_get_devices:
        jsr devices_initialize
        jsr storage_scan_bus
        jsr sid_scan
        jsr rrnet_initialize
        lda #36
        sta zpCount
        lda #0
        sta zpCount+1
        jsr allocate_bytes
        bcc :+
        jmp build_all_devices_oom
:
        lda zpC
        sta D4
        lda zpC+1
        sta D4H
        lda zpC
        sta zpPtr
        lda zpC+1
        sta zpPtr+1
        ldx #0
build_all_devices_fixed:
        ldy #0
        lda device_graphics_object,x
        sta (zpPtr),y
        iny
        lda device_graphics_object+1,x
        sta (zpPtr),y
        jsr table_advance
        inx
        inx
        cpx #8
        bne build_all_devices_fixed
        jsr append_audio_pointers
        lda #<storage_devices_table
        sta D2
        lda #>storage_devices_table
        sta D2H
build_all_devices_storage:
        ldy #0
        lda (D2),y
        iny
        ora (D2),y
        beq build_all_devices_storage_done
        ldy #0
        lda (D2),y
        sta (zpPtr),y
        iny
        lda (D2),y
        sta (zpPtr),y
        jsr table_advance
        lda D2
        clc
        adc #2
        sta D2
        bcc build_all_devices_storage
        inc D2H
        jmp build_all_devices_storage
build_all_devices_storage_done:
        lda rrnet_present
        beq build_all_devices_network_done
        ldy #0
        lda device_network_object
        sta (zpPtr),y
        iny
        lda device_network_object+1
        sta (zpPtr),y
        jsr table_advance
build_all_devices_network_done:
        ldy #0
        lda #0
        sta (zpPtr),y
        iny
        sta (zpPtr),y
        lda D4
        sta zpPtr
        lda D4H
        sta zpPtr+1
        jmp build_list
build_all_devices_oom:
        jmp error_out_of_memory

handler_processor_to_string:
        lda #<text_processor_name
        sta zpA
        lda #>text_processor_name
        sta zpA+1
        lda #8
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string

handler_processor_get_index:
        jsr span_get_this
        ldy #0
        lda (zpA),y
        sta zpE
        iny
        lda (zpA),y
        sta zpE+1
        jmp integer_result

table_advance:
        lda zpPtr
        clc
        adc #2
        sta zpPtr
        bcc :+
        inc zpPtr+1
:
        rts

append_audio_pointers:
        lda #0
        sta D5
        lda #1
        sta D6
append_audio_pointers_loop:
        lda sid_present_mask
        and D6
        beq append_audio_pointers_skip
        ldy D5
        lda sid_objects,y
        sta D7
        lda sid_objects+1,y
        sta D7H
        ldy #0
        lda D7
        sta (zpPtr),y
        iny
        lda D7H
        sta (zpPtr),y
        jsr table_advance
append_audio_pointers_skip:
        inc D5
        inc D5
        asl D6
        lda D5
        cmp #16
        bne append_audio_pointers_loop
        rts

handler_system_get_available_memory:
        sec
        lda #<DATAEND
        sbc zpHeapData
        sta zpE
        lda #>DATAEND
        sbc zpHeapData+1
        sta zpE+1
        sec
        lda #<CELLEND
        sbc zpHeapCell
        sta zpA
        lda #>CELLEND
        sbc zpHeapCell+1
        sta zpA+1
        clc
        lda zpE
        adc zpA
        sta zpE
        lda zpE+1
        adc zpA+1
        sta zpE+1
        jmp integer_result

handler_system_get_processors:
        jsr devices_initialize
        lda #<processor_devices_table
        sta zpPtr
        lda #>processor_devices_table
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
        lda #<storage_devices_table
        sta zpPtr
        lda #>storage_devices_table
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
        jsr sid_scan
        lda #18
        sta zpCount
        lda #0
        sta zpCount+1
        jsr allocate_bytes
        bcs build_audio_devices_oom
        lda zpC
        sta D4
        lda zpC+1
        sta D4H
        lda zpC
        sta zpPtr
        lda zpC+1
        sta zpPtr+1
        jsr append_audio_pointers
        ldy #0
        lda #0
        sta (zpPtr),y
        iny
        sta (zpPtr),y
        lda D4
        sta zpPtr
        lda D4H
        sta zpPtr+1
        jmp build_list
build_audio_devices_oom:
        jmp error_out_of_memory
handler_system_get_network_devices:
        jsr devices_initialize
        jsr rrnet_initialize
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
        sta storage_devices_table,y
        iny
        lda zpDriveObjects+1,x
        sta storage_devices_table,y
        iny
        sty zpIecCount
storage_scan_next:
        inc zpIecDevice
        lda zpIecDevice
        cmp #12
        bne storage_scan_loop
        ldy zpIecCount
        lda #0
        sta storage_devices_table,y
        iny
        sta storage_devices_table,y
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
