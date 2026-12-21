; OZone4 - class tables and String code.

.include "zero.inc"

.export string_class, integer16_class, class_class, console_class, error_class, system_class
.import array_class, objectarray_class, method_class, handler_class_get_methods
.import list_class, objectlist_class, boolean_class, bytearray_class
.import device_class, storagedevice_class, removablestorage_class, partition_class
.import filesystem_class, cbmfilesystem_class, folder_class, file_class, cbmfile_class, cbmfilereader_class
.import graphicsdevice_class, vic2graphicsdevice_class, displaymode_class
.import renderer_class, vic2renderer_class, consolerenderer_class
.import image_class, imagerenderer_class
.import null_class
.import networkdevice_class, rrnetdevice_class, network_class, networkconnection_class
.import internetconnection_class, internetpacket_class, tcppacket_class
.import udppacket_class, ipaddress_class, macaddress_class
.import audio_device_class, sidaudiodevice_class, processor_class
.import handler_system_get_devices, handler_system_get_console_devices, handler_system_get_keyboard_devices, handler_system_get_clock_devices
.import handler_system_get_storage_devices, handler_system_get_graphics_devices, handler_system_get_audio_devices, handler_system_get_network_devices
.import handler_system_get_processors
.import handler_system_get_available_memory
.export class_list, text_to_string, text_get_class, text_create, text_get_name, text_get_devices, text_get_network_devices, text_get_methods
.import string_argument, integer_argument, integer_this_value, integer_result, print_bytes
.export handler_string_upper, handler_string_lower, handler_string_reverse, handler_string_length
.export handler_string_get, handler_string_to_string
.export handler_system_shutdown, handler_system_reset, handler_system_get_platform

.import make_string, make_integer16, integer16_to_string, string_to_integer16, memory_copy
.import span_get_this, span_get_result, set_span, allocate_bytes, object_new
.import error_argument_missing, error_argument_type, error_index_range, error_overflow
.import error_divide_by_zero, error_out_of_memory, message_clear, message_add_zero_terminated, message_add_memory, message_finish, error_message
.import start
.import argument_zero, object_to_string
.import console_write

.import handler_get_class, handler_string_create, handler_string_concatenate, handler_string_compare
.import handler_integer_create, handler_integer_add, handler_integer_subtract, handler_integer_multiply, handler_integer_divide, handler_integer_remainder
.import handler_integer_compare, handler_integer_to_string
.import handler_class_get_name, handler_class_to_string
.import handler_console_print, handler_console_print_line
.import handler_error_get_message, handler_error_to_string

; ---------------------------------------------------------------
; class structures
string_class:
        .word text_string
        .byte 6, 0
        .word 0
        .word string_instance_methods
        .word string_static_methods
        .word 0
        .word 0
        .word 0

integer16_class:
        .word text_integer16
        .byte 9, 0
        .word 0
        .word integer16_instance_methods
        .word integer16_static_methods
        .word 2
        .word 0
        .word 0

class_class:
        .word text_class
        .byte 5, 0
        .word 0
        .word class_instance_methods
        .word 0
        .word 0
        .word 0
        .word 0

console_class:
        .word text_console
        .byte 7, 0
        .word 0
        .word 0
        .word console_static_methods
        .word 0
        .word 0
        .word 0

error_class:
        .word text_error
        .byte 5, 0
        .word 0
        .word error_instance_methods
        .word 0
        .word 0
        .word 0
        .word 0

system_class:
        .word text_system
        .byte 6, 0
        .word 0
        .word 0
        .word system_static_methods
        .word 0
        .word 0
        .word 0

class_list:
        .word string_class
        .word integer16_class
        .word class_class
        .word console_class
        .word error_class
        .word system_class
        .word array_class
        .word objectarray_class
        .word method_class
        .word list_class
        .word objectlist_class
        .word boolean_class
        .word bytearray_class
        .word device_class
        .word storagedevice_class
        .word removablestorage_class
        .word partition_class
        .word filesystem_class
        .word cbmfilesystem_class
        .word folder_class
        .word file_class
        .word cbmfile_class
        .word cbmfilereader_class
        .word graphicsdevice_class
        .word vic2graphicsdevice_class
        .word displaymode_class
        .word renderer_class
        .word vic2renderer_class
        .word consolerenderer_class
        .word image_class
        .word imagerenderer_class
        .word null_class
        .word networkdevice_class
        .word rrnetdevice_class
        .word network_class
        .word networkconnection_class
        .word internetconnection_class
        .word internetpacket_class
        .word tcppacket_class
        .word udppacket_class
        .word ipaddress_class
        .word macaddress_class
        .word audio_device_class
        .word sidaudiodevice_class
        .word processor_class
        .word 0

; ---------------------------------------------------------------
; method tables
string_instance_methods:
        .word text_upper
        .byte 5
        .word handler_string_upper
        .word text_lower
        .byte 5
        .word handler_string_lower
        .word text_reverse
        .byte 7
        .word handler_string_reverse
        .word text_length
        .byte 6
        .word handler_string_length
        .word text_get
        .byte 3
        .word handler_string_get
        .word text_concatenate
        .byte 6
        .word handler_string_concatenate
        .word text_compare
        .byte 7
        .word handler_string_compare
        .word text_to_string
        .byte 8
        .word handler_string_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
string_static_methods:
        .word text_create
        .byte 6
        .word handler_string_create
        .word 0

integer16_instance_methods:
        .word text_add
        .byte 3
        .word handler_integer_add
        .word text_subtract
        .byte 8
        .word handler_integer_subtract
        .word text_multiply
        .byte 8
        .word handler_integer_multiply
        .word text_divide
        .byte 6
        .word handler_integer_divide
        .word text_remainder
        .byte 9
        .word handler_integer_remainder
        .word text_compare
        .byte 7
        .word handler_integer_compare
        .word text_to_string
        .byte 8
        .word handler_integer_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0
integer16_static_methods:
        .word text_create
        .byte 6
        .word handler_integer_create
        .word 0

class_instance_methods:
        .word text_get_name
        .byte 7
        .word handler_class_get_name
        .word text_to_string
        .byte 8
        .word handler_class_to_string
        .word text_get_methods
        .byte 10
        .word handler_class_get_methods
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0

console_static_methods:
        .word text_print
        .byte 5
        .word handler_console_print
        .word text_print_line
        .byte 9
        .word handler_console_print_line
        .word 0

error_instance_methods:
        .word text_get_message
        .byte 10
        .word handler_error_get_message
        .word text_to_string
        .byte 8
        .word handler_error_to_string
        .word text_get_class
        .byte 8
        .word handler_get_class
        .word 0

text_integer16:  .byte "Integer16"
text_to_string:   .byte "ToString"
text_string = text_to_string + 2
text_get_class:   .byte "GetClass"
text_class = text_get_class + 3
text_get = text_get_class + 0
text_get_console_devices: .byte "GetConsoleDevices"
text_console = text_get_console_devices + 3
text_error:      .byte "Error"
text_upper:      .byte "Upper"
text_lower:      .byte "Lower"
text_reverse:    .byte "Reverse"
text_length:     .byte "Length"
text_concatenate:     .byte "Concat"
text_compare:    .byte "Compare"
text_create:     .byte "Create"
text_add:        .byte "Add"
text_subtract:   .byte "Subtract"
text_multiply:   .byte "Multiply"
text_divide:     .byte "Divide"
text_remainder:  .byte "Remainder"
text_get_name:    .byte "GetName"
text_print_line:  .byte "PrintLine"
text_print = text_print_line + 0
text_get_message: .byte "GetMessage"
text_system:     .byte "System"
text_get_methods: .byte "GetMethods"

; ---------------------------------------------------------------
; System.Shutdown: the C64 cannot switch itself off.
handler_system_shutdown:
        lda #<text_system_shutdown
        ldx #>text_system_shutdown
        jmp error_message

; System.Reset: restart the operating system from its entry point.
handler_system_reset:
        jmp start

; System.GetPlatform: return the platform name as a String.
handler_system_get_platform:
        lda #<text_system_platform
        sta zpA
        lda #>text_system_platform
        sta zpA+1
        lda #12
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string

text_system_shutdown:    .byte "System.Shutdown is not supported on this platform", 0
text_system_platform:    .byte "Commodore 64"


; ---------------------------------------------------------------
string_copy_this:
        jsr span_get_this
        jmp make_string

handler_string_upper:
        jsr string_copy_this
        bcc :+
        rts
:
        jsr span_get_result
        jsr upper_bytes
string_upper_done:
        rts

handler_string_lower:
        jsr string_copy_this
        bcc :+
        rts
:
        jsr span_get_result
        jsr lower_bytes
string_lower_done:
        rts

upper_bytes:
        lda zpCount
        ora zpCount+1
        beq upper_bytes_done
        lda zpA
        sta zpPtr
        lda zpA+1
        sta zpPtr+1
upper_bytes_loop:
        ldy #0
        lda (zpPtr),y
        cmp #'a'
        bcc upper_bytes_next
        cmp #'z'+1
        bcs upper_bytes_next
        sec
        sbc #32
        sta (zpPtr),y
upper_bytes_next:
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne upper_bytes_loop
upper_bytes_done:
        rts

lower_bytes:
        lda zpCount
        ora zpCount+1
        beq lower_bytes_done
        lda zpA
        sta zpPtr
        lda zpA+1
        sta zpPtr+1
lower_bytes_loop:
        ldy #0
        lda (zpPtr),y
        cmp #'A'
        bcc lower_bytes_next
        cmp #'Z'+1
        bcs lower_bytes_next
        clc
        adc #32
        sta (zpPtr),y
lower_bytes_next:
        PTR_INC zpPtr
        COUNT_DEC
        lda zpCount
        ora zpCount+1
        bne lower_bytes_loop
lower_bytes_done:
        rts

handler_string_reverse:
        jsr string_copy_this
        bcc :+
        rts
:
        jsr span_get_result
        ; first pointer zpPtr, last pointer zpC
        lda zpA
        sta zpPtr
        lda zpA+1
        sta zpPtr+1
        lda zpCount
        ora zpCount+1
        beq string_reverse_done
        lda zpA
        clc
        adc zpCount
        sta zpC
        lda zpA+1
        adc zpCount+1
        sta zpC+1
        ; last = end - 1
        lda zpC
        bne :+
        dec zpC+1
:       dec zpC
string_reverse_loop:
        ; while first < last
        lda zpPtr+1
        cmp zpC+1
        bcc string_reverse_swap
        bne string_reverse_done
        lda zpPtr
        cmp zpC
        bcc :+
        rts
:
string_reverse_swap:
        ldy #0
        lda (zpPtr),y
        sta zpTmp
        lda (zpC),y
        sta (zpPtr),y
        lda zpTmp
        sta (zpC),y
        PTR_INC zpPtr
        ; decrement zpC
        lda zpC
        bne :+
        dec zpC+1
:       dec zpC
        jmp string_reverse_loop
string_reverse_done:
        rts

handler_string_length:
        jsr span_get_this
        lda zpCount
        sta zpE
        lda zpCount+1
        sta zpE+1
        jmp integer_result

handler_string_get:
        jsr integer_argument
        bcc :+
        rts
:
        jsr span_get_this
        lda zpF+1
        cmp zpCount+1
        bcc string_get_ok
        bne string_get_range
        lda zpF
        cmp zpCount
        bcs string_get_range
string_get_ok:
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
        jsr integer_result
string_get_done:
        rts
string_get_range:
        jmp error_index_range

handler_string_to_string:
        lda zpThis
        sta zpResult
        lda zpThis+1
        sta zpResult+1
        rts
system_static_methods:
        .word text_shutdown
        .byte 8
        .word handler_system_shutdown
        .word text_reset
        .byte 5
        .word handler_system_reset
        .word text_get_platform
        .byte 11
        .word handler_system_get_platform
        .word text_get_available_memory
        .byte 18
        .word handler_system_get_available_memory
        .word text_get_devices
        .byte 10
        .word handler_system_get_devices
        .word text_get_processors
        .byte 13
        .word handler_system_get_processors
        .word text_get_console_devices
        .byte 17
        .word handler_system_get_console_devices
        .word text_get_keyboard_devices
        .byte 18
        .word handler_system_get_keyboard_devices
        .word text_get_clock_devices
        .byte 15
        .word handler_system_get_clock_devices
        .word text_get_storage_devices
        .byte 17
        .word handler_system_get_storage_devices
        .word text_get_graphics_devices
        .byte 18
        .word handler_system_get_graphics_devices
        .word text_get_audio_devices
        .byte 15
        .word handler_system_get_audio_devices
        .word text_get_network_devices
        .byte 17
        .word handler_system_get_network_devices
        .word 0
text_shutdown: .byte "Shutdown"
text_reset: .byte "Reset"
text_get_platform: .byte "GetPlatform"
text_get_available_memory: .byte "GetAvailableMemory"
text_get_devices: .byte "GetDevices"
text_get_processors: .byte "GetProcessors"
text_get_keyboard_devices: .byte "GetKeyboardDevices"
text_get_clock_devices: .byte "GetClockDevices"
text_get_storage_devices: .byte "GetStorageDevices"
text_get_graphics_devices: .byte "GetGraphicsDevices"
text_get_audio_devices: .byte "GetAudioDevices"
text_get_network_devices: .byte "GetNetworkDevices"
