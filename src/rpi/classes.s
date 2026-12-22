@ OZone4 - Raspberry Pi core class descriptors, method tables and names.

.syntax unified
.arm

.equ OBJ_CLASS,     0
.equ OBJ_DATA,      4
.equ OBJ_LEN,       8
.equ OBJ_AUX,       12
.equ CD_NAME,       0
.equ CD_NAMELEN,    4
.equ CD_PARENT,     8
.equ CD_IMETH,      12
.equ CD_SMETH,      16
.equ CD_SIZE,       20
.equ CD_OBJ,        24
.equ CD_TOTAL,      32
.equ ME_NAME,       0
.equ ME_LEN,        4
.equ ME_FUNC,       8
.equ ME_SIZE,       12

.macro MENT name, len, fn
        .word   \name
        .word   \len
        .word   \fn
.endm

.section .text
.global classes_initialize, build_device_list
.global make_usb_device_obj, make_method_obj, make_processor_obj
.global dev_console_obj, dev_clock_obj, dev_storage_obj
.global dev_gfx_obj, dev_usbctrl_obj, dev_console_renderer_obj
.global dev_gfx_renderer_obj

classes_initialize:
        push    {r4-r6, lr}
        ldr     r4, =class_list
1:      ldr     r5, [r4], #4
        cmp     r5, #0
        beq     2f
        ldr     r0, =class_class
        mov     r1, r5
        mov     r2, #CD_TOTAL
        bl      make_object_span
        str     r0, [r5, #CD_OBJ]
        b       1b
2:      @ null object
        ldr     r0, =null_class
        bl      obj_new
        ldr     r1, =null_obj
        str     r0, [r1]
        @ true and false objects
        ldr     r0, =boolean_class
        bl      obj_new
        mov     r1, #1
        str     r1, [r0, #OBJ_AUX]
        ldr     r1, =bool_true_obj
        str     r0, [r1]
        ldr     r0, =boolean_class
        bl      obj_new
        mov     r1, #0
        str     r1, [r0, #OBJ_AUX]
        ldr     r1, =bool_false_obj
        str     r0, [r1]
        pop     {r4-r6, pc}
.ltorg

@ r0 = index.  Returns r0 = new Processor object.
make_processor_obj:
        push    {r4-r6, lr}
        mov     r4, r0
        mov     r0, #8
        bl      data_alloc
        str     r4, [r0]
        mov     r1, r0
        mov     r2, #8
        ldr     r0, =processor_class
        bl      make_object_span
        pop     {r4-r6, pc}
.ltorg

@ r0 = method table entry.  Returns r0 = Method object.
make_method_obj:
        push    {r4, lr}
        mov     r4, r0
        ldr     r0, =method_class
        mov     r1, r4
        mov     r2, #ME_SIZE
        bl      make_object_span
        pop     {r4, pc}

@ r0 = pointer to a 128-byte usb_entries entry.  Returns r0 = Device object.
@ Entry fields: present 0, kind 4, product length 44, product buffer 48.
make_usb_device_obj:
        push    {r4-r8, lr}
        mov     r4, r0
        @ Choose class and default name/kind.
        ldr     r5, [r4, #4]            @ kind
        cmp     r5, #1
        beq     mu_kbd
        cmp     r5, #2
        beq     mu_hub
        ldr     r6, =usb_device_class
        ldr     r7, =nm_usb_device
        mov     r8, #10                 @ "USB Device"
        ldr     r2, =kd_usb
        mov     r3, #3
        b       mu_build
mu_kbd:
        ldr     r6, =usb_keyboard_class
        ldr     r7, =nm_usb_keyboard
        mov     r8, #12                 @ "USB Keyboard"
        ldr     r2, =kd_keyboard
        mov     r3, #8
        b       mu_build
mu_hub:
        ldr     r6, =usb_hub_class
        ldr     r7, =nm_usb_hub
        mov     r8, #7                  @ "USB Hub"
        ldr     r2, =kd_usb
        mov     r3, #3
mu_build:
        @ Use the product string when the device returned one.
        ldr     r0, [r4, #44]
        cmp     r0, #0
        beq     1f
        add     r7, r4, #48
        mov     r8, r0
1:      push    {r2-r3}                 @ kind ptr/len
        mov     r0, #16
        bl      data_alloc
        mov     r1, r0
        str     r7, [r1, #0]            @ name ptr
        str     r8, [r1, #4]            @ name len
        pop     {r2-r3}
        str     r2, [r1, #8]            @ kind ptr
        str     r3, [r1, #12]           @ kind len
        mov     r0, r6
        mov     r2, #16
        bl      make_object_span
        pop     {r4-r8, pc}
.ltorg

@ r0 = kind ptr or 0 for all, r1 = kind len.  Returns ObjectList of devices.
build_device_list:
        push    {r4-r11, lr}
        mov     r4, r0                  @ filter
        mov     r5, r1
        mov     r0, #8
        bl      make_list
        mov     r6, r0                  @ result list
        @ Static device objects: console, clock, storage, graphics, USB controller.
        ldr     r7, =static_devices
1:      ldr     r8, [r7], #4
        cmp     r8, #0
        beq     2f
        ldr     r8, [r8]                @ table holds address of object pointer
        cmp     r8, #0
        beq     1b
        mov     r0, r8
        mov     r1, r4
        mov     r2, r5
        bl      device_matches_filter
        cmp     r0, #0
        beq     1b
        mov     r0, r6
        mov     r1, r8
        bl      list_add
        b       1b
2:      @ USB devices attached to the root port.
        ldr     r0, =usb_device_count
        ldr     r7, [r0]
        cmp     r7, #0
        beq     5f
        ldr     r8, =usb_entries
        mov     r9, #0
3:      cmp     r9, r7
        bhs     5f
        ldr     r10, [r8, #0]           @ present
        cmp     r10, #0
        beq     4f
        ldr     r10, [r8, #4]           @ skip network entries (static device)
        cmp     r10, #3
        beq     4f
        mov     r0, r8
        mov     r1, r4
        mov     r2, r5
        bl      usb_entry_matches_filter
        cmp     r0, #0
        beq     4f
        mov     r0, r8
        bl      make_usb_device_obj
        mov     r11, r0
        mov     r0, r6
        mov     r1, r11
        bl      list_add
4:      add     r8, r8, #128
        add     r9, r9, #1
        b       3b
5:      mov     r0, r6
        pop     {r4-r11, pc}
.ltorg

@ r0 = device object, r1 = filter ptr or 0, r2 = filter len.
@ Returns r0 = 1 on match.
device_matches_filter:
        cmp     r1, #0
        moveq   r0, #1
        bxeq    lr
        ldr     r3, [r0, #OBJ_DATA]
        ldr     r12, [r3, #12]          @ kind len
        cmp     r12, r2
        bne     1f
        ldr     r0, [r3, #8]            @ kind ptr@ r1 = filter ptr
        mov     r2, r12
        b       bytes_equal
1:      mov     r0, #0
        bx      lr

@ r0 = usb entry, r1 = filter ptr or 0, r2 = filter len.
usb_entry_matches_filter:
        cmp     r1, #0
        moveq   r0, #1
        bxeq    lr
        ldr     r3, [r0, #4]            @ kind
        cmp     r3, #1
        bne     1f
        ldr     r0, =kd_keyboard
        mov     r12, #8
        b       2f
1:      ldr     r0, =kd_usb
        mov     r12, #3
2:      cmp     r12, r2
        bne     3f
        mov     r2, r12
        b       bytes_equal
3:      mov     r0, #0
        bx      lr

@ r0 = a, r1 = b, r2 = len.  Returns r0 = 1 when equal.
bytes_equal:
        push    {r4, lr}
        mov     r3, #0
1:      cmp     r3, r2
        bhs     2f
        ldrb    r12, [r0, r3]
        ldrb    r4, [r1, r3]
        cmp     r12, r4
        bne     3f
        add     r3, r3, #1
        b       1b
2:      mov     r0, #1
        pop     {r4, pc}
3:      mov     r0, #0
        pop     {r4, pc}
.ltorg

@ ---------------------------------------------------------------
@ Class descriptors.  CD_OBJ is filled at startup.
.section .data
.balign 4
.global string_class, integer16_class, class_class, console_class, error_class
.global system_class, array_class, objectarray_class, method_class
.global list_class, objectlist_class, boolean_class, bytearray_class
.global device_class, storagedevice_class, removablestorage_class
.global partition_class, filesystem_class, fatfilesystem_class
.global folder_class, file_class, null_class, clock_class, processor_class
.global dev_console_obj, dev_clock_obj, dev_storage_obj
.global dev_gfx_obj, dev_usbctrl_obj
.global dev_console_renderer_obj, dev_gfx_renderer_obj
.global dev_net_obj

string_class:
        .word   cn_String, 6, 0, string_imeth, string_smeth, 0, 0, 0
integer16_class:
        .word   cn_Integer16, 9, 0, integer16_imeth, integer16_smeth, 4, 0, 0
class_class:
        .word   cn_Class, 5, 0, class_imeth, 0, 0, 0, 0
console_class:
        .word   cn_Console, 7, 0, 0, console_smeth, 0, 0, 0
error_class:
        .word   cn_Error, 5, 0, error_imeth, 0, 0, 0, 0
system_class:
        .word   cn_System, 6, 0, 0, system_smeth, 0, 0, 0
array_class:
        .word   cn_Array, 5, 0, array_imeth, 0, 0, 0, 0
objectarray_class:
        .word   cn_ObjectArray, 11, array_class, objectarray_imeth, objectarray_smeth, 0, 0, 0
method_class:
        .word   cn_Method, 6, 0, method_imeth, 0, 0, 0, 0
list_class:
        .word   cn_List, 4, array_class, list_imeth, 0, 0, 0, 0
objectlist_class:
        .word   cn_ObjectList, 10, list_class, objectlist_imeth, objectlist_smeth, 0, 0, 0
boolean_class:
        .word   cn_Boolean, 7, 0, boolean_imeth, boolean_smeth, 0, 0, 0
bytearray_class:
        .word   cn_ByteArray, 9, array_class, bytearray_imeth, bytearray_smeth, 0, 0, 0
device_class:
        .word   cn_Device, 6, 0, device_imeth, 0, 0, 0, 0
storagedevice_class:
        .word   cn_StorageDevice, 13, device_class, storagedevice_imeth, 0, 0, 0, 0
removablestorage_class:
        .word   cn_RemovableStorage, 16, storagedevice_class, removablestorage_imeth, 0, 0, 0, 0
partition_class:
        .word   cn_Partition, 9, 0, partition_imeth, 0, 0, 0, 0
filesystem_class:
        .word   cn_FileSystem, 10, 0, filesystem_imeth, 0, 0, 0, 0
fatfilesystem_class:
        .word   cn_FatFileSystem, 13, filesystem_class, 0, 0, 0, 0, 0
folder_class:
        .word   cn_Folder, 6, 0, folder_imeth, 0, 0, 0, 0
file_class:
        .word   cn_File, 4, 0, file_imeth, file_smeth, 0, 0, 0
null_class:
        .word   cn_Null, 4, 0, null_imeth, null_smeth, 0, 0, 0
clock_class:
        .word   cn_Clock, 5, 0, 0, clock_smeth, 0, 0, 0
processor_class:
        .word   cn_Processor, 9, 0, processor_imeth, 0, 0, 0, 0

.section .rodata
.balign 4
.global class_list
class_list:
        .word string_class, integer16_class, class_class, console_class
        .word error_class, system_class, array_class, objectarray_class
        .word method_class, list_class, objectlist_class, boolean_class
        .word bytearray_class, device_class, storagedevice_class
        .word removablestorage_class, partition_class, filesystem_class
        .word fatfilesystem_class, folder_class, file_class, null_class
        .word clock_class, processor_class
        .word graphicsdevice_class, rpi_graphicsdevice_class, displaymode_class
        .word renderer_class, rpi_renderer_class, consolerenderer_class
        .word image_class, imagerenderer_class
        .word rpi_consoledevice_class, rpi_clockdevice_class
        .word rpi_storagedevice_class, rpi_usbcontroller_class
        .word usb_device_class, usb_keyboard_class, usb_hub_class
        .word networkdevice_class, usbnetworkdevice_class, network_class
        .word networkconnection_class, internetconnection_class
        .word internetpacket_class, tcppacket_class, udppacket_class
        .word ipaddress_class, macaddress_class
        .word 0

static_devices:
        .word dev_gfx_obj, dev_console_obj, dev_clock_obj
        .word dev_storage_obj, dev_usbctrl_obj, dev_net_obj, 0

@ ---------------------------------------------------------------
@ Method tables.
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
        .word 0, 0, 0
string_smeth:
        MENT n_Create, 6, h_string_create
        .word 0, 0, 0
integer16_imeth:
        MENT n_Add, 3, h_int_add
        MENT n_Subtract, 8, h_int_subtract
        MENT n_Multiply, 8, h_int_multiply
        MENT n_Divide, 6, h_int_divide
        MENT n_Remainder, 9, h_int_remainder
        MENT n_Compare, 7, h_int_compare
        MENT n_ToString, 8, h_int_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
integer16_smeth:
        MENT n_Create, 6, h_int_create
        .word 0, 0, 0
class_imeth:
        MENT n_GetName, 7, h_class_getname
        MENT n_GetParent, 10, h_class_getparent
        MENT n_GetMethods, 10, h_class_getmethods
        MENT n_GetStaticMethods, 16, h_class_getsmethods
        MENT n_GetSize, 7, h_class_getsize
        MENT n_ToString, 8, h_class_getname
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
console_smeth:
        MENT n_Print, 5, h_console_print
        MENT n_PrintLine, 9, h_console_printline
        MENT n_ReadLine, 8, h_console_readline
        MENT n_GetRenderer, 11, h_console_getrenderer
        .word 0, 0, 0
error_imeth:
        MENT n_GetMessage, 10, h_error_getmessage
        MENT n_ToString, 8, h_error_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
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
        .word 0, 0, 0
array_imeth:
        MENT n_GetClass, 8, h_get_class
        MENT n_GetSize, 7, h_array_getsize
        MENT n_Get, 3, h_array_get
        MENT n_Set, 3, h_array_set
        MENT n_First, 5, h_array_first
        MENT n_Last, 4, h_array_last
        MENT n_ToString, 8, h_array_tostring
        .word 0, 0, 0
objectarray_imeth:
        .word 0, 0, 0
objectarray_smeth:
        MENT n_Create, 6, h_objectarray_create
        .word 0, 0, 0
method_imeth:
        MENT n_GetName, 7, h_method_getname
        MENT n_GetArguments, 12, h_method_getargs
        MENT n_ToString, 8, h_method_getname
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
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
        .word 0, 0, 0
objectlist_imeth:
        .word 0, 0, 0
objectlist_smeth:
        MENT n_Create, 6, h_list_create
        .word 0, 0, 0
boolean_imeth:
        MENT n_ToString, 8, h_boolean_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
boolean_smeth:
        MENT n_True, 4, h_boolean_true
        MENT n_False, 5, h_boolean_false
        .word 0, 0, 0
bytearray_imeth:
        MENT n_GetSize, 7, h_bytearray_getsize
        MENT n_Get, 3, h_bytearray_get
        MENT n_Set, 3, h_bytearray_set
        MENT n_First, 5, h_bytearray_first
        MENT n_Last, 4, h_bytearray_last
        MENT n_ToString, 8, h_array_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
bytearray_smeth:
        MENT n_Create, 6, h_bytearray_create
        .word 0, 0, 0
device_imeth:
        MENT n_GetName, 7, h_device_getname
        MENT n_GetKind, 7, h_device_getkind
        MENT n_ToString, 8, h_device_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
storagedevice_imeth:
        MENT n_GetRemovable, 12, h_storage_getremovable
        MENT n_GetBlockSize, 12, h_storage_getblocksize
        MENT n_ReadBlock, 9, h_storage_readblock
        MENT n_WriteBlock, 10, h_storage_writeblock
        MENT n_GetReader, 9, h_not_supported
        MENT n_GetPartitions, 13, h_storage_getpartitions
        MENT n_GetFileSystem, 13, h_storage_getfilesystem
        .word 0, 0, 0
removablestorage_imeth:
        MENT n_Eject, 5, h_get_this
        .word 0, 0, 0
partition_imeth:
        MENT n_GetBlockSize, 12, h_storage_getblocksize
        MENT n_ReadBlock, 9, h_storage_readblock
        MENT n_WriteBlock, 10, h_storage_writeblock
        MENT n_GetReader, 9, h_not_supported
        MENT n_GetFileSystem, 13, h_storage_getfilesystem
        .word 0, 0, 0
filesystem_imeth:
        MENT n_GetReader, 9, h_not_supported
        MENT n_GetFiles, 8, h_empty_list
        MENT n_GetAllFiles, 11, h_empty_list
        MENT n_GetFolders, 10, h_empty_list
        MENT n_GetAllFolders, 13, h_empty_list
        MENT n_ToString, 8, h_object_class_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
folder_imeth:
        MENT n_GetName, 7, h_object_class_tostring
        MENT n_GetFiles, 8, h_empty_list
        MENT n_GetAllFiles, 11, h_empty_list
        MENT n_GetFolders, 10, h_empty_list
        MENT n_GetAllFolders, 13, h_empty_list
        MENT n_ToString, 8, h_object_class_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
file_imeth:
        MENT n_ToString, 8, h_object_class_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
file_smeth:
        MENT n_Open, 4, h_not_supported
        .word 0, 0, 0
null_imeth:
        MENT n_ToString, 8, h_null_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
null_smeth:
        MENT n_Value, 5, h_null_value
        .word 0, 0, 0
clock_smeth:
        MENT n_Ticks, 5, h_clock_ticks
        .word 0, 0, 0
processor_imeth:
        MENT n_GetIndex, 8, h_processor_getindex
        MENT n_ToString, 8, h_processor_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0

@ ---------------------------------------------------------------
@ Class and method names.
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
.section .bss
.balign 4
dev_console_obj:        .skip 4
dev_clock_obj:          .skip 4
dev_storage_obj:        .skip 4
dev_gfx_obj:            .skip 4
dev_usbctrl_obj:        .skip 4
dev_console_renderer_obj: .skip 4
dev_gfx_renderer_obj:   .skip 4
dev_net_obj:            .skip 4
.section .rodata
.balign 4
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
