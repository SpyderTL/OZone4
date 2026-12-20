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

.export list_class, objectlist_class, boolean_class, bytearray_class
.export device_class, storagedevice_class, removablestorage_class, partition_class
.export filesystem_class, commodorefilesystem_class, folder_class, file_class
.export graphicsdevice_class, vic2graphicsdevice_class, displaymode_class
.export renderer_class, vic2renderer_class, consolerenderer_class
.export networkdevice_class, network_class, networkconnection_class
.export internetconnection_class, internetpacket_class, tcppacket_class
.export udppacket_class, ipaddress_class
.export audio_device_class, sidaudiodevice_class
.export h_sys_getdevices, h_sys_getconsole, h_sys_getkeyboard, h_sys_getclock
.export h_sys_getstorage, h_sys_getgraphics, h_sys_getaudio, h_sys_getnetwork
.export str_arg, int_arg, int_this_value, int_result, print_bytes
.import make_string, make_int16, int16_to_string, int16_to_decimal, mem_copy
.import span_get_this, span_get_res, set_span, alloc_bytes, obj_new, is_error
.import string_class, integer16_class, console_write
.import arg0, arg_at, obj_tostring, call_instance, call_static
.import class_obj_of, error_msg, error_arg_missing, error_arg_type
.import error_index_range, error_overflow, error_oom
.import msg_clear, msg_add_z, msg_add_mem, msg_add_chr, msg_finish, msgbuf, msgp
.import array_class, objectarray_class, method_class, h_class_getmethods
.import this_is_array, print_object
.import h_getclass

.segment "EXTRA"

; ---------------------------------------------------------------
; helpers
return_this:
        lda zpThis
        sta zpResult
        lda zpThis+1
        sta zpResult+1
        rts

obj_class_name_string:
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
new_obj_span:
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
        jsr obj_new
        bcs nos_fail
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
nos_fail:
        jmp error_oom

; zpE = capacity. Out: zpResult = ObjectList, carry clear on success.
make_objlist:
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
        jsr alloc_bytes
        bcc :+
        jmp error_oom
:
        lda zpC
        sta D1
        lda zpC+1
        sta D1H
        lda #<objectlist_class
        ldx #>objectlist_class
        jsr obj_new
        bcc :+
        jmp error_oom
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
bl_count:
        ldy #0
        lda (zpC),y
        iny
        ora (zpC),y
        beq bl_count_done
        inc D3
        lda zpC
        clc
        adc #2
        sta zpC
        bcc bl_count
        inc zpC+1
        jmp bl_count
bl_count_done:
        lda #8
        sta zpE
        lda #0
        sta zpE+1
        jsr make_objlist
        jsr is_error
        bcc :+
        jmp bl_done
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
bl_copy:
        cpx #0
        beq bl_done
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
        jmp bl_copy
bl_done:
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
array_im:
        .word txt_getclass
        .byte 8
        .word h_getclass
        .word 0
list_im:
        .word txt_getclass
        .byte 8
        .word h_getclass
        .word 0
im_empty:
        .word 0

list_class:
        .word txt_list
        .byte 4, 0
        .word array_class
        .word list_im
        .word 0
        .word 0, 0, 0
objectlist_class:
        .word txt_objectlist
        .byte 10, 0
        .word list_class
        .word objectlist_im
        .word objectlist_sm
        .word 0, 0, 0
boolean_class:
        .word txt_boolean
        .byte 7, 0
        .word 0
        .word boolean_im
        .word boolean_sm
        .word 0, 0, 0
bytearray_class:
        .word txt_bytearray
        .byte 9, 0
        .word array_class
        .word im_empty
        .word 0
        .word 0, 0, 0

objectlist_im:
        .word txt_getsize
        .byte 7
        .word h_list_getsize
        .word txt_get
        .byte 3
        .word h_list_get
        .word txt_set
        .byte 3
        .word h_list_set
        .word txt_add
        .byte 3
        .word h_list_add
        .word txt_remove
        .byte 6
        .word h_list_remove
        .word txt_getcapacity
        .byte 11
        .word h_list_getcap
        .word txt_first
        .byte 5
        .word h_list_first
        .word txt_last
        .byte 4
        .word h_list_last
        .word 0
objectlist_sm:
        .word txt_create
        .byte 6
        .word h_list_create
        .word 0
boolean_im:
        .word txt_tostring
        .byte 8
        .word h_bool_tostring
        .word txt_getclass
        .byte 8
        .word h_getclass
        .word 0
boolean_sm:
        .word txt_true
        .byte 4
        .word h_bool_true
        .word txt_false
        .byte 5
        .word h_bool_false
        .word 0

txt_list:        .byte "List"
txt_device:      .byte "Device"
txt_tostring:    .byte "ToString"
txt_getwriter:   .byte "GetWriter"
txt_objectlist:  .byte "ObjectList"
txt_boolean:     .byte "Boolean"
txt_bytearray:   .byte "ByteArray"
txt_getsize:     .byte "GetSize"
txt_get:         .byte "Get"
txt_set:         .byte "Set"
txt_add:         .byte "Add"
txt_remove:      .byte "Remove"
txt_getcapacity: .byte "GetCapacity"
txt_first:       .byte "First"
txt_last:        .byte "Last"
txt_create:      .byte "Create"
txt_true:        .byte "True"
txt_false:       .byte "False"
txt_getclass:    .byte "GetClass"

; ---------------------------------------------------------------
; ObjectList methods
h_list_create:
        ldx #0
        jsr arg_at
        bcs llc_def
        jsr int_conv
        bcc :+
        jmp llc_done
        :
        lda zpF+1
        bmi llc_bad
        lda zpF
        sta zpE
        lda zpF+1
        sta zpE+1
        jmp make_objlist
llc_def:
        lda #8
        sta zpE
        lda #0
        sta zpE+1
        jmp make_objlist
llc_bad:
        jmp error_arg_type
llc_done:
        rts

h_list_getsize:
        jsr span_get_this
        lsr zpCount+1
        ror zpCount
        lda zpCount
        sta zpE
        lda #0
        sta zpE+1
        jmp int_result

h_list_getcap:
        ldy #6
        lda (zpThis),y
        sta zpE
        iny
        lda (zpThis),y
        sta zpE+1
        jmp int_result

h_list_get:
        jsr int_arg
        bcc :+
        jmp llg_done
        :
        jsr span_get_this
        lsr zpCount+1
        ror zpCount
        lda zpF+1
        bne llg_range
        lda zpF
        cmp zpCount
        bcs llg_range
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
llg_range:
        jmp error_index_range
llg_done:
        rts

h_list_set:
        ldx #1
        jsr arg_at
        bcc :+
        jmp lls_missing
        :
        lda zpArg
        sta D2
        lda zpArg+1
        sta D2H
        jsr int_arg
        bcc :+
        jmp lls_done
        :
        jsr span_get_this
        lsr zpCount+1
        ror zpCount
        lda zpF+1
        bne lls_range
        lda zpF
        cmp zpCount
        bcs lls_range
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
lls_missing:
        jmp error_arg_missing
lls_range:
        jmp error_index_range
lls_done:
        rts

h_list_first:
        jsr span_get_this
        lda zpCount
        ora zpCount+1
        beq llf_range
        ldy #0
        lda (zpA),y
        sta zpResult
        iny
        lda (zpA),y
        sta zpResult+1
        rts
llf_range:
        jmp error_index_range

h_list_last:
        jsr span_get_this
        lda zpCount
        ora zpCount+1
        beq lll_range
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
lll_range:
        jmp error_index_range

h_list_add:
        ldx #0
        jsr arg_at
        bcc :+
        jmp lla_missing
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
        bne lla_append
        lda D3
        cmp D4
        bcs lla_grow
lla_append:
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
lla_grow:
        lda D4
        ora D4H
        bne lla_double
        lda #1
        sta D7
        lda #0
        sta D7H
        jmp lla_alloc
lla_double:
        lda D4
        asl
        sta D7
        lda D4H
        rol
        sta D7H
        bcc lla_alloc
        jmp error_overflow
lla_alloc:
        lda D7
        asl
        sta zpCount
        lda D7H
        rol
        sta zpCount+1
        bcc :+
        jmp error_oom
:
        jsr alloc_bytes
        bcc :+
        jmp error_oom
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
        jsr mem_copy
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
        jmp lla_append
lla_missing:
        jmp error_arg_missing

h_list_remove:
        jsr int_arg
        bcc :+
        jmp llr_done
        :
        jsr span_get_this
        lsr zpCount+1
        ror zpCount
        lda zpF+1
        bne llr_range
        lda zpF
        cmp zpCount
        bcs llr_range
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
llr_loop:
        inc D3
        lda D3
        cmp D2
        bcc :+
        jmp llr_shift_done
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
        bcc llr_loop
        inc zpPtr+1
        jmp llr_loop
llr_shift_done:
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
llr_range:
        jmp error_index_range
llr_done:
        rts

; ---------------------------------------------------------------
; Boolean
b_true_data:  .byte 1
b_false_data: .byte 0

h_bool_true:
        jsr devices_init
        lda bool_true_obj
        sta zpResult
        lda bool_true_obj+1
        sta zpResult+1
        rts
h_bool_false:
        jsr devices_init
        lda bool_false_obj
        sta zpResult
        lda bool_false_obj+1
        sta zpResult+1
        rts
h_bool_tostring:
        jsr span_get_this
        ldy #0
        lda (zpA),y
        beq hbt_false
        lda #<str_true
        sta zpA
        lda #>str_true
        sta zpA+1
        lda #4
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string
hbt_false:
        lda #<str_false
        sta zpA
        lda #>str_false
        sta zpA+1
        lda #5
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string
str_true:  .byte "true"
str_false: .byte "false"

; ---------------------------------------------------------------
; Device base
device_im:
        .word txt_getname
        .byte 7
        .word h_dev_getname
        .word txt_getkind
        .byte 7
        .word h_dev_getkind
        .word txt_tostring
        .byte 8
        .word h_dev_tostring
        .word txt_getclass
        .byte 8
        .word h_getclass
        .word 0

device_class:
        .word txt_device
        .byte 6, 0
        .word 0
        .word device_im
        .word 0
        .word 0, 0, 0

h_dev_getname:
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

h_dev_getkind:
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

h_dev_tostring:
        jsr msg_clear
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
        jsr msg_add_mem
        lda #<str_colon
        ldx #>str_colon
        jsr msg_add_z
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
        jsr msg_add_mem
        lda #<msgbuf
        sta zpA
        lda #>msgbuf
        sta zpA+1
        lda msgp
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string
str_colon: .byte ": ", 0

; ---------------------------------------------------------------
; storage classes
storagedevice_class:
        .word txt_storagedevice
        .byte 13, 0
        .word device_class
        .word storagedevice_im
        .word 0
        .word 0, 0, 0
removablestorage_class:
        .word txt_removablestorage
        .byte 16, 0
        .word storagedevice_class
        .word removablestorage_im
        .word 0
        .word 0, 0, 0
partition_class:
        .word txt_partition
        .byte 9, 0
        .word 0
        .word partition_im
        .word 0
        .word 0, 0, 0
filesystem_class:
        .word txt_filesystem
        .byte 10, 0
        .word 0
        .word filesystem_im
        .word 0
        .word 0, 0, 0
commodorefilesystem_class:
        .word txt_commodorefs
        .byte 19, 0
        .word filesystem_class
        .word im_empty
        .word 0
        .word 0, 0, 0
folder_class:
        .word txt_folder
        .byte 6, 0
        .word 0
        .word folder_im
        .word 0
        .word 0, 0, 0
file_class:
        .word txt_file
        .byte 4, 0
        .word 0
        .word file_im
        .word file_sm
        .word 0, 0, 0

storagedevice_im:
        .word txt_getremovable
        .byte 12
        .word h_storage_getremovable
        .word txt_getblocksize
        .byte 12
        .word h_storage_getblocksize
        .word txt_readblock
        .byte 9
        .word h_storage_readblock
        .word txt_writeblock
        .byte 10
        .word h_storage_writeblock
        .word txt_getreader
        .byte 9
        .word h_no_disk
        .word txt_getpartitions
        .byte 13
        .word h_storage_getpartitions
        .word txt_getfilesystem
        .byte 13
        .word h_storage_getfilesystem
        .word 0
removablestorage_im:
        .word txt_eject
        .byte 5
        .word h_removable_eject
        .word 0
partition_im:
        .word txt_getblocksize
        .byte 12
        .word h_storage_getblocksize
        .word txt_readblock
        .byte 9
        .word h_storage_readblock
        .word txt_writeblock
        .byte 10
        .word h_storage_writeblock
        .word txt_getreader
        .byte 9
        .word h_no_disk
        .word txt_getfilesystem
        .byte 13
        .word h_storage_getfilesystem
        .word txt_getclass
        .byte 8
        .word h_getclass
        .word 0
filesystem_im:
        .word txt_getreader
        .byte 9
        .word h_no_disk
        .word txt_getfiles
        .byte 8
        .word h_empty_list
        .word txt_getallfiles
        .byte 11
        .word h_empty_list
        .word txt_getfolders
        .byte 10
        .word h_empty_list
        .word txt_getallfolders
        .byte 13
        .word h_empty_list
        .word txt_tostring
        .byte 8
        .word h_obj_class_tostring
        .word txt_getclass
        .byte 8
        .word h_getclass
        .word 0
folder_im:
        .word txt_getname
        .byte 7
        .word h_dev_getname
        .word txt_getfiles
        .byte 8
        .word h_empty_list
        .word txt_getallfiles
        .byte 11
        .word h_empty_list
        .word txt_getfolders
        .byte 10
        .word h_empty_list
        .word txt_getallfolders
        .byte 13
        .word h_empty_list
        .word txt_tostring
        .byte 8
        .word h_obj_class_tostring
        .word 0
file_im:
        .word txt_read
        .byte 4
        .word h_no_disk
        .word txt_write
        .byte 5
        .word h_no_disk
        .word txt_close
        .byte 5
        .word return_this
        .word txt_lines
        .byte 5
        .word h_empty_list
        .word txt_getreader
        .byte 9
        .word h_no_disk
        .word txt_getwriter
        .byte 9
        .word h_no_disk
        .word txt_tostring
        .byte 8
        .word h_obj_class_tostring
        .word 0
file_sm:
        .word txt_open
        .byte 4
        .word h_no_disk
        .word 0

txt_storagedevice: .byte "StorageDevice"
txt_removablestorage: .byte "RemovableStorage"
txt_partition: .byte "Partition"
txt_filesystem: .byte "FileSystem"
txt_commodorefs: .byte "CommodoreFileSystem"
txt_folder: .byte "Folder"
txt_file: .byte "File"
txt_getremovable: .byte "GetRemovable"
txt_getblocksize: .byte "GetBlockSize"
txt_readblock: .byte "ReadBlock"
txt_writeblock: .byte "WriteBlock"
txt_getreader: .byte "GetReader"
txt_getpartitions: .byte "GetPartitions"
txt_getfilesystem: .byte "GetFileSystem"
txt_eject: .byte "Eject"
txt_getfiles: .byte "GetFiles"
txt_getallfiles: .byte "GetAllFiles"
txt_getfolders: .byte "GetFolders"
txt_getallfolders: .byte "GetAllFolders"
txt_getname: .byte "GetName"
txt_getkind: .byte "GetKind"
txt_read: .byte "Read"
txt_write: .byte "Write"
txt_close: .byte "Close"
txt_lines: .byte "Lines"
txt_open: .byte "Open"

str_nodisk: .byte "No disk in drive", 0
h_no_disk:
        lda #<str_nodisk
        ldx #>str_nodisk
        jmp error_msg

h_obj_class_tostring:
        jmp obj_class_name_string

h_empty_list:
        lda #0
        sta zpE
        sta zpE+1
        jmp make_objlist

h_storage_getremovable:
        jsr devices_init
        lda bool_true_obj
        sta zpResult
        lda bool_true_obj+1
        sta zpResult+1
        rts

h_storage_getblocksize:
        lda #0
        sta zpE
        lda #1
        sta zpE+1
        jmp int_result

h_storage_readblock:
        jsr arg0
        bcc :+
        jmp error_arg_missing
:
        jmp h_no_disk
h_storage_writeblock:
        ldx #1
        jsr arg_at
        bcs :+
        jmp h_no_disk
:
        jmp error_arg_missing

h_removable_eject:
        jmp return_this

h_storage_getpartitions:
        jsr devices_init
        lda #<parts_tab
        sta zpPtr
        lda #>parts_tab
        sta zpPtr+1
        jmp build_list

h_storage_getfilesystem:
        jsr devices_init
        lda dev_fs
        sta zpResult
        lda dev_fs+1
        sta zpResult+1
        rts

; descriptors (name ptr, len, kind ptr, len)
d_storage:
        .word nm_drive8
        .byte 12, 0
        .word nm_kind_storage
        .byte 7, 0
d_graphics:
        .word nm_vic
        .byte 6, 0
        .word nm_kind_graphics
        .byte 8, 0
d_console:
        .word nm_scr
        .byte 6, 0
        .word nm_kind_console
        .byte 7, 0
d_keyboard:
        .word nm_kbd
        .byte 8, 0
        .word nm_kind_keyboard
        .byte 8, 0
d_clock:
        .word nm_clock
        .byte 5, 0
        .word nm_kind_clock
        .byte 5, 0
d_part:
        .byte 0,0,0,0,0,0,0,0
d_fs:
        .byte 0,0,0,0,0,0,0,0
d_mode:
        .word 0, 320, 200, 16
d_render:
        .byte 0,0,0,0,0,0,0,0
nm_drive8: .byte "Disk Drive 8"
nm_vic:    .byte "VIC-II"
nm_scr:    .byte "Screen"
nm_kbd:    .byte "Keyboard"
nm_clock:  .byte "Clock"
nm_kind_storage:  .byte "storage"
nm_kind_graphics: .byte "graphics"
nm_kind_console:  .byte "console"
nm_kind_keyboard: .byte "keyboard"
nm_kind_clock:    .byte "clock"

; ---------------------------------------------------------------
; graphics classes
graphicsdevice_class:
        .word txt_graphicsdevice
        .byte 14, 0
        .word device_class
        .word graphicsdevice_im
        .word 0
        .word 0, 0, 0
vic2graphicsdevice_class:
        .word txt_vic2dev
        .byte 18, 0
        .word graphicsdevice_class
        .word im_empty
        .word 0
        .word 0, 0, 0
displaymode_class:
        .word txt_displaymode
        .byte 11, 0
        .word 0
        .word displaymode_im
        .word 0
        .word 0, 0, 0
renderer_class:
        .word txt_renderer
        .byte 8, 0
        .word 0
        .word renderer_im
        .word 0
        .word 0, 0, 0
vic2renderer_class:
        .word txt_vic2rend
        .byte 12, 0
        .word renderer_class
        .word im_empty
        .word 0
        .word 0, 0, 0
consolerenderer_class:
        .word txt_consolerend
        .byte 15, 0
        .word renderer_class
        .word im_empty
        .word 0
        .word 0, 0, 0

graphicsdevice_im:
        .word txt_setgraphicsmode
        .byte 15
        .word h_gfx_setgfxmode
        .word txt_getmodes
        .byte 8
        .word h_gfx_getmodes
        .word txt_setmode
        .byte 7
        .word h_gfx_setmode
        .word txt_clear
        .byte 5
        .word h_gfx_clear
        .word txt_setpixel
        .byte 8
        .word h_setpixel_common
        .word txt_getrenderer
        .byte 11
        .word h_gfx_getrenderer
        .word 0
displaymode_im:
        .word txt_getindex
        .byte 8
        .word h_dm_getindex
        .word txt_getwidth
        .byte 8
        .word h_dm_getwidth
        .word txt_getheight
        .byte 9
        .word h_dm_getheight
        .word txt_getcolorcount
        .byte 13
        .word h_dm_getcolors
        .word txt_tostring
        .byte 8
        .word h_dm_tostring
        .word txt_getclass
        .byte 8
        .word h_getclass
        .word 0
renderer_im:
        .word txt_setpixel
        .byte 8
        .word h_setpixel_common
        .word txt_drawline
        .byte 8
        .word h_drawline
        .word txt_drawhline
        .byte 18
        .word h_drawhline
        .word txt_drawvline
        .byte 16
        .word h_drawvline
        .word txt_drawrect
        .byte 13
        .word h_drawrect
        .word txt_fillrect
        .byte 13
        .word h_fillrect
        .word txt_drawimage
        .byte 9
        .word return_this
        .word txt_tostring
        .byte 8
        .word h_obj_class_tostring
        .word txt_getclass
        .byte 8
        .word h_getclass
        .word 0

txt_graphicsdevice: .byte "GraphicsDevice"
txt_vic2dev: .byte "Vic2GraphicsDevice"
txt_displaymode: .byte "DisplayMode"
txt_renderer: .byte "Renderer"
txt_vic2rend: .byte "Vic2Renderer"
txt_consolerend: .byte "ConsoleRenderer"
txt_setgraphicsmode: .byte "SetGraphicsMode"
txt_getmodes: .byte "GetModes"
txt_setmode: .byte "SetMode"
txt_clear: .byte "Clear"
txt_setpixel: .byte "SetPixel"
txt_getrenderer: .byte "GetRenderer"
txt_getindex: .byte "GetIndex"
txt_getwidth: .byte "GetWidth"
txt_getheight: .byte "GetHeight"
txt_getcolorcount: .byte "GetColorCount"
txt_drawline: .byte "DrawLine"
txt_drawhline: .byte "DrawHorizontalLine"
txt_drawvline: .byte "DrawVerticalLine"
txt_drawrect: .byte "DrawRectangle"
txt_fillrect: .byte "FillRectangle"
txt_drawimage: .byte "DrawImage"
str_mode_text: .byte "320x200, 16 colors"
str_mode_err1: .byte "Graphics mode ", 0
str_mode_err2: .byte "x", 0
str_mode_err3: .byte " with ", 0
str_mode_err4: .byte " colors is not available", 0

; ---------------------------------------------------------------
; network classes (C64 has no network hardware; methods still exist)
networkdevice_class:
        .word txt_networkdevice
        .byte 13, 0
        .word device_class
        .word networkdevice_im
        .word 0
        .word 0, 0, 0
network_class:
        .word txt_network
        .byte 7, 0
        .word 0
        .word network_im
        .word 0
        .word 0, 0, 0
networkconnection_class:
        .word txt_networkconn
        .byte 17, 0
        .word 0
        .word netconn_im
        .word 0
        .word 0, 0, 0
internetconnection_class:
        .word txt_inetconn
        .byte 18, 0
        .word networkconnection_class
        .word inetconn_im
        .word 0
        .word 0, 0, 0
internetpacket_class:
        .word txt_inetpacket
        .byte 14, 0
        .word 0
        .word inetpacket_im
        .word inetpacket_sm
        .word 0, 0, 0
tcppacket_class:
        .word txt_tcppacket
        .byte 9, 0
        .word internetpacket_class
        .word tcppacket_im
        .word tcppacket_sm
        .word 0, 0, 0
udppacket_class:
        .word txt_udppacket
        .byte 9, 0
        .word internetpacket_class
        .word udppacket_im
        .word udppacket_sm
        .word 0, 0, 0
ipaddress_class:
        .word txt_ipaddress
        .byte 9, 0
        .word 0
        .word ipaddress_im
        .word ipaddress_sm
        .word 0, 0, 0

networkdevice_im:
        .word txt_gethwaddr
        .byte 18
        .word h_not_supported
        .word txt_getnetworks
        .byte 11
        .word h_not_supported
        .word txt_connect
        .byte 7
        .word h_not_supported
        .word txt_enablepromisc
        .byte 21
        .word h_not_supported
        .word txt_disablepromisc
        .byte 22
        .word h_not_supported
        .word 0
network_im:
        .word txt_getname
        .byte 7
        .word h_no_disk
        .word txt_getsignal
        .byte 17
        .word h_not_supported
        .word txt_getvirtnet
        .byte 19
        .word h_not_supported
        .word txt_tostring
        .byte 8
        .word h_obj_class_tostring
        .word 0
netconn_im:
        .word txt_send
        .byte 4
        .word h_not_supported
        .word txt_receive
        .byte 7
        .word h_not_supported
        .word txt_close
        .byte 5
        .word return_this
        .word txt_getinetconn
        .byte 21
        .word h_not_supported
        .word 0
inetconn_im:
        .word txt_getip4
        .byte 13
        .word h_not_supported
        .word txt_getip6
        .byte 13
        .word h_not_supported
        .word txt_getgw4
        .byte 18
        .word h_not_supported
        .word txt_getgw6
        .byte 18
        .word h_not_supported
        .word txt_send
        .byte 4
        .word h_not_supported
        .word txt_receive
        .byte 7
        .word h_not_supported
        .word txt_getaddress
        .byte 10
        .word h_not_supported
        .word 0
inetpacket_im:
        .word txt_getsrc
        .byte 16
        .word h_not_supported
        .word txt_getdst
        .byte 21
        .word h_not_supported
        .word txt_getdata
        .byte 7
        .word h_not_supported
        .word 0
inetpacket_sm:
        .word txt_create
        .byte 6
        .word h_not_supported
        .word 0
tcppacket_im:
        .word txt_getsport
        .byte 13
        .word h_not_supported
        .word txt_getdport
        .byte 18
        .word h_not_supported
        .word 0
tcppacket_sm:
        .word txt_create
        .byte 6
        .word h_not_supported
        .word 0
udppacket_im:
        .word txt_getsport
        .byte 12
        .word h_not_supported
        .word txt_getdport
        .byte 15
        .word h_not_supported
        .word 0
udppacket_sm:
        .word txt_create
        .byte 6
        .word h_not_supported
        .word 0
ipaddress_im:
        .word txt_tostring
        .byte 8
        .word h_not_supported
        .word txt_getbytes
        .byte 8
        .word h_not_supported
        .word txt_getclass
        .byte 8
        .word h_getclass
        .word 0
ipaddress_sm:
        .word txt_create
        .byte 6
        .word h_not_supported
        .word 0

txt_networkdevice: .byte "NetworkDevice"
txt_network: .byte "Network"
txt_networkconn: .byte "NetworkConnection"
txt_inetconn: .byte "InternetConnection"
txt_inetpacket: .byte "InternetPacket"
txt_tcppacket: .byte "TcpPacket"
txt_udppacket: .byte "UdpPacket"
txt_ipaddress: .byte "IPAddress"
txt_gethwaddr: .byte "GetHardwareAddress"
txt_getnetworks: .byte "GetNetworks"
txt_connect: .byte "Connect"
txt_enablepromisc: .byte "EnablePromiscuousMode"
txt_disablepromisc: .byte "DisablePromiscuousMode"
txt_getsignal: .byte "GetSignalStrength"
txt_getvirtnet: .byte "GetVirtualNetworkId"
txt_send: .byte "Send"
txt_receive: .byte "Receive"
txt_getinetconn: .byte "GetInternetConnection"
txt_getip4: .byte "GetIPAddress4"
txt_getip6: .byte "GetIPAddress6"
txt_getgw4: .byte "GetGatewayAddress4"
txt_getgw6: .byte "GetGatewayAddress6"
txt_getaddress: .byte "GetAddress"
txt_getsrc: .byte "GetSourceAddress"
txt_getdst: .byte "GetDestinationAddress"
txt_getdata: .byte "GetData"
txt_getsport: .byte "GetSourcePort"
txt_getdport: .byte "GetDestinationPort"
txt_getbytes: .byte "GetBytes"
str_notsup: .byte "Not supported on this platform", 0
h_not_supported:
        lda #<str_notsup
        ldx #>str_notsup
        jmp error_msg

; ---------------------------------------------------------------
; graphics implementation
.segment "EXTRA2"
enable_gfx:
        lda $dd00
        ora #$03
        sta $dd00
        lda $d011
        ora #$20
        sta $d011
        lda #$1e
        sta $d018
        rts

h_gfx_setgfxmode:
        jsr enable_gfx
        jmp return_this

h_gfx_clear:
        jsr int_arg
        bcc :+
        rts
:
        jsr enable_gfx
        lda zpF
        and #$0f
        sta D0
        asl
        asl
        asl
        asl
        ora D0
        sta D1
        lda #<$2000
        sta zpPtr
        lda #>$2000
        sta zpPtr+1
        lda #$40
        sta zpCount
        lda #$1f
        sta zpCount+1
gc_bm:
        ldy #0
        lda #0
        sta (zpPtr),y
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne gc_bm
        lda #<$0400
        sta zpPtr
        lda #>$0400
        sta zpPtr+1
        lda #$e8
        sta zpCount
        lda #$03
        sta zpCount+1
gc_sc:
        ldy #0
        lda D1
        sta (zpPtr),y
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne gc_sc
        jmp return_this

h_gfx_getmodes:
        jsr devices_init
        lda #<modes_tab
        sta zpPtr
        lda #>modes_tab
        sta zpPtr+1
        jmp build_list

h_gfx_setmode:
        ldx #0
        jsr arg_at
        bcc :+
        jmp gsm_missing
        :
        jsr int_conv
        bcc :+
        jmp gsm_done
        :
        lda zpF
        sta D0
        lda zpF+1
        sta D0H
        ldx #1
        jsr arg_at
        bcc :+
        jmp gsm_missing
        :
        jsr int_conv
        bcc :+
        jmp gsm_done
        :
        lda zpF
        sta D1
        lda zpF+1
        sta D1H
        ldx #2
        jsr arg_at
        bcc :+
        jmp gsm_missing
        :
        jsr int_conv
        bcc :+
        jmp gsm_done
        :
        lda zpF
        sta D2
        lda zpF+1
        sta D2H
        ; match 320, 200, 16
        lda D0
        cmp #$40
        bne gsm_bad
        lda D0H
        cmp #$01
        bne gsm_bad
        lda D1
        cmp #$c8
        bne gsm_bad
        lda D1H
        bne gsm_bad
        lda D2
        cmp #16
        bne gsm_bad
        lda D2H
        bne gsm_bad
        jsr enable_gfx
        jmp return_this
gsm_bad:
        jsr msg_clear
        lda #<str_mode_err1
        ldx #>str_mode_err1
        jsr msg_add_z
        lda D0
        sta zpA
        lda D0H
        sta zpA+1
        jsr int16_to_decimal
        lda zpCount
        sta zpD
        jsr msg_add_mem
        lda #<str_mode_err2
        ldx #>str_mode_err2
        jsr msg_add_z
        lda D1
        sta zpA
        lda D1H
        sta zpA+1
        jsr int16_to_decimal
        lda zpCount
        sta zpD
        jsr msg_add_mem
        lda #<str_mode_err3
        ldx #>str_mode_err3
        jsr msg_add_z
        lda D2
        sta zpA
        lda D2H
        sta zpA+1
        jsr int16_to_decimal
        lda zpCount
        sta zpD
        jsr msg_add_mem
        lda #<str_mode_err4
        ldx #>str_mode_err4
        jsr msg_add_z
        jmp msg_finish
gsm_missing:
        jmp error_arg_missing
gsm_done:
        rts

h_gfx_getrenderer:
        jsr devices_init
        lda dev_render
        sta zpResult
        lda dev_render+1
        sta zpResult+1
        rts

; DisplayMode getters: data words at offsets 0,2,4,6
h_dm_getindex:
        lda #0
        sta zpF
        sta zpF+1
        jmp dm_value
h_dm_getwidth:
        lda #2
        sta zpF
        lda #0
        sta zpF+1
        jmp dm_value
h_dm_getheight:
        lda #4
        sta zpF
        lda #0
        sta zpF+1
        jmp dm_value
h_dm_getcolors:
        lda #6
        sta zpF
        lda #0
        sta zpF+1
dm_value:
        jsr span_get_this
        ldy zpF
        lda (zpA),y
        sta zpE
        iny
        lda (zpA),y
        sta zpE+1
        jmp int_result
h_dm_tostring:
        lda #<str_mode_text
        sta zpA
        lda #>str_mode_text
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
        ; bitmap byte at $2000 + D5*8 + (PY&7)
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
        adc #$20
        sta zpPtr+1
        lda PX
        and #$07
        tax
        lda bitmask,x
        sta D6
        ldy #0
        lda (zpPtr),y
        ora D6
        sta (zpPtr),y
        rts
bitmask: .byte $80, $40, $20, $10, $08, $04, $02, $01

; Check x in A/D? helpers for coords
; out_of_range helper
h_oob:
        jmp error_index_range

; SetPixel(x, y, color)
h_setpixel_common:
        ldx #0
        jsr arg_at
        bcc :+
        jmp sp_missing
        :
        jsr int_conv
        bcc :+
        jmp sp_done
        :
        lda zpF
        sta PX
        lda zpF+1
        sta PXH
        ldx #1
        jsr arg_at
        bcc :+
        jmp sp_missing
        :
        jsr int_conv
        bcc :+
        jmp sp_done
        :
        lda zpF
        sta PY
        lda zpF+1
        sta PYH
        ldx #2
        jsr arg_at
        bcc :+
        jmp sp_missing
        :
        jsr int_conv
        bcc :+
        jmp sp_done
        :
        lda zpF
        and #$0f
        sta PC
        jsr check_xy
        bcc :+
        jmp h_oob
        :
        jsr plot_pixel
        jmp return_this
sp_missing:
        jmp error_arg_missing
sp_done:
        rts

; carry set when PX/PY outside 320x200
check_xy:
        lda PXH
        bmi cxy_bad
        cmp #1
        bcc cxy_xok
        bne cxy_bad
        lda PX
        cmp #$40
        bcs cxy_bad
cxy_xok:
        lda PYH
        bne cxy_bad
        lda PY
        cmp #200
        bcs cxy_bad
        clc
        rts
cxy_bad:
        sec
        rts

; DrawHorizontalLine(x,y,len,color)
h_drawhline:
        ldx #0
        jsr arg_at
        bcc :+
        jmp dh_missing
        :
        jsr int_conv
        bcc :+
        jmp dh_done
        :
        lda zpF
        sta PX
        lda zpF+1
        sta PXH
        ldx #1
        jsr arg_at
        bcc :+
        jmp dh_missing
        :
        jsr int_conv
        bcc :+
        jmp dh_done
        :
        lda zpF
        sta PY
        lda zpF+1
        sta PYH
        ldx #2
        jsr arg_at
        bcc :+
        jmp dh_missing
        :
        jsr int_conv
        bcc :+
        jmp dh_done
        :
        lda zpF
        sta PLEN
        lda zpF+1
        sta PLENH
        ldx #3
        jsr arg_at
        bcc :+
        jmp dh_missing
        :
        jsr int_conv
        bcc :+
        jmp dh_done
        :
        lda zpF
        and #$0f
        sta PC
        jsr check_xy
        bcc :+
        jmp h_oob
        :
        lda PLENH
        bpl :+
        jmp h_oob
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
        jmp h_oob
        :
        cmp #1
        bcc dh_ok
        beq :+
        jmp h_oob
        :
        lda D0
        cmp #$40
        bcc :+
        jmp h_oob
        :
dh_ok:
        jsr draw_hline_raw
        jmp return_this
dh_missing:
        jmp error_arg_missing
dh_done:
        rts

draw_hline_raw:
        lda PLEN
        ora PLENH
        beq dhl_done
dhl_loop:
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
        bne dhl_loop
dhl_done:
        rts

h_drawvline:
        ldx #0
        jsr arg_at
        bcc :+
        jmp dv_missing
        :
        jsr int_conv
        bcc :+
        jmp dv_done
        :
        lda zpF
        sta PX
        lda zpF+1
        sta PXH
        ldx #1
        jsr arg_at
        bcc :+
        jmp dv_missing
        :
        jsr int_conv
        bcc :+
        jmp dv_done
        :
        lda zpF
        sta PY
        lda zpF+1
        sta PYH
        ldx #2
        jsr arg_at
        bcc :+
        jmp dv_missing
        :
        jsr int_conv
        bcc :+
        jmp dv_done
        :
        lda zpF
        sta PLEN
        lda zpF+1
        sta PLENH
        ldx #3
        jsr arg_at
        bcc :+
        jmp dv_missing
        :
        jsr int_conv
        bcc :+
        jmp dv_done
        :
        lda zpF
        and #$0f
        sta PC
        jsr check_xy
        bcc :+
        jmp h_oob
        :
        lda PLENH
        bpl :+
        jmp h_oob
        :
        lda PY
        clc
        adc PLEN
        sta D0
        lda PYH
        adc PLENH
        sta D0H
        beq :+
        jmp h_oob
        :
        lda D0
        cmp #200
        bcc :+
        jmp h_oob
        :
dv_ok:
        jsr draw_vline_raw
        jmp return_this
dv_missing:
        jmp error_arg_missing
dv_done:
        rts

draw_vline_raw:
        lda PLEN
        ora PLENH
        beq dvl_done
dvl_loop:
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
        bne dvl_loop
dvl_done:
        rts

; DrawRectangle(x,y,w,h,color)
h_drawrect:
        jsr rect_args
        bcc :+
        jmp dr_done
        :
        jsr check_rect
        bcc :+
        jmp h_oob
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
        jsr draw_hline_raw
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
        jsr draw_hline_raw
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
        jsr draw_vline_raw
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
        jsr draw_vline_raw
        jmp return_this
dr_done:
        rts

; FillRectangle(x,y,w,h,color)
h_fillrect:
        jsr rect_args
        bcc :+
        jmp fr_done
        :
        jsr check_rect
        bcc :+
        jmp h_oob
        :
fr_row:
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
        jsr draw_hline_raw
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
        bne fr_row
        jmp return_this
fr_done:
        rts

; args x,y,w,h,color -> D0=x,D1=y,D2=w,D3=h,PC=color; carry set on missing
rect_args:
        ldx #0
        jsr arg_at
        bcc :+
        jmp ra_missing
        :
        jsr int_conv
        bcs ra_err
        lda zpF
        sta D0
        lda zpF+1
        sta D0H
        ldx #1
        jsr arg_at
        bcc :+
        jmp ra_missing
        :
        jsr int_conv
        bcs ra_err
        lda zpF
        sta D1
        lda zpF+1
        sta D1H
        ldx #2
        jsr arg_at
        bcc :+
        jmp ra_missing
        :
        jsr int_conv
        bcs ra_err
        lda zpF
        sta D2
        lda zpF+1
        sta D2H
        ldx #3
        jsr arg_at
        bcc :+
        jmp ra_missing
        :
        jsr int_conv
        bcs ra_err
        lda zpF
        sta D3
        lda zpF+1
        sta D3H
        ldx #4
        jsr arg_at
        bcc :+
        jmp ra_missing
        :
        jsr int_conv
        bcs ra_err
        lda zpF
        and #$0f
        sta PC
        clc
        rts
ra_missing:
        jmp error_arg_missing
ra_err:
        sec
        rts

; carry set when rectangle invalid
check_rect:
        lda D0H
        bmi cr_bad
        lda D1H
        bmi cr_bad
        lda D2H
        bmi cr_bad
        lda D3H
        bmi cr_bad
        lda D2
        ora D2H
        beq cr_bad
        lda D3
        ora D3H
        beq cr_bad
        ; x+w <= 320
        lda D0
        clc
        adc D2
        sta zpC
        lda D0H
        adc D2H
        sta zpC+1
        lda zpC+1
        bmi cr_bad
        cmp #1
        bcc :+
        bne cr_bad
        lda zpC
        cmp #$40
        bcs cr_bad
:
        ; y+h <= 200
        lda D1
        clc
        adc D3
        sta zpC
        lda D1H
        adc D3H
        sta zpC+1
        bne cr_bad
        lda zpC
        cmp #200
        bcs cr_bad
        clc
        rts
cr_bad:
        sec
        rts

; DrawLine(x1,y1,x2,y2,color)
h_drawline:
        ldx #0
        jsr arg_at
        bcc :+
        jmp dl_missing
        :
        jsr int_conv
        bcc :+
        jmp dl_done
        :
        lda zpF
        sta PX
        lda zpF+1
        sta PXH
        ldx #1
        jsr arg_at
        bcc :+
        jmp dl_missing
        :
        jsr int_conv
        bcc :+
        jmp dl_done
        :
        lda zpF
        sta PY
        lda zpF+1
        sta PYH
        ldx #2
        jsr arg_at
        bcc :+
        jmp dl_missing
        :
        jsr int_conv
        bcc :+
        jmp dl_done
        :
        lda zpF
        sta DLX2
        lda zpF+1
        sta DLX2H
        ldx #3
        jsr arg_at
        bcc :+
        jmp dl_missing
        :
        jsr int_conv
        bcc :+
        jmp dl_done
        :
        lda zpF
        sta DLY2
        lda zpF+1
        sta DLY2H
        ldx #4
        jsr arg_at
        bcc :+
        jmp dl_missing
        :
        jsr int_conv
        bcc :+
        jmp dl_done
        :
        lda zpF
        and #$0f
        sta PC
        jsr check_xy
        bcc :+
        jmp h_oob
        :
        lda DLX2
        sta PX
        lda DLX2H
        sta PXH
        lda DLY2
        sta PY
        lda DLY2H
        sta PYH
        jsr check_xy
        bcc :+
        jmp h_oob
        :
        ; restore start
        ldx #0
        jsr arg_at
        jsr int_conv
        lda zpF
        sta PX
        lda zpF+1
        sta PXH
        ldx #1
        jsr arg_at
        jsr int_conv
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
        bpl dl_dxpos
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
        jmp dl_dy
dl_dxpos:
        lda #1
        sta DSX
        lda #0
        sta DSXH
dl_dy:
        ; dy = -abs(y2-y1) in DDY
        lda DLY2
        sec
        sbc PY
        sta DDY
        lda DLY2H
        sbc PYH
        sta DDYH
        bpl dl_dypos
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
        jmp dl_dyneg
dl_dypos:
        lda #1
        sta DSY
        lda #0
        sta DSYH
dl_dyneg:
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
dl_loop:
        jsr plot_pixel
        ; compare PX==DLX2 && PY==DLY2
        lda PX
        cmp DLX2
        bne dl_step
        lda PXH
        cmp DLX2H
        bne dl_step
        lda PY
        cmp DLY2
        bne dl_step
        lda PYH
        cmp DLY2H
        bne dl_step
        jmp return_this
dl_step:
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
        bmi dl_noy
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
dl_noy:
        ; if e2 <= dx (signed): DE2 - DDX <= 0 => DE2 - DDX has sign or zero
        sec
        lda DE2
        sbc DDX
        lda DE2H
        sbc DDXH
        bmi dl_nox
        beq dl_nox
        jmp dl_loop
dl_nox:
        ; careful: condition e2 <= dx -> subtract gives <=0 => if result positive then skip
        ; above bmi/dl_nox reversed; fix: check positive
        jmp dl_yup
dl_yup:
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
        jmp dl_loop
dl_missing:
        jmp error_arg_missing
dl_done:
        rts

; audio classes
.segment "EXTRA2"
audio_device_class:
        .word txt_audiodevice
        .byte 11, 0
        .word device_class
        .word audio_im
        .word 0
        .word 0, 0, 0
sidaudiodevice_class:
        .word txt_sidaudio
        .byte 14, 0
        .word audio_device_class
        .word im_empty
        .word 0
        .word 0, 0, 0
audio_im:
        .word txt_play
        .byte 4
        .word h_not_supported
        .word txt_stop
        .byte 4
        .word h_not_supported
        .word 0
d_audio:
        .word nm_sid
        .byte 8, 0
        .word nm_kind_audio
        .byte 5, 0
txt_audiodevice: .byte "AudioDevice"
txt_sidaudio: .byte "SidAudioDevice"
txt_play: .byte "Play"
txt_stop: .byte "Stop"
nm_sid: .byte "MOS 6581"
nm_kind_audio: .byte "audio"

; ---------------------------------------------------------------
; device objects and System.Get*Devices
dev_ready:     .byte 0
dev_storage:   .word 0
dev_graphics:  .word 0
dev_console:   .word 0
dev_keyboard:  .word 0
dev_clock:     .word 0
dev_part:      .word 0
dev_fs:        .word 0
dev_mode:      .word 0
dev_render:    .word 0
dev_audio:     .word 0
bool_true_obj: .word 0
bool_false_obj:.word 0
all_tab:       .res 14
storage_tab:   .res 4
graphics_tab:  .res 4
console_tab:   .res 4
keyboard_tab:  .res 4
clock_tab:     .res 4
network_tab:   .res 2
audio_tab:     .res 4
parts_tab:     .res 4
modes_tab:     .res 4

devices_init:
        lda dev_ready
        beq :+
        jmp di_done
        :
        lda #1
        sta dev_ready
        ; booleans
        lda #<b_true_data
        sta zpPtr
        lda #>b_true_data
        sta zpPtr+1
        lda #1
        sta zpE
        lda #0
        sta zpE+1
        lda #<boolean_class
        ldx #>boolean_class
        jsr new_obj_span
        lda zpResult
        sta bool_true_obj
        lda zpResult+1
        sta bool_true_obj+1
        lda #<b_false_data
        sta zpPtr
        lda #>b_false_data
        sta zpPtr+1
        lda #1
        sta zpE
        lda #0
        sta zpE+1
        lda #<boolean_class
        ldx #>boolean_class
        jsr new_obj_span
        lda zpResult
        sta bool_false_obj
        lda zpResult+1
        sta bool_false_obj+1
        ; storage
        lda #<d_storage
        sta zpPtr
        lda #>d_storage
        sta zpPtr+1
        lda #<removablestorage_class
        ldx #>removablestorage_class
        jsr new_device
        lda zpResult
        sta dev_storage
        lda zpResult+1
        sta dev_storage+1
        ; graphics
        lda #<d_graphics
        sta zpPtr
        lda #>d_graphics
        sta zpPtr+1
        lda #<vic2graphicsdevice_class
        ldx #>vic2graphicsdevice_class
        jsr new_device
        lda zpResult
        sta dev_graphics
        lda zpResult+1
        sta dev_graphics+1
        ; console
        lda #<d_console
        sta zpPtr
        lda #>d_console
        sta zpPtr+1
        lda #<device_class
        ldx #>device_class
        jsr new_device
        lda zpResult
        sta dev_console
        lda zpResult+1
        sta dev_console+1
        ; keyboard
        lda #<d_keyboard
        sta zpPtr
        lda #>d_keyboard
        sta zpPtr+1
        lda #<device_class
        ldx #>device_class
        jsr new_device
        lda zpResult
        sta dev_keyboard
        lda zpResult+1
        sta dev_keyboard+1
        ; clock
        lda #<d_clock
        sta zpPtr
        lda #>d_clock
        sta zpPtr+1
        lda #<device_class
        ldx #>device_class
        jsr new_device
        lda zpResult
        sta dev_clock
        lda zpResult+1
        sta dev_clock+1
        ; partition, filesystem, mode, renderer
        lda #<d_part
        sta zpPtr
        lda #>d_part
        sta zpPtr+1
        lda #<partition_class
        ldx #>partition_class
        jsr new_device
        lda zpResult
        sta dev_part
        lda zpResult+1
        sta dev_part+1
        lda #<d_fs
        sta zpPtr
        lda #>d_fs
        sta zpPtr+1
        lda #<commodorefilesystem_class
        ldx #>commodorefilesystem_class
        jsr new_device
        lda zpResult
        sta dev_fs
        lda zpResult+1
        sta dev_fs+1
        lda #<d_mode
        sta zpPtr
        lda #>d_mode
        sta zpPtr+1
        lda #<displaymode_class
        ldx #>displaymode_class
        jsr new_device
        lda zpResult
        sta dev_mode
        lda zpResult+1
        sta dev_mode+1
        lda #<d_render
        sta zpPtr
        lda #>d_render
        sta zpPtr+1
        lda #<vic2renderer_class
        ldx #>vic2renderer_class
        jsr new_device
        lda zpResult
        sta dev_render
        lda zpResult+1
        sta dev_render+1
        lda #<d_audio
        sta zpPtr
        lda #>d_audio
        sta zpPtr+1
        lda #<sidaudiodevice_class
        ldx #>sidaudiodevice_class
        jsr new_device
        lda zpResult
        sta dev_audio
        lda zpResult+1
        sta dev_audio+1
        ; tables
        lda dev_storage
        sta all_tab
        lda dev_storage+1
        sta all_tab+1
        lda dev_graphics
        sta all_tab+2
        lda dev_graphics+1
        sta all_tab+3
        lda dev_console
        sta all_tab+4
        lda dev_console+1
        sta all_tab+5
        lda dev_keyboard
        sta all_tab+6
        lda dev_keyboard+1
        sta all_tab+7
        lda dev_clock
        sta all_tab+8
        lda dev_clock+1
        sta all_tab+9
        lda dev_audio
        sta all_tab+10
        lda dev_audio+1
        sta all_tab+11
        lda #0
        sta all_tab+12
        sta all_tab+13
        lda dev_storage
        sta storage_tab
        lda dev_storage+1
        sta storage_tab+1
        lda #0
        sta storage_tab+2
        sta storage_tab+3
        lda dev_graphics
        sta graphics_tab
        lda dev_graphics+1
        sta graphics_tab+1
        lda #0
        sta graphics_tab+2
        sta graphics_tab+3
        lda dev_console
        sta console_tab
        lda dev_console+1
        sta console_tab+1
        lda #0
        sta console_tab+2
        sta console_tab+3
        lda dev_keyboard
        sta keyboard_tab
        lda dev_keyboard+1
        sta keyboard_tab+1
        lda #0
        sta keyboard_tab+2
        sta keyboard_tab+3
        lda dev_clock
        sta clock_tab
        lda dev_clock+1
        sta clock_tab+1
        lda #0
        sta clock_tab+2
        sta clock_tab+3
        lda #0
        sta network_tab
        sta network_tab+1
        lda dev_audio
        sta audio_tab
        lda dev_audio+1
        sta audio_tab+1
        lda #0
        sta audio_tab+2
        sta audio_tab+3
        lda dev_part
        sta parts_tab
        lda dev_part+1
        sta parts_tab+1
        lda #0
        sta parts_tab+2
        sta parts_tab+3
        lda dev_mode
        sta modes_tab
        lda dev_mode+1
        sta modes_tab+1
        lda #0
        sta modes_tab+2
        sta modes_tab+3
di_done:
        rts

new_device:
        sta D0
        lda #8
        sta zpE
        lda #0
        sta zpE+1
        lda D0
        jmp new_obj_span

h_sys_getdevices:
        jsr devices_init
        lda #<all_tab
        sta zpPtr
        lda #>all_tab
        sta zpPtr+1
        jmp build_list
h_sys_getconsole:
        jsr devices_init
        lda #<console_tab
        sta zpPtr
        lda #>console_tab
        sta zpPtr+1
        jmp build_list
h_sys_getkeyboard:
        jsr devices_init
        lda #<keyboard_tab
        sta zpPtr
        lda #>keyboard_tab
        sta zpPtr+1
        jmp build_list
h_sys_getclock:
        jsr devices_init
        lda #<clock_tab
        sta zpPtr
        lda #>clock_tab
        sta zpPtr+1
        jmp build_list
h_sys_getstorage:
        jsr devices_init
        lda #<storage_tab
        sta zpPtr
        lda #>storage_tab
        sta zpPtr+1
        jmp build_list
h_sys_getgraphics:
        jsr devices_init
        lda #<graphics_tab
        sta zpPtr
        lda #>graphics_tab
        sta zpPtr+1
        jmp build_list
h_sys_getaudio:
        jsr devices_init
        lda #<audio_tab
        sta zpPtr
        lda #>audio_tab
        sta zpPtr+1
        jmp build_list
h_sys_getnetwork:
        jsr devices_init
        lda #<network_tab
        sta zpPtr
        lda #>network_tab
        sta zpPtr+1
        jmp build_list


.segment "EXTRA2"
; ---------------------------------------------------------------
; arg 0 must be a String.  Out: zpA = bytes, zpCount = length.
str_arg:
        jsr arg0
        bcs sa_missing
        ldy #OBJ_CLASS
        lda (zpArg),y
        sta zpC
        iny
        lda (zpArg),y
        sta zpC+1
        lda zpC
        cmp #<string_class
        bne sa_type
        lda zpC+1
        cmp #>string_class
        bne sa_type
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
sa_missing:
        jsr error_arg_missing
        sec
        rts
sa_type:
        jsr error_arg_type
        sec
        rts

; ---------------------------------------------------------------
; arg 0 must be an Integer16.  Out: zpF = value.
int_arg:
        jsr arg0
        bcs ia_missing
int_conv:
        ldy #OBJ_CLASS
        lda (zpArg),y
        sta zpC
        iny
        lda (zpArg),y
        sta zpC+1
        lda zpC
        cmp #<integer16_class
        bne ia_type
        lda zpC+1
        cmp #>integer16_class
        bne ia_type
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
ia_missing:
        jsr error_arg_missing
        sec
        rts
ia_type:
        jsr error_arg_type
        sec
        rts

; ---------------------------------------------------------------
; Receiver Integer16 value into zpE.
int_this_value:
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
int_result:
        lda zpE
        sta zpA
        lda zpE+1
        sta zpA+1
        jmp make_int16

; ---------------------------------------------------------------
; Write zpA/zpCount bytes with the console.
print_bytes:
        lda zpCount
        ora zpCount+1
        beq pb_done
        lda zpA
        sta zpPtr
        lda zpA+1
        sta zpPtr+1
pb_loop:
        ldy #0
        lda (zpPtr),y
        jsr console_write
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne pb_loop
pb_done:
        rts
