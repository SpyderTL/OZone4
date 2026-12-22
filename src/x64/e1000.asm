; OZone4 - Intel e1000 PCI Ethernet driver (polled, MMIO).

%include "defs.inc"

%define E1000_CTRL      0x0000
%define E1000_STATUS    0x0008
%define E1000_EERD      0x0014
%define E1000_ICR       0x00C0
%define E1000_IMC       0x00D8
%define E1000_RCTL      0x0100
%define E1000_TCTL      0x0400
%define E1000_TIPG      0x0410
%define E1000_RDBAL     0x2800
%define E1000_RDBAH     0x2804
%define E1000_RDLEN     0x2808
%define E1000_RDH       0x2810
%define E1000_RDT       0x2818
%define E1000_TDBAL     0x3800
%define E1000_TDBAH     0x3804
%define E1000_TDLEN     0x3808
%define E1000_TDH       0x3810
%define E1000_TDT       0x3818
%define E1000_RAL       0x5400
%define E1000_RAH       0x5404

%define E1000_RING      16
%define E1000_BUFSZ     2048

; Find the e1000 PCI function and enable I/O, memory space, and bus master.
; Returns rax = BAR0 MMIO address, or 0 when not found.
e1000_pci_find:
    PROLOG
    xor r12d, r12d
.slot:
    xor edi, edi
    mov esi, r12d
    xor edx, edx
    xor ecx, ecx
    call pci_read32
    mov edx, eax
    and eax, 0xFFFF
    cmp eax, 0x8086
    jne .next
    shr edx, 16
    cmp edx, 0x100E
    je .found
    cmp edx, 0x100F
    je .found
    cmp edx, 0x10D3
    je .found
    cmp edx, 0x1004
    je .found
.next:
    inc r12d
    cmp r12d, 32
    jb .slot
    xor eax, eax
    EPILOG
.found:
    xor edi, edi
    mov esi, r12d
    xor edx, edx
    mov ecx, 0x10
    call pci_read32
    and eax, 0xFFFFFFF0
    test eax, eax
    jz .none
    mov r13d, eax
    xor edi, edi
    mov esi, r12d
    xor edx, edx
    mov ecx, 0x04
    call pci_read32
    or eax, 0x00000007
    mov r8d, eax
    xor edi, edi
    mov esi, r12d
    xor edx, edx
    mov ecx, 0x04
    call pci_write32
    mov eax, r13d
    EPILOG
.none:
    xor eax, eax
    EPILOG

; Read one EEPROM word.  r12 = MMIO base, edi = word index.
; Returns rax = 16-bit word, or -1 on timeout.
e1000_eeprom_read:
    mov eax, edi
    shl eax, 8
    or eax, 1
    mov [r12 + E1000_EERD], eax
    mov ecx, 100000
.wait:
    mov eax, [r12 + E1000_EERD]
    test eax, 0x10
    jnz .done
    pause
    dec ecx
    jnz .wait
    mov rax, -1
    ret
.done:
    shr eax, 16
    and eax, 0xFFFF
    ret

; rdi = 6-byte MAC pointer.  Returns rax = 1 when valid.
e1000_mac_ok:
    xor r8d, r8d
    mov r9d, 0xFF
    xor ecx, ecx
.loop:
    movzx eax, byte [rdi + rcx]
    or r8d, eax
    and r9d, eax
    inc ecx
    cmp ecx, 6
    jb .loop
    test r8d, r8d
    jz .bad
    cmp r9d, 0xFF
    je .bad
    mov eax, 1
    ret
.bad:
    xor eax, eax
    ret

; Detect and initialize the e1000 controller.
e1000_init:
    PROLOG
    mov qword [e1000_present], 0
    call e1000_pci_find
    test rax, rax
    jz .absent
    mov r12, rax
    mov [e1000_mmio], rax

    ; Disable interrupts and clear pending interrupts.
    mov dword [r12 + E1000_IMC], 0xFFFFFFFF
    mov eax, [r12 + E1000_ICR]

    ; Prefer the receive address registers, which firmware initializes.
    lea rbx, [e1000_mac]
    mov eax, [r12 + E1000_RAL]
    mov [rbx], eax
    mov eax, [r12 + E1000_RAH]
    mov [rbx + 4], ax
    lea rdi, [e1000_mac]
    call e1000_mac_ok
    test rax, rax
    jnz .mac_ready

    ; Fall back to the EEPROM, then to a local default address.
    mov qword [rbx], 0
    xor r14d, r14d
.eeprom_loop:
    mov edi, r14d
    call e1000_eeprom_read
    test rax, rax
    js .mac_fallback
    mov ecx, r14d
    shl ecx, 1
    mov [rbx + rcx], al
    shr eax, 8
    mov [rbx + rcx + 1], al
    inc r14d
    cmp r14d, 3
    jb .eeprom_loop
    lea rdi, [e1000_mac]
    call e1000_mac_ok
    test rax, rax
    jnz .mac_ready
.mac_fallback:
    lea rsi, [e1000_default_mac]
    mov rcx, 6
    mov rdi, rbx
    rep movsb
.mac_ready:

    ; Clear both descriptor rings.
    lea rdi, [e1000_rx_desc]
    xor eax, eax
    mov ecx, E1000_RING * 16 / 8
    rep stosq
    lea rdi, [e1000_tx_desc]
    xor eax, eax
    mov ecx, E1000_RING * 16 / 8
    rep stosq

    ; Set receive buffer addresses.
    xor r14d, r14d
.rx_desc_loop:
    mov rcx, r14
    shl rcx, 4
    lea rdx, [e1000_rx_desc]
    add rdx, rcx
    mov rax, r14
    shl rax, 11
    lea r8, [e1000_rx_bufs]
    add r8, rax
    mov [rdx], r8
    mov qword [rdx + 8], 0
    inc r14d
    cmp r14d, E1000_RING
    jb .rx_desc_loop

    ; Program the MAC address and accept broadcast frames.
    mov eax, [rbx]
    mov [r12 + E1000_RAL], eax
    movzx eax, word [rbx + 4]
    or eax, 0x80000000
    mov [r12 + E1000_RAH], eax

    ; Receive ring registers.
    lea rax, [e1000_rx_desc]
    mov [r12 + E1000_RDBAL], eax
    shr rax, 32
    mov [r12 + E1000_RDBAH], eax
    mov dword [r12 + E1000_RDLEN], E1000_RING * 16
    mov dword [r12 + E1000_RDH], 0
    mov dword [r12 + E1000_RDT], E1000_RING - 1

    ; Transmit ring registers.
    lea rax, [e1000_tx_desc]
    mov [r12 + E1000_TDBAL], eax
    shr rax, 32
    mov [r12 + E1000_TDBAH], eax
    mov dword [r12 + E1000_TDLEN], E1000_RING * 16
    mov dword [r12 + E1000_TDH], 0
    mov dword [r12 + E1000_TDT], 0

    ; Set link up, then enable receive and transmit.
    mov eax, [r12 + E1000_CTRL]
    or eax, 0x00000040
    mov [r12 + E1000_CTRL], eax
    mov dword [r12 + E1000_TIPG], 0x0060200A
    mov dword [r12 + E1000_RCTL], 0x04008002
    mov dword [r12 + E1000_TCTL], 0x040100FA

    mov qword [e1000_rx_cur], 0
    mov qword [e1000_tx_slot], 0
    mov qword [e1000_present], 1
    xor eax, eax
    EPILOG
.absent:
    xor eax, eax
    EPILOG

; rdi = frame pointer, rsi = length.  Returns rax = 0 on success, -1 on error.
e1000_tx:
    PROLOG
    cmp qword [e1000_present], 0
    je .fail
    test rsi, rsi
    jz .fail
    cmp rsi, 1518
    ja .fail
    mov r12, rdi
    mov r13, rsi
    mov r14, [e1000_tx_slot]

    ; Copy the frame into the transmit buffer for this slot.
    mov rax, r14
    shl rax, 11
    lea r15, [e1000_tx_bufs]
    add r15, rax
    mov rdi, r15
    mov rsi, r12
    mov rcx, r13
    rep movsb
    ; Pad short frames to 60 bytes without FCS.
    mov rcx, 60
    cmp r13, rcx
    jae .no_pad
    sub rcx, r13
    xor al, al
    rep stosb
.no_pad:
    mov rbx, r13
    cmp rbx, 60
    jae .len_ok
    mov rbx, 60
.len_ok:

    ; Fill the transmit descriptor.
    mov rcx, r14
    shl rcx, 4
    lea rdx, [e1000_tx_desc]
    add rdx, rcx
    mov [rdx], r15
    mov word [rdx + 8], bx
    mov byte [rdx + 10], 0
    mov byte [rdx + 11], 0x0B
    mov byte [rdx + 12], 0
    mov byte [rdx + 13], 0
    mov word [rdx + 14], 0
    mfence

    mov rax, r14
    inc rax
    and eax, E1000_RING - 1
    mov r12, [e1000_mmio]
    mov [r12 + E1000_TDT], eax

    ; Wait for the descriptor done bit.
    mov ecx, 5000000
.wait:
    test byte [rdx + 12], 1
    jnz .sent
    pause
    dec ecx
    jnz .wait
    jmp .fail
.sent:
    mov rax, r14
    inc rax
    and eax, E1000_RING - 1
    mov [e1000_tx_slot], rax
    xor eax, eax
    EPILOG
.fail:
    mov rax, -1
    EPILOG

; rdi = buffer pointer, rsi = maximum length.
; Returns rax = received frame length, or 0 when no frame is waiting.
e1000_rx:
    PROLOG
    cmp qword [e1000_present], 0
    je .none
    mov r12, rdi
    mov r13, rsi
.again:
    mov r14, [e1000_rx_cur]
    mov rcx, r14
    shl rcx, 4
    lea rdx, [e1000_rx_desc]
    add rdx, rcx
    test byte [rdx + 12], 1
    jz .none
    movzx r15d, byte [rdx + 13]
    movzx ebx, word [rdx + 8]

    ; Clear the descriptor and return it to the receive ring.
    mov byte [rdx + 12], 0
    mfence
    mov r8, [e1000_mmio]
    mov [r8 + E1000_RDT], r14d
    mov rax, r14
    inc rax
    and eax, E1000_RING - 1
    mov [e1000_rx_cur], rax

    ; Drop damaged or empty frames.
    test r15d, r15d
    jnz .again
    test ebx, ebx
    jz .again

    mov rbx, rbx
    cmp rbx, r13
    jbe .copy_len
    mov rbx, r13
.copy_len:
    mov rax, r14
    shl rax, 11
    lea rsi, [e1000_rx_bufs]
    add rsi, rax
    mov rdi, r12
    mov rcx, rbx
    rep movsb
    mov rax, rbx
    EPILOG
.none:
    xor eax, eax
    EPILOG

; rdi = 1 to enable promiscuous mode, 0 to disable.
e1000_set_promisc:
    cmp qword [e1000_present], 0
    je .done
    mov rcx, [e1000_mmio]
    mov eax, 0x04008002
    test rdi, rdi
    jz .write
    or eax, 0x00000018
.write:
    mov [rcx + E1000_RCTL], eax
.done:
    ret

align 8
e1000_default_mac:  db 0x52, 0x54, 0x00, 0x12, 0x34, 0x56

align 16
e1000_present:      resq 1
e1000_mmio:         resq 1
e1000_rx_cur:       resq 1
e1000_tx_slot:      resq 1
e1000_mac:          resb 8
align 16
e1000_rx_desc:      resb E1000_RING * 16
e1000_tx_desc:      resb E1000_RING * 16
align 16
e1000_rx_bufs:      resb E1000_RING * E1000_BUFSZ
e1000_tx_bufs:      resb E1000_RING * E1000_BUFSZ
