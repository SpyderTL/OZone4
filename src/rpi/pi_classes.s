@ OZone4 - Raspberry Pi specific classes: graphics, display modes,
@ renderers, images and the device objects of the Pi 1 Model A.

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
.equ ME_NAME,       0
.equ ME_LEN,        4
.equ ME_FUNC,       8
.equ ME_SIZE,       12

.macro MENT name, len, fn
        .word   \name
        .word   \len
        .word   \fn
.endm
.macro HP
        push    {r4-r11, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, r2
.endm
.macro HR
        pop     {r4-r11, pc}
.endm

.section .data
.balign 4
.global graphicsdevice_class, rpi_graphicsdevice_class, displaymode_class
.global renderer_class, rpi_renderer_class, consolerenderer_class
.global image_class, imagerenderer_class
.global rpi_consoledevice_class, rpi_clockdevice_class
.global rpi_storagedevice_class, rpi_usbcontroller_class
.global usb_device_class, usb_keyboard_class, usb_hub_class

graphicsdevice_class:
        .word pcn_GraphicsDevice, 14, device_class, gfx_imeth, 0, 0, 0, 0
rpi_graphicsdevice_class:
        .word pcn_RPiGraphicsDevice, 25, graphicsdevice_class, 0, 0, 0, 0, 0
displaymode_class:
        .word pcn_DisplayMode, 11, 0, displaymode_imeth, 0, 0, 0, 0
renderer_class:
        .word pcn_Renderer, 8, 0, renderer_imeth, 0, 0, 0, 0
rpi_renderer_class:
        .word pcn_RPiRenderer, 19, renderer_class, 0, 0, 0, 0, 0
consolerenderer_class:
        .word pcn_ConsoleRenderer, 15, renderer_class, 0, 0, 0, 0, 0
image_class:
        .word pcn_Image, 5, 0, image_imeth, image_smeth, 0, 0, 0
imagerenderer_class:
        .word pcn_ImageRenderer, 13, renderer_class, 0, 0, 0, 0, 0
rpi_consoledevice_class:
        .word pcn_RPiConsoleDevice, 24, device_class, 0, 0, 0, 0, 0
rpi_clockdevice_class:
        .word pcn_RPiClockDevice, 22, device_class, 0, 0, 0, 0, 0
rpi_storagedevice_class:
        .word pcn_RPiStorageDevice, 24, removablestorage_class, 0, 0, 0, 0, 0
rpi_usbcontroller_class:
        .word pcn_RPiUsbController, 24, device_class, 0, 0, 0, 0, 0
usb_device_class:
        .word pcn_UsbDevice, 9, device_class, 0, 0, 0, 0, 0
usb_keyboard_class:
        .word pcn_UsbKeyboard, 11, usb_device_class, 0, 0, 0, 0, 0
usb_hub_class:
        .word pcn_UsbHub, 6, usb_device_class, 0, 0, 0, 0, 0

.section .rodata
.balign 4
gfx_imeth:
        MENT n_Enable, 6, h_gfx_enable
        MENT n_Disable, 7, h_gfx_disable
        MENT n_GetModes, 8, h_gfx_getmodes
        MENT n_SetMode, 7, h_gfx_setmode
        MENT n_Clear, 5, h_gfx_clear
        MENT n_SetPixel, 8, h_gfx_setpixel
        MENT n_GetRenderer, 11, h_gfx_getrenderer
        .word 0, 0, 0
displaymode_imeth:
        MENT n_GetIndex, 8, h_dm_getindex
        MENT n_GetWidth, 8, h_dm_getwidth
        MENT n_GetHeight, 9, h_dm_getheight
        MENT n_GetColorCount, 13, h_dm_getcolors
        MENT n_ToString, 8, h_dm_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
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
        .word 0, 0, 0
image_imeth:
        MENT n_GetWidth, 8, h_image_getwidth
        MENT n_GetHeight, 9, h_image_getheight
        MENT n_GetRenderer, 11, h_image_getrenderer
        MENT n_ToString, 8, h_image_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
image_smeth:
        MENT n_Create, 6, h_image_create
        .word 0, 0, 0

pcn_GraphicsDevice:     .ascii "GraphicsDevice"
pcn_RPiGraphicsDevice:  .ascii "RaspberryPiGraphicsDevice"
pcn_DisplayMode:        .ascii "DisplayMode"
pcn_Renderer:           .ascii "Renderer"
pcn_RPiRenderer:        .ascii "RaspberryPiRenderer"
pcn_ConsoleRenderer:    .ascii "ConsoleRenderer"
pcn_Image:              .ascii "Image"
pcn_ImageRenderer:      .ascii "ImageRenderer"
pcn_RPiConsoleDevice:   .ascii "RaspberryPiConsoleDevice"
pcn_RPiClockDevice:     .ascii "RaspberryPiClockDevice"
pcn_RPiStorageDevice:   .ascii "RaspberryPiStorageDevice"
pcn_RPiUsbController:   .ascii "RaspberryPiUsbController"
pcn_UsbDevice:          .ascii "UsbDevice"
pcn_UsbKeyboard:        .ascii "UsbKeyboard"
pcn_UsbHub:             .ascii "UsbHub"

.global n_Enable, n_Disable, n_GetModes, n_SetMode, n_Clear, n_SetPixel
.global n_GetRenderer, n_GetIndex, n_GetWidth, n_GetHeight, n_GetColorCount
.global n_DrawLine, n_DrawHorizontalLine, n_DrawVerticalLine
.global n_DrawRectangle, n_FillRectangle, n_DrawImage
n_Enable:          .ascii "Enable"
n_Disable:         .ascii "Disable"
n_GetModes:        .ascii "GetModes"
n_SetMode:         .ascii "SetMode"
n_Clear:           .ascii "Clear"
n_SetPixel:        .ascii "SetPixel"
n_GetRenderer:     .ascii "GetRenderer"
n_GetIndex:        .ascii "GetIndex"
n_GetWidth:        .ascii "GetWidth"
n_GetHeight:       .ascii "GetHeight"
n_GetColorCount:   .ascii "GetColorCount"
n_DrawLine:        .ascii "DrawLine"
n_DrawHorizontalLine: .ascii "DrawHorizontalLine"
n_DrawVerticalLine: .ascii "DrawVerticalLine"
n_DrawRectangle:   .ascii "DrawRectangle"
n_FillRectangle:   .ascii "FillRectangle"
n_DrawImage:       .ascii "DrawImage"

@ Static strings for Pi device descriptors.
pdev_console_name:  .ascii "HDMI Console"
pdev_console_kind:  .ascii "console"
pdev_clock_name:    .ascii "System Timer"
pdev_clock_kind:    .ascii "clock"
pdev_storage_name:  .ascii "SD Card"
pdev_storage_kind:  .ascii "storage"
pdev_gfx_name:      .ascii "HDMI Framebuffer"
pdev_gfx_kind:      .ascii "graphics"
pdev_usb_name:      .ascii "BCM2835 USB"
pdev_usb_kind:      .ascii "usb"
txt_gfx_mode_1:     .asciz "Graphics mode "
txt_gfx_mode_2:     .ascii "x"
txt_gfx_mode_3:     .asciz " with "
txt_gfx_mode_4:     .asciz " colors is not available"
txt_img_suffix:     .asciz " image"
txt_mode_suffix:    .asciz " colors"
txt_comma_space:    .asciz ", "
txt_x:              .asciz "x"

.section .text
.global pi_devices_init, renderer_target, plot_target, append_int_msg
.global h_gfx_enable, h_gfx_disable, h_gfx_getmodes, h_gfx_setmode
.global h_gfx_clear, h_gfx_setpixel, h_gfx_getrenderer
.global h_dm_getindex, h_dm_getwidth, h_dm_getheight, h_dm_getcolors
.global h_dm_tostring, h_rend_setpixel, h_rend_drawline
.global h_rend_drawhline, h_rend_drawvline, h_rend_drawrect
.global h_rend_fillrect, h_rend_drawimage, h_image_getwidth
.global h_image_getheight, h_image_getrenderer, h_image_tostring
.global h_image_create

@ r0 = class, r1 = name ptr, r2 = name len, r3 = kind ptr, r4 = kind len.
@ Returns r0 = new device object.
make_device_obj:
        push    {r4-r9, lr}
        mov     r5, r0
        mov     r6, r1
        mov     r7, r2
        mov     r8, r3
        mov     r9, r4
        mov     r0, #16
        bl      data_alloc
        str     r6, [r0, #0]
        str     r7, [r0, #4]
        str     r8, [r0, #8]
        str     r9, [r0, #12]
        mov     r1, r0
        mov     r0, r5
        mov     r2, #16
        bl      make_object_span
        pop     {r4-r9, pc}

pi_devices_init:
        push    {r4, lr}
        ldr     r0, =rpi_consoledevice_class
        ldr     r1, =pdev_console_name
        mov     r2, #12
        ldr     r3, =pdev_console_kind
        mov     r4, #7
        bl      make_device_obj
        ldr     r1, =dev_console_obj
        str     r0, [r1]

        ldr     r0, =rpi_clockdevice_class
        ldr     r1, =pdev_clock_name
        mov     r2, #12
        ldr     r3, =pdev_clock_kind
        mov     r4, #5
        bl      make_device_obj
        ldr     r1, =dev_clock_obj
        str     r0, [r1]

        ldr     r0, =rpi_storagedevice_class
        ldr     r1, =pdev_storage_name
        mov     r2, #7
        ldr     r3, =pdev_storage_kind
        mov     r4, #7
        bl      make_device_obj
        ldr     r1, =dev_storage_obj
        str     r0, [r1]

        ldr     r0, =rpi_graphicsdevice_class
        ldr     r1, =pdev_gfx_name
        mov     r2, #16
        ldr     r3, =pdev_gfx_kind
        mov     r4, #8
        bl      make_device_obj
        ldr     r1, =dev_gfx_obj
        str     r0, [r1]

        ldr     r0, =rpi_usbcontroller_class
        ldr     r1, =pdev_usb_name
        mov     r2, #11
        ldr     r3, =pdev_usb_kind
        mov     r4, #3
        bl      make_device_obj
        ldr     r1, =dev_usbctrl_obj
        str     r0, [r1]

        ldr     r0, =rpi_renderer_class
        bl      obj_new
        ldr     r1, =dev_gfx_renderer_obj
        str     r0, [r1]

        ldr     r0, =consolerenderer_class
        bl      obj_new
        ldr     r1, =dev_console_renderer_obj
        str     r0, [r1]
        bl      net_update_device
        pop     {r4, pc}
.ltorg

@ Append a signed decimal integer to msg_buf.
append_int_msg:
        push    {r4, lr}
        bl      int_to_dec
        bl      msg_append_bytes
        pop     {r4, pc}

@ Return r0 = width, r1 = height, r2 = pixel buffer (0 for the screen).
renderer_target:
        push    {r4, lr}
        mov     r4, r0
        ldr     r0, [r4, #OBJ_CLASS]
        ldr     r1, =imagerenderer_class
        cmp     r0, r1
        bne     1f
        ldr     r0, [r4, #OBJ_AUX]      @ image object
        ldr     r1, [r0, #OBJ_DATA]     @ image data: w, h, pixels
        ldr     r2, [r1, #0]
        ldr     r3, [r1, #4]
        ldr     r4, [r1, #8]
        mov     r0, r2
        mov     r1, r3
        mov     r2, r4
        pop     {r4, pc}
1:      mov     r0, #320
        mov     r1, #200
        mov     r2, #0
        pop     {r4, pc}
.ltorg

@ r0 = renderer, r1 = x, r2 = y, r3 = colour.  Returns r0 = 0 or -1.
plot_target:
        push    {r4-r8, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, r2
        mov     r7, r3
        bl      renderer_target
        mov     r8, r2                  @ pixels or 0
        cmp     r5, r0
        bhs     pt_fail
        cmp     r6, r1
        bhs     pt_fail
        cmp     r8, #0
        beq     pt_screen
        mov     r2, r0
        mul     r3, r6, r2
        add     r3, r3, r5
        strb    r7, [r8, r3]
        mov     r0, #0
        pop     {r4-r8, pc}
pt_screen:
        mov     r0, r5
        mov     r1, r6
        mov     r2, r7
        bl      gfx_plot
        pop     {r4-r8, pc}
pt_fail:
        mvn     r0, #0
        pop     {r4-r8, pc}
.ltorg

@ r0 = index, r1 = argc, r2 = args.  Returns r0 = value, r1 = 1 valid,
@ 2 missing, 0 wrong type.
arg_int:
        push    {r4-r6, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, r2
        mov     r0, r4
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     1f
        bl      int16_value
        pop     {r4-r6, pc}
1:      mov     r0, #0
        mov     r1, #2
        pop     {r4-r6, pc}
.ltorg

@ ---------------------------------------------------------------
@ GraphicsDevice.
h_gfx_enable:
        HP
        bl      gfx_enable
        mov     r0, r4
        HR
h_gfx_disable:
        HP
        bl      gfx_disable
        mov     r0, r4
        HR
h_gfx_clear:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     agf_fail
        bl      gfx_clear
        mov     r0, r4
        HR
agf_fail:
        cmp     r1, #2
        beq     1f
        bl      error_arg_type
        HR
1:      bl      error_arg_missing
        HR
h_gfx_setpixel:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     agf_fail
        mov     r7, r0
        mov     r0, #1
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     agf_fail
        mov     r8, r0
        mov     r0, #2
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     agf_fail
        mov     r2, r0
        mov     r0, r7
        mov     r1, r8
        cmp     r0, #320
        bhs     agsp_range
        cmp     r1, #200
        bhs     agsp_range
        bl      gfx_plot
        mov     r0, r4
        HR
agsp_range:
        bl      error_index_range
        HR
h_gfx_getrenderer:
        ldr     r0, =dev_gfx_renderer_obj
        ldr     r0, [r0]
        bx      lr
h_gfx_getmodes:
        HP
        mov     r0, #8
        bl      make_list
        mov     r7, r0
        mov     r0, #16
        bl      data_alloc
        mov     r8, r0
        mov     r1, #0
        str     r1, [r8, #0]            @ index
        mov     r1, #320
        str     r1, [r8, #4]            @ width
        mov     r1, #200
        str     r1, [r8, #8]            @ height
        mov     r1, #2
        str     r1, [r8, #12]           @ colors
        ldr     r0, =displaymode_class
        mov     r1, r8
        mov     r2, #16
        bl      make_object_span
        mov     r1, r0
        mov     r0, r7
        bl      list_add
        HR
h_gfx_setmode:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     agm_fail
        mov     r7, r0
        mov     r0, #1
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     agm_fail
        mov     r8, r0
        mov     r0, #2
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     agm_fail
        mov     r9, r0
        cmp     r7, #320
        bne     agm_bad
        cmp     r8, #200
        bne     agm_bad
        cmp     r9, #2
        bne     agm_bad
        bl      gfx_enable
        mov     r0, r4
        HR
agm_fail:
        cmp     r1, #2
        beq     1f
        bl      error_arg_type
        HR
1:      bl      error_arg_missing
        HR
agm_bad:
        bl      msg_clear
        ldr     r0, =txt_gfx_mode_1
        bl      msg_append_z
        mov     r0, r7
        bl      append_int_msg
        ldr     r0, =txt_x
        bl      msg_append_z
        mov     r0, r8
        bl      append_int_msg
        ldr     r0, =txt_gfx_mode_3
        bl      msg_append_z
        mov     r0, r9
        bl      append_int_msg
        ldr     r0, =txt_gfx_mode_4
        bl      msg_append_z
        bl      msg_finish
        HR
.ltorg

@ ---------------------------------------------------------------
@ DisplayMode.
h_dm_getindex:
        HP
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r0, [r7, #0]
        bl      make_int16
        HR
h_dm_getwidth:
        HP
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r0, [r7, #4]
        bl      make_int16
        HR
h_dm_getheight:
        HP
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r0, [r7, #8]
        bl      make_int16
        HR
h_dm_getcolors:
        HP
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r0, [r7, #12]
        bl      make_int16
        HR
h_dm_tostring:
        HP
        bl      msg_clear
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r0, [r7, #4]
        bl      append_int_msg
        ldr     r0, =txt_x
        bl      msg_append_z
        ldr     r0, [r7, #8]
        bl      append_int_msg
        ldr     r0, =txt_comma_space
        bl      msg_append_z
        ldr     r0, [r7, #12]
        bl      append_int_msg
        ldr     r0, =txt_mode_suffix
        bl      msg_append_z
        ldr     r0, =msg_buf
        ldr     r1, =msg_len
        ldr     r1, [r1]
        bl      make_string
        HR
.ltorg

@ ---------------------------------------------------------------
@ Image.
h_image_create:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     aif_fail
        mov     r7, r0
        mov     r0, #1
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     aif_fail
        mov     r8, r0
        cmp     r7, #0
        blt     aif_fail
        cmp     r8, #0
        blt     aif_fail
        cmp     r7, #1024
        bhi     aif_fail
        cmp     r8, #1024
        bhi     aif_fail
        mov     r0, #12
        bl      data_alloc
        mov     r9, r0
        str     r7, [r9, #0]
        str     r8, [r9, #4]
        mul     r0, r7, r8
        cmp     r0, #0
        bne     1f
        mov     r0, #4
1:      mov     r10, r0
        bl      data_alloc
        mov     r11, r0
        mov     r1, #0
        mov     r2, #0
2:      cmp     r1, r10
        bhs     3f
        strb    r2, [r11, r1]
        add     r1, r1, #1
        b       2b
3:      str     r11, [r9, #8]
        ldr     r0, =image_class
        mov     r1, r9
        mov     r2, #12
        bl      make_object_span
        HR
aif_fail:
        cmp     r1, #2
        beq     1f
        bl      error_arg_type
        HR
1:      bl      error_arg_missing
        HR
h_image_getwidth:
        HP
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r0, [r7, #0]
        bl      make_int16
        HR
h_image_getheight:
        HP
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r0, [r7, #4]
        bl      make_int16
        HR
h_image_getrenderer:
        HP
        ldr     r0, =imagerenderer_class
        bl      obj_new
        str     r4, [r0, #OBJ_AUX]
        HR
h_image_tostring:
        HP
        bl      msg_clear
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r0, [r7, #0]
        bl      append_int_msg
        ldr     r0, =txt_x
        bl      msg_append_z
        ldr     r0, [r7, #4]
        bl      append_int_msg
        ldr     r0, =txt_img_suffix
        bl      msg_append_z
        ldr     r0, =msg_buf
        ldr     r1, =msg_len
        ldr     r1, [r1]
        bl      make_string
        HR
.ltorg

@ ---------------------------------------------------------------
@ Renderer.
h_rend_setpixel:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     arf_fail
        mov     r7, r0
        mov     r0, #1
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     arf_fail
        mov     r8, r0
        mov     r0, #2
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     arf_fail
        mov     r3, r0
        mov     r0, r4
        mov     r1, r7
        mov     r2, r8
        bl      plot_target
        cmp     r0, #0
        bne     arsp_range
        mov     r0, r4
        HR
arsp_range:
        bl      error_index_range
        HR
arf_fail:
        cmp     r1, #2
        beq     1f
        bl      error_arg_type
        HR
1:      bl      error_arg_missing
        HR

h_rend_drawline:
        HP
        sub     sp, sp, #32
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     adl_fail
        mov     r7, r0
        mov     r0, #1
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     adl_fail
        mov     r8, r0
        mov     r0, #2
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     adl_fail
        mov     r9, r0
        mov     r0, #3
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     adl_fail
        mov     r10, r0
        mov     r0, #4
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     adl_fail
        mov     r11, r0
        mov     r0, r4
        bl      renderer_target
        cmp     r7, r0
        bhs     adl_range
        cmp     r8, r1
        bhs     adl_range
        cmp     r9, r0
        bhs     adl_range
        cmp     r10, r1
        bhs     adl_range
        sub     r0, r9, r7
        cmp     r0, #0
        bge     1f
        neg     r0, r0
1:      str     r0, [sp, #0]
        mov     r1, #1
        cmp     r7, r9
        blt     2f
        mvn     r1, #0
2:      str     r1, [sp, #4]
        sub     r0, r10, r8
        cmp     r0, #0
        bge     3f
        neg     r0, r0
3:      neg     r0, r0
        str     r0, [sp, #8]
        mov     r1, #1
        cmp     r8, r10
        blt     4f
        mvn     r1, #0
4:      str     r1, [sp, #12]
        ldr     r0, [sp, #0]
        ldr     r1, [sp, #8]
        add     r0, r0, r1
        str     r0, [sp, #16]
5:      mov     r0, r4
        mov     r1, r7
        mov     r2, r8
        mov     r3, r11
        bl      plot_target
        cmp     r7, r9
        bne     6f
        cmp     r8, r10
        beq     adl_ok
6:      ldr     r5, [sp, #16]
        lsl     r0, r5, #1
        ldr     r1, [sp, #8]
        cmp     r0, r1
        blt     7f
        add     r5, r5, r1
        str     r5, [sp, #16]
        ldr     r2, [sp, #4]
        add     r7, r7, r2
7:      ldr     r5, [sp, #16]
        lsl     r0, r5, #1
        ldr     r1, [sp, #0]
        cmp     r0, r1
        bgt     5b
        add     r5, r5, r1
        str     r5, [sp, #16]
        ldr     r2, [sp, #12]
        add     r8, r8, r2
        b       5b
adl_ok:
        add     sp, sp, #32
        mov     r0, r4
        HR
adl_fail:
        add     sp, sp, #32
        cmp     r1, #2
        beq     1f
        bl      error_arg_type
        HR
1:      bl      error_arg_missing
        HR
adl_range:
        add     sp, sp, #32
        bl      error_index_range
        HR

h_rend_drawhline:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r7, r0
        mov     r0, #1
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r8, r0
        mov     r0, #2
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r9, r0
        mov     r0, #3
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r10, r0
        cmp     r9, #0
        blt     ahv_range
        mov     r0, r4
        bl      renderer_target
        cmp     r7, r0
        bhs     ahv_range
        cmp     r8, r1
        bhs     ahv_range
        add     r2, r7, r9
        cmp     r2, r0
        bhi     ahv_range
1:      cmp     r9, #0
        beq     2f
        mov     r0, r4
        mov     r1, r7
        mov     r2, r8
        mov     r3, r10
        bl      plot_target
        add     r7, r7, #1
        sub     r9, r9, #1
        b       1b
2:      mov     r0, r4
        HR

h_rend_drawvline:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r7, r0
        mov     r0, #1
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r8, r0
        mov     r0, #2
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r9, r0
        mov     r0, #3
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r10, r0
        cmp     r9, #0
        blt     ahv_range
        mov     r0, r4
        bl      renderer_target
        cmp     r7, r0
        bhs     ahv_range
        cmp     r8, r1
        bhs     ahv_range
        add     r2, r8, r9
        cmp     r2, r1
        bhi     ahv_range
1:      cmp     r9, #0
        beq     2f
        mov     r0, r4
        mov     r1, r7
        mov     r2, r8
        mov     r3, r10
        bl      plot_target
        add     r8, r8, #1
        sub     r9, r9, #1
        b       1b
2:      mov     r0, r4
        HR
ahv_fail:
        cmp     r1, #2
        beq     1f
        bl      error_arg_type
        HR
1:      bl      error_arg_missing
        HR
ahv_range:
        bl      error_index_range
        HR

h_rend_drawrect:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r7, r0
        mov     r0, #1
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r8, r0
        mov     r0, #2
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r9, r0
        mov     r0, #3
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r10, r0
        mov     r0, #4
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r11, r0
        cmp     r9, #0
        blt     ahv_range
        cmp     r10, #0
        blt     ahv_range
        mov     r0, r4
        bl      renderer_target
        cmp     r7, r0
        bhs     ahv_range
        cmp     r8, r1
        bhs     ahv_range
        add     r2, r7, r9
        cmp     r2, r0
        bhi     ahv_range
        add     r2, r8, r10
        cmp     r2, r1
        bhi     ahv_range
        cmp     r9, #0
        beq     adr_done
        cmp     r10, #0
        beq     adr_done
        @ top and bottom edges
        mov     r5, #0
1:      cmp     r5, r9
        bhs     2f
        mov     r0, r4
        add     r1, r7, r5
        mov     r2, r8
        mov     r3, r11
        bl      plot_target
        mov     r0, r4
        add     r1, r7, r5
        add     r2, r8, r10
        sub     r2, r2, #1
        mov     r3, r11
        bl      plot_target
        add     r5, r5, #1
        b       1b
2:      mov     r5, #0
3:      cmp     r5, r10
        bhs     adr_done
        mov     r0, r4
        mov     r1, r7
        add     r2, r8, r5
        mov     r3, r11
        bl      plot_target
        mov     r0, r4
        add     r1, r7, r9
        sub     r1, r1, #1
        add     r2, r8, r5
        mov     r3, r11
        bl      plot_target
        add     r5, r5, #1
        b       3b
adr_done:
        mov     r0, r4
        HR

h_rend_fillrect:
        HP
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r7, r0
        mov     r0, #1
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r8, r0
        mov     r0, #2
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r9, r0
        mov     r0, #3
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r10, r0
        mov     r0, #4
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     ahv_fail
        mov     r11, r0
        cmp     r9, #0
        blt     ahv_range
        cmp     r10, #0
        blt     ahv_range
        mov     r0, r4
        bl      renderer_target
        cmp     r7, r0
        bhs     ahv_range
        cmp     r8, r1
        bhs     ahv_range
        add     r2, r7, r9
        cmp     r2, r0
        bhi     ahv_range
        add     r2, r8, r10
        cmp     r2, r1
        bhi     ahv_range
        mov     r5, #0
1:      cmp     r5, r10
        bhs     afr_done
        mov     r6, #0
2:      cmp     r6, r9
        bhs     3f
        mov     r0, r4
        add     r1, r7, r6
        add     r2, r8, r5
        mov     r3, r11
        bl      plot_target
        add     r6, r6, #1
        b       2b
3:      add     r5, r5, #1
        b       1b
afr_done:
        mov     r0, r4
        HR

h_rend_drawimage:
        HP
        sub     sp, sp, #48
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     adi_missing
        mov     r7, r0
        ldr     r1, [r7, #OBJ_CLASS]
        ldr     r2, =image_class
        cmp     r1, r2
        bne     adi_type
        mov     r0, #1
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     adi_fail
        mov     r8, r0
        mov     r0, #2
        mov     r1, r5
        mov     r2, r6
        bl      arg_int
        cmp     r1, #1
        bne     adi_fail
        mov     r9, r0
        ldr     r10, [r7, #OBJ_DATA]
        ldr     r0, [r10, #0]
        str     r0, [sp, #0]            @ image width
        ldr     r0, [r10, #4]
        str     r0, [sp, #4]            @ image height
        ldr     r0, [r10, #8]
        str     r0, [sp, #8]            @ pixels
        str     r8, [sp, #12]           @ origin x
        str     r9, [sp, #16]           @ origin y
        mov     r0, r4
        bl      renderer_target
        str     r0, [sp, #20]           @ target width
        str     r1, [sp, #24]           @ target height
        mov     r5, #0                  @ sy
adi_sy:
        ldr     r0, [sp, #4]
        cmp     r5, r0
        bhs     adi_done
        mov     r6, #0                  @ sx
adi_sx:
        ldr     r0, [sp, #0]
        cmp     r6, r0
        bhs     adi_next_y
        ldr     r0, [sp, #12]
        add     r0, r0, r6              @ dest x
        ldr     r1, [sp, #16]
        add     r1, r1, r5              @ dest y
        cmp     r0, #0
        blt     adi_next_x
        cmp     r1, #0
        blt     adi_next_x
        ldr     r2, [sp, #20]
        cmp     r0, r2
        bhs     adi_next_x
        ldr     r2, [sp, #24]
        cmp     r1, r2
        bhs     adi_next_x
        ldr     r2, [sp, #0]
        mul     r3, r5, r2
        add     r3, r3, r6
        ldr     r2, [sp, #8]
        ldrb    r3, [r2, r3]
        mov     r2, r1
        mov     r1, r0
        mov     r0, r4
        bl      plot_target
adi_next_x:
        add     r6, r6, #1
        b       adi_sx
adi_next_y:
        add     r5, r5, #1
        b       adi_sy
adi_done:
        add     sp, sp, #48
        mov     r0, r4
        HR
adi_fail:
        add     sp, sp, #48
        cmp     r1, #2
        bne     adi_type_only
        bl      error_arg_missing
        HR
adi_type_only:
        bl      error_arg_type
        HR
adi_missing:
        add     sp, sp, #48
        bl      error_arg_missing
        HR
adi_type:
        add     sp, sp, #48
        bl      error_arg_type
        HR
