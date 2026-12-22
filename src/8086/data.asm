; OZone4 - 8086 class descriptors, method tables, names and fixed data.
; This section is copied to the data segment at DS:0000 at startup.

%include "defs.inc"

section .data vstart=0 align=1
data_start:
    dw 0                ; offset 0 is reserved: 0 marks empty class list slot

%macro MENT 3
    dw %1, %2, %3
%endmacro

; ---------------------------------------------------------------
; Class descriptors.
string_class:           dw cn_String, 6, 0, string_imeth, string_smeth, 0, 0
integer16_class:        dw cn_Integer16, 9, 0, integer16_imeth, integer16_smeth, 2, 0
class_class:            dw cn_Class, 5, 0, class_imeth, 0, 0, 0
console_class:          dw cn_Console, 7, 0, 0, console_smeth, 0, 0
error_class:            dw cn_Error, 5, 0, error_imeth, 0, 0, 0
system_class:           dw cn_System, 6, 0, 0, system_smeth, 0, 0
array_class:            dw cn_Array, 5, 0, array_imeth, 0, 0, 0
objectarray_class:      dw cn_ObjectArray, 11, array_class, objectarray_imeth, objectarray_smeth, 0, 0
method_class:           dw cn_Method, 6, 0, method_imeth, 0, 0, 0
list_class:             dw cn_List, 4, array_class, list_imeth, 0, 0, 0
objectlist_class:       dw cn_ObjectList, 10, list_class, objectlist_imeth, objectlist_smeth, 0, 0
boolean_class:          dw cn_Boolean, 7, 0, boolean_imeth, boolean_smeth, 0, 0
bytearray_class:        dw cn_ByteArray, 9, array_class, bytearray_imeth, bytearray_smeth, 0, 0
device_class:           dw cn_Device, 6, 0, device_imeth, 0, 0, 0
storagedevice_class:    dw cn_StorageDevice, 13, device_class, storagedevice_imeth, 0, 0, 0
removablestorage_class: dw cn_RemovableStorage, 16, storagedevice_class, removablestorage_imeth, 0, 0, 0
partition_class:        dw cn_Partition, 9, 0, partition_imeth, 0, 0, 0
filesystem_class:       dw cn_FileSystem, 10, 0, filesystem_imeth, 0, 0, 0
fatfilesystem_class:    dw cn_FatFileSystem, 13, filesystem_class, 0, 0, 0, 0
folder_class:           dw cn_Folder, 6, 0, folder_imeth, 0, 0, 0
file_class:             dw cn_File, 4, 0, file_imeth, file_smeth, 0, 0
null_class:             dw cn_Null, 4, 0, null_imeth, null_smeth, 0, 0
clock_class:            dw cn_Clock, 5, 0, 0, clock_smeth, 0, 0
processor_class:        dw cn_Processor, 9, 0, processor_imeth, 0, 0, 0
graphicsdevice_class:   dw cn_GraphicsDevice, 14, device_class, gfx_imeth, 0, 0, 0
vga_graphicsdevice_class: dw cn_VgaGraphicsDevice, 17, graphicsdevice_class, 0, 0, 0, 0
bochs_graphicsdevice_class: dw cn_BochsGraphicsDevice, 19, graphicsdevice_class, bochs_gfx_imeth, 0, 0, 0
displaymode_class:      dw cn_DisplayMode, 11, 0, displaymode_imeth, 0, 0, 0
renderer_class:         dw cn_Renderer, 8, 0, renderer_imeth, 0, 0, 0
vga_renderer_class:     dw cn_VgaRenderer, 11, renderer_class, 0, 0, 0, 0
consolerenderer_class:  dw cn_ConsoleRenderer, 15, renderer_class, 0, 0, 0, 0
image_class:            dw cn_Image, 5, 0, image_imeth, image_smeth, 0, 0
imagerenderer_class:    dw cn_ImageRenderer, 13, renderer_class, 0, 0, 0, 0
pc8086_consoledevice_class: dw cn_PC8086ConsoleDevice, 19, device_class, 0, 0, 0, 0
pc8086_clockdevice_class:   dw cn_PC8086ClockDevice, 17, device_class, 0, 0, 0, 0
pc8086_keyboarddevice_class: dw cn_PC8086KeyboardDevice, 20, device_class, 0, 0, 0, 0

class_list:
    dw string_class, integer16_class, class_class, console_class
    dw error_class, system_class, array_class, objectarray_class
    dw method_class, list_class, objectlist_class, boolean_class
    dw bytearray_class, device_class, storagedevice_class
    dw removablestorage_class, partition_class, filesystem_class
    dw fatfilesystem_class, folder_class, file_class, null_class
    dw clock_class, processor_class
    dw graphicsdevice_class, vga_graphicsdevice_class, bochs_graphicsdevice_class, displaymode_class
    dw renderer_class, vga_renderer_class, consolerenderer_class
    dw image_class, imagerenderer_class
    dw pc8086_consoledevice_class, pc8086_clockdevice_class, pc8086_keyboarddevice_class
    dw 0

static_devices:
    dw dev_gfx_obj, dev_console_obj, dev_clock_obj, dev_kbd_obj, 0

; ---------------------------------------------------------------
; Method tables.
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
    dw 0, 0, 0
string_smeth:
    MENT n_Create, 6, h_string_create
    dw 0, 0, 0
integer16_imeth:
    MENT n_Add, 3, h_int_add
    MENT n_Subtract, 8, h_int_subtract
    MENT n_Multiply, 8, h_int_multiply
    MENT n_Divide, 6, h_int_divide
    MENT n_Remainder, 9, h_int_remainder
    MENT n_Compare, 7, h_int_compare
    MENT n_ToString, 8, h_int_tostring
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
integer16_smeth:
    MENT n_Create, 6, h_int_create
    dw 0, 0, 0
class_imeth:
    MENT n_GetName, 7, h_class_getname
    MENT n_GetParent, 10, h_class_getparent
    MENT n_GetMethods, 10, h_class_getmethods
    MENT n_GetStaticMethods, 16, h_class_getsmethods
    MENT n_GetSize, 7, h_class_getsize
    MENT n_ToString, 8, h_class_getname
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
console_smeth:
    MENT n_Print, 5, h_console_print
    MENT n_PrintLine, 9, h_console_printline
    MENT n_ReadLine, 8, h_console_readline
    MENT n_GetRenderer, 11, h_console_getrenderer
    dw 0, 0, 0
error_imeth:
    MENT n_GetMessage, 10, h_error_getmessage
    MENT n_ToString, 8, h_error_tostring
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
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
    dw 0, 0, 0
array_imeth:
    MENT n_GetClass, 8, h_get_class
    MENT n_GetSize, 7, h_array_getsize
    MENT n_Get, 3, h_array_get
    MENT n_Set, 3, h_array_set
    MENT n_First, 5, h_array_first
    MENT n_Last, 4, h_array_last
    MENT n_ToString, 8, h_array_tostring
    dw 0, 0, 0
objectarray_imeth:
    dw 0, 0, 0
objectarray_smeth:
    MENT n_Create, 6, h_objectarray_create
    dw 0, 0, 0
method_imeth:
    MENT n_GetName, 7, h_method_getname
    MENT n_GetArguments, 12, h_method_getargs
    MENT n_ToString, 8, h_method_getname
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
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
    dw 0, 0, 0
objectlist_imeth:
    dw 0, 0, 0
objectlist_smeth:
    MENT n_Create, 6, h_list_create
    dw 0, 0, 0
boolean_imeth:
    MENT n_ToString, 8, h_boolean_tostring
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
boolean_smeth:
    MENT n_True, 4, h_boolean_true
    MENT n_False, 5, h_boolean_false
    dw 0, 0, 0
bytearray_imeth:
    MENT n_GetSize, 7, h_bytearray_getsize
    MENT n_Get, 3, h_bytearray_get
    MENT n_Set, 3, h_bytearray_set
    MENT n_First, 5, h_bytearray_first
    MENT n_Last, 4, h_bytearray_last
    MENT n_ToString, 8, h_array_tostring
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
bytearray_smeth:
    MENT n_Create, 6, h_bytearray_create
    dw 0, 0, 0
device_imeth:
    MENT n_GetName, 7, h_device_getname
    MENT n_GetKind, 7, h_device_getkind
    MENT n_ToString, 8, h_device_tostring
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
storagedevice_imeth:
    MENT n_GetRemovable, 12, h_storage_getremovable
    MENT n_GetBlockSize, 12, h_storage_getblocksize
    MENT n_ReadBlock, 9, h_storage_readblock
    MENT n_WriteBlock, 10, h_storage_writeblock
    MENT n_GetReader, 9, h_not_supported
    MENT n_GetPartitions, 13, h_storage_getpartitions
    MENT n_GetFileSystem, 13, h_storage_getfilesystem
    dw 0, 0, 0
removablestorage_imeth:
    MENT n_Eject, 5, h_get_this
    dw 0, 0, 0
partition_imeth:
    MENT n_GetBlockSize, 12, h_storage_getblocksize
    MENT n_ReadBlock, 9, h_storage_readblock
    MENT n_WriteBlock, 10, h_storage_writeblock
    MENT n_GetReader, 9, h_not_supported
    MENT n_GetFileSystem, 13, h_storage_getfilesystem
    dw 0, 0, 0
filesystem_imeth:
    MENT n_GetReader, 9, h_not_supported
    MENT n_GetFiles, 8, h_empty_list
    MENT n_GetAllFiles, 11, h_empty_list
    MENT n_GetFolders, 10, h_empty_list
    MENT n_GetAllFolders, 13, h_empty_list
    MENT n_ToString, 8, h_object_class_tostring
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
folder_imeth:
    MENT n_GetName, 7, h_object_class_tostring
    MENT n_GetFiles, 8, h_empty_list
    MENT n_GetAllFiles, 11, h_empty_list
    MENT n_GetFolders, 10, h_empty_list
    MENT n_GetAllFolders, 13, h_empty_list
    MENT n_ToString, 8, h_object_class_tostring
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
file_imeth:
    MENT n_ToString, 8, h_object_class_tostring
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
file_smeth:
    MENT n_Open, 4, h_not_supported
    dw 0, 0, 0
null_imeth:
    MENT n_ToString, 8, h_null_tostring
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
null_smeth:
    MENT n_Value, 5, h_null_value
    dw 0, 0, 0
clock_smeth:
    MENT n_Ticks, 5, h_clock_ticks
    dw 0, 0, 0
processor_imeth:
    MENT n_GetIndex, 8, h_processor_getindex
    MENT n_ToString, 8, h_processor_tostring
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
gfx_imeth:
    MENT n_Enable, 6, h_gfx_enable
    MENT n_Disable, 7, h_gfx_disable
    MENT n_GetModes, 8, h_gfx_getmodes
    MENT n_SetMode, 7, h_gfx_setmode
    MENT n_Clear, 5, h_gfx_clear
    MENT n_SetPixel, 8, h_gfx_setpixel
    MENT n_GetRenderer, 11, h_gfx_getrenderer
    dw 0, 0, 0
bochs_gfx_imeth:
    MENT n_Enable, 6, h_bochs_enable
    MENT n_GetModes, 8, h_bochs_getmodes
    dw 0, 0, 0
displaymode_imeth:
    MENT n_GetIndex, 8, h_dm_getindex
    MENT n_GetWidth, 8, h_dm_getwidth
    MENT n_GetHeight, 9, h_dm_getheight
    MENT n_GetColorCount, 13, h_dm_getcolors
    MENT n_ToString, 8, h_dm_tostring
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
renderer_imeth:
    MENT n_SetPixel, 8, h_rend_setpixel
    MENT n_DrawLine, 8, h_rend_drawline
    MENT n_DrawHorizontalLine, 18, h_rend_drawhline
    MENT n_DrawVerticalLine, 16, h_rend_drawvline
    MENT n_DrawRectangle, 13, h_rend_drawrect
    MENT n_FillRectangle, 13, h_rend_fillrect
    MENT n_DrawImage, 9, h_rend_drawimage
    MENT n_ToString, 8, h_object_class_tostring
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
image_imeth:
    MENT n_GetWidth, 8, h_image_getwidth
    MENT n_GetHeight, 9, h_image_getheight
    MENT n_GetRenderer, 11, h_image_getrenderer
    MENT n_ToString, 8, h_image_tostring
    MENT n_GetClass, 8, h_get_class
    dw 0, 0, 0
image_smeth:
    MENT n_Create, 6, h_image_create
    dw 0, 0, 0

; ---------------------------------------------------------------
; Class and method names.
cn_String:              db "String"
cn_Integer16:           db "Integer16"
cn_Class:               db "Class"
cn_Console:             db "Console"
cn_Error:               db "Error"
cn_System:              db "System"
cn_Array:               db "Array"
cn_ObjectArray:         db "ObjectArray"
cn_Method:              db "Method"
cn_List:                db "List"
cn_ObjectList:          db "ObjectList"
cn_Boolean:             db "Boolean"
cn_ByteArray:           db "ByteArray"
cn_Device:              db "Device"
cn_StorageDevice:       db "StorageDevice"
cn_RemovableStorage:    db "RemovableStorage"
cn_Partition:           db "Partition"
cn_FileSystem:          db "FileSystem"
cn_FatFileSystem:       db "FatFileSystem"
cn_Folder:              db "Folder"
cn_File:                db "File"
cn_Null:                db "Null"
cn_Clock:               db "Clock"
cn_Processor:           db "Processor"
cn_GraphicsDevice:      db "GraphicsDevice"
cn_VgaGraphicsDevice:   db "VgaGraphicsDevice"
cn_BochsGraphicsDevice: db "BochsGraphicsDevice"
cn_DisplayMode:         db "DisplayMode"
cn_Renderer:            db "Renderer"
cn_VgaRenderer:         db "VgaRenderer"
cn_ConsoleRenderer:     db "ConsoleRenderer"
cn_Image:               db "Image"
cn_ImageRenderer:       db "ImageRenderer"
cn_PC8086ConsoleDevice: db "PC8086ConsoleDevice"
cn_PC8086ClockDevice:   db "PC8086ClockDevice"
cn_PC8086KeyboardDevice: db "PC8086KeyboardDevice"

n_Upper:        db "Upper"
n_Lower:        db "Lower"
n_Reverse:      db "Reverse"
n_Length:       db "Length"
n_Get:          db "Get"
n_Concat:       db "Concat"
n_Compare:      db "Compare"
n_ToString:     db "ToString"
n_GetClass:     db "GetClass"
n_Create:       db "Create"
n_Add:          db "Add"
n_Subtract:     db "Subtract"
n_Multiply:     db "Multiply"
n_Divide:       db "Divide"
n_Remainder:    db "Remainder"
n_GetName:      db "GetName"
n_GetParent:    db "GetParent"
n_GetMethods:   db "GetMethods"
n_GetStaticMethods: db "GetStaticMethods"
n_GetSize:      db "GetSize"
n_Print:        db "Print"
n_PrintLine:    db "PrintLine"
n_ReadLine:     db "ReadLine"
n_GetRenderer:  db "GetRenderer"
n_GetMessage:   db "GetMessage"
n_Shutdown:     db "Shutdown"
n_Reset:        db "Reset"
n_GetPlatform:  db "GetPlatform"
n_GetAvailableMemory: db "GetAvailableMemory"
n_GetDevices:   db "GetDevices"
n_GetProcessors: db "GetProcessors"
n_GetConsoleDevices: db "GetConsoleDevices"
n_GetKeyboardDevices: db "GetKeyboardDevices"
n_GetClockDevices: db "GetClockDevices"
n_GetStorageDevices: db "GetStorageDevices"
n_GetGraphicsDevices: db "GetGraphicsDevices"
n_GetAudioDevices: db "GetAudioDevices"
n_GetNetworkDevices: db "GetNetworkDevices"
n_Set:          db "Set"
n_First:        db "First"
n_Last:         db "Last"
n_Remove:       db "Remove"
n_GetCapacity:  db "GetCapacity"
n_True:         db "True"
n_False:        db "False"
n_Value:        db "Value"
n_GetKind:      db "GetKind"
n_GetRemovable: db "GetRemovable"
n_GetBlockSize: db "GetBlockSize"
n_ReadBlock:    db "ReadBlock"
n_WriteBlock:   db "WriteBlock"
n_GetReader:    db "GetReader"
n_GetPartitions: db "GetPartitions"
n_GetFileSystem: db "GetFileSystem"
n_Eject:        db "Eject"
n_Ticks:        db "Ticks"
n_GetArguments: db "GetArguments"
n_Open:         db "Open"
n_GetFiles:     db "GetFiles"
n_GetAllFiles:  db "GetAllFiles"
n_GetFolders:   db "GetFolders"
n_GetAllFolders: db "GetAllFolders"
n_Enable:       db "Enable"
n_Disable:      db "Disable"
n_GetModes:     db "GetModes"
n_SetMode:      db "SetMode"
n_Clear:        db "Clear"
n_SetPixel:     db "SetPixel"
n_GetIndex:     db "GetIndex"
n_GetWidth:     db "GetWidth"
n_GetHeight:    db "GetHeight"
n_GetColorCount: db "GetColorCount"
n_DrawLine:     db "DrawLine"
n_DrawHorizontalLine: db "DrawHorizontalLine"
n_DrawVerticalLine: db "DrawVerticalLine"
n_DrawRectangle: db "DrawRectangle"
n_FillRectangle: db "FillRectangle"
n_DrawImage:    db "DrawImage"

pdev_console_name:  db "VGA Console"
pdev_console_kind:  db "console"
pdev_clock_name:    db "System Timer"
pdev_clock_kind:    db "clock"
pdev_kbd_name:      db "PS/2 Keyboard"
pdev_kbd_kind:      db "keyboard"
pdev_gfx_name:      db "VGA Graphics"
pdev_gfx_kind:      db "graphics"

; ---------------------------------------------------------------
; Literal strings.
kw_null:        db "null"
kw_true:        db "true"
kw_false:       db "false"
txt_error_prefix: db "error: "
txt_true:       db "true"
txt_false:      db "false"
txt_null:       db "null"
txt_not_supported: db "Not supported on this platform", 0
txt_no_sd:      db "No SD card in slot", 0
txt_no_fs:      db "No file system", 0
txt_platform:   db "8086 PC"
txt_processor_name: db "8086 CPU"
kd_console:     db "console"
kd_keyboard:    db "keyboard"
kd_clock_k:     db "clock"
kd_storage:     db "storage"
kd_graphics:    db "graphics"
kd_audio:       db "audio"
kd_network:     db "network"
txt_gfx_mode_1: db "Graphics mode ", 0
txt_x:          db "x", 0
txt_gfx_mode_3: db " with ", 0
txt_gfx_mode_4: db " colors is not available", 0
txt_img_suffix: db " image", 0
txt_mode_suffix: db " colors", 0
txt_comma_space: db ", ", 0
txt_bochs_unavailable: db "Bochs graphics device is not available", 0

et_arg_missing: db "Argument expected", 0
et_arg_type:    db "Wrong argument type", 0
et_index_range: db "Index out of range", 0
et_divide_zero: db "Divide by zero", 0
et_overflow:    db "Integer16 overflow in ", 0
et_literal_overflow: db "Integer16 overflow in literal", 0
et_syntax:      db "Syntax error", 0
et_too_deep:    db "Expression too deep", 0
et_oom:         db "Out of memory", 0
et_unknown_class: db "Unknown class ", 0
et_no_method:   db " has no function ", 0

; ---------------------------------------------------------------
; Scan-code tables (set 1).
sc_lower:
    db 0x00,0x1B,0x31,0x32,0x33,0x34,0x35,0x36,0x37,0x38,0x39,0x30,0x2D,0x3D,0x7F,0x09
    db 0x71,0x77,0x65,0x72,0x74,0x79,0x75,0x69,0x6F,0x70,0x5B,0x5D,0x0D,0x00,0x61,0x73
    db 0x64,0x66,0x67,0x68,0x6A,0x6B,0x6C,0x3B,0x27,0x60,0x00,0x5C,0x7A,0x78,0x63,0x76
    db 0x62,0x6E,0x6D,0x2C,0x2E,0x2F,0x00,0x2A,0x00,0x20,0x00,0x00,0x00,0x00,0x00,0x00
    times 64 db 0
sc_upper:
    db 0x00,0x1B,0x21,0x40,0x23,0x24,0x25,0x5E,0x26,0x2A,0x28,0x29,0x5F,0x2B,0x7F,0x09
    db 0x51,0x57,0x45,0x52,0x54,0x59,0x55,0x49,0x4F,0x50,0x7B,0x7D,0x0D,0x00,0x41,0x53
    db 0x44,0x46,0x47,0x48,0x4A,0x4B,0x4C,0x3A,0x22,0x7E,0x00,0x7C,0x5A,0x58,0x43,0x56
    db 0x42,0x4E,0x4D,0x3C,0x3E,0x3F,0x00,0x2A,0x00,0x20,0x00,0x00,0x00,0x00,0x00,0x00
    times 64 db 0

; ---------------------------------------------------------------
; VGA register tables.
vga_mode13:
    db 0x63
    db 0x03,0x01,0x0F,0x00,0x0E
    db 0x5F,0x4F,0x50,0x82,0x54,0x80,0xBF,0x1F,0x00,0x41,0x00,0x00,0x00,0x00,0x00,0x00,0x9C,0x0E,0x8F,0x28,0x40,0x96,0xB9,0xA3,0xFF
    db 0x00,0x00,0x00,0x00,0x00,0x40,0x05,0x0F,0xFF
    db 0x00,0x01,0x02,0x03,0x04,0x05,0x06,0x07,0x08,0x09,0x0A,0x0B,0x0C,0x0D,0x0E,0x0F,0x41,0x00,0x0F,0x00,0x00
vga_modeq:
    db 0x63
    db 0x03,0x01,0x0F,0x00,0x0E
    db 0x5F,0x3F,0x40,0x82,0x4A,0x9A,0x23,0xB2,0x00,0x61,0x00,0x00,0x00,0x00,0x00,0x00,0x0A,0xAC,0xFF,0x20,0x40,0x07,0x1A,0xE3,0xFF
    db 0x00,0x00,0x00,0x00,0x00,0x40,0x05,0x0F,0xFF
    db 0x00,0x01,0x02,0x03,0x04,0x05,0x06,0x07,0x08,0x09,0x0A,0x0B,0x0C,0x0D,0x0E,0x0F,0x41,0x00,0x0F,0x00,0x00
vga_mode12:
    db 0xE3
    db 0x03,0x01,0x0F,0x00,0x06
    db 0x5F,0x4F,0x50,0x82,0x54,0x80,0x0B,0x3E,0x00,0x40,0x00,0x00,0x00,0x00,0x00,0x00,0xEA,0x8C,0xDF,0x28,0x00,0xE7,0x04,0xE3,0xFF
    db 0x00,0x00,0x00,0x00,0x00,0x00,0x05,0x0F,0xFF
    db 0x00,0x01,0x02,0x03,0x04,0x05,0x14,0x07,0x38,0x39,0x3A,0x3B,0x3C,0x3D,0x3E,0x3F,0x01,0x00,0x0F,0x00,0x00
vga_mode3:
    db 0x67
    db 0x03,0x00,0x03,0x00,0x02
    db 0x5F,0x4F,0x50,0x82,0x55,0x81,0xBF,0x1F,0x00,0x4F,0x0D,0x0E,0x00,0x00,0x00,0x01,0x9C,0x8E,0x8F,0x28,0x1F,0x96,0xB9,0xA3,0xFF
    db 0x00,0x00,0x00,0x00,0x00,0x10,0x0E,0x0F,0xFF
    db 0x00,0x01,0x02,0x03,0x04,0x05,0x14,0x07,0x38,0x39,0x3A,0x3B,0x3C,0x3D,0x3E,0x3F,0x0C,0x00,0x0F,0x08,0x00

; ---------------------------------------------------------------
; Variables and writable buffers (zeroed at startup).
data_init_end:
data_size equ data_init_end - data_start

align 2
cell_heap:      resw 1
data_heap:      resw 1
parse_ptr:      resw 1
eval_depth:     resw 1
msg_len:        resw 1
cur_m_name:     resw 1
cur_m_len:      resw 1
null_obj:       resw 1
bool_true_obj:  resw 1
bool_false_obj: resw 1
h_this:         resw 1
h_argc:         resw 1
h_args:         resw 1
line_len:       resw 1
hist_count:     resw 1
hist_sel:       resw 1
c_tab_len:      resw 1
c_tab_pos:      resw 1
m_tab_len:      resw 1
m_tab_plen:     resw 1
m_tab_dot:      resw 1
m_tab_mode:     resw 1
m_tab_cls:      resw 1
m_tab_pos:      resw 1

dev_console_obj:            resw 1
dev_clock_obj:              resw 1
dev_kbd_obj:                resw 1
dev_gfx_obj:                resw 1
dev_console_renderer_obj:   resw 1
dev_gfx_renderer_obj:       resw 1

con_x:          resw 1
con_y:          resw 1
shift_state:    resw 1
ps2_ext:        resw 1
gfx_mode:       resw 1
in_count:       resw 1
in_head:        resw 1
in_tail:        resw 1
tmp0:           resw 1
tmp1:           resw 1
tmp2:           resw 1
tmp3:           resw 1
tmp4:           resw 1
tmp5:           resw 1
tmp6:           resw 1
tmp7:           resw 1
tmp8:           resw 1
tmp9:           resw 1

msg_buf:        resb 256
num_buf:        resb 32
readline_buf:   resb 128
line_buf:       resb 128
hist_buf:       resb 8*128
in_buf:         resb 64
text_cells:     resb 80*25
vga_palette:    resb 768
font_backup:    resb 8192

data_end:
data_total_size equ data_end - data_start
