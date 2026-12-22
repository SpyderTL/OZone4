// OZone4 - Raspberry Pi 4 AArch64 specific classes: graphics, display modes,
// renderers, images and the device objects of the Pi 4 Model B.

.arch armv8-a
.include "defs.inc"

.macro MENT name, len, fn
        .quad   \name
        .quad   \len
        .quad   \fn
.endm

.data
.balign 8
.global graphicsdevice_class, rpi_graphicsdevice_class, displaymode_class
.global renderer_class, rpi_renderer_class, consolerenderer_class
.global image_class, imagerenderer_class
.global rpi_consoledevice_class, rpi_clockdevice_class
.global rpi_storagedevice_class, rpi_usbcontroller_class
.global usb_device_class, usb_keyboard_class, usb_hub_class

graphicsdevice_class:
        .quad pcn_GraphicsDevice, 14, device_class, gfx_imeth, 0, 0, 0
rpi_graphicsdevice_class:
        .quad pcn_RPiGraphicsDevice, 25, graphicsdevice_class, 0, 0, 0, 0
displaymode_class:
        .quad pcn_DisplayMode, 11, 0, displaymode_imeth, 0, 0, 0, 0
renderer_class:
        .quad pcn_Renderer, 8, 0, renderer_imeth, 0, 0, 0, 0
rpi_renderer_class:
        .quad pcn_RPiRenderer, 19, renderer_class, 0, 0, 0, 0
consolerenderer_class:
        .quad pcn_ConsoleRenderer, 15, renderer_class, 0, 0, 0, 0
image_class:
        .quad pcn_Image, 5, 0, image_imeth, image_smeth, 0, 0, 0
imagerenderer_class:
        .quad pcn_ImageRenderer, 13, renderer_class, 0, 0, 0, 0
rpi_consoledevice_class:
        .quad pcn_RPiConsoleDevice, 24, device_class, 0, 0, 0, 0
rpi_clockdevice_class:
        .quad pcn_RPiClockDevice, 22, device_class, 0, 0, 0, 0
rpi_storagedevice_class:
        .quad pcn_RPiStorageDevice, 24, removablestorage_class, 0, 0, 0, 0
rpi_usbcontroller_class:
        .quad pcn_RPiUsbController, 24, device_class, 0, 0, 0, 0
usb_device_class:
        .quad pcn_UsbDevice, 9, device_class, 0, 0, 0, 0
usb_keyboard_class:
        .quad pcn_UsbKeyboard, 11, usb_device_class, 0, 0, 0, 0
usb_hub_class:
        .quad pcn_UsbHub, 6, usb_device_class, 0, 0, 0, 0

.section .rodata
.balign 8
gfx_imeth:
        MENT n_Enable, 6, h_gfx_enable
        MENT n_Disable, 7, h_gfx_disable
        MENT n_GetModes, 8, h_gfx_getmodes
        MENT n_SetMode, 7, h_gfx_setmode
        MENT n_Clear, 5, h_gfx_clear
        MENT n_SetPixel, 8, h_gfx_setpixel
        MENT n_GetRenderer, 11, h_gfx_getrenderer
        .quad 0, 0, 0
displaymode_imeth:
        MENT n_GetIndex, 8, h_dm_getindex
        MENT n_GetWidth, 8, h_dm_getwidth
        MENT n_GetHeight, 9, h_dm_getheight
        MENT n_GetColorCount, 13, h_dm_getcolors
        MENT n_ToString, 8, h_dm_tostring
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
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
        .quad 0, 0, 0
image_imeth:
        MENT n_GetWidth, 8, h_image_getwidth
        MENT n_GetHeight, 9, h_image_getheight
        MENT n_GetRenderer, 11, h_image_getrenderer
        MENT n_ToString, 8, h_image_tostring
        MENT n_GetClass, 8, h_get_class
        .quad 0, 0, 0
image_smeth:
        MENT n_Create, 6, h_image_create
        .quad 0, 0, 0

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

pdev_console_name:  .ascii "HDMI Console"
pdev_console_kind:  .ascii "console"
pdev_clock_name:    .ascii "System Timer"
pdev_clock_kind:    .ascii "clock"
pdev_storage_name:  .ascii "SD Card"
pdev_storage_kind:  .ascii "storage"
pdev_gfx_name:      .ascii "HDMI Framebuffer"
pdev_gfx_kind:      .ascii "graphics"
pdev_usb_name:      .ascii "BCM2711 USB"
pdev_usb_kind:      .ascii "usb"
txt_gfx_mode_1:     .asciz "Graphics mode "
txt_gfx_mode_2:     .ascii "x"
txt_gfx_mode_3:     .asciz " with "
txt_gfx_mode_4:     .asciz " colors is not available"
txt_img_suffix:     .asciz " image"
txt_mode_suffix:    .asciz " colors"
txt_comma_space:    .asciz ", "
txt_x:              .asciz "x"

.text
.global pi_devices_init, renderer_target, plot_target, append_int_msg
.global h_gfx_enable, h_gfx_disable, h_gfx_getmodes, h_gfx_setmode
.global h_gfx_clear, h_gfx_setpixel, h_gfx_getrenderer
.global h_dm_getindex, h_dm_getwidth, h_dm_getheight, h_dm_getcolors
.global h_dm_tostring, h_rend_setpixel, h_rend_drawline
.global h_rend_drawhline, h_rend_drawvline, h_rend_drawrect
.global h_rend_fillrect, h_rend_drawimage, h_image_getwidth
.global h_image_getheight, h_image_getrenderer, h_image_tostring
.global h_image_create

pi_devices_init:
        PROLOG
        ldr     x0, =rpi_consoledevice_class
        ldr     x1, =pdev_console_name
        mov     x2, #12
        ldr     x3, =pdev_console_kind
        mov     x4, #7
        bl      make_device_obj
        ldr     x1, =dev_console_obj
        str     x0, [x1]

        ldr     x0, =rpi_clockdevice_class
        ldr     x1, =pdev_clock_name
        mov     x2, #12
        ldr     x3, =pdev_clock_kind
        mov     x4, #5
        bl      make_device_obj
        ldr     x1, =dev_clock_obj
        str     x0, [x1]

        ldr     x0, =rpi_storagedevice_class
        ldr     x1, =pdev_storage_name
        mov     x2, #7
        ldr     x3, =pdev_storage_kind
        mov     x4, #7
        bl      make_device_obj
        ldr     x1, =dev_storage_obj
        str     x0, [x1]

        ldr     x0, =rpi_graphicsdevice_class
        ldr     x1, =pdev_gfx_name
        mov     x2, #16
        ldr     x3, =pdev_gfx_kind
        mov     x4, #8
        bl      make_device_obj
        ldr     x1, =dev_gfx_obj
        str     x0, [x1]

        ldr     x0, =rpi_usbcontroller_class
        ldr     x1, =pdev_usb_name
        mov     x2, #11
        ldr     x3, =pdev_usb_kind
        mov     x4, #3
        bl      make_device_obj
        ldr     x1, =dev_usbctrl_obj
        str     x0, [x1]

        ldr     x0, =rpi_renderer_class
        bl      obj_new
        ldr     x1, =dev_gfx_renderer_obj
        str     x0, [x1]

        ldr     x0, =consolerenderer_class
        bl      obj_new
        ldr     x1, =dev_console_renderer_obj
        str     x0, [x1]
        bl      net_init
        EPILOG

append_int_msg:
        PROLOG
        bl      int_to_dec
        bl      msg_append_bytes
        EPILOG

// Return x0 = width, x1 = height, x2 = pixel buffer (0 for the screen).
renderer_target:
        PROLOG
        mov     x19, x0
        ldr     x0, [x19, #OBJ_CLASS]
        ldr     x1, =imagerenderer_class
        cmp     x0, x1
        b.ne    1f
        ldr     x0, [x19, #OBJ_AUX]
        ldr     x1, [x0, #OBJ_DATA]
        ldr     x2, [x1, #0]
        ldr     x3, [x1, #8]
        ldr     x4, [x1, #16]
        mov     x0, x2
        mov     x1, x3
        mov     x2, x4
        EPILOG
1:      mov     x0, #320
        mov     x1, #200
        mov     x2, #0
        EPILOG

// x0 = renderer, x1 = x, x2 = y, x3 = colour.  Returns x0 = 0 or -1.
plot_target:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, x2
        mov     x22, x3
        bl      renderer_target
        mov     x23, x0
        mov     x24, x1
        mov     x25, x2
        cmp     x20, x23
        b.hs    pt_fail
        cmp     x21, x24
        b.hs    pt_fail
        cbz     x25, pt_screen
        mov     x2, x23
        mul     x3, x21, x2
        add     x3, x3, x20
        strb    w22, [x25, x3]
        mov     x0, #0
        RESTORE_ALL
pt_screen:
        mov     x0, x20
        mov     x1, x21
        mov     x2, x22
        bl      gfx_plot
        RESTORE_ALL
pt_fail:
        mov     x0, #-1
        RESTORE_ALL

// x0 = index, x1 = argc, x2 = args.  Returns x0 = value, x1 = 1 valid,
// 2 missing, 0 wrong type.
arg_int:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, x2
        mov     x0, x19
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, 1f
        bl      int16_value
        RESTORE_ALL
1:      mov     x0, #0
        mov     x1, #2
        RESTORE_ALL

// ---------------------------------------------------------------
// GraphicsDevice.
h_gfx_enable:
        HP
        bl      gfx_enable
        mov     x0, x19
        HR
h_gfx_disable:
        HP
        bl      gfx_disable
        mov     x0, x19
        HR
h_gfx_clear:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    agf_fail
        bl      gfx_clear
        mov     x0, x19
        HR
agf_fail:
        cmp     x1, #2
        b.eq    1f
        bl      error_arg_type
        HR
1:      bl      error_arg_missing
        HR
h_gfx_setpixel:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    agf_fail
        mov     x22, x0
        mov     x0, #1
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    agf_fail
        mov     x23, x0
        mov     x0, #2
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    agf_fail
        mov     x2, x0
        mov     x0, x22
        mov     x1, x23
        cmp     x0, #320
        b.hs    agsp_range
        cmp     x1, #200
        b.hs    agsp_range
        bl      gfx_plot
        mov     x0, x19
        HR
agsp_range:
        bl      error_index_range
        HR
h_gfx_getrenderer:
        ldr     x0, =dev_gfx_renderer_obj
        ldr     x0, [x0]
        ret

h_gfx_getmodes:
        HP
        mov     x0, #8
        bl      make_list
        mov     x22, x0
        mov     x0, #24
        bl      data_alloc
        mov     x23, x0
        str     xzr, [x23, #0]            // index
        mov     x1, #320
        str     x1, [x23, #8]             // width
        mov     x1, #200
        str     x1, [x23, #16]            // height
        mov     x1, #2
        str     x1, [x23, #24]            // colors
        ldr     x0, =displaymode_class
        mov     x1, x23
        mov     x2, #32
        bl      make_object_span
        mov     x1, x0
        mov     x0, x22
        bl      list_add
        HR

h_gfx_setmode:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    agm_fail
        mov     x22, x0
        mov     x0, #1
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    agm_fail
        mov     x23, x0
        mov     x0, #2
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    agm_fail
        mov     x24, x0
        cmp     x22, #320
        b.ne    agm_bad
        cmp     x23, #200
        b.ne    agm_bad
        cmp     x24, #2
        b.ne    agm_bad
        bl      gfx_enable
        mov     x0, x19
        HR
agm_fail:
        cmp     x1, #2
        b.eq    1f
        bl      error_arg_type
        HR
1:      bl      error_arg_missing
        HR
agm_bad:
        bl      msg_clear
        ldr     x0, =txt_gfx_mode_1
        bl      msg_append_z
        mov     x0, x22
        bl      append_int_msg
        ldr     x0, =txt_x
        bl      msg_append_z
        mov     x0, x23
        bl      append_int_msg
        ldr     x0, =txt_gfx_mode_3
        bl      msg_append_z
        mov     x0, x24
        bl      append_int_msg
        ldr     x0, =txt_gfx_mode_4
        bl      msg_append_z
        bl      msg_finish
        HR

// ---------------------------------------------------------------
// DisplayMode.
h_dm_getindex:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #0]
        bl      make_int16
        HR
h_dm_getwidth:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #8]
        bl      make_int16
        HR
h_dm_getheight:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #16]
        bl      make_int16
        HR
h_dm_getcolors:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #24]
        bl      make_int16
        HR
h_dm_tostring:
        HP
        bl      msg_clear
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #8]
        bl      append_int_msg
        ldr     x0, =txt_x
        bl      msg_append_z
        ldr     x0, [x22, #16]
        bl      append_int_msg
        ldr     x0, =txt_comma_space
        bl      msg_append_z
        ldr     x0, [x22, #24]
        bl      append_int_msg
        ldr     x0, =txt_mode_suffix
        bl      msg_append_z
        ldr     x0, =msg_buf
        ldr     x1, =msg_len
        ldr     x1, [x1]
        bl      make_string
        HR

// ---------------------------------------------------------------
// Image.
h_image_create:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    aif_fail
        mov     x22, x0
        mov     x0, #1
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    aif_fail
        mov     x23, x0
        cmp     x22, #0
        b.lt    aif_fail
        cmp     x23, #0
        b.lt    aif_fail
        cmp     x22, #1024
        b.hi    aif_fail
        cmp     x23, #1024
        b.hi    aif_fail
        mov     x0, #24
        bl      data_alloc
        mov     x24, x0
        str     x22, [x24, #0]
        str     x23, [x24, #8]
        mul     x0, x22, x23
        cbnz    x0, 1f
        mov     x0, #8
1:      mov     x25, x0
        bl      data_alloc
        mov     x26, x0
        str     x26, [x24, #16]
        ldr     x0, =image_class
        mov     x1, x24
        mov     x2, #24
        bl      make_object_span
        HR
aif_fail:
        cmp     x1, #2
        b.eq    1f
        bl      error_arg_type
        HR
1:      bl      error_arg_missing
        HR

h_image_getwidth:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #0]
        bl      make_int16
        HR
h_image_getheight:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #8]
        bl      make_int16
        HR
h_image_getrenderer:
        HP
        ldr     x0, =imagerenderer_class
        bl      obj_new
        str     x19, [x0, #OBJ_AUX]
        HR
h_image_tostring:
        HP
        bl      msg_clear
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #0]
        bl      append_int_msg
        ldr     x0, =txt_x
        bl      msg_append_z
        ldr     x0, [x22, #8]
        bl      append_int_msg
        ldr     x0, =txt_img_suffix
        bl      msg_append_z
        ldr     x0, =msg_buf
        ldr     x1, =msg_len
        ldr     x1, [x1]
        bl      make_string
        HR

// ---------------------------------------------------------------
// Renderer.
h_rend_setpixel:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    arf_fail
        mov     x22, x0
        mov     x0, #1
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    arf_fail
        mov     x23, x0
        mov     x0, #2
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    arf_fail
        mov     x3, x0
        mov     x0, x19
        mov     x1, x22
        mov     x2, x23
        bl      plot_target
        cbnz    x0, arsp_range
        mov     x0, x19
        HR
arsp_range:
        bl      error_index_range
        HR
arf_fail:
        cmp     x1, #2
        b.eq    1f
        bl      error_arg_type
        HR
1:      bl      error_arg_missing
        HR

h_rend_drawline:
        HP
        sub     sp, sp, #80
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    adl_fail
        mov     x22, x0
        mov     x0, #1
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    adl_fail
        mov     x23, x0
        mov     x0, #2
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    adl_fail
        mov     x24, x0
        mov     x0, #3
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    adl_fail
        mov     x25, x0
        mov     x0, #4
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    adl_fail
        mov     x26, x0
        mov     x0, x19
        bl      renderer_target
        cmp     x22, x0
        b.hs    adl_range
        cmp     x23, x1
        b.hs    adl_range
        cmp     x24, x0
        b.hs    adl_range
        cmp     x25, x1
        b.hs    adl_range
        sub     x0, x24, x22
        cmp     x0, #0
        b.ge    1f
        neg     x0, x0
1:      str     x0, [sp, #0]
        mov     x1, #1
        cmp     x22, x24
        b.lt    2f
        mov     x1, #-1
2:      str     x1, [sp, #8]
        sub     x0, x25, x23
        cmp     x0, #0
        b.ge    3f
        neg     x0, x0
3:      neg     x0, x0
        str     x0, [sp, #16]
        mov     x1, #1
        cmp     x23, x25
        b.lt    4f
        mov     x1, #-1
4:      str     x1, [sp, #24]
        ldr     x0, [sp, #0]
        ldr     x1, [sp, #16]
        add     x0, x0, x1
        str     x0, [sp, #32]
5:      mov     x0, x19
        mov     x1, x22
        mov     x2, x23
        mov     x3, x26
        bl      plot_target
        cmp     x22, x24
        b.ne    6f
        cmp     x23, x25
        b.eq    adl_ok
6:      ldr     x27, [sp, #32]
        lsl     x0, x27, #1
        ldr     x1, [sp, #16]
        cmp     x0, x1
        b.lt    7f
        add     x27, x27, x1
        str     x27, [sp, #32]
        ldr     x2, [sp, #8]
        add     x22, x22, x2
7:      ldr     x27, [sp, #32]
        lsl     x0, x27, #1
        ldr     x1, [sp, #0]
        cmp     x0, x1
        b.gt    5b
        add     x27, x27, x1
        str     x27, [sp, #32]
        ldr     x2, [sp, #24]
        add     x23, x23, x2
        b       5b
adl_ok:
        add     sp, sp, #80
        mov     x0, x19
        HR
adl_fail:
        add     sp, sp, #80
        cmp     x1, #2
        b.eq    1f
        bl      error_arg_type
        HR
1:      bl      error_arg_missing
        HR
adl_range:
        add     sp, sp, #80
        bl      error_index_range
        HR

h_rend_drawhline:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x22, x0
        mov     x0, #1
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x23, x0
        mov     x0, #2
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x24, x0
        mov     x0, #3
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x25, x0
        cmp     x24, #0
        b.lt    ahv_range
        mov     x0, x19
        bl      renderer_target
        cmp     x22, x0
        b.hs    ahv_range
        cmp     x23, x1
        b.hs    ahv_range
        add     x2, x22, x24
        cmp     x2, x0
        b.hi    ahv_range
1:      cbz     x24, 2f
        mov     x0, x19
        mov     x1, x22
        mov     x2, x23
        mov     x3, x25
        bl      plot_target
        add     x22, x22, #1
        sub     x24, x24, #1
        b       1b
2:      mov     x0, x19
        HR
ahv_fail:
        cmp     x1, #2
        b.eq    1f
        bl      error_arg_type
        HR
1:      bl      error_arg_missing
        HR
ahv_range:
        bl      error_index_range
        HR

h_rend_drawvline:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x22, x0
        mov     x0, #1
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x23, x0
        mov     x0, #2
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x24, x0
        mov     x0, #3
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x25, x0
        cmp     x24, #0
        b.lt    ahv_range
        mov     x0, x19
        bl      renderer_target
        cmp     x22, x0
        b.hs    ahv_range
        cmp     x23, x1
        b.hs    ahv_range
        add     x2, x23, x24
        cmp     x2, x1
        b.hi    ahv_range
1:      cbz     x24, 2f
        mov     x0, x19
        mov     x1, x22
        mov     x2, x23
        mov     x3, x25
        bl      plot_target
        add     x23, x23, #1
        sub     x24, x24, #1
        b       1b
2:      mov     x0, x19
        HR

h_rend_drawrect:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x22, x0
        mov     x0, #1
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x23, x0
        mov     x0, #2
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x24, x0
        mov     x0, #3
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x25, x0
        mov     x0, #4
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x26, x0
        cmp     x24, #0
        b.lt    ahv_range
        cmp     x25, #0
        b.lt    ahv_range
        mov     x0, x19
        bl      renderer_target
        mov     x2, x0
        mov     x3, x1
        cmp     x22, x2
        b.hs    ahv_range
        cmp     x23, x3
        b.hs    ahv_range
        add     x4, x22, x24
        cmp     x4, x2
        b.hi    ahv_range
        add     x4, x23, x25
        cmp     x4, x3
        b.hi    ahv_range
        cbz     x24, adr_done
        cbz     x25, adr_done
        mov     x27, #0
1:      cmp     x27, x24
        b.hs    2f
        mov     x0, x19
        add     x1, x22, x27
        mov     x2, x23
        mov     x3, x26
        bl      plot_target
        mov     x0, x19
        add     x1, x22, x27
        add     x2, x23, x25
        sub     x2, x2, #1
        mov     x3, x26
        bl      plot_target
        add     x27, x27, #1
        b       1b
2:      mov     x27, #0
3:      cmp     x27, x25
        b.hs    adr_done
        mov     x0, x19
        mov     x1, x22
        add     x2, x23, x27
        mov     x3, x26
        bl      plot_target
        mov     x0, x19
        add     x1, x22, x24
        sub     x1, x1, #1
        add     x2, x23, x27
        mov     x3, x26
        bl      plot_target
        add     x27, x27, #1
        b       3b
adr_done:
        mov     x0, x19
        HR

h_rend_fillrect:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x22, x0
        mov     x0, #1
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x23, x0
        mov     x0, #2
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x24, x0
        mov     x0, #3
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x25, x0
        mov     x0, #4
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    ahv_fail
        mov     x26, x0
        cmp     x24, #0
        b.lt    ahv_range
        cmp     x25, #0
        b.lt    ahv_range
        mov     x0, x19
        bl      renderer_target
        mov     x2, x0
        mov     x3, x1
        cmp     x22, x2
        b.hs    ahv_range
        cmp     x23, x3
        b.hs    ahv_range
        add     x4, x22, x24
        cmp     x4, x2
        b.hi    ahv_range
        add     x4, x23, x25
        cmp     x4, x3
        b.hi    ahv_range
        mov     x27, #0
1:      cmp     x27, x25
        b.hs    afr_done
        mov     x28, #0
2:      cmp     x28, x24
        b.hs    3f
        mov     x0, x19
        add     x1, x22, x28
        add     x2, x23, x27
        mov     x3, x26
        bl      plot_target
        add     x28, x28, #1
        b       2b
3:      add     x27, x27, #1
        b       1b
afr_done:
        mov     x0, x19
        HR

h_rend_drawimage:
        HP
        sub     sp, sp, #96
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, adi_missing
        mov     x22, x0
        ldr     x1, [x22, #OBJ_CLASS]
        ldr     x2, =image_class
        cmp     x1, x2
        b.ne    adi_type
        mov     x0, #1
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    adi_fail
        mov     x23, x0
        mov     x0, #2
        mov     x1, x20
        mov     x2, x21
        bl      arg_int
        cmp     x1, #1
        b.ne    adi_fail
        mov     x24, x0
        ldr     x25, [x22, #OBJ_DATA]
        ldr     x0, [x25, #0]
        str     x0, [sp, #0]
        ldr     x0, [x25, #8]
        str     x0, [sp, #8]
        ldr     x0, [x25, #16]
        str     x0, [sp, #16]
        str     x23, [sp, #24]
        str     x24, [sp, #32]
        mov     x0, x19
        bl      renderer_target
        str     x0, [sp, #40]
        str     x1, [sp, #48]
        mov     x20, #0
adi_sy:
        ldr     x0, [sp, #8]
        cmp     x20, x0
        b.hs    adi_done
        mov     x21, #0
adi_sx:
        ldr     x0, [sp, #0]
        cmp     x21, x0
        b.hs    adi_next_y
        ldr     x0, [sp, #24]
        add     x0, x0, x21
        ldr     x1, [sp, #32]
        add     x1, x1, x20
        cmp     x0, #0
        b.lt    adi_next_x
        cmp     x1, #0
        b.lt    adi_next_x
        ldr     x2, [sp, #40]
        cmp     x0, x2
        b.hs    adi_next_x
        ldr     x2, [sp, #48]
        cmp     x1, x2
        b.hs    adi_next_x
        ldr     x2, [sp, #0]
        mul     x3, x20, x2
        add     x3, x3, x21
        ldr     x2, [sp, #16]
        ldrb    w3, [x2, x3]
        mov     x2, x1
        mov     x1, x0
        mov     x0, x19
        bl      plot_target
adi_next_x:
        add     x21, x21, #1
        b       adi_sx
adi_next_y:
        add     x20, x20, #1
        b       adi_sy
adi_done:
        add     sp, sp, #96
        mov     x0, x19
        HR
adi_fail:
        add     sp, sp, #96
        cmp     x1, #2
        b.ne    adi_type_only
        bl      error_arg_missing
        HR
adi_type_only:
        bl      error_arg_type
        HR
adi_missing:
        add     sp, sp, #96
        bl      error_arg_missing
        HR
adi_type:
        add     sp, sp, #96
        bl      error_arg_type
        HR
.ltorg
