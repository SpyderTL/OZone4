// OZone4 - Raspberry Pi 4 AArch64 class descriptors, method tables and names.

.arch armv8-a
.include "defs.inc"

.macro MENT name, len, fn
        .quad   \name
        .quad   \len
        .quad   \fn
.endm

.text
.global classes_initialize, build_device_list
.global make_method_obj, make_device_obj, make_usb_device_obj, make_processor_obj
.global dev_console_obj, dev_clock_obj, dev_storage_obj
.global dev_gfx_obj, dev_usbctrl_obj, dev_console_renderer_obj
.global dev_gfx_renderer_obj

classes_initialize:
        PROLOG
        ldr     x19, =class_list
1:      ldr     x20, [x19], #8
        cbz     x20, 2f
        ldr     x0, =class_class
        mov     x1, x20
        mov     x2, #CD_TOTAL
        bl      make_object_span
        str     x0, [x20, #CD_OBJ]
        b       1b
2:      ldr     x0, =null_class
        bl      obj_new
        ldr     x1, =null_obj
        str     x0, [x1]
        ldr     x0, =boolean_class
        bl      obj_new
        mov     x1, #1
        str     x1, [x0, #OBJ_AUX]
        ldr     x1, =bool_true_obj
        str     x0, [x1]
        ldr     x0, =boolean_class
        bl      obj_new
        str     xzr, [x0, #OBJ_AUX]
        ldr     x1, =bool_false_obj
        str     x0, [x1]
        EPILOG

// x0 = method table entry.  Returns x0 = Method object.
make_method_obj:
        PROLOG
        mov     x19, x0
        ldr     x0, =method_class
        mov     x1, x19
        mov     x2, #ME_SIZE
        bl      make_object_span
        EPILOG

// x0 = index.  Returns x0 = new Processor object.
make_processor_obj:
        SAVE_ALL
        mov     x19, x0
        mov     x0, #8
        bl      data_alloc
        str     x19, [x0]
        mov     x1, x0
        mov     x2, #8
        ldr     x0, =processor_class
        bl      make_object_span
        RESTORE_ALL

// x0 = class, x1 = name ptr, x2 = name len, x3 = kind ptr, x4 = kind len.
// Returns x0 = new device object.
make_device_obj:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, x2
        mov     x22, x3
        mov     x23, x4
        mov     x0, #32
        bl      data_alloc
        str     x20, [x0, #0]
        str     x21, [x0, #8]
        str     x22, [x0, #16]
        str     x23, [x0, #24]
        mov     x1, x0
        mov     x0, x19
        mov     x2, #32
        bl      make_object_span
        RESTORE_ALL

// x0 = kind ptr or 0 for all, x1 = kind len.  Returns ObjectList of devices.
build_device_list:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x0, #8
        bl      make_list
        mov     x21, x0
        ldr     x22, =static_devices
1:      ldr     x23, [x22], #8
        cbz     x23, 2f
        ldr     x23, [x23]                // table holds address of object pointer
        cbz     x23, 1b
        mov     x0, x23
        mov     x1, x19
        mov     x2, x20
        bl      device_matches_filter
        cbz     x0, 1b
        mov     x0, x21
        mov     x1, x23
        bl      list_add
        b       1b
2:      // USB devices attached to the controller.
        ldr     x0, =usb_device_count
        ldr     x22, [x0]
        cbz     x22, 5f
        ldr     x23, =usb_entries
        mov     x24, #0
3:      cmp     x24, x22
        b.hs    5f
        ldr     w0, [x23, #4]            // kind
        cmp     w0, #3                   // network handled by NetworkDevice
        b.eq    4f
        ldr     w0, [x23, #0]            // present
        cbz     w0, 4f
        mov     x0, x23
        mov     x1, x19
        mov     x2, x20
        bl      usb_entry_matches_filter
        cbz     x0, 4f
        mov     x0, x23
        bl      make_usb_device_obj
        mov     x25, x0
        mov     x0, x21
        mov     x1, x25
        bl      list_add
4:      add     x23, x23, #128
        add     x24, x24, #1
        b       3b
5:      mov     x0, x21
        RESTORE_ALL

// x0 = device object, x1 = filter ptr or 0, x2 = filter len.
// Returns x0 = 1 on match.
device_matches_filter:
        cbz     x1, 1f
        ldr     x3, [x0, #OBJ_DATA]
        ldr     x4, [x3, #24]             // kind len
        cmp     x4, x2
        b.ne    2f
        ldr     x0, [x3, #16]             // kind ptr
        mov     x2, x4
        b       mem_eq
1:      mov     x0, #1
        ret
2:      mov     x0, #0
        ret

// x0 = usb entry ptr.  Returns a Device object.
make_usb_device_obj:
        SAVE_ALL
        mov     x19, x0
        ldr     w20, [x19, #4]            // kind
        cmp     w20, #1
        b.eq    mu_kbd
        cmp     w20, #2
        b.eq    mu_hub
        ldr     x21, =usb_device_class
        ldr     x22, =nm_usb_device
        mov     x23, #10
        ldr     x24, =kd_usb
        mov     x25, #3
        b       mu_build
mu_kbd:
        ldr     x21, =usb_keyboard_class
        ldr     x22, =nm_usb_keyboard
        mov     x23, #12
        ldr     x24, =kd_keyboard
        mov     x25, #8
        b       mu_build
mu_hub:
        ldr     x21, =usb_hub_class
        ldr     x22, =nm_usb_hub
        mov     x23, #7
        ldr     x24, =kd_usb
        mov     x25, #3
mu_build:
        ldr     w0, [x19, #44]            // product length
        cbz     w0, 1f
        add     x22, x19, #48
        mov     x23, x0
1:      mov     x0, x21
        mov     x1, x22
        mov     x2, x23
        mov     x3, x24
        mov     x4, x25
        bl      make_device_obj
        RESTORE_ALL

// x0 = usb entry, x1 = filter ptr or 0, x2 = filter len.  Returns 1 match.
usb_entry_matches_filter:
        cbnz    x1, 1f
        mov     x0, #1
        ret
1:      ldr     w3, [x0, #4]
        cmp     w3, #1
        b.ne    2f
        ldr     x0, =kd_keyboard
        mov     x3, #8
        b       3f
2:      ldr     x0, =kd_usb
        mov     x3, #3
3:      cmp     x3, x2
        b.ne    4f
        mov     x2, x3
        b       bytes_equal
4:      mov     x0, #0
        ret

// x0 = a, x1 = b, x2 = len.  Returns 1 when equal.
bytes_equal:
        mov     x3, #0
1:      cmp     x3, x2
        b.hs    2f
        ldrb    w4, [x0, x3]
        ldrb    w5, [x1, x3]
        cmp     w4, w5
        b.ne    3f
        add     x3, x3, #1
        b       1b
2:      mov     x0, #1
        ret
3:      mov     x0, #0
        ret

// ---------------------------------------------------------------
.data
.balign 8
.global string_class, integer16_class, class_class, console_class, error_class
.global system_class, array_class, objectarray_class, method_class
.global list_class, objectlist_class, boolean_class, bytearray_class
.global device_class, storagedevice_class, removablestorage_class
.global partition_class, filesystem_class, fatfilesystem_class
.global folder_class, file_class, null_class, clock_class, processor_class

string_class:
        .quad   cn_String, 6, 0, string_imeth, string_smeth, 0, 0
integer16_class:
        .quad   cn_Integer16, 9, 0, integer16_imeth, integer16_smeth, 4, 0
class_class:
        .quad   cn_Class, 5, 0, class_imeth, 0, 0, 0
console_class:
        .quad   cn_Console, 7, 0, 0, console_smeth, 0, 0
error_class:
        .quad   cn_Error, 5, 0, error_imeth, 0, 0, 0
system_class:
        .quad   cn_System, 6, 0, 0, system_smeth, 0, 0
array_class:
        .quad   cn_Array, 5, 0, array_imeth, 0, 0, 0
objectarray_class:
        .quad   cn_ObjectArray, 11, array_class, objectarray_imeth, objectarray_smeth, 0, 0
method_class:
        .quad   cn_Method, 6, 0, method_imeth, 0, 0, 0
list_class:
        .quad   cn_List, 4, array_class, list_imeth, 0, 0, 0
objectlist_class:
        .quad   cn_ObjectList, 10, list_class, objectlist_imeth, objectlist_smeth, 0, 0
boolean_class:
        .quad   cn_Boolean, 7, 0, boolean_imeth, boolean_smeth, 0, 0
bytearray_class:
        .quad   cn_ByteArray, 9, array_class, bytearray_imeth, bytearray_smeth, 0, 0
device_class:
        .quad   cn_Device, 6, 0, device_imeth, 0, 0, 0
storagedevice_class:
        .quad   cn_StorageDevice, 13, device_class, storagedevice_imeth, 0, 0, 0
removablestorage_class:
        .quad   cn_RemovableStorage, 16, storagedevice_class, removablestorage_imeth, 0, 0, 0
partition_class:
        .quad   cn_Partition, 9, 0, partition_imeth, 0, 0, 0
filesystem_class:
        .quad   cn_FileSystem, 10, 0, filesystem_imeth, 0, 0, 0
fatfilesystem_class:
        .quad   cn_FatFileSystem, 13, filesystem_class, 0, 0, 0, 0
folder_class:
        .quad   cn_Folder, 6, 0, folder_imeth, 0, 0, 0
file_class:
        .quad   cn_File, 4, 0, file_imeth, file_smeth, 0, 0
null_class:
        .quad   cn_Null, 4, 0, null_imeth, null_smeth, 0, 0
clock_class:
        .quad   cn_Clock, 5, 0, 0, clock_smeth, 0, 0
processor_class:
        .quad   cn_Processor, 9, 0, processor_imeth, 0, 0, 0

.section .rodata
.balign 8
.global class_list
class_list:
        .quad string_class, integer16_class, class_class, console_class
        .quad error_class, system_class, array_class, objectarray_class
        .quad method_class, list_class, objectlist_class, boolean_class
        .quad bytearray_class, device_class, storagedevice_class
        .quad removablestorage_class, partition_class, filesystem_class
        .quad fatfilesystem_class, folder_class, file_class, null_class
        .quad clock_class, processor_class
        .quad graphicsdevice_class, rpi_graphicsdevice_class, displaymode_class
        .quad renderer_class, rpi_renderer_class, consolerenderer_class
        .quad image_class, imagerenderer_class
        .quad rpi_consoledevice_class, rpi_clockdevice_class
        .quad rpi_storagedevice_class, rpi_usbcontroller_class
        .quad usb_device_class, usb_keyboard_class, usb_hub_class
        .quad networkdevice_class, usbnetworkdevice_class, network_class
        .quad networkconnection_class, internetconnection_class
        .quad internetpacket_class, tcppacket_class, udppacket_class
        .quad ipaddress_class, macaddress_class
        .quad 0

static_devices:
        .quad dev_gfx_obj, dev_console_obj, dev_clock_obj
        .quad dev_storage_obj, dev_usbctrl_obj, dev_net_obj, 0

// ---------------------------------------------------------------
// Method tables.
string_imeth:
        MENT n_Upper, 5, h_string_upper
        MENT n_Lower, 5, h_string_lower
        MENT n_Reverse, 7, h_string_reverse
        MENT n_Length, 6, h_string_length
        MENT n_Get, 3, h_string_get
        MENT n_Concat, 6, h_string_concat
        MENT n_Compare, 7, h_string_compare
        MENT n_ToString, 8, h_get_this
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
string_smeth:
        MENT n_Create, 6, h_string_create
        .quad 0, 0, 0
integer16_imeth:
        MENT n_Add, 3, h_int_add
        MENT n_Subtract, 8, h_int_subtract
        MENT n_Multiply, 8, h_int_multiply
        MENT n_Divide, 6, h_int_divide
        MENT n_Remainder, 9, h_int_remainder
        MENT n_Compare, 7, h_int_compare
        MENT n_ToString, 8, h_int_tostring
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
integer16_smeth:
        MENT n_Create, 6, h_int_create
        .quad 0, 0, 0
class_imeth:
        MENT n_GetName, 7, h_class_getname
        MENT n_GetParent, 10, h_class_getparent
        MENT n_GetMethods, 10, h_class_getmethods
        MENT n_GetStaticMethods, 16, h_class_getsmethods
        MENT n_GetSize, 7, h_class_getsize
        MENT n_ToString, 8, h_class_getname
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
console_smeth:
        MENT n_Print, 5, h_console_print
        MENT n_PrintLine, 9, h_console_printline
        MENT n_ReadLine, 8, h_console_readline
        MENT n_GetRenderer, 11, h_console_getrenderer
        .quad 0, 0, 0
error_imeth:
        MENT n_GetMessage, 10, h_error_getmessage
        MENT n_ToString, 8, h_error_tostring
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
system_smeth:
        MENT n_Shutdown, 8, h_system_shutdown
        MENT n_Reset, 5, h_system_reset
        MENT n_GetPlatform, 11, h_system_getplatform
        MENT n_GetAvailableMemory, 18, h_system_getavailablememory
        MENT n_GetDevices, 10, h_system_getdevices
        MENT n_GetProcessors, 13, h_system_getprocessors
        MENT n_GetConsoleDevices, 17, h_system_getconsole
        MENT n_GetKeyboardDevices, 18, h_system_getkeyboard
        MENT n_GetClockDevices, 15, h_system_getclock
        MENT n_GetStorageDevices, 17, h_system_getstorage
        MENT n_GetGraphicsDevices, 18, h_system_getgraphics
        MENT n_GetAudioDevices, 15, h_system_getaudio
        MENT n_GetNetworkDevices, 17, h_system_getnetwork
        .quad 0, 0, 0
array_imeth:
        MENT n_GetClass, 8, h_get_class
        MENT n_GetSize, 7, h_array_getsize
        MENT n_Get, 3, h_array_get
        MENT n_Set, 3, h_array_set
        MENT n_First, 5, h_array_first
        MENT n_Last, 4, h_array_last
        MENT n_ToString, 8, h_array_tostring
        .quad 0, 0, 0
objectarray_imeth:
        .quad 0, 0, 0
objectarray_smeth:
        MENT n_Create, 6, h_objectarray_create
        .quad 0, 0, 0
method_imeth:
        MENT n_GetName, 7, h_method_getname
        MENT n_GetArguments, 12, h_method_getargs
        MENT n_ToString, 8, h_method_getname
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
list_imeth:
        MENT n_GetSize, 7, h_list_getsize
        MENT n_Get, 3, h_list_get
        MENT n_Set, 3, h_list_set
        MENT n_Add, 3, h_list_add
        MENT n_Remove, 6, h_list_remove
        MENT n_GetCapacity, 11, h_list_getcapacity
        MENT n_First, 5, h_list_first
        MENT n_Last, 4, h_list_last
        MENT n_ToString, 8, h_array_tostring
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
objectlist_imeth:
        .quad 0, 0, 0
objectlist_smeth:
        MENT n_Create, 6, h_list_create
        .quad 0, 0, 0
boolean_imeth:
        MENT n_ToString, 8, h_boolean_tostring
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
boolean_smeth:
        MENT n_True, 4, h_boolean_true
        MENT n_False, 5, h_boolean_false
        .quad 0, 0, 0
bytearray_imeth:
        MENT n_GetSize, 7, h_bytearray_getsize
        MENT n_Get, 3, h_bytearray_get
        MENT n_Set, 3, h_bytearray_set
        MENT n_First, 5, h_bytearray_first
        MENT n_Last, 4, h_bytearray_last
        MENT n_ToString, 8, h_array_tostring
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
bytearray_smeth:
        MENT n_Create, 6, h_bytearray_create
        .quad 0, 0, 0
device_imeth:
        MENT n_GetName, 7, h_device_getname
        MENT n_GetKind, 7, h_device_getkind
        MENT n_ToString, 8, h_device_tostring
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
storagedevice_imeth:
        MENT n_GetRemovable, 12, h_storage_getremovable
        MENT n_GetBlockSize, 12, h_storage_getblocksize
        MENT n_ReadBlock, 9, h_storage_readblock
        MENT n_WriteBlock, 10, h_storage_writeblock
        MENT n_GetReader, 9, h_not_supported
        MENT n_GetPartitions, 13, h_storage_getpartitions
        MENT n_GetFileSystem, 13, h_storage_getfilesystem
        .quad 0, 0, 0
removablestorage_imeth:
        MENT n_Eject, 5, h_get_this
        .quad 0, 0, 0
partition_imeth:
        MENT n_GetBlockSize, 12, h_storage_getblocksize
        MENT n_ReadBlock, 9, h_storage_readblock
        MENT n_WriteBlock, 10, h_storage_writeblock
        MENT n_GetReader, 9, h_not_supported
        MENT n_GetFileSystem, 13, h_storage_getfilesystem
        .quad 0, 0, 0
filesystem_imeth:
        MENT n_GetReader, 9, h_not_supported
        MENT n_GetFiles, 8, h_empty_list
        MENT n_GetAllFiles, 11, h_empty_list
        MENT n_GetFolders, 10, h_empty_list
        MENT n_GetAllFolders, 13, h_empty_list
        MENT n_ToString, 8, h_object_class_tostring
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
folder_imeth:
        MENT n_GetName, 7, h_object_class_tostring
        MENT n_GetFiles, 8, h_empty_list
        MENT n_GetAllFiles, 11, h_empty_list
        MENT n_GetFolders, 10, h_empty_list
        MENT n_GetAllFolders, 13, h_empty_list
        MENT n_ToString, 8, h_object_class_tostring
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
file_imeth:
        MENT n_ToString, 8, h_object_class_tostring
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
file_smeth:
        MENT n_Open, 4, h_not_supported
        .quad 0, 0, 0
null_imeth:
        MENT n_ToString, 8, h_null_tostring
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
null_smeth:
        MENT n_Value, 5, h_null_value
        .quad 0, 0, 0
clock_smeth:
        MENT n_Ticks, 5, h_clock_ticks
        .quad 0, 0, 0
processor_imeth:
        MENT n_GetIndex, 8, h_processor_getindex
        MENT n_ToString, 8, h_processor_tostring
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0

// ---------------------------------------------------------------
// Class and method names.
cn_String:      .ascii "String"
cn_Integer16:   .ascii "Integer16"
cn_Class:       .ascii "Class"
cn_Console:     .ascii "Console"
cn_Error:       .ascii "Error"
cn_System:      .ascii "System"
cn_Array:       .ascii "Array"
cn_ObjectArray: .ascii "ObjectArray"
cn_Method:      .ascii "Method"
cn_List:        .ascii "List"
cn_ObjectList:  .ascii "ObjectList"
cn_Boolean:     .ascii "Boolean"
cn_ByteArray:   .ascii "ByteArray"
cn_Device:      .ascii "Device"
cn_StorageDevice: .ascii "StorageDevice"
cn_RemovableStorage: .ascii "RemovableStorage"
cn_Partition:   .ascii "Partition"
cn_FileSystem:  .ascii "FileSystem"
cn_FatFileSystem: .ascii "FatFileSystem"
cn_Folder:      .ascii "Folder"
cn_File:        .ascii "File"
cn_Null:        .ascii "Null"
cn_Clock:       .ascii "Clock"
cn_Processor:   .ascii "Processor"

.global kd_keyboard, kd_usb, nm_usb_device, nm_usb_keyboard, nm_usb_hub
.global n_ToString, n_GetClass, n_Create, n_Get
.bss
.balign 8
dev_console_obj:        .skip 8
dev_clock_obj:          .skip 8
dev_storage_obj:        .skip 8
dev_gfx_obj:            .skip 8
dev_usbctrl_obj:        .skip 8
dev_console_renderer_obj: .skip 8
dev_gfx_renderer_obj:   .skip 8

.section .rodata
.balign 8
kd_keyboard:    .ascii "keyboard"
kd_usb:         .ascii "usb"
nm_usb_device:  .ascii "USB Device"
nm_usb_keyboard: .ascii "USB Keyboard"
nm_usb_hub:     .ascii "USB Hub"

n_Upper:        .ascii "Upper"
n_Lower:        .ascii "Lower"
n_Reverse:      .ascii "Reverse"
n_Length:       .ascii "Length"
n_Get:          .ascii "Get"
n_Concat:       .ascii "Concat"
n_Compare:      .ascii "Compare"
n_ToString:     .ascii "ToString"
n_GetClass:     .ascii "GetClass"
n_Create:       .ascii "Create"
n_Add:          .ascii "Add"
n_Subtract:     .ascii "Subtract"
n_Multiply:     .ascii "Multiply"
n_Divide:       .ascii "Divide"
n_Remainder:    .ascii "Remainder"
n_GetName:      .ascii "GetName"
n_GetParent:    .ascii "GetParent"
n_GetMethods:   .ascii "GetMethods"
n_GetStaticMethods: .ascii "GetStaticMethods"
n_GetSize:      .ascii "GetSize"
n_Print:        .ascii "Print"
n_PrintLine:    .ascii "PrintLine"
n_ReadLine:     .ascii "ReadLine"
n_GetRenderer:  .ascii "GetRenderer"
n_GetMessage:   .ascii "GetMessage"
n_Shutdown:     .ascii "Shutdown"
n_Reset:        .ascii "Reset"
n_GetPlatform:  .ascii "GetPlatform"
n_GetAvailableMemory: .ascii "GetAvailableMemory"
n_GetDevices:   .ascii "GetDevices"
n_GetProcessors: .ascii "GetProcessors"
n_GetConsoleDevices: .ascii "GetConsoleDevices"
n_GetKeyboardDevices: .ascii "GetKeyboardDevices"
n_GetClockDevices: .ascii "GetClockDevices"
n_GetStorageDevices: .ascii "GetStorageDevices"
n_GetGraphicsDevices: .ascii "GetGraphicsDevices"
n_GetAudioDevices: .ascii "GetAudioDevices"
n_GetNetworkDevices: .ascii "GetNetworkDevices"
n_Set:          .ascii "Set"
n_First:        .ascii "First"
n_Last:         .ascii "Last"
n_Remove:       .ascii "Remove"
n_GetCapacity:  .ascii "GetCapacity"
n_True:         .ascii "True"
n_False:        .ascii "False"
n_Value:        .ascii "Value"
n_GetKind:      .ascii "GetKind"
n_GetRemovable: .ascii "GetRemovable"
n_GetBlockSize: .ascii "GetBlockSize"
n_ReadBlock:    .ascii "ReadBlock"
n_WriteBlock:   .ascii "WriteBlock"
n_GetReader:    .ascii "GetReader"
n_GetPartitions: .ascii "GetPartitions"
n_GetFileSystem: .ascii "GetFileSystem"
n_Eject:        .ascii "Eject"
n_Ticks:        .ascii "Ticks"
n_GetArguments: .ascii "GetArguments"
n_Open:         .ascii "Open"
n_GetFiles:     .ascii "GetFiles"
n_GetAllFiles:  .ascii "GetAllFiles"
n_GetFolders:   .ascii "GetFolders"
n_GetAllFolders: .ascii "GetAllFolders"
.ltorg
