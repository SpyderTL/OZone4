; OZone4 - x86 (32-bit) class descriptors, method tables, names and devices.

%include "defs.inc"

%macro MENT 3
    dd %1
    dd %2
    dd %3
%endmacro


; Create Class objects for all class descriptors and the fixed objects.
classes_initialize:
    PROLOG
    mov esi, class_list
.loop:
    mov ebx, [esi]
    test ebx, ebx
    jz .done
    add esi, 4
    mov eax, class_class
    mov edx, ebx
    mov ecx, CD_TOTAL
    call make_object_span
    mov [ebx + CD_OBJ], eax
    jmp .loop
.done:
    mov eax, null_class
    call obj_new
    mov [null_obj], eax
    mov eax, boolean_class
    call obj_new
    mov dword [eax + OBJ_AUX], 1
    mov [bool_true_obj], eax
    mov eax, boolean_class
    call obj_new
    mov dword [eax + OBJ_AUX], 0
    mov [bool_false_obj], eax
    EPILOG

; eax = method table entry.  Returns eax = Method object.
make_method_obj:
    mov edx, eax
    mov eax, method_class
    mov ecx, ME_SIZE
    jmp make_object_span

; eax = index.  Returns eax = new Processor object.
make_processor_obj:
    PROLOG
    mov esi, eax
    mov eax, 4
    call data_alloc
    mov [eax], esi
    mov edx, eax
    mov eax, processor_class
    mov ecx, 4
    call make_object_span
    EPILOG

; eax = class, edx = name ptr, ecx = name len, ebx = kind ptr, esi = kind len.
make_device32:
    PROLOG
    push ecx                ; name len
    push ebx                ; kind ptr
    push esi                ; kind len
    mov edi, eax            ; class
    mov esi, edx            ; name ptr
    mov eax, 16
    call data_alloc
    mov [eax + 0], esi
    pop edx                 ; kind len
    mov [eax + 12], edx
    pop edx                 ; kind ptr
    mov [eax + 8], edx
    pop edx                 ; name len
    mov [eax + 4], edx
    mov edx, eax
    mov eax, edi
    mov ecx, 16
    call make_object_span
    EPILOG

; eax = kind ptr or 0 for all, edx = kind len.  Returns ObjectList of devices.
build_device_list:
    PROLOG
    sub esp, 8
    mov [esp], eax          ; filter ptr
    mov [esp + 4], edx      ; filter len
    mov eax, 8
    call make_list
    mov ebp, eax            ; list
    mov ebx, static_devices
.loop:
    mov edi, [ebx]
    add ebx, 4
    test edi, edi
    jz .done
    mov edi, [edi]
    test edi, edi
    jz .loop
    mov eax, edi
    mov edx, [esp]
    mov ecx, [esp + 4]
    call device_matches_filter
    test eax, eax
    jz .loop
    mov eax, ebp
    mov edx, edi
    call list_add
    jmp .loop
.done:
    mov eax, ebp
    add esp, 8
    EPILOG

; eax = device object, edx = filter ptr or 0, ecx = filter len.
; Returns eax = 1 on match.
device_matches_filter:
    test edx, edx
    jnz .check
    mov eax, 1
    ret
.check:
    PROLOG
    mov esi, [eax + OBJ_DATA]
    mov eax, [esi + 12]     ; kind len
    cmp eax, ecx
    jne .no
    mov edi, edx            ; filter
    mov eax, [esi + 8]      ; kind ptr
    mov edx, edi
    mov ecx, [esi + 12]
    call mem_eq
    EPILOG
.no:
    xor eax, eax
    EPILOG

; Device objects of the x86 PC.
platform_devices_init:
    PROLOG
    mov eax, x86_consoledevice_class
    mov edx, pdev_console_name
    mov ecx, 11
    mov ebx, pdev_console_kind
    mov esi, 7
    call make_device32
    mov [dev_console_obj], eax

    mov eax, x86_clockdevice_class
    mov edx, pdev_clock_name
    mov ecx, 12
    mov ebx, pdev_clock_kind
    mov esi, 5
    call make_device32
    mov [dev_clock_obj], eax

    mov eax, x86_keyboarddevice_class
    mov edx, pdev_kbd_name
    mov ecx, 13
    mov ebx, pdev_kbd_kind
    mov esi, 8
    call make_device32
    mov [dev_kbd_obj], eax

    mov eax, vga_graphicsdevice_class
    mov edx, pdev_gfx_name
    mov ecx, 12
    mov ebx, pdev_gfx_kind
    mov esi, 8
    call make_device32
    mov [dev_gfx_obj], eax

    mov eax, bochs_graphicsdevice_class
    mov edx, pdev_bochs_gfx_name
    mov ecx, 14
    mov ebx, pdev_bochs_gfx_kind
    mov esi, 8
    call make_device32
    mov [dev_bochs_gfx_obj], eax

    mov eax, vga_renderer_class
    call obj_new
    mov [dev_gfx_renderer_obj], eax

    mov eax, consolerenderer_class
    call obj_new
    mov [dev_console_renderer_obj], eax
    EPILOG

align 8
string_class:           dd cn_String, 6, 0, string_imeth, string_smeth, 0, 0
integer16_class:        dd cn_Integer16, 9, 0, integer16_imeth, integer16_smeth, 4, 0
class_class:            dd cn_Class, 5, 0, class_imeth, 0, 0, 0
console_class:          dd cn_Console, 7, 0, 0, console_smeth, 0, 0
error_class:            dd cn_Error, 5, 0, error_imeth, 0, 0, 0
system_class:           dd cn_System, 6, 0, 0, system_smeth, 0, 0
array_class:            dd cn_Array, 5, 0, array_imeth, 0, 0, 0
objectarray_class:      dd cn_ObjectArray, 11, array_class, objectarray_imeth, objectarray_smeth, 0, 0
method_class:           dd cn_Method, 6, 0, method_imeth, 0, 0, 0
list_class:             dd cn_List, 4, array_class, list_imeth, 0, 0, 0
objectlist_class:       dd cn_ObjectList, 10, list_class, objectlist_imeth, objectlist_smeth, 0, 0
boolean_class:          dd cn_Boolean, 7, 0, boolean_imeth, boolean_smeth, 0, 0
bytearray_class:        dd cn_ByteArray, 9, array_class, bytearray_imeth, bytearray_smeth, 0, 0
device_class:           dd cn_Device, 6, 0, device_imeth, 0, 0, 0
storagedevice_class:    dd cn_StorageDevice, 13, device_class, storagedevice_imeth, 0, 0, 0
removablestorage_class: dd cn_RemovableStorage, 16, storagedevice_class, removablestorage_imeth, 0, 0, 0
partition_class:        dd cn_Partition, 9, 0, partition_imeth, 0, 0, 0
filesystem_class:       dd cn_FileSystem, 10, 0, filesystem_imeth, 0, 0, 0
fatfilesystem_class:    dd cn_FatFileSystem, 13, filesystem_class, 0, 0, 0, 0
folder_class:           dd cn_Folder, 6, 0, folder_imeth, 0, 0, 0
file_class:             dd cn_File, 4, 0, file_imeth, file_smeth, 0, 0
null_class:             dd cn_Null, 4, 0, null_imeth, null_smeth, 0, 0
clock_class:            dd cn_Clock, 5, 0, 0, clock_smeth, 0, 0
processor_class:        dd cn_Processor, 9, 0, processor_imeth, 0, 0, 0
graphicsdevice_class:   dd cn_GraphicsDevice, 14, device_class, gfx_imeth, 0, 0, 0
vga_graphicsdevice_class: dd cn_VgaGraphicsDevice, 17, graphicsdevice_class, 0, 0, 0, 0
bochs_graphicsdevice_class: dd cn_BochsGraphicsDevice, 19, graphicsdevice_class, bochs_gfx_imeth, 0, 0, 0
displaymode_class:      dd cn_DisplayMode, 11, 0, displaymode_imeth, 0, 0, 0
renderer_class:         dd cn_Renderer, 8, 0, renderer_imeth, 0, 0, 0
vga_renderer_class:     dd cn_VgaRenderer, 11, renderer_class, 0, 0, 0, 0
consolerenderer_class:  dd cn_ConsoleRenderer, 15, renderer_class, 0, 0, 0, 0
image_class:            dd cn_Image, 5, 0, image_imeth, image_smeth, 0, 0
imagerenderer_class:    dd cn_ImageRenderer, 13, renderer_class, 0, 0, 0, 0
x86_consoledevice_class: dd cn_X86ConsoleDevice, 16, device_class, 0, 0, 0, 0
x86_clockdevice_class:   dd cn_X86ClockDevice, 14, device_class, 0, 0, 0, 0
x86_keyboarddevice_class: dd cn_X86KeyboardDevice, 17, device_class, 0, 0, 0, 0

class_list:
    dd string_class, integer16_class, class_class, console_class
    dd error_class, system_class, array_class, objectarray_class
    dd method_class, list_class, objectlist_class, boolean_class
    dd bytearray_class, device_class, storagedevice_class
    dd removablestorage_class, partition_class, filesystem_class
    dd fatfilesystem_class, folder_class, file_class, null_class
    dd clock_class, processor_class
    dd graphicsdevice_class, vga_graphicsdevice_class, bochs_graphicsdevice_class, displaymode_class
    dd renderer_class, vga_renderer_class, consolerenderer_class
    dd image_class, imagerenderer_class
    dd x86_consoledevice_class, x86_clockdevice_class, x86_keyboarddevice_class
    dd 0

static_devices:
    dd dev_gfx_obj, dev_bochs_gfx_obj, dev_console_obj, dev_clock_obj, dev_kbd_obj, 0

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
    dd 0, 0, 0
string_smeth:
    MENT n_Create, 6, h_string_create
    dd 0, 0, 0
integer16_imeth:
    MENT n_Add, 3, h_int_add
    MENT n_Subtract, 8, h_int_subtract
    MENT n_Multiply, 8, h_int_multiply
    MENT n_Divide, 6, h_int_divide
    MENT n_Remainder, 9, h_int_remainder
    MENT n_Compare, 7, h_int_compare
    MENT n_ToString, 8, h_int_tostring
    MENT n_GetClass, 8, h_get_class
    dd 0, 0, 0
integer16_smeth:
    MENT n_Create, 6, h_int_create
    dd 0, 0, 0
class_imeth:
    MENT n_GetName, 7, h_class_getname
    MENT n_GetParent, 10, h_class_getparent
    MENT n_GetMethods, 10, h_class_getmethods
    MENT n_GetStaticMethods, 16, h_class_getsmethods
    MENT n_GetSize, 7, h_class_getsize
    MENT n_ToString, 8, h_class_getname
    MENT n_GetClass, 8, h_get_class
    dd 0, 0, 0
console_smeth:
    MENT n_Print, 5, h_console_print
    MENT n_PrintLine, 9, h_console_printline
    MENT n_ReadLine, 8, h_console_readline
    MENT n_GetRenderer, 11, h_console_getrenderer
    dd 0, 0, 0
error_imeth:
    MENT n_GetMessage, 10, h_error_getmessage
    MENT n_ToString, 8, h_error_tostring
    MENT n_GetClass, 8, h_get_class
    dd 0, 0, 0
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
    dd 0, 0, 0
array_imeth:
    MENT n_GetClass, 8, h_get_class
    MENT n_GetSize, 7, h_array_getsize
    MENT n_Get, 3, h_array_get
    MENT n_Set, 3, h_array_set
    MENT n_First, 5, h_array_first
    MENT n_Last, 4, h_array_last
    MENT n_ToString, 8, h_array_tostring
    dd 0, 0, 0
objectarray_imeth:
    dd 0, 0, 0
objectarray_smeth:
    MENT n_Create, 6, h_objectarray_create
    dd 0, 0, 0
method_imeth:
    MENT n_GetName, 7, h_method_getname
    MENT n_GetArguments, 12, h_method_getargs
    MENT n_ToString, 8, h_method_getname
    MENT n_GetClass, 8, h_get_class
    dd 0, 0, 0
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
    dd 0, 0, 0
objectlist_imeth:
    dd 0, 0, 0
objectlist_smeth:
    MENT n_Create, 6, h_list_create
    dd 0, 0, 0
boolean_imeth:
    MENT n_ToString, 8, h_boolean_tostring
    MENT n_GetClass, 8, h_get_class
    dd 0, 0, 0
boolean_smeth:
    MENT n_True, 4, h_boolean_true
    MENT n_False, 5, h_boolean_false
    dd 0, 0, 0
bytearray_imeth:
    MENT n_GetSize, 7, h_bytearray_getsize
    MENT n_Get, 3, h_bytearray_get
    MENT n_Set, 3, h_bytearray_set
    MENT n_First, 5, h_bytearray_first
    MENT n_Last, 4, h_bytearray_last
    MENT n_ToString, 8, h_array_tostring
    MENT n_GetClass, 8, h_get_class
    dd 0, 0, 0
bytearray_smeth:
    MENT n_Create, 6, h_bytearray_create
    dd 0, 0, 0
device_imeth:
    MENT n_GetName, 7, h_device_getname
    MENT n_GetKind, 7, h_device_getkind
    MENT n_ToString, 8, h_device_tostring
    MENT n_GetClass, 8, h_get_class
    dd 0, 0, 0
storagedevice_imeth:
    MENT n_GetRemovable, 12, h_storage_getremovable
    MENT n_GetBlockSize, 12, h_storage_getblocksize
    MENT n_ReadBlock, 9, h_storage_readblock
    MENT n_WriteBlock, 10, h_storage_writeblock
    MENT n_GetReader, 9, h_not_supported
    MENT n_GetPartitions, 13, h_storage_getpartitions
    MENT n_GetFileSystem, 13, h_storage_getfilesystem
    dd 0, 0, 0
removablestorage_imeth:
    MENT n_Eject, 5, h_get_this
    dd 0, 0, 0
partition_imeth:
    MENT n_GetBlockSize, 12, h_storage_getblocksize
    MENT n_ReadBlock, 9, h_storage_readblock
    MENT n_WriteBlock, 10, h_storage_writeblock
    MENT n_GetReader, 9, h_not_supported
    MENT n_GetFileSystem, 13, h_storage_getfilesystem
    dd 0, 0, 0
filesystem_imeth:
    MENT n_GetReader, 9, h_not_supported
    MENT n_GetFiles, 8, h_empty_list
    MENT n_GetAllFiles, 11, h_empty_list
    MENT n_GetFolders, 10, h_empty_list
    MENT n_GetAllFolders, 13, h_empty_list
    MENT n_ToString, 8, h_object_class_tostring
    MENT n_GetClass, 8, h_get_class
    dd 0, 0, 0
folder_imeth:
    MENT n_GetName, 7, h_object_class_tostring
    MENT n_GetFiles, 8, h_empty_list
    MENT n_GetAllFiles, 11, h_empty_list
    MENT n_GetFolders, 10, h_empty_list
    MENT n_GetAllFolders, 13, h_empty_list
    MENT n_ToString, 8, h_object_class_tostring
    MENT n_GetClass, 8, h_get_class
    dd 0, 0, 0
file_imeth:
    MENT n_ToString, 8, h_object_class_tostring
    MENT n_GetClass, 8, h_get_class
    dd 0, 0, 0
file_smeth:
    MENT n_Open, 4, h_not_supported
    dd 0, 0, 0
null_imeth:
    MENT n_ToString, 8, h_null_tostring
    MENT n_GetClass, 8, h_get_class
    dd 0, 0, 0
null_smeth:
    MENT n_Value, 5, h_null_value
    dd 0, 0, 0
clock_smeth:
    MENT n_Ticks, 5, h_clock_ticks
    dd 0, 0, 0
processor_imeth:
    MENT n_GetIndex, 8, h_processor_getindex
    MENT n_ToString, 8, h_processor_tostring
    MENT n_GetClass, 8, h_get_class
    dd 0, 0, 0
gfx_imeth:
    MENT n_Enable, 6, h_gfx_enable
    MENT n_Disable, 7, h_gfx_disable
    MENT n_GetModes, 8, h_gfx_getmodes
    MENT n_SetMode, 7, h_gfx_setmode
    MENT n_Clear, 5, h_gfx_clear
    MENT n_SetPixel, 8, h_gfx_setpixel
    MENT n_GetRenderer, 11, h_gfx_getrenderer
    dd 0, 0, 0
bochs_gfx_imeth:
    MENT n_Enable, 6, h_bochs_enable
    MENT n_GetModes, 8, h_bochs_getmodes
    dd 0, 0, 0
displaymode_imeth:
    MENT n_GetIndex, 8, h_dm_getindex
    MENT n_GetWidth, 8, h_dm_getwidth
    MENT n_GetHeight, 9, h_dm_getheight
    MENT n_GetColorCount, 13, h_dm_getcolors
    MENT n_ToString, 8, h_dm_tostring
    MENT n_GetClass, 8, h_get_class
    dd 0, 0, 0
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
    dd 0, 0, 0
image_imeth:
    MENT n_GetWidth, 8, h_image_getwidth
    MENT n_GetHeight, 9, h_image_getheight
    MENT n_GetRenderer, 11, h_image_getrenderer
    MENT n_ToString, 8, h_image_tostring
    MENT n_GetClass, 8, h_get_class
    dd 0, 0, 0
image_smeth:
    MENT n_Create, 6, h_image_create
    dd 0, 0, 0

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
cn_X86ConsoleDevice:    db "X86ConsoleDevice"
cn_X86ClockDevice:      db "X86ClockDevice"
cn_X86KeyboardDevice:   db "X86KeyboardDevice"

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
pdev_bochs_gfx_name: db "Bochs Graphics"
pdev_bochs_gfx_kind: db "graphics"

align 8
dev_console_obj:            resd 1
dev_clock_obj:              resd 1
dev_kbd_obj:                resd 1
dev_gfx_obj:                resd 1
dev_bochs_gfx_obj:          resd 1
dev_console_renderer_obj:   resd 1
dev_gfx_renderer_obj:       resd 1
