; OZone4 - x86-64 USB support: UHCI host controller, enumeration,
; HID boot keyboard and CDC ECM Ethernet network adapter.

%include "defs.inc"

%define UHCI_USBCMD     0x00
%define UHCI_USBSTS     0x02
%define UHCI_USBINTR    0x04
%define UHCI_FRNUM      0x06
%define UHCI_FLBASEADD  0x08
%define UHCI_SOFMOD     0x0C
%define UHCI_PORTSC1    0x10
%define UHCI_PORTSC2    0x12

%define USB_PORT_CCS    0x0001
%define USB_PORT_CSC    0x0002
%define USB_PORT_PE     0x0004
%define USB_PORT_PEC    0x0008
%define USB_PORT_LSDA   0x0100
%define USB_PORT_PR     0x0200
%define USB_PORT_OCC    0x0800
%define USB_PORT_KEEP   0x1FF5

%define TD_PID_OUT      0xE1
%define TD_PID_IN       0x69
%define TD_PID_SETUP    0x2D

%define TD_ACTIVE       0x00800000
%define TD_ERR          0x00760000
%define TD_NAK          0x00080000

%define USB_TD_MAX      48

; ---------------------------------------------------------------
; I/O port helpers.
; edi = register offset.  Returns eax = 16-bit value.
usb_rd16:
    mov edx, [usb_io]
    add edx, edi
    xor eax, eax
    in ax, dx
    ret

; edi = register offset, esi = value.
usb_wr16:
    mov edx, [usb_io]
    add edx, edi
    mov eax, esi
    out dx, ax
    ret

; edi = register offset.  Returns eax = 32-bit value.
usb_rd32:
    mov edx, [usb_io]
    add edx, edi
    in eax, dx
    ret

; edi = register offset, esi = value.
usb_wr32:
    mov edx, [usb_io]
    add edx, edi
    mov eax, esi
    out dx, eax
    ret

; Returns full 64-bit TSC.
usb_now:
    rdtsc
    shl rdx, 32
    or rax, rdx
    ret

; rdi = milliseconds.
usb_delay_ms:
    shl rdi, 20
    rdtsc
    shl rdx, 32
    or rax, rdx
    add rdi, rax
.loop:
    rdtsc
    shl rdx, 32
    or rax, rdx
    cmp rax, rdi
    jb .loop
    ret

; ---------------------------------------------------------------
; Find the PIIX3/PIIX4 UHCI controller and enable I/O and bus master.
; Returns rax = I/O base, or 0.
usb_pci_find:
    PROLOG
    xor r12d, r12d
.slot:
    xor r13d, r13d
.func:
    xor edi, edi
    mov esi, r12d
    mov edx, r13d
    xor ecx, ecx
    call pci_read32
    cmp eax, 0x70208086
    je .found
    cmp eax, 0x71128086
    je .found
    inc r13d
    cmp r13d, 8
    jb .func
    inc r12d
    cmp r12d, 32
    jb .slot
    xor eax, eax
    EPILOG
.found:
    xor edi, edi
    mov esi, r12d
    mov edx, r13d
    mov ecx, 0x20
    call pci_read32
    and eax, 0xFFFFFFE0
    test eax, eax
    jz .none
    mov r14d, eax
    xor edi, edi
    mov esi, r12d
    mov edx, r13d
    mov ecx, 0x04
    call pci_read32
    or eax, 0x00000005
    mov r8d, eax
    xor edi, edi
    mov esi, r12d
    mov edx, r13d
    mov ecx, 0x04
    call pci_write32
    mov eax, r14d
    EPILOG
.none:
    xor eax, eax
    EPILOG

; ---------------------------------------------------------------
; Transfer descriptor setup.
; rdi = TD pointer, esi = dev addr, edx = endpoint, ecx = PID,
; r8d = data toggle, r9d = max length, r10 = buffer, r11d = link.
; usb_td_ls holds the low-speed flag.
usb_td_init:
    mov [rdi], r11d
    mov eax, 0x18800000
    cmp qword [usb_td_ls], 0
    je .no_ls
    or eax, 0x04000000
.no_ls:
    mov [rdi + 4], eax
    mov eax, ecx
    and eax, 0xFF
    mov ecx, r8d
    and ecx, 1
    shl ecx, 19
    or eax, ecx
    mov ecx, esi
    and ecx, 0x7F
    shl ecx, 8
    or eax, ecx
    mov ecx, edx
    and ecx, 0x0F
    shl ecx, 15
    or eax, ecx
    mov ecx, r9d
    test ecx, ecx
    jnz .len_nonzero
    mov ecx, 0x7FF
    jmp .len_ok
.len_nonzero:
    dec ecx
    and ecx, 0x7FF
.len_ok:
    shl ecx, 21
    or eax, ecx
    mov [rdi + 8], eax
    mov [rdi + 12], r10d
    ret

; Remove the control schedule and deactivate the first TD.
usb_td_abort:
    PROLOG
    mov qword [usb_qh_ctrl + 4], 1
    mfence
    mov edi, 1
    call usb_delay_ms
    lea rax, [usb_td_pool]
    and dword [rax + 4], 0xFF7FFFFF
    mfence
    EPILOG

; ---------------------------------------------------------------
; Control transfer.
; rdi = bmRequestType, rsi = bRequest, rdx = wValue, rcx = wIndex,
; r8 = wLength, r9 = buffer pointer.  Returns rax = 0 or -1.
usb_ctrl:
    PROLOG
    sub rsp, 64
    mov [rsp + 0], rdi
    mov [rsp + 8], rsi
    mov [rsp + 16], rdx
    mov [rsp + 24], rcx
    mov [rsp + 32], r8
    mov [rsp + 40], r9

    mov al, [rsp + 0]
    mov [usb_setup + 0], al
    mov al, [rsp + 8]
    mov [usb_setup + 1], al
    mov ax, [rsp + 16]
    mov [usb_setup + 2], ax
    mov ax, [rsp + 24]
    mov [usb_setup + 4], ax
    mov ax, [rsp + 32]
    mov [usb_setup + 6], ax

    mov rax, [usb_ls]
    mov [usb_td_ls], rax

    lea r12, [usb_td_pool]
    mov rbx, r12
    mov r13, r12
    mov qword [rsp + 48], 0

    ; Setup stage TD.
    mov rdi, r12
    mov esi, [usb_cur_addr]
    xor edx, edx
    mov ecx, TD_PID_SETUP
    xor r8d, r8d
    mov r9d, 8
    lea r10, [usb_setup]
    mov r11d, 1
    call usb_td_init
    inc qword [rsp + 48]
    add rbx, 16

    ; Data stage TDs.
    mov r14, [rsp + 32]
    xor r15d, r15d
    mov ebp, 1
.data_loop:
    test r14, r14
    jz .status_stage
    mov rax, [usb_ep0_mps]
    cmp rax, r14
    jbe .chunk_ok
    mov rax, r14
.chunk_ok:
    mov [rsp + 56], rax
    mov rdi, rbx
    mov esi, [usb_cur_addr]
    xor edx, edx
    mov ecx, TD_PID_IN
    test qword [rsp + 0], 0x80
    jnz .pid_ok
    mov ecx, TD_PID_OUT
.pid_ok:
    mov r8d, ebp
    mov r9d, [rsp + 56]
    mov r10, [rsp + 40]
    add r10, r15
    mov r11d, 1
    call usb_td_init
    lea rax, [rbx]
    or eax, 4
    mov [r13], eax
    mov r13, rbx
    add rbx, 16
    inc qword [rsp + 48]
    mov rax, [rsp + 56]
    add r15, rax
    sub r14, rax
    xor ebp, 1
    jmp .data_loop

.status_stage:
    mov rdi, rbx
    mov esi, [usb_cur_addr]
    xor edx, edx
    mov ecx, TD_PID_OUT
    test qword [rsp + 0], 0x80
    jnz .status_pid_ok
    mov ecx, TD_PID_IN
.status_pid_ok:
    mov r8d, 1
    xor r9d, r9d
    lea r10, [usb_dummy_buf]
    mov r11d, 1
    call usb_td_init
    lea rax, [rbx]
    or eax, 4
    mov [r13], eax
    inc qword [rsp + 48]

    ; Link the QH to the first TD and wait.
    mfence
    lea rax, [usb_td_pool]
    mov [usb_qh_ctrl + 4], eax
    mfence
    call usb_now
    mov rcx, 1000000000
    add rax, rcx
    mov [rsp + 32], rax
.poll:
    xor ebx, ebx
.scan:
    cmp rbx, [rsp + 48]
    jae .success
    mov rcx, rbx
    shl rcx, 4
    lea rdx, [usb_td_pool]
    add rdx, rcx
    mov eax, [rdx + 4]
    test eax, TD_ACTIVE
    jnz .not_done
    test eax, TD_ERR
    jnz .fail
    inc rbx
    jmp .scan
.not_done:
    call usb_now
    cmp rax, [rsp + 32]
    jb .poll
.fail:
    mov qword [usb_qh_ctrl + 4], 1
    mfence
    mov edi, 1
    call usb_delay_ms
    mov rax, -1
    add rsp, 64
    EPILOG
.success:
    mov qword [usb_qh_ctrl + 4], 1
    mfence
    xor eax, eax
    add rsp, 64
    EPILOG

; ---------------------------------------------------------------
; Enumerate the device on one root port.
; rdi = port index (0 or 1).
usb_enumerate_port:
    PROLOG
    mov r12, rdi
    mov r13d, UHCI_PORTSC1
    mov eax, r12d
    add eax, eax
    add r13d, eax

    mov edi, r13d
    call usb_rd16
    mov r14d, eax
    test r14d, USB_PORT_CCS
    jz .done

    ; Clear change bits, then reset the port.
    mov edi, r13d
    call usb_rd16
    and eax, USB_PORT_KEEP
    or eax, USB_PORT_CSC | USB_PORT_PEC | USB_PORT_OCC
    mov esi, eax
    mov edi, r13d
    call usb_wr16

    mov edi, r13d
    call usb_rd16
    and eax, USB_PORT_KEEP
    or eax, USB_PORT_PR
    mov esi, eax
    mov edi, r13d
    call usb_wr16

    mov ecx, 2000000
.rst_wait:
    mov edi, r13d
    call usb_rd16
    test eax, USB_PORT_PR
    jz .rst_done
    pause
    dec ecx
    jnz .rst_wait
.rst_done:
    mov edi, 10
    call usb_delay_ms

    ; Clear change bits again and check the port.
    mov edi, r13d
    call usb_rd16
    and eax, USB_PORT_KEEP
    or eax, USB_PORT_CSC | USB_PORT_PEC | USB_PORT_OCC
    mov esi, eax
    mov edi, r13d
    call usb_wr16

    mov edi, r13d
    call usb_rd16
    mov r14d, eax
    test r14d, USB_PORT_CCS
    jz .done

    test r14d, USB_PORT_PE
    jnz .enabled
    mov edi, r13d
    call usb_rd16
    and eax, USB_PORT_KEEP
    or eax, USB_PORT_PE
    mov esi, eax
    mov edi, r13d
    call usb_wr16
    mov edi, 5
    call usb_delay_ms
    mov edi, r13d
    call usb_rd16
    mov r14d, eax
.enabled:
    mov eax, r14d
    shr eax, 8
    and eax, 1
    mov [usb_ls], rax

    mov qword [usb_cur_addr], 0
    call usb_alloc_addr
    mov [usb_enum_new_addr], rax
    call usb_enumerate
    test rax, rax
    jnz .mark_fail

    mov rax, [usb_enum_kind]
    cmp rax, 1
    je .kbd
    cmp rax, 2
    je .hub
    cmp rax, 3
    je .net
    jmp .mark
.kbd:
    call usb_configure_kbd
    jmp .mark
.hub:
    call usb_configure_hub
    jmp .mark
.net:
    call usb_configure_net
.mark:
    lea rax, [usb_port_done]
    mov byte [rax + r12], 1
    jmp .done
.mark_fail:
    lea rax, [usb_port_done]
    mov byte [rax + r12], 1
.done:
    EPILOG

; ---------------------------------------------------------------
; Enumerate the device at usb_cur_addr.  Returns rax = 0 when a
; keyboard or network device was found, -1 otherwise.
usb_enumerate:
    PROLOG
    sub rsp, 192

    mov qword [usb_cur_addr], 0
    mov qword [usb_ep0_mps], 8
    mov qword [usb_enum_kind], 0

    ; GET_DESCRIPTOR(Device, 8 bytes).
    mov edi, 0x80
    mov esi, 6
    mov edx, 0x0100
    xor ecx, ecx
    mov r8d, 8
    lea r9, [usb_desc_buf]
    call usb_ctrl
    test rax, rax
    jnz .fail
    movzx eax, byte [usb_desc_buf + 7]
    cmp eax, 8
    jb .mps_ok
    cmp eax, 64
    ja .mps_ok
    mov [usb_ep0_mps], rax
.mps_ok:

    ; GET_DESCRIPTOR(Device, 18 bytes).
    mov edi, 0x80
    mov esi, 6
    mov edx, 0x0100
    xor ecx, ecx
    mov r8d, 18
    lea r9, [usb_desc_buf]
    call usb_ctrl
    test rax, rax
    jnz .fail

    movzx eax, byte [usb_desc_buf + 15]
    mov [rsp + 0], rax
    movzx eax, byte [usb_desc_buf + 17]
    mov [rsp + 8], rax
    movzx eax, byte [usb_desc_buf + 4]
    mov [rsp + 16], rax

    ; SET_ADDRESS.
    mov edx, [usb_enum_new_addr]
    xor edi, edi
    mov esi, 5
    xor ecx, ecx
    xor r8d, r8d
    lea r9, [usb_dummy_buf]
    call usb_ctrl
    test rax, rax
    jnz .fail
    mov rax, [usb_enum_new_addr]
    mov [usb_cur_addr], rax
    mov edi, 2
    call usb_delay_ms

    ; Pick the CDC ECM configuration when the device has two.
    mov qword [rsp + 24], 0
    cmp qword [rsp + 8], 2
    jb .cfg_index_ok
    cmp qword [rsp + 16], 2
    jne .cfg_index_ok
    mov qword [rsp + 24], 1
.cfg_index_ok:

    ; GET_DESCRIPTOR(Configuration, 9 bytes).
    mov edi, 0x80
    mov esi, 6
    mov edx, 0x0200
    mov rax, [rsp + 24]
    or edx, eax
    xor ecx, ecx
    mov r8d, 9
    lea r9, [usb_cfg_buf]
    call usb_ctrl
    test rax, rax
    jnz .fail

    movzx eax, word [usb_cfg_buf + 2]
    cmp eax, 9
    jae .total_ok
    mov eax, 9
.total_ok:
    cmp eax, 256
    jbe .total_clamped
    mov eax, 256
.total_clamped:
    mov [rsp + 32], rax

    movzx eax, byte [usb_cfg_buf + 5]
    test eax, eax
    jnz .bcfg_ok
    mov eax, 1
.bcfg_ok:
    mov [usb_enum_bconfig], rax

    ; GET_DESCRIPTOR(Configuration, wTotalLength).
    mov edi, 0x80
    mov esi, 6
    mov edx, 0x0200
    mov rax, [rsp + 24]
    or edx, eax
    xor ecx, ecx
    mov r8, [rsp + 32]
    lea r9, [usb_cfg_buf]
    call usb_ctrl
    test rax, rax
    jnz .fail

    ; Clear parse state.
    mov qword [rsp + 48], 0
    mov qword [rsp + 56], 0
    mov qword [rsp + 64], 0
    mov qword [rsp + 72], 0
    mov qword [rsp + 80], 0
    mov qword [rsp + 88], 0
    mov qword [rsp + 96], 0
    mov qword [rsp + 104], 0
    mov qword [rsp + 112], 0
    mov qword [rsp + 120], 0
    mov qword [rsp + 128], 0
    mov qword [rsp + 136], 0
    mov qword [rsp + 144], 0
    mov qword [rsp + 152], 0
    mov qword [rsp + 160], 0

    lea r12, [usb_cfg_buf]
    xor r13d, r13d
    mov r14, [rsp + 32]
.parse_loop:
    cmp r13, r14
    jae .parse_done
    lea rax, [r12 + r13]
    movzx r15d, byte [rax]
    cmp r15d, 2
    jb .parse_done
    lea rcx, [r13 + r15]
    cmp rcx, r14
    ja .parse_done
    movzx edx, byte [rax + 1]
    cmp edx, 4
    je .d_iface
    cmp edx, 0x24
    je .d_cs
    cmp edx, 5
    je .d_ep
    jmp .parse_next

.d_iface:
    mov qword [rsp + 64], 0
    mov qword [rsp + 72], 0
    movzx r8d, byte [rax + 5]
    movzx r9d, byte [rax + 3]
    movzx r10d, byte [rax + 2]
    cmp r8d, 3
    je .d_if_hid
    cmp r8d, 9
    je .d_if_hub
    cmp r8d, 2
    je .d_if_cdc
    cmp r8d, 10
    je .d_if_data
    jmp .parse_next
.d_if_hid:
    mov qword [rsp + 56], 1
    movzx ecx, byte [rax + 6]
    cmp ecx, 1
    je .d_if_kbd
    movzx ecx, byte [rax + 7]
    cmp ecx, 1
    jne .parse_next
.d_if_kbd:
    mov qword [rsp + 64], 1
    mov [rsp + 104], r10
    jmp .parse_next
.d_if_hub:
    mov qword [rsp + 48], 1
    jmp .parse_next
.d_if_cdc:
    movzx ecx, byte [rax + 6]
    cmp ecx, 6
    jne .parse_next
    inc r10
    mov [rsp + 80], r10
    jmp .parse_next
.d_if_data:
    cmp r9d, 1
    jne .parse_next
    inc r10
    mov [rsp + 88], r10
    mov qword [rsp + 72], 1
    jmp .parse_next

.d_cs:
    cmp r15d, 4
    jb .parse_next
    movzx edx, byte [rax + 2]
    cmp edx, 0x0F
    jne .parse_next
    movzx edx, byte [rax + 3]
    mov [rsp + 96], rdx
    jmp .parse_next

.d_ep:
    cmp qword [rsp + 64], 0
    jne .ep_kbd
    cmp qword [rsp + 72], 0
    jne .ep_net
    jmp .parse_next
.ep_kbd:
    movzx edx, byte [rax + 2]
    test edx, 0x80
    jz .parse_next
    movzx ecx, byte [rax + 3]
    and ecx, 3
    cmp ecx, 3
    jne .parse_next
    and edx, 0x0F
    mov [rsp + 112], rdx
    movzx edx, word [rax + 4]
    and edx, 0x7FF
    mov [rsp + 120], rdx
    movzx edx, byte [rax + 6]
    mov [rsp + 128], rdx
    jmp .parse_next
.ep_net:
    movzx ecx, byte [rax + 3]
    and ecx, 3
    cmp ecx, 2
    jne .parse_next
    movzx edx, byte [rax + 2]
    mov ecx, edx
    and ecx, 0x0F
    movzx r8d, word [rax + 4]
    and r8d, 0x7FF
    test edx, 0x80
    jz .ep_net_out
    mov [rsp + 136], rcx
    mov [rsp + 152], r8
    jmp .parse_next
.ep_net_out:
    mov [rsp + 144], rcx
    mov [rsp + 160], r8

.parse_next:
    add r13, r15
    jmp .parse_loop

.parse_done:
    mov rax, [rsp + 136]
    test rax, rax
    jz .no_net
    mov rax, [rsp + 144]
    test rax, rax
    jz .no_net
    mov rax, [rsp + 80]
    dec rax
    mov [usb_net_ctrl_iface], rax
    mov rax, [rsp + 88]
    dec rax
    mov [usb_net_data_iface], rax
    mov rax, [rsp + 96]
    mov [usb_net_mac_str_idx], rax
    mov rax, [rsp + 136]
    mov [usb_net_in_ep], rax
    mov rax, [rsp + 144]
    mov [usb_net_out_ep], rax
    mov rax, [rsp + 152]
    mov [usb_net_in_mps], rax
    mov rax, [rsp + 160]
    mov [usb_net_out_mps], rax
    mov qword [usb_enum_kind], 3
    jmp .kind_ok

.no_net:
    cmp qword [rsp + 48], 0
    jne .kind_hub
    cmp qword [rsp + 16], 9
    je .kind_hub
    mov rax, [rsp + 112]
    test rax, rax
    jz .fail
    mov [usb_enum_kbd_ep], rax
    mov rax, [rsp + 104]
    mov [usb_enum_kbd_iface], rax
    mov rax, [rsp + 120]
    mov [usb_enum_kbd_mps], rax
    mov rax, [rsp + 128]
    mov [usb_enum_kbd_interval], rax
    mov qword [usb_enum_kind], 1
    jmp .kind_ok

.kind_hub:
    mov qword [usb_enum_kind], 2

.kind_ok:
    xor eax, eax
    add rsp, 192
    EPILOG
.fail:
    mov rax, -1
    add rsp, 192
    EPILOG

; ---------------------------------------------------------------
; Keyboard configuration and polling.
usb_configure_kbd:
    PROLOG
    ; SET_CONFIGURATION.
    xor edi, edi
    mov esi, 9
    mov edx, [usb_enum_bconfig]
    xor ecx, ecx
    xor r8d, r8d
    lea r9, [usb_dummy_buf]
    call usb_ctrl

    ; SET_PROTOCOL(boot).
    mov edi, 0x21
    mov esi, 0x0B
    xor edx, edx
    mov ecx, [usb_enum_kbd_iface]
    xor r8d, r8d
    lea r9, [usb_dummy_buf]
    call usb_ctrl

    ; SET_IDLE(0).
    mov edi, 0x21
    mov esi, 0x0A
    xor edx, edx
    mov ecx, [usb_enum_kbd_iface]
    xor r8d, r8d
    lea r9, [usb_dummy_buf]
    call usb_ctrl

    mov rax, [usb_cur_addr]
    mov [usb_kbd_addr], rax
    mov rax, [usb_enum_kbd_ep]
    mov [usb_kbd_ep], rax
    mov rax, [usb_enum_kbd_mps]
    mov [usb_kbd_mps], rax
    mov rax, [usb_ls]
    mov [usb_kbd_ls], rax
    mov qword [usb_kbd_toggle], 0
    mov qword [usb_kbd_prev], 0
    mov qword [usb_kbd_prev + 4], 0
    mov qword [usb_kbd_active], 1
    call usb_kbd_arm
    EPILOG

usb_kbd_arm:
    PROLOG
    mov rax, [usb_kbd_ls]
    mov [usb_td_ls], rax
    lea rdi, [usb_td_kbd]
    mov esi, [usb_kbd_addr]
    mov edx, [usb_kbd_ep]
    mov ecx, TD_PID_IN
    mov r8d, [usb_kbd_toggle]
    mov r9, [usb_kbd_mps]
    lea r10, [usb_kbd_buf]
    mov r11d, 1
    call usb_td_init
    mfence
    lea rax, [usb_td_kbd]
    mov [usb_qh_int + 4], eax
    mfence
    EPILOG

; Process one 8-byte HID boot report.
usb_process_report:
    PROLOG
    lea r12, [usb_kbd_buf]
    lea r13, [usb_kbd_prev]
    movzx eax, byte [r12]
    and eax, 0x22
    mov rbp, rax
    xor r14d, r14d
.key_loop:
    movzx r15d, byte [r12 + 2 + r14]
    test r15d, r15d
    jz .key_next
    xor ebx, ebx
.prev_loop:
    movzx eax, byte [r13 + rbx]
    cmp eax, r15d
    je .key_next
    inc ebx
    cmp ebx, 6
    jb .prev_loop

    cmp r15d, 0x28
    je .k_enter
    cmp r15d, 0x29
    je .k_esc
    cmp r15d, 0x2A
    je .k_bsp
    cmp r15d, 0x2B
    je .k_tab
    cmp r15d, 0x2C
    je .k_space
    cmp r15d, 0x52
    je .k_up
    mov eax, r15d
    sub eax, 4
    cmp eax, 0x34
    ja .key_next
    test rbp, rbp
    jz .unshifted
    lea rcx, [hid_shifted]
    jmp .table_ok
.unshifted:
    lea rcx, [hid_unshifted]
.table_ok:
    movzx edi, byte [rcx + rax]
    test edi, edi
    jz .key_next
    call input_push
    jmp .key_next
.k_enter:
    mov edi, 13
    call input_push
    jmp .key_next
.k_esc:
    mov edi, KEY_STOP
    call input_push
    jmp .key_next
.k_bsp:
    mov edi, 0x7F
    call input_push
    jmp .key_next
.k_tab:
    mov edi, 9
    call input_push
    jmp .key_next
.k_space:
    mov edi, ' '
    call input_push
    jmp .key_next
.k_up:
    mov edi, KEY_UP
    test rbp, rbp
    jz .up_push
    mov edi, KEY_UP_FWD
.up_push:
    call input_push
.key_next:
    inc r14d
    cmp r14d, 6
    jb .key_loop

    mov eax, [r12 + 2]
    mov [r13], eax
    mov ax, [r12 + 6]
    mov [r13 + 4], ax
    EPILOG

; Called from platform_keyboard_poll.
usb_poll:
    PROLOG
    cmp qword [usb_present], 0
    je .done

    cmp byte [usb_port_done], 0
    jne .check_port1
    mov edi, UHCI_PORTSC1
    call usb_rd16
    test eax, USB_PORT_CCS
    jz .check_port1
    xor edi, edi
    call usb_enumerate_port
.check_port1:
    cmp byte [usb_port_done + 1], 0
    jne .kbd
    mov edi, UHCI_PORTSC2
    call usb_rd16
    test eax, USB_PORT_CCS
    jz .kbd
    mov edi, 1
    call usb_enumerate_port

.kbd:
    cmp qword [usb_kbd_active], 0
    je .done
    lea rbx, [usb_td_kbd]
    mov eax, [rbx + 4]
    test eax, TD_ACTIVE
    jnz .done
    test eax, TD_ERR
    jnz .kbd_rearm
    and eax, 0x7FF
    inc eax
    and eax, 0x7FF
    cmp eax, 8
    jb .kbd_toggle
    call usb_process_report
.kbd_toggle:
    xor qword [usb_kbd_toggle], 1
.kbd_rearm:
    call usb_kbd_arm
.done:
    EPILOG

; ---------------------------------------------------------------
; USB hub configuration and downstream enumeration.
usb_configure_hub:
    PROLOG
    mov rax, [usb_cur_addr]
    mov [usb_hub_addr], rax

    ; SET_CONFIGURATION on the hub.
    xor edi, edi
    mov esi, 9
    mov edx, [usb_enum_bconfig]
    xor ecx, ecx
    xor r8d, r8d
    lea r9, [usb_dummy_buf]
    call usb_ctrl
    test rax, rax
    jnz .done

    ; GET_DESCRIPTOR(Hub) for bNbrPorts.
    mov edi, 0xA0
    mov esi, 6
    mov edx, 0x2900
    xor ecx, ecx
    mov r8d, 9
    lea r9, [usb_desc_buf]
    call usb_ctrl
    test rax, rax
    jnz .done
    movzx eax, byte [usb_desc_buf + 2]
    test eax, eax
    jz .done
    cmp eax, 8
    jbe .nports_ok
    mov eax, 8
.nports_ok:
    mov [usb_hub_nports], rax
    mov qword [usb_hub_port], 1

.port_loop:
    mov rax, [usb_hub_port]
    cmp rax, [usb_hub_nports]
    ja .done

    mov rax, [usb_hub_addr]
    mov [usb_cur_addr], rax
    mov r12, [usb_hub_port]

    ; SET_FEATURE(PORT_POWER = 8).
    mov edi, 0x23
    mov esi, 3
    mov edx, 8
    mov ecx, r12d
    xor r8d, r8d
    lea r9, [usb_dummy_buf]
    call usb_ctrl
    mov edi, 20
    call usb_delay_ms

    ; GET_STATUS port.
    mov rax, [usb_hub_addr]
    mov [usb_cur_addr], rax
    mov edi, 0xA3
    xor esi, esi
    xor edx, edx
    mov ecx, r12d
    mov r8d, 4
    lea r9, [usb_port_status]
    call usb_ctrl
    test rax, rax
    jnz .next_port
    movzx eax, word [usb_port_status]
    test eax, 1
    jz .next_port

    ; SET_FEATURE(PORT_RESET = 4).
    mov rax, [usb_hub_addr]
    mov [usb_cur_addr], rax
    mov edi, 0x23
    mov esi, 3
    mov edx, 4
    mov ecx, r12d
    xor r8d, r8d
    lea r9, [usb_dummy_buf]
    call usb_ctrl
    mov edi, 60
    call usb_delay_ms

    ; CLEAR_FEATURE(C_PORT_RESET = 20).
    mov rax, [usb_hub_addr]
    mov [usb_cur_addr], rax
    mov edi, 0x23
    mov esi, 1
    mov edx, 20
    mov ecx, r12d
    xor r8d, r8d
    lea r9, [usb_dummy_buf]
    call usb_ctrl

    ; Read port status again.
    mov rax, [usb_hub_addr]
    mov [usb_cur_addr], rax
    mov edi, 0xA3
    xor esi, esi
    xor edx, edx
    mov ecx, r12d
    mov r8d, 4
    lea r9, [usb_port_status]
    call usb_ctrl
    test rax, rax
    jnz .next_port
    movzx eax, word [usb_port_status]
    test eax, 1
    jz .next_port
    shr eax, 9
    and eax, 1
    mov [usb_ls], rax

    ; Enumerate the downstream device.
    mov qword [usb_cur_addr], 0
    call usb_alloc_addr
    mov [usb_enum_new_addr], rax
    call usb_enumerate
    test rax, rax
    jnz .next_port
    mov rax, [usb_enum_kind]
    cmp rax, 1
    je .down_kbd
    cmp rax, 3
    je .down_net
    jmp .next_port
.down_kbd:
    call usb_configure_kbd
    jmp .next_port
.down_net:
    call usb_configure_net
.next_port:
    inc qword [usb_hub_port]
    jmp .port_loop
.done:
    EPILOG

; Returns rax = next USB device address.
usb_alloc_addr:
    mov rax, [usb_next_addr]
    lea rcx, [rax + 1]
    mov [usb_next_addr], rcx
    ret

; ---------------------------------------------------------------
; USB CDC ECM network configuration.
usb_configure_net:
    PROLOG
    ; SET_CONFIGURATION.
    xor edi, edi
    mov esi, 9
    mov edx, [usb_enum_bconfig]
    xor ecx, ecx
    xor r8d, r8d
    lea r9, [usb_dummy_buf]
    call usb_ctrl
    test rax, rax
    jnz .fail

    ; SET_INTERFACE(data, alternate setting 1).
    mov edi, 1
    mov esi, 0x0B
    mov edx, 1
    mov ecx, [usb_net_data_iface]
    xor r8d, r8d
    lea r9, [usb_dummy_buf]
    call usb_ctrl
    test rax, rax
    jnz .fail

    ; Enable directed and broadcast packets.
    mov edi, 0x000C
    call usb_net_set_filter

    ; Default MAC.
    lea rcx, [usb_net_mac]
    mov byte [rcx + 0], 2
    mov byte [rcx + 1], 0
    mov byte [rcx + 2], 0
    mov byte [rcx + 3], 0
    mov byte [rcx + 4], 0
    mov byte [rcx + 5], 1

    ; Fetch the MAC address string descriptor.
    mov r12, [usb_net_mac_str_idx]
    test r12, r12
    jz .active
    mov edi, 0x80
    mov esi, 6
    mov edx, 0x0300
    or edx, r12d
    mov ecx, 0x0409
    mov r8d, 2
    lea r9, [usb_string_buf]
    call usb_ctrl
    test rax, rax
    jnz .active
    movzx r12d, byte [usb_string_buf]
    cmp r12d, 4
    jb .active
    cmp r12d, 255
    jbe .str_len_ok
    mov r12d, 255
.str_len_ok:
    mov edi, 0x80
    mov esi, 6
    mov edx, 0x0300
    mov rax, [usb_net_mac_str_idx]
    or edx, eax
    mov ecx, 0x0409
    mov r8d, r12d
    lea r9, [usb_string_buf]
    call usb_ctrl
    test rax, rax
    jnz .active
    lea rdi, [usb_string_buf]
    mov esi, 60
    lea rdx, [usb_net_mac_str]
    call usb_parse_string
    mov rsi, rax
    test rsi, rsi
    jz .active
    lea rdi, [usb_net_mac_str]
    call usb_net_parse_mac

.active:
    mov rax, [usb_cur_addr]
    mov [usb_net_addr], rax
    mov rax, [usb_ls]
    mov [usb_net_ls], rax
    mov qword [usb_net_toggle_in], 0
    mov qword [usb_net_toggle_out], 0
    mov qword [usb_net_promisc], 0
    mov qword [usb_net_active], 1
    xor eax, eax
    EPILOG
.fail:
    mov rax, -1
    EPILOG

; rdi = UTF-16LE descriptor, rsi = max chars, rdx = dest.
; Returns rax = ASCII length.
usb_parse_string:
    movzx ecx, byte [rdi]
    cmp ecx, 2
    jbe .empty
    sub ecx, 2
    shr ecx, 1
    cmp rcx, rsi
    jbe .len_ok
    mov rcx, rsi
.len_ok:
    xor r8d, r8d
    xor r9d, r9d
.loop:
    cmp r8, rcx
    jae .done
    movzx eax, word [rdi + 2 + r8*2]
    test al, al
    jz .done
    mov [rdx + r9], al
    inc r9
    inc r8
    jmp .loop
.done:
    mov rax, r9
    ret
.empty:
    xor eax, eax
    ret

; rdi = ASCII string, rsi = length.  Parse 12 hex digits into usb_net_mac.
usb_net_parse_mac:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    xor r14d, r14d
    xor r15d, r15d
    xor ebx, ebx
    xor ebp, ebp
.loop:
    cmp r14, r13
    jae .done
    movzx eax, byte [r12 + r14]
    inc r14
    cmp al, '0'
    jb .loop
    cmp al, '9'
    jbe .digit_dec
    or al, 0x20
    cmp al, 'a'
    jb .loop
    cmp al, 'f'
    ja .loop
    sub al, 87
    jmp .digit
.digit_dec:
    sub al, '0'
.digit:
    shl ebx, 4
    or ebx, eax
    inc ebp
    cmp ebp, 2
    jne .loop
    xor ebp, ebp
    cmp r15, 6
    jae .loop
    lea rcx, [usb_net_mac]
    mov [rcx + r15], bl
    inc r15
    xor ebx, ebx
    jmp .loop
.done:
    cmp r15, 6
    je .ok
    lea rcx, [usb_net_mac]
    mov byte [rcx + 0], 2
    mov byte [rcx + 1], 0
    mov byte [rcx + 2], 0
    mov byte [rcx + 3], 0
    mov byte [rcx + 4], 0
    mov byte [rcx + 5], 1
.ok:
    EPILOG

; edi = packet filter value.
usb_net_set_filter:
    PROLOG
    mov r10d, edi
    cmp qword [usb_present], 0
    je .done
    mov edi, 0x21
    mov esi, 0x43
    mov edx, r10d
    mov ecx, [usb_net_ctrl_iface]
    xor r8d, r8d
    lea r9, [usb_dummy_buf]
    call usb_ctrl
.done:
    EPILOG

; edi = 1 to enable promiscuous mode, 0 to disable.
usb_net_set_promisc:
    PROLOG
    cmp qword [usb_net_active], 0
    je .done
    mov rax, rdi
    mov [usb_net_promisc], rax
    mov edi, 0x000C
    test rax, rax
    jz .filter_ok
    mov edi, 0x001F
.filter_ok:
    call usb_net_set_filter
.done:
    EPILOG

; rdi = frame pointer, rsi = length.  Returns rax = 0 or -1.
usb_net_tx:
    PROLOG
    sub rsp, 64
    mov [rsp + 0], rdi
    mov [rsp + 8], rsi
    cmp qword [usb_net_active], 0
    je .fail
    test rsi, rsi
    jz .fail
    cmp rsi, 1518
    ja .fail

    mov r12, [usb_net_out_mps]
    test r12, r12
    jnz .mps_ok
    mov r12, 64
.mps_ok:
    mov rax, [usb_net_ls]
    mov [usb_td_ls], rax
    lea r13, [usb_td_pool]
    mov rbx, r13
    mov rbp, r13
    mov qword [rsp + 16], 0
    mov qword [rsp + 24], 0
    mov r14, [rsp + 8]
    mov r15, [usb_net_toggle_out]

    ; Need a zero-length packet when length is a multiple of mps.
    mov rax, r14
    xor edx, edx
    div r12
    mov qword [rsp + 40], rdx

.build_loop:
    test r14, r14
    jz .build_zlp_check
    mov r9, r12
    cmp r9, r14
    jbe .chunk_ok
    mov r9, r14
.chunk_ok:
    mov [rsp + 32], r9
    lea r10, [usb_dummy_buf]
    test r9, r9
    jz .buf_ok
    mov r10, [rsp + 0]
    add r10, [rsp + 24]
.buf_ok:
    mov rdi, rbx
    mov esi, [usb_net_addr]
    mov edx, [usb_net_out_ep]
    mov ecx, TD_PID_OUT
    mov r8d, r15d
    mov r11d, 1
    call usb_td_init
    cmp rbx, rbp
    je .no_link
    lea rax, [rbx]
    or eax, 4
    mov [rbp], eax
.no_link:
    mov rbp, rbx
    add rbx, 16
    inc qword [rsp + 16]
    xor r15d, 1
    mov rax, [rsp + 32]
    add [rsp + 24], rax
    sub r14, rax
    jmp .build_loop

.build_zlp_check:
    cmp qword [rsp + 40], 0
    jne .chain_done
    mov rdi, rbx
    mov esi, [usb_net_addr]
    mov edx, [usb_net_out_ep]
    mov ecx, TD_PID_OUT
    mov r8d, r15d
    xor r9d, r9d
    lea r10, [usb_dummy_buf]
    mov r11d, 1
    call usb_td_init
    cmp rbx, rbp
    je .no_link2
    lea rax, [rbx]
    or eax, 4
    mov [rbp], eax
.no_link2:
    mov rbp, rbx
    add rbx, 16
    inc qword [rsp + 16]
    xor r15d, 1

.chain_done:
    mfence
    lea rax, [usb_td_pool]
    mov [usb_qh_ctrl + 4], eax
    mfence
    call usb_now
    mov rcx, 1000000000
    add rax, rcx
    mov [rsp + 48], rax
.poll:
    xor ebx, ebx
.scan:
    cmp rbx, [rsp + 16]
    jae .success
    mov rcx, rbx
    shl rcx, 4
    lea rdx, [usb_td_pool]
    add rdx, rcx
    mov eax, [rdx + 4]
    test eax, TD_ACTIVE
    jnz .not_done
    test eax, TD_ERR
    jnz .fail
    inc rbx
    jmp .scan
.not_done:
    call usb_now
    cmp rax, [rsp + 48]
    jb .poll
.fail:
    mov qword [usb_qh_ctrl + 4], 1
    mfence
    mov edi, 1
    call usb_delay_ms
    mov rax, -1
    add rsp, 64
    EPILOG
.success:
    mov qword [usb_qh_ctrl + 4], 1
    mfence
    mov [usb_net_toggle_out], r15
    xor eax, eax
    add rsp, 64
    EPILOG

; rdi = buffer pointer, rsi = maximum length.
; Returns rax = frame length, or 0 when no frame is waiting.
usb_net_rx:
    PROLOG
    sub rsp, 48
    mov [rsp + 0], rdi
    mov [rsp + 8], rsi
    cmp qword [usb_net_active], 0
    je .none
    test rsi, rsi
    jz .none

    mov r12, [usb_net_in_mps]
    test r12, r12
    jnz .mps_ok
    mov r12, 64
.mps_ok:
    mov rax, [usb_net_ls]
    mov [usb_td_ls], rax
    xor r13d, r13d
    mov r14, [usb_net_toggle_in]
    mov r15, [usb_net_in_ep]

.rx_loop:
    mov rax, [rsp + 8]
    sub rax, r13
    jz .done_frame
    mov r9, r12
    cmp r9, rax
    jbe .chunk_ok
    mov r9, rax
.chunk_ok:
    mov [rsp + 16], r9
    lea rdi, [usb_td_pool]
    mov esi, [usb_net_addr]
    mov edx, r15d
    mov ecx, TD_PID_IN
    mov r8d, r14d
    mov r10, [rsp + 0]
    add r10, r13
    mov r11d, 1
    call usb_td_init
    mfence
    lea rax, [usb_td_pool]
    mov [usb_qh_ctrl + 4], eax
    mfence
    call usb_now
    mov rcx, 100000000
    add rax, rcx
    mov [rsp + 24], rax
.poll:
    lea rbx, [usb_td_pool]
    mov eax, [rbx + 4]
    test eax, TD_ACTIVE
    jz .complete
    test eax, TD_NAK
    jnz .no_data
    call usb_now
    cmp rax, [rsp + 24]
    jb .poll
.no_data:
    call usb_td_abort
    xor eax, eax
    jmp .ret

.complete:
    mov qword [usb_qh_ctrl + 4], 1
    mfence
    lea rbx, [usb_td_pool]
    mov eax, [rbx + 4]
    test eax, TD_ERR
    jnz .rx_err
    and eax, 0x7FF
    inc eax
    and eax, 0x7FF
    mov rcx, rax
    xor r14d, 1
    test ecx, ecx
    jz .end_frame
    add r13, rcx
    cmp rcx, [rsp + 16]
    jb .end_frame
    jmp .rx_loop
.rx_err:
    call usb_td_abort
    xor eax, eax
    jmp .ret
.end_frame:
    mov [usb_net_toggle_in], r14
.done_frame:
    mov rax, r13
    jmp .ret
.none:
    xor eax, eax
.ret:
    add rsp, 48
    EPILOG

; ---------------------------------------------------------------
; Initialization.
usb_init:
    PROLOG
    mov qword [usb_present], 0
    mov qword [usb_kbd_active], 0
    mov qword [usb_net_active], 0
    mov dword [usb_port_done], 0
    mov qword [usb_ls], 0
    mov qword [usb_cur_addr], 0
    mov qword [usb_ep0_mps], 8
    mov qword [usb_next_addr], 1

    call usb_pci_find
    test rax, rax
    jz .done
    mov [usb_io], rax

    ; Host controller reset.
    mov edi, UHCI_USBCMD
    mov esi, 0x0002
    call usb_wr16
    mov ecx, 1000000
.reset_wait:
    mov edi, UHCI_USBCMD
    call usb_rd16
    test eax, 2
    jz .reset_done
    pause
    dec ecx
    jnz .reset_wait
.reset_done:
    mov edi, UHCI_USBCMD
    xor esi, esi
    call usb_wr16
    mov edi, UHCI_USBINTR
    xor esi, esi
    call usb_wr16
    mov edi, UHCI_USBSTS
    mov esi, 0x003F
    call usb_wr16

    ; Control QH followed by keyboard interrupt QH.
    lea rax, [usb_qh_int]
    or eax, 2
    mov [usb_qh_ctrl], eax
    mov dword [usb_qh_ctrl + 4], 1
    mov dword [usb_qh_int], 1
    mov dword [usb_qh_int + 4], 1

    ; Frame list entries all point to the control QH.
    lea rax, [usb_qh_ctrl]
    or eax, 2
    lea rdi, [usb_framelist]
    mov ecx, 1024
.framelist:
    mov [rdi], eax
    add rdi, 4
    dec ecx
    jnz .framelist

    lea rax, [usb_framelist]
    mov esi, eax
    mov edi, UHCI_FLBASEADD
    call usb_wr32
    mov edi, UHCI_FRNUM
    xor esi, esi
    call usb_wr16
    mov edi, UHCI_USBCMD
    mov esi, 0x00C1
    call usb_wr16
    mov edi, 2
    call usb_delay_ms
    mov qword [usb_present], 1

    xor edi, edi
    call usb_enumerate_port
    mov edi, 1
    call usb_enumerate_port
.done:
    EPILOG

; ---------------------------------------------------------------
align 8
usb_io:                 resq 1
usb_present:            resq 1
usb_ls:                 resq 1
usb_cur_addr:           resq 1
usb_ep0_mps:            resq 1
usb_next_addr:          resq 1
usb_hub_addr:           resq 1
usb_hub_nports:         resq 1
usb_hub_port:           resq 1
usb_enum_new_addr:      resq 1
usb_enum_kind:          resq 1
usb_enum_bconfig:       resq 1
usb_enum_kbd_iface:     resq 1
usb_enum_kbd_ep:        resq 1
usb_enum_kbd_mps:       resq 1
usb_enum_kbd_interval:  resq 1
usb_td_ls:              resq 1
usb_port_done:          resb 2
align 8
usb_kbd_active:         resq 1
usb_kbd_addr:           resq 1
usb_kbd_ep:             resq 1
usb_kbd_mps:            resq 1
usb_kbd_ls:             resq 1
usb_kbd_toggle:         resq 1
usb_net_active:         resq 1
usb_net_addr:           resq 1
usb_net_ls:             resq 1
usb_net_ctrl_iface:     resq 1
usb_net_data_iface:     resq 1
usb_net_in_ep:          resq 1
usb_net_out_ep:         resq 1
usb_net_in_mps:         resq 1
usb_net_out_mps:        resq 1
usb_net_mac_str_idx:    resq 1
usb_net_toggle_in:      resq 1
usb_net_toggle_out:     resq 1
usb_net_promisc:        resq 1
usb_net_mac:            resb 8
usb_net_mac_str:        resb 64
align 16
usb_port_status:        resb 16
align 16
usb_setup:              resb 8
usb_dummy_buf:          resb 16
usb_kbd_buf:            resb 16
usb_kbd_prev:           resb 16
usb_desc_buf:           resb 32
align 16
usb_cfg_buf:            resb 256
align 16
usb_string_buf:         resb 256
align 16
usb_qh_ctrl:            resb 16
usb_qh_int:             resb 16
align 16
usb_td_pool:            resb USB_TD_MAX * 16
usb_td_kbd:             resb 16
align 4096
usb_framelist:          resd 1024

; USB HID usage 0x04..0x38 (53 entries), unshifted and shifted.
hid_unshifted:
    db 'a','b','c','d','e','f','g','h','i','j','k','l','m'
    db 'n','o','p','q','r','s','t','u','v','w','x','y','z'
    db '1','2','3','4','5','6','7','8','9','0'
    db 0,0,0,0,' '
    db '-','=', '[',']',0x5C,0,0x40,0x27,0x60,',','.','/'
hid_shifted:
    db 'A','B','C','D','E','F','G','H','I','J','K','L','M'
    db 'N','O','P','Q','R','S','T','U','V','W','X','Y','Z'
    db '!','@','#','$','%','^','&','*','(',')'
    db 0,0,0,0,' '
    db '_','+','{','}','|',0,':',0x22,'~','<','>','?'
