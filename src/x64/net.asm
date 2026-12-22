; OZone4 - x86-64 network classes and Internet stack (Intel e1000).
; Implements the network classes from the C64 reference over the e1000
; Ethernet controller: Ethernet send/receive, DHCP, ARP, DNS lookup,
; IPAddress/MacAddress, and InternetPacket/TcpPacket/UdpPacket.

%include "defs.inc"

%define PKT_SRC     0
%define PKT_DST     8
%define PKT_DATA    16
%define PKT_SPORT   24
%define PKT_DPORT   32
%define PKT_SPAN    40

%define DHCP_FRAME_LEN 342

; ---------------------------------------------------------------
; Class descriptors.
align 8
networkdevice_class:        dq cn_NetworkDevice, 13, device_class, netdev_imeth, 0, 0, 0
e1000networkdevice_class:   dq cn_E1000NetworkDevice, 18, networkdevice_class, 0, 0, 0, 0
network_class:              dq cn_Network, 7, 0, network_imeth, 0, 0, 0
networkconnection_class:    dq cn_NetworkConnection, 17, 0, netconn_imeth, 0, 0, 0
internetconnection_class:   dq cn_InternetConnection, 18, networkconnection_class, inetconn_imeth, 0, 0, 0
internetpacket_class:       dq cn_InternetPacket, 14, 0, inetpkt_imeth, inetpkt_smeth, 0, 0
tcppacket_class:            dq cn_TcpPacket, 9, internetpacket_class, tcppkt_imeth, tcppkt_smeth, 0, 0
udppacket_class:            dq cn_UdpPacket, 9, internetpacket_class, udppkt_imeth, udppkt_smeth, 0, 0
ipaddress_class:            dq cn_IPAddress, 9, 0, ipaddr_imeth, ipaddr_smeth, 0, 0
macaddress_class:           dq cn_MacAddress, 10, 0, macaddr_imeth, macaddr_smeth, 0, 0

; ---------------------------------------------------------------
; Method tables.
netdev_imeth:
    MENT nm_Enable, 6, h_netdev_enable
    MENT nm_GetHardwareAddress, 18, h_netdev_gethwaddr
    MENT nm_GetNetworks, 11, h_netdev_getnetworks
    MENT nm_Connect, 7, h_netdev_connect
    MENT nm_EnablePromiscuousMode, 21, h_netdev_enable_promisc
    MENT nm_DisablePromiscuousMode, 22, h_netdev_disable_promisc
    dq 0, 0, 0
network_imeth:
    MENT nm_GetName, 7, h_network_getname
    MENT nm_GetSignalStrength, 17, h_network_getsignal
    MENT nm_GetVirtualNetworkId, 19, h_network_getvirtual
    MENT nm_ToString, 8, h_network_tostring
    MENT nm_GetClass, 8, h_get_class
    dq 0, 0, 0
netconn_imeth:
    MENT nm_Send, 4, h_netconn_send
    MENT nm_Receive, 7, h_netconn_receive
    MENT nm_Close, 5, h_netconn_close
    MENT nm_GetInternetConnection, 21, h_netconn_getinternet
    MENT nm_ToString, 8, h_netconn_tostring
    MENT nm_GetClass, 8, h_get_class
    dq 0, 0, 0
inetconn_imeth:
    MENT nm_GetIPAddress4, 13, h_inetconn_getip4
    MENT nm_GetIPAddress6, 13, h_not_supported
    MENT nm_GetGatewayAddress4, 18, h_inetconn_getgw4
    MENT nm_GetGatewayAddress6, 18, h_not_supported
    MENT nm_GetDnsAddress, 13, h_inetconn_getdns
    MENT nm_Send, 4, h_not_supported
    MENT nm_Receive, 7, h_not_supported
    MENT nm_GetAddress, 10, h_inetconn_getaddress
    MENT nm_ToString, 8, h_inetconn_tostring
    MENT nm_GetClass, 8, h_get_class
    dq 0, 0, 0
inetpkt_imeth:
    MENT nm_GetSourceAddress, 16, h_inetpkt_getsource
    MENT nm_GetDestinationAddress, 21, h_inetpkt_getdest
    MENT nm_GetData, 7, h_inetpkt_getdata
    MENT nm_ToString, 8, h_inetpkt_tostring
    MENT nm_GetClass, 8, h_get_class
    dq 0, 0, 0
inetpkt_smeth:
    MENT nm_Create, 6, h_inetpkt_create
    dq 0, 0, 0
tcppkt_imeth:
    MENT nm_GetSourcePort, 13, h_pkt_getsourceport
    MENT nm_GetDestinationPort, 18, h_pkt_getdestport
    MENT nm_ToString, 8, h_inetpkt_tostring
    MENT nm_GetClass, 8, h_get_class
    dq 0, 0, 0
tcppkt_smeth:
    MENT nm_Create, 6, h_tcppkt_create
    dq 0, 0, 0
udppkt_imeth:
    MENT nm_GetSourcePort, 13, h_pkt_getsourceport
    MENT nm_GetDestinationPort, 18, h_pkt_getdestport
    MENT nm_ToString, 8, h_inetpkt_tostring
    MENT nm_GetClass, 8, h_get_class
    dq 0, 0, 0
udppkt_smeth:
    MENT nm_Create, 6, h_udppkt_create
    dq 0, 0, 0
ipaddr_imeth:
    MENT nm_ToString, 8, h_ipaddr_tostring
    MENT nm_GetBytes, 8, h_ipaddr_getbytes
    MENT nm_GetClass, 8, h_get_class
    dq 0, 0, 0
ipaddr_smeth:
    MENT nm_Create, 6, h_ipaddr_create
    dq 0, 0, 0
macaddr_imeth:
    MENT nm_ToString, 8, h_macaddr_tostring
    MENT nm_GetBytes, 8, h_macaddr_getbytes
    MENT nm_GetClass, 8, h_get_class
    dq 0, 0, 0
macaddr_smeth:
    MENT nm_Create, 6, h_macaddr_create
    dq 0, 0, 0

; ---------------------------------------------------------------
; Names.
align 8
cn_NetworkDevice:      db "NetworkDevice"
cn_E1000NetworkDevice: db "E1000NetworkDevice"
cn_Network:            db "Network"
cn_NetworkConnection:  db "NetworkConnection"
cn_InternetConnection: db "InternetConnection"
cn_InternetPacket:     db "InternetPacket"
cn_TcpPacket:          db "TcpPacket"
cn_UdpPacket:          db "UdpPacket"
cn_IPAddress:          db "IPAddress"
cn_MacAddress:         db "MacAddress"

nm_Enable:                 db "Enable"
nm_GetHardwareAddress:     db "GetHardwareAddress"
nm_GetNetworks:            db "GetNetworks"
nm_Connect:                db "Connect"
nm_EnablePromiscuousMode:  db "EnablePromiscuousMode"
nm_DisablePromiscuousMode: db "DisablePromiscuousMode"
nm_GetName:                db "GetName"
nm_GetSignalStrength:      db "GetSignalStrength"
nm_GetVirtualNetworkId:    db "GetVirtualNetworkId"
nm_ToString:               db "ToString"
nm_GetClass:               db "GetClass"
nm_Send:                   db "Send"
nm_Receive:                db "Receive"
nm_Close:                  db "Close"
nm_GetInternetConnection:  db "GetInternetConnection"
nm_GetIPAddress4:          db "GetIPAddress4"
nm_GetIPAddress6:          db "GetIPAddress6"
nm_GetGatewayAddress4:     db "GetGatewayAddress4"
nm_GetGatewayAddress6:     db "GetGatewayAddress6"
nm_GetDnsAddress:          db "GetDnsAddress"
nm_GetAddress:             db "GetAddress"
nm_Create:                 db "Create"
nm_GetSourceAddress:       db "GetSourceAddress"
nm_GetDestinationAddress:  db "GetDestinationAddress"
nm_GetData:                db "GetData"
nm_GetSourcePort:          db "GetSourcePort"
nm_GetDestinationPort:     db "GetDestinationPort"
nm_GetBytes:               db "GetBytes"

txt_net_dev_name:    db "Intel e1000 Ethernet"
txt_net_kind:        db "network"
txt_eth_name:        db "Ethernet"
txt_no_internet:     db "No internet connection", 0
txt_no_dns:          db "No DNS server", 0
txt_host_not_found:  db "Host not found", 0
txt_send_failed:     db "Network send failed", 0
txt_conn_closed:     db "Connection is closed", 0
txt_unknown_network: db "Network is not available", 0
txt_ip_len:          db "IP address must be 4 or 6 bytes", 0
txt_mac_len:         db "MAC address must be 6 bytes", 0
txt_data_big:        db "Packet data is too large", 0
txt_net_conn_str:    db "network connection"
txt_inet_conn_str:   db "internet connection "
txt_arrow:           db " -> "
net_hex_digits:      db "0123456789ABCDEF"

; ---------------------------------------------------------------
; Small helpers.
; rdi = object, rsi = class descriptor.  Returns rax = 0 on match.
net_check_class:
    mov rax, [rdi + OBJ_CLASS]
    cmp rax, rsi
    setne al
    movzx eax, al
    ret

; rdi = src, rsi = len.  Returns rax = ByteArray copy.
net_bytearray_copy:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    mov rdi, r13
    call data_alloc
    mov r14, rax
    mov rdi, r14
    mov rsi, r12
    mov rcx, r13
    rep movsb
    lea rdi, [bytearray_class]
    mov rsi, r14
    mov rdx, r13
    call make_object_span
    EPILOG

; rdi = 4-byte address ptr.  Returns rax = IPAddress object.
net_make_ipaddress:
    PROLOG
    mov r12, rdi
    mov rdi, 4
    call data_alloc
    mov r13, rax
    mov eax, [r12]
    mov [r13], eax
    lea rdi, [ipaddress_class]
    mov rsi, r13
    mov rdx, 4
    call make_object_span
    EPILOG

; rdi = 6-byte address ptr.  Returns rax = MacAddress object.
net_make_macaddress:
    PROLOG
    mov r12, rdi
    mov rdi, 6
    call data_alloc
    mov r13, rax
    mov eax, [r12]
    mov [r13], eax
    mov ax, [r12 + 4]
    mov [r13 + 4], ax
    lea rdi, [macaddress_class]
    mov rsi, r13
    mov rdx, 6
    call make_object_span
    EPILOG

; rdi = value.  Append decimal text to msg buffer.
net_append_dec:
    call int_to_dec
    mov rdi, rax
    mov rsi, rdx
    jmp msg_append_bytes

; rdi = address bytes ptr, rsi = length (4 or 6).
net_addr_append_bytes:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    cmp r13, 4
    je .v4
    cmp r13, 6
    je .v6
    EPILOG
.v4:
    xor ebx, ebx
.v4_loop:
    movzx edi, byte [r12 + rbx]
    call net_append_dec
    inc rbx
    cmp rbx, 4
    jae .done
    mov edi, '.'
    call msg_append_char
    jmp .v4_loop
.v6:
    xor ebx, ebx
.v6_loop:
    movzx eax, byte [r12 + rbx]
    mov r8d, eax
    shr eax, 4
    lea rcx, [net_hex_digits]
    movzx edi, byte [rcx + rax]
    call msg_append_char
    and r8d, 0x0F
    lea rcx, [net_hex_digits]
    movzx edi, byte [rcx + r8]
    call msg_append_char
    inc rbx
    cmp rbx, 6
    jae .done
    mov edi, ':'
    call msg_append_char
    jmp .v6_loop
.done:
    EPILOG

; rdi = address bytes ptr, rsi = length.  Returns rax = String.
net_addr_to_string:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    call msg_clear
    mov rdi, r12
    mov rsi, r13
    call net_addr_append_bytes
    lea rdi, [msg_buf]
    mov rsi, [msg_len]
    call make_string
    EPILOG

; rdi = address object.  Append text to msg buffer.
net_append_addr_object:
    mov rsi, [rdi + OBJ_LEN]
    mov rdi, [rdi + OBJ_DATA]
    jmp net_addr_append_bytes

; rdi = class descriptor, rsi = initial open flag.  Returns connection object.
net_make_connection:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    mov rdi, 8
    call data_alloc
    mov [rax], r13
    mov r14, rax
    mov rdi, r12
    mov rsi, r14
    mov rdx, 8
    call make_object_span
    EPILOG

; rdi = connection object.  Returns rax = 0 open, else Error object.
net_check_open:
    PROLOG
    mov r12, rdi
    mov rax, [r12 + OBJ_DATA]
    test rax, rax
    jz .closed
    cmp qword [rax], 0
    je .closed
    xor eax, eax
    EPILOG
.closed:
    lea rdi, [txt_conn_closed]
    call make_error_z
    EPILOG

; Returns full 64-bit TSC value.
net_now:
    rdtsc
    shl rdx, 32
    or rax, rdx
    ret

; rdi = ptr, rsi = value.  Store 16-bit big-endian.
net_store_be16:
    mov eax, esi
    shr eax, 8
    mov [rdi], al
    mov [rdi + 1], sil
    ret

; rdi = ptr, esi = value.  Store 32-bit big-endian.
net_store_be32:
    mov eax, esi
    bswap eax
    mov [rdi], eax
    ret

; rdi = ptr.  Returns eax = 16-bit big-endian value.
net_load_be16:
    movzx eax, byte [rdi]
    shl eax, 8
    movzx ecx, byte [rdi + 1]
    or eax, ecx
    ret

; rdi = ptr.  Returns eax = 32-bit big-endian value.
net_load_be32:
    mov eax, [rdi]
    bswap eax
    ret

; rdi = dest ptr, rsi = src ptr.  Copy 4 bytes.
net_copy4:
    mov eax, [rsi]
    mov [rdi], eax
    ret

; rdi = ptr, rsi = length.  Zero bytes.
net_zero:
    xor eax, eax
    mov rcx, rsi
    rep stosb
    ret

; rdi = frame ptr.  Compute IPv4 header checksum at offset 14 and store it.
net_ip_checksum:
    xor r8d, r8d
    xor ecx, ecx
.loop:
    movzx eax, byte [rdi + 14 + rcx*2]
    shl eax, 8
    movzx edx, byte [rdi + 15 + rcx*2]
    or eax, edx
    add r8d, eax
    inc ecx
    cmp ecx, 10
    jb .loop
    mov eax, r8d
    shr eax, 16
    and r8d, 0xFFFF
    add r8d, eax
    mov eax, r8d
    shr eax, 16
    add r8d, eax
    and r8d, 0xFFFF
    not r8d
    and r8d, 0xFFFF
    mov eax, r8d
    shr eax, 8
    mov [rdi + 24], al
    mov [rdi + 25], r8b
    ret

; ---------------------------------------------------------------
; Request argument helpers.
; rdi = index, rsi = argc, rdx = args.
; Returns rax = IPAddress object (rdx = 1), or Error (rdx = 0).
net_get_ip_arg:
    PROLOG
    call get_arg
    test rax, rax
    jz .missing
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [ipaddress_class]
    call net_check_class
    test rax, rax
    jnz .type
    mov rax, rbx
    mov edx, 1
    EPILOG
.missing:
    call error_arg_missing
    xor edx, edx
    EPILOG
.type:
    call error_arg_type
    xor edx, edx
    EPILOG

; Returns rax = port value (rdx = 1), or Error (rdx = 0).
net_get_port_arg:
    PROLOG
    call get_arg
    test rax, rax
    jz .missing
    mov rdi, rax
    call int16_value
    test rdx, rdx
    jz .type
    test rax, rax
    js .range
    mov edx, 1
    EPILOG
.missing:
    call error_arg_missing
    xor edx, edx
    EPILOG
.type:
    call error_arg_type
    xor edx, edx
    EPILOG
.range:
    call error_index_range
    xor edx, edx
    EPILOG

; Returns rax = ByteArray object (rdx = 1), or Error (rdx = 0).
net_get_ba_arg:
    PROLOG
    call get_arg
    test rax, rax
    jz .missing
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [bytearray_class]
    call net_check_class
    test rax, rax
    jnz .type
    cmp qword [rbx + OBJ_LEN], 65507
    ja .big
    mov rax, rbx
    mov edx, 1
    EPILOG
.missing:
    call error_arg_missing
    xor edx, edx
    EPILOG
.type:
    call error_arg_type
    xor edx, edx
    EPILOG
.big:
    lea rdi, [txt_data_big]
    call make_error_z
    xor edx, edx
    EPILOG

; ---------------------------------------------------------------
; NetworkDevice.
h_netdev_enable:
    HP
    lea rdi, [networkconnection_class]
    mov rsi, 1
    call net_make_connection
    HR

h_netdev_gethwaddr:
    HP
    lea rdi, [e1000_mac]
    call net_make_macaddress
    HR

h_netdev_getnetworks:
    HP
    mov rdi, 4
    call make_list
    mov rbx, rax
    mov rdi, 32
    call data_alloc
    mov rbp, rax
    lea rcx, [txt_eth_name]
    mov [rbp + 0], rcx
    mov qword [rbp + 8], 8
    mov qword [rbp + 16], 100
    mov qword [rbp + 24], 0
    lea rdi, [network_class]
    mov rsi, rbp
    mov rdx, 32
    call make_object_span
    mov rsi, rax
    mov rdi, rbx
    call list_add
    mov rax, rbx
    HR

h_netdev_connect:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [network_class]
    call net_check_class
    test rax, rax
    jnz .unknown_network
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rbp, rax
    mov rax, [rbp + OBJ_CLASS]
    lea rcx, [null_class]
    cmp rax, rcx
    je .pass_ok
    lea rcx, [string_class]
    cmp rax, rcx
    jne .type
.pass_ok:
    lea rdi, [networkconnection_class]
    mov rsi, 1
    call net_make_connection
    HR
.missing:
    call error_arg_missing
    HR
.unknown_network:
    lea rdi, [txt_unknown_network]
    call make_error_z
    HR
.type:
    call error_arg_type
    HR

h_netdev_enable_promisc:
    HP
    cmp qword [net_promisc], 0
    jne .done
    mov qword [net_promisc], 1
    mov rdi, 1
    call e1000_set_promisc
.done:
    mov rax, r12
    HR

h_netdev_disable_promisc:
    HP
    cmp qword [net_promisc], 0
    je .done
    mov qword [net_promisc], 0
    xor edi, edi
    call e1000_set_promisc
.done:
    mov rax, r12
    HR

; ---------------------------------------------------------------
; Network.
h_network_getname:
    HP
    mov rax, [r12 + OBJ_DATA]
    mov rdi, [rax + 0]
    mov rsi, [rax + 8]
    call make_string
    HR

h_network_tostring:
    jmp h_network_getname

h_network_getsignal:
    HP
    mov rax, [r12 + OBJ_DATA]
    mov rdi, [rax + 16]
    call make_int16
    HR

h_network_getvirtual:
    HP
    mov rax, [r12 + OBJ_DATA]
    mov rdi, [rax + 24]
    call make_int16
    HR

; ---------------------------------------------------------------
; NetworkConnection.
h_netconn_send:
    HP
    mov rdi, r12
    call net_check_open
    test rax, rax
    jnz .ret
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [bytearray_class]
    call net_check_class
    test rax, rax
    jnz .type
    mov r15, [rbx + OBJ_LEN]
    test r15, r15
    jz .fail
    cmp r15, 1518
    ja .fail
    mov rdi, [rbx + OBJ_DATA]
    mov rsi, r15
    call e1000_tx
    test rax, rax
    jnz .fail
    mov rax, r12
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.fail:
    lea rdi, [txt_send_failed]
    call make_error_z
.ret:
    HR

h_netconn_receive:
    HP
    mov rdi, r12
    call net_check_open
    test rax, rax
    jnz .ret
    lea rdi, [net_frame_rx]
    mov rsi, 1600
    call e1000_rx
    test rax, rax
    jle .none
    mov rbx, rax
    lea rdi, [net_frame_rx]
    mov rsi, rbx
    call net_bytearray_copy
    HR
.none:
    mov rax, [null_obj]
.ret:
    HR

h_netconn_close:
    HP
    mov rax, [r12 + OBJ_DATA]
    test rax, rax
    jz .done
    mov qword [rax], 0
.done:
    mov rax, r12
    HR

h_netconn_getinternet:
    HP
    mov rdi, r12
    call net_check_open
    test rax, rax
    jnz .ret
    call dhcp_acquire
    test rax, rax
    jnz .fail
    lea rdi, [internetconnection_class]
    mov rsi, 1
    call net_make_connection
    HR
.fail:
    lea rdi, [txt_no_internet]
    call make_error_z
.ret:
    HR

h_netconn_tostring:
    HP
    lea rdi, [txt_net_conn_str]
    mov rsi, 18
    call make_string
    HR

h_inetconn_tostring:
    HP
    call msg_clear
    lea rdi, [txt_inet_conn_str]
    mov rsi, 20
    call msg_append_bytes
    lea rdi, [net_ip]
    mov rsi, 4
    call net_addr_append_bytes
    lea rdi, [msg_buf]
    mov rsi, [msg_len]
    call make_string
    HR

; ---------------------------------------------------------------
; InternetConnection.
h_inetconn_getip4:
    HP
    lea rdi, [net_ip]
    call net_make_ipaddress
    HR

h_inetconn_getgw4:
    HP
    lea rdi, [net_gateway]
    call net_make_ipaddress
    HR

h_inetconn_getdns:
    HP
    mov eax, [net_dns]
    test eax, eax
    jz .fail
    lea rdi, [net_dns]
    call net_make_ipaddress
    HR
.fail:
    lea rdi, [txt_no_dns]
    call make_error_z
    HR

h_inetconn_getaddress:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [string_class]
    call net_check_class
    test rax, rax
    jnz .type
    mov rbp, [rbx + OBJ_DATA]
    mov r15, [rbx + OBJ_LEN]
    test r15, r15
    jz .notfound
    cmp r15, 253
    ja .notfound
    mov eax, [net_dns]
    test eax, eax
    jz .no_dns

    ; Select the next hop: DNS server if on the local subnet, else gateway.
    xor ebx, ebx
.nh_cmp:
    movzx eax, byte [net_dns + rbx]
    movzx ecx, byte [net_ip + rbx]
    xor eax, ecx
    movzx ecx, byte [net_mask + rbx]
    and eax, ecx
    jnz .nh_gw
    inc rbx
    cmp rbx, 4
    jb .nh_cmp
    lea rdi, [net_dns_next_hop]
    lea rsi, [net_dns]
    call net_copy4
    jmp .nh_done
.nh_gw:
    mov eax, [net_gateway]
    test eax, eax
    jz .nh_dns_fallback
    lea rdi, [net_dns_next_hop]
    lea rsi, [net_gateway]
    call net_copy4
    jmp .nh_done
.nh_dns_fallback:
    lea rdi, [net_dns_next_hop]
    lea rsi, [net_dns]
    call net_copy4
.nh_done:
    lea rdi, [net_dns_next_hop]
    call net_arp_resolve
    test rax, rax
    jnz .notfound
    mov rdi, rbp
    mov rsi, r15
    call net_dns_build_query
    test rax, rax
    jle .notfound
    mov rbx, rax
    lea rdi, [net_frame_tx]
    mov rsi, rbx
    call e1000_tx
    test rax, rax
    jnz .notfound
    call net_now
    mov rcx, 5000000000
    add rax, rcx
    mov rbx, rax
.poll:
    lea rdi, [net_frame_rx]
    mov rsi, 1600
    call e1000_rx
    test rax, rax
    jle .tick
    mov rsi, rax
    lea rdi, [net_frame_rx]
    call net_dns_parse_reply
    test eax, eax
    jz .found
    cmp eax, 1
    je .notfound
.tick:
    call net_now
    cmp rax, rbx
    jb .poll
    jmp .notfound
.found:
    lea rdi, [net_dns_answer]
    call net_make_ipaddress
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR
.no_dns:
    lea rdi, [txt_no_dns]
    call make_error_z
    HR
.notfound:
    lea rdi, [txt_host_not_found]
    call make_error_z
    HR

; ---------------------------------------------------------------
; IPAddress and MacAddress.
h_ipaddr_create:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [bytearray_class]
    call net_check_class
    test rax, rax
    jnz .type
    mov rbp, [rbx + OBJ_LEN]
    cmp rbp, 4
    je .len_ok
    cmp rbp, 6
    je .len_ok
    lea rdi, [txt_ip_len]
    call make_error_z
    HR
.len_ok:
    mov rdi, rbp
    call data_alloc
    mov r15, rax
    mov rdi, r15
    mov rsi, [rbx + OBJ_DATA]
    mov rcx, rbp
    rep movsb
    lea rdi, [ipaddress_class]
    mov rsi, r15
    mov rdx, rbp
    call make_object_span
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR

h_ipaddr_tostring:
    HP
    mov rdi, [r12 + OBJ_DATA]
    mov rsi, [r12 + OBJ_LEN]
    call net_addr_to_string
    HR

h_ipaddr_getbytes:
    HP
    mov rdi, [r12 + OBJ_DATA]
    mov rsi, [r12 + OBJ_LEN]
    call net_bytearray_copy
    HR

h_macaddr_create:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call get_arg
    test rax, rax
    jz .missing
    mov rbx, rax
    mov rdi, rbx
    lea rsi, [bytearray_class]
    call net_check_class
    test rax, rax
    jnz .type
    cmp qword [rbx + OBJ_LEN], 6
    je .len_ok
    lea rdi, [txt_mac_len]
    call make_error_z
    HR
.len_ok:
    mov rdi, 6
    call data_alloc
    mov r15, rax
    mov rdi, r15
    mov rsi, [rbx + OBJ_DATA]
    mov rcx, 6
    rep movsb
    lea rdi, [macaddress_class]
    mov rsi, r15
    mov rdx, 6
    call make_object_span
    HR
.missing:
    call error_arg_missing
    HR
.type:
    call error_arg_type
    HR

h_macaddr_tostring:
    HP
    mov rdi, [r12 + OBJ_DATA]
    mov rsi, [r12 + OBJ_LEN]
    call net_addr_to_string
    HR

h_macaddr_getbytes:
    HP
    mov rdi, [r12 + OBJ_DATA]
    mov rsi, [r12 + OBJ_LEN]
    call net_bytearray_copy
    HR

; ---------------------------------------------------------------
; InternetPacket / TcpPacket / UdpPacket.
h_inetpkt_create:
    HP
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call net_get_ip_arg
    test rdx, rdx
    jz .ret
    mov rbx, rax
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call net_get_ip_arg
    test rdx, rdx
    jz .ret
    mov rbp, rax
    mov rdi, 2
    mov rsi, r13
    mov rdx, r14
    call net_get_ba_arg
    test rdx, rdx
    jz .ret
    mov r15, rax
    mov rdi, PKT_SPAN
    call data_alloc
    mov r13, rax
    mov [r13 + PKT_SRC], rbx
    mov [r13 + PKT_DST], rbp
    mov [r13 + PKT_DATA], r15
    mov qword [r13 + PKT_SPORT], 0
    mov qword [r13 + PKT_DPORT], 0
    lea rdi, [internetpacket_class]
    mov rsi, r13
    mov rdx, PKT_SPAN
    call make_object_span
.ret:
    HR

h_tcppkt_create:
    HP
    lea r15, [tcppacket_class]
    jmp net_port_packet_create

h_udppkt_create:
    HP
    lea r15, [udppacket_class]
    jmp net_port_packet_create

net_port_packet_create:
    sub rsp, 56
    mov rdi, 0
    mov rsi, r13
    mov rdx, r14
    call net_get_ip_arg
    test rdx, rdx
    jz .err
    mov [rsp + 0], rax
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call net_get_port_arg
    test rdx, rdx
    jz .err
    mov [rsp + 8], rax
    mov rdi, 2
    mov rsi, r13
    mov rdx, r14
    call net_get_ip_arg
    test rdx, rdx
    jz .err
    mov [rsp + 16], rax
    mov rdi, 3
    mov rsi, r13
    mov rdx, r14
    call net_get_port_arg
    test rdx, rdx
    jz .err
    mov [rsp + 24], rax
    mov rdi, 4
    mov rsi, r13
    mov rdx, r14
    call net_get_ba_arg
    test rdx, rdx
    jz .err
    mov [rsp + 32], rax
    mov rdi, PKT_SPAN
    call data_alloc
    mov rbx, rax
    mov rax, [rsp + 0]
    mov [rbx + PKT_SRC], rax
    mov rax, [rsp + 8]
    mov [rbx + PKT_SPORT], rax
    mov rax, [rsp + 16]
    mov [rbx + PKT_DST], rax
    mov rax, [rsp + 24]
    mov [rbx + PKT_DPORT], rax
    mov rax, [rsp + 32]
    mov [rbx + PKT_DATA], rax
    mov rdi, r15
    mov rsi, rbx
    mov rdx, PKT_SPAN
    call make_object_span
.err:
    add rsp, 56
    HR

h_inetpkt_getsource:
    HP
    mov rax, [r12 + OBJ_DATA]
    mov rax, [rax + PKT_SRC]
    HR

h_inetpkt_getdest:
    HP
    mov rax, [r12 + OBJ_DATA]
    mov rax, [rax + PKT_DST]
    HR

h_inetpkt_getdata:
    HP
    mov rax, [r12 + OBJ_DATA]
    mov rax, [rax + PKT_DATA]
    HR

h_pkt_getsourceport:
    HP
    mov rax, [r12 + OBJ_DATA]
    mov rdi, [rax + PKT_SPORT]
    call make_int16
    HR

h_pkt_getdestport:
    HP
    mov rax, [r12 + OBJ_DATA]
    mov rdi, [rax + PKT_DPORT]
    call make_int16
    HR

h_inetpkt_tostring:
    HP
    call msg_clear
    mov rbx, [r12 + OBJ_DATA]
    mov rax, [r12 + OBJ_CLASS]
    mov rdi, [rax + CD_NAME]
    mov rsi, [rax + CD_NAMELEN]
    call msg_append_bytes
    mov edi, ' '
    call msg_append_char
    mov rdi, [rbx + PKT_SRC]
    call net_append_addr_object
    mov rax, [r12 + OBJ_CLASS]
    lea rcx, [internetpacket_class]
    cmp rax, rcx
    je .arrow
    mov edi, ':'
    call msg_append_char
    mov rdi, [rbx + PKT_SPORT]
    call net_append_dec
.arrow:
    lea rdi, [txt_arrow]
    mov rsi, 4
    call msg_append_bytes
    mov rdi, [rbx + PKT_DST]
    call net_append_addr_object
    mov rax, [r12 + OBJ_CLASS]
    lea rcx, [internetpacket_class]
    cmp rax, rcx
    je .finish
    mov edi, ':'
    call msg_append_char
    mov rdi, [rbx + PKT_DPORT]
    call net_append_dec
.finish:
    lea rdi, [msg_buf]
    mov rsi, [msg_len]
    call make_string
    HR

; ---------------------------------------------------------------
; DHCP client.
; rdi = message type (1 or 3), rsi = 1 for request.
; Returns rax = frame length (342).
dhcp_build:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    lea r14, [net_frame_tx]
    mov rdi, r14
    mov rsi, 352
    call net_zero

    ; Ethernet header.
    mov dword [r14 + 0], 0xFFFFFFFF
    mov word [r14 + 4], 0xFFFF
    mov rax, [e1000_mac]
    mov [r14 + 6], rax
    mov byte [r14 + 12], 0x08
    mov byte [r14 + 13], 0

    ; IPv4 header.
    mov byte [r14 + 14], 0x45
    mov byte [r14 + 16], 0x01
    mov byte [r14 + 17], 0x48
    mov byte [r14 + 22], 64
    mov byte [r14 + 23], 17
    mov dword [r14 + 30], 0xFFFFFFFF

    ; UDP header.
    mov byte [r14 + 34], 0
    mov byte [r14 + 35], 0x44
    mov byte [r14 + 36], 0
    mov byte [r14 + 37], 0x43
    mov byte [r14 + 38], 0x01
    mov byte [r14 + 39], 0x34

    ; BOOTP header.
    mov byte [r14 + 42], 1
    mov byte [r14 + 43], 1
    mov byte [r14 + 44], 6
    mov esi, [net_dhcp_xid]
    lea rdi, [r14 + 46]
    call net_store_be32
    mov byte [r14 + 52], 0x80
    mov rax, [e1000_mac]
    mov [r14 + 70], rax
    mov byte [r14 + 278], 0x63
    mov byte [r14 + 279], 0x82
    mov byte [r14 + 280], 0x53
    mov byte [r14 + 281], 0x63

    ; Options.
    lea rbx, [r14 + 282]
    mov byte [rbx + 0], 53
    mov byte [rbx + 1], 1
    mov byte [rbx + 2], r12b
    add rbx, 3
    test r13, r13
    jz .opt_55
    mov byte [rbx + 0], 50
    mov byte [rbx + 1], 4
    lea rdi, [rbx + 2]
    lea rsi, [net_dhcp_offer]
    call net_copy4
    add rbx, 6
    mov byte [rbx + 0], 54
    mov byte [rbx + 1], 4
    lea rdi, [rbx + 2]
    lea rsi, [net_dhcp_server]
    call net_copy4
    add rbx, 6
.opt_55:
    mov byte [rbx + 0], 55
    mov byte [rbx + 1], 3
    mov byte [rbx + 2], 1
    mov byte [rbx + 3], 3
    mov byte [rbx + 4], 6
    mov byte [rbx + 5], 0xFF

    mov rdi, r14
    call net_ip_checksum
    mov rax, DHCP_FRAME_LEN
    EPILOG

; rdi = frame ptr, rsi = len.  Returns eax = DHCP message type or 0.
dhcp_parse_reply:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    cmp r13, 282
    jb .bad
    cmp byte [r12 + 12], 0x08
    jne .bad
    cmp byte [r12 + 13], 0
    jne .bad
    cmp byte [r12 + 23], 17
    jne .bad
    movzx eax, byte [r12 + 14]
    and eax, 0x0F
    shl eax, 2
    lea r14, [r12 + 14]
    add r14, rax
    lea r15, [r14 + 8]

    mov rdi, r14
    call net_load_be16
    cmp eax, 67
    jne .bad
    lea rdi, [r14 + 2]
    call net_load_be16
    cmp eax, 68
    jne .bad
    cmp byte [r15], 2
    jne .bad
    lea rdi, [r15 + 4]
    call net_load_be32
    cmp eax, [net_dhcp_xid]
    jne .bad
    lea rdi, [r15 + 236]
    cmp byte [rdi], 0x63
    jne .bad
    cmp byte [rdi + 1], 0x82
    jne .bad
    cmp byte [rdi + 2], 0x53
    jne .bad
    cmp byte [rdi + 3], 0x63
    jne .bad

    ; Clear stored DHCP option fields and copy the offered address.
    lea rdi, [net_dhcp_offer]
    mov rsi, 20
    call net_zero
    lea rdi, [net_dhcp_offer]
    lea rsi, [r15 + 16]
    call net_copy4

    ; Parse options starting at BOOTP + 240.
    lea rbx, [r15 + 240]
    lea r13, [r12 + r13]
    xor ebp, ebp
.opt_loop:
    cmp rbx, r13
    jae .opt_done
    movzx eax, byte [rbx]
    test eax, eax
    jz .opt_zero
    cmp eax, 255
    je .opt_done
    lea rcx, [rbx + 1]
    cmp rcx, r13
    jae .opt_done
    movzx edx, byte [rbx + 1]
    lea r8, [rbx + 2]
    lea r9, [r8 + rdx]
    cmp r9, r13
    ja .opt_done
    cmp eax, 53
    je .c53
    cmp eax, 54
    je .c54
    cmp eax, 1
    je .c1
    cmp eax, 3
    je .c3
    cmp eax, 6
    je .c6
    jmp .opt_adv
.c53:
    cmp edx, 1
    jb .opt_adv
    movzx ebp, byte [r8]
    jmp .opt_adv
.c54:
    cmp edx, 4
    jb .opt_adv
    lea rdi, [net_dhcp_server]
    mov rsi, r8
    call net_copy4
    jmp .opt_adv
.c1:
    cmp edx, 4
    jb .opt_adv
    lea rdi, [net_dhcp_mask]
    mov rsi, r8
    call net_copy4
    jmp .opt_adv
.c3:
    cmp edx, 4
    jb .opt_adv
    lea rdi, [net_dhcp_router]
    mov rsi, r8
    call net_copy4
    jmp .opt_adv
.c6:
    cmp edx, 4
    jb .opt_adv
    lea rdi, [net_dhcp_dns]
    mov rsi, r8
    call net_copy4
.opt_adv:
    movzx edx, byte [rbx + 1]
    lea rbx, [rbx + rdx + 2]
    jmp .opt_loop
.opt_zero:
    inc rbx
    jmp .opt_loop
.opt_done:
    mov eax, ebp
    EPILOG
.bad:
    xor eax, eax
    EPILOG

; Run DHCP DISCOVER/REQUEST.  Returns rax = 0 on success, -1 on failure.
dhcp_acquire:
    PROLOG
    inc dword [net_dhcp_xid]
    mov rdi, 1
    xor esi, esi
    call dhcp_build
    mov rsi, rax
    lea rdi, [net_frame_tx]
    call e1000_tx
    test rax, rax
    jnz .fail
    call net_now
    mov rcx, 5000000000
    add rax, rcx
    mov r12, rax
.offer_poll:
    lea rdi, [net_frame_rx]
    mov rsi, 1600
    call e1000_rx
    test rax, rax
    jle .offer_tick
    mov rsi, rax
    lea rdi, [net_frame_rx]
    call dhcp_parse_reply
    cmp eax, 2
    je .got_offer
    cmp eax, 6
    je .fail
.offer_tick:
    call net_now
    cmp rax, r12
    jb .offer_poll
    jmp .fail
.got_offer:
    mov rdi, 3
    mov rsi, 1
    call dhcp_build
    mov rsi, rax
    lea rdi, [net_frame_tx]
    call e1000_tx
    test rax, rax
    jnz .fail
    call net_now
    mov rcx, 5000000000
    add rax, rcx
    mov r12, rax
.ack_poll:
    lea rdi, [net_frame_rx]
    mov rsi, 1600
    call e1000_rx
    test rax, rax
    jle .ack_tick
    mov rsi, rax
    lea rdi, [net_frame_rx]
    call dhcp_parse_reply
    cmp eax, 5
    je .ack
    cmp eax, 6
    je .fail
.ack_tick:
    call net_now
    cmp rax, r12
    jb .ack_poll
    jmp .fail
.ack:
    lea rdi, [net_ip]
    lea rsi, [net_dhcp_offer]
    call net_copy4
    lea rdi, [net_mask]
    lea rsi, [net_dhcp_mask]
    call net_copy4
    lea rdi, [net_gateway]
    lea rsi, [net_dhcp_router]
    call net_copy4
    lea rdi, [net_dns]
    lea rsi, [net_dhcp_dns]
    call net_copy4
    mov qword [net_has_ip], 1
    mov qword [net_arp_valid], 0
    xor eax, eax
    EPILOG
.fail:
    mov rax, -1
    EPILOG

; ---------------------------------------------------------------
; ARP.
; rdi = destination IP ptr (4 bytes).  Returns rax = 0 on success.
net_arp_resolve:
    PROLOG
    mov r12, rdi
    cmp qword [net_arp_valid], 0
    je .send
    mov eax, [net_arp_ip]
    cmp eax, [r12]
    jne .send
    xor eax, eax
    EPILOG
.send:
    lea r14, [net_frame_tx]
    mov rdi, r14
    mov rsi, 60
    call net_zero
    mov dword [r14 + 0], 0xFFFFFFFF
    mov word [r14 + 4], 0xFFFF
    mov rax, [e1000_mac]
    mov [r14 + 6], rax
    mov byte [r14 + 12], 0x08
    mov byte [r14 + 13], 0x06
    mov byte [r14 + 14], 0
    mov byte [r14 + 15], 1
    mov byte [r14 + 16], 0x08
    mov byte [r14 + 17], 0
    mov byte [r14 + 18], 6
    mov byte [r14 + 19], 4
    mov byte [r14 + 20], 0
    mov byte [r14 + 21], 1
    mov rax, [e1000_mac]
    mov [r14 + 22], rax
    mov eax, [net_ip]
    mov [r14 + 28], eax
    mov eax, [r12]
    mov [r14 + 38], eax
    mov rdi, r14
    mov rsi, 60
    call e1000_tx
    test rax, rax
    jnz .fail
    call net_now
    mov rcx, 2000000000
    add rax, rcx
    mov r13, rax
.poll:
    lea rdi, [net_frame_rx]
    mov rsi, 1600
    call e1000_rx
    test rax, rax
    jle .tick
    mov r14d, eax
    cmp r14d, 42
    jb .tick
    lea r15, [net_frame_rx]
    cmp byte [r15 + 12], 0x08
    jne .tick
    cmp byte [r15 + 13], 0x06
    jne .tick
    cmp byte [r15 + 20], 0
    jne .tick
    cmp byte [r15 + 21], 2
    jne .tick
    mov eax, [r15 + 28]
    cmp eax, [r12]
    jne .tick
    mov eax, [r15 + 22]
    mov [net_arp_mac], eax
    mov ax, [r15 + 26]
    mov [net_arp_mac + 4], ax
    mov eax, [r12]
    mov [net_arp_ip], eax
    mov qword [net_arp_valid], 1
    xor eax, eax
    EPILOG
.tick:
    call net_now
    cmp rax, r13
    jb .poll
.fail:
    mov rax, -1
    EPILOG

; ---------------------------------------------------------------
; DNS.
; rdi = name ptr, rsi = len, rdx = dst buffer.  Returns rax = end ptr or 0.
net_dns_encode_name:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    xor r15d, r15d
.label:
    cmp r15, r13
    jae .fail
    mov rbx, r14
    mov byte [r14], 0
    inc r14
    xor ebp, ebp
.char:
    cmp r15, r13
    jae .end_name
    movzx eax, byte [r12 + r15]
    cmp al, '.'
    je .dot
    cmp rbp, 63
    jae .fail
    mov [r14], al
    inc r14
    inc rbp
    inc r15
    jmp .char
.dot:
    inc r15
    test rbp, rbp
    jz .fail
    mov [rbx], bpl
    jmp .label
.end_name:
    test rbp, rbp
    jz .fail
    mov [rbx], bpl
    mov byte [r14], 0
    lea rax, [r14 + 1]
    EPILOG
.fail:
    xor eax, eax
    EPILOG

; rdi = name ptr, rsi = len.  Returns rax = frame length or -1.
net_dns_build_query:
    PROLOG
    mov r12, rdi
    mov r13, rsi
    lea r14, [net_frame_tx]
    mov rdi, r14
    mov rsi, 600
    call net_zero

    ; Ethernet header: destination is the ARP-resolved next hop.
    mov eax, [net_arp_mac]
    mov [r14 + 0], eax
    mov ax, [net_arp_mac + 4]
    mov [r14 + 4], ax
    mov rax, [e1000_mac]
    mov [r14 + 6], rax
    mov byte [r14 + 12], 0x08
    mov byte [r14 + 13], 0

    ; IPv4 header.
    mov byte [r14 + 14], 0x45
    mov byte [r14 + 22], 64
    mov byte [r14 + 23], 17
    mov eax, [net_ip]
    mov [r14 + 26], eax
    mov eax, [net_dns]
    mov [r14 + 30], eax

    ; UDP header: source port 40000, destination port 53.
    mov byte [r14 + 34], 0x9C
    mov byte [r14 + 35], 0x40
    mov byte [r14 + 36], 0
    mov byte [r14 + 37], 53

    ; DNS header.
    movzx esi, word [net_dns_id]
    inc esi
    mov [net_dns_id], si
    lea rdi, [r14 + 42]
    call net_store_be16
    mov byte [r14 + 44], 1
    mov byte [r14 + 47], 1
    lea rdx, [r14 + 54]
    mov rdi, r12
    mov rsi, r13
    call net_dns_encode_name
    test rax, rax
    jz .fail
    mov r15, rax
    mov byte [r15], 0
    mov byte [r15 + 1], 1
    mov byte [r15 + 2], 0
    mov byte [r15 + 3], 1
    add r15, 4
    sub r15, r14
    mov rbx, r15
    mov rsi, rbx
    sub rsi, 14
    lea rdi, [r14 + 16]
    call net_store_be16
    mov rsi, rbx
    sub rsi, 34
    lea rdi, [r14 + 38]
    call net_store_be16
    mov rdi, r14
    call net_ip_checksum
    mov rax, rbx
    cmp rax, 60
    jae .done
    mov rax, 60
.done:
    EPILOG
.fail:
    mov rax, -1
    EPILOG

; rdi = ptr, rsi = end.  Returns rax = next ptr or 0.
net_dns_skip_name:
    mov rdx, rdi
    mov r8, rsi
.loop:
    cmp rdx, r8
    jae .bad
    movzx eax, byte [rdx]
    test eax, eax
    jz .zero
    mov ecx, eax
    and ecx, 0xC0
    cmp ecx, 0xC0
    je .ptr
    test ecx, ecx
    jnz .bad
    add rdx, rax
    inc rdx
    jmp .loop
.zero:
    lea rax, [rdx + 1]
    ret
.ptr:
    add rdx, 2
    cmp rdx, r8
    ja .bad
    mov rax, rdx
    ret
.bad:
    xor eax, eax
    ret

; rdi = frame ptr, rsi = len.  Returns eax = 0 found, 1 failure, -1 ignore.
net_dns_parse_reply:
    PROLOG
    sub rsp, 16
    mov r12, rdi
    mov r13, rsi
    cmp r13, 54
    jb .ignore
    cmp byte [r12 + 12], 0x08
    jne .ignore
    cmp byte [r12 + 13], 0
    jne .ignore
    cmp byte [r12 + 23], 17
    jne .ignore
    movzx eax, byte [r12 + 14]
    and eax, 0x0F
    shl eax, 2
    lea r14, [r12 + 14]
    add r14, rax
    lea r15, [r14 + 8]
    lea rax, [r15 + 12]
    mov rbp, r12
    add rbp, r13
    cmp rax, rbp
    ja .ignore
    mov rdi, r14
    call net_load_be16
    cmp eax, 53
    jne .ignore
    lea rdi, [r14 + 2]
    call net_load_be16
    cmp eax, 40000
    jne .ignore
    mov rdi, r15
    call net_load_be16
    movzx ecx, word [net_dns_id]
    cmp eax, ecx
    jne .ignore
    test byte [r15 + 2], 0x80
    jz .ignore
    movzx eax, byte [r15 + 3]
    and eax, 0x0F
    jnz .final
    lea rdi, [r15 + 4]
    call net_load_be16
    mov [rsp + 0], rax
    lea rdi, [r15 + 6]
    call net_load_be16
    mov [rsp + 8], rax
    test rax, rax
    jz .final
    lea rbx, [r15 + 12]
.q_loop:
    cmp qword [rsp + 0], 0
    je .a_loop
    mov rdi, rbx
    mov rsi, rbp
    call net_dns_skip_name
    test rax, rax
    jz .ignore
    lea rbx, [rax + 4]
    cmp rbx, rbp
    ja .ignore
    dec qword [rsp + 0]
    jmp .q_loop
.a_loop:
    cmp qword [rsp + 8], 0
    je .final
    mov rdi, rbx
    mov rsi, rbp
    call net_dns_skip_name
    test rax, rax
    jz .ignore
    mov rbx, rax
    lea rax, [rbx + 10]
    cmp rax, rbp
    ja .ignore
    mov rdi, rbx
    call net_load_be16
    mov r14, rax
    lea rdi, [rbx + 2]
    call net_load_be16
    mov r15, rax
    lea rdi, [rbx + 8]
    call net_load_be16
    mov r13, rax
    cmp r14, 1
    jne .next_a
    cmp r15, 1
    jne .next_a
    cmp r13, 4
    jne .next_a
    lea rax, [rbx + 14]
    cmp rax, rbp
    ja .ignore
    mov eax, [rbx + 10]
    mov [net_dns_answer], eax
    xor eax, eax
    add rsp, 16
    EPILOG
.next_a:
    lea rbx, [rbx + r13 + 10]
    cmp rbx, rbp
    ja .ignore
    dec qword [rsp + 8]
    jmp .a_loop
.ignore:
    mov rax, -1
    add rsp, 16
    EPILOG
.final:
    mov rax, 1
    add rsp, 16
    EPILOG

; ---------------------------------------------------------------
; Device creation at boot.
net_init:
    PROLOG
    call e1000_init
    cmp qword [e1000_present], 0
    je .done
    cmp qword [dev_net_obj], 0
    jne .done
    mov rdi, 32
    call data_alloc
    mov r12, rax
    lea rcx, [txt_net_dev_name]
    mov [r12 + 0], rcx
    mov qword [r12 + 8], 20
    lea rcx, [txt_net_kind]
    mov [r12 + 16], rcx
    mov qword [r12 + 24], 7
    lea rdi, [e1000networkdevice_class]
    mov rsi, r12
    mov rdx, 32
    call make_object_span
    mov [dev_net_obj], rax
.done:
    EPILOG

; ---------------------------------------------------------------
; State.
align 8
net_promisc:        resq 1
net_ip:             resb 4
net_mask:           resb 4
net_gateway:        resb 4
net_dns:            resb 4
net_dhcp_offer:     resb 4
net_dhcp_server:    resb 4
net_dhcp_mask:      resb 4
net_dhcp_router:    resb 4
net_dhcp_dns:       resb 4
net_dns_next_hop:   resb 4
net_arp_ip:         resb 4
net_arp_mac:        resb 6
net_dns_answer:     resb 4
net_has_ip:         resq 1
net_arp_valid:      resq 1
net_dhcp_xid:       resd 1
net_dns_id:         resw 1
align 8
net_frame_tx:       resb 1600
net_frame_rx:       resb 1600
