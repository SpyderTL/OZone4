@ OZone4 - Raspberry Pi 1 network stack: USB CDC ECM Ethernet driver,
@ network classes, DHCP, ARP and DNS.

.syntax unified
.arm

.equ OBJ_CLASS,     0
.equ OBJ_DATA,      4
.equ OBJ_LEN,       8
.equ OBJ_AUX,       12
.equ OBJ_SIZE,      16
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
        .word   \name, \len, \fn
.endm

.section .bss
.balign 4
.global net_present
@ USB adapter state.
net_present:        .skip 4
net_driver:         .skip 4          @ 0 = CDC ECM, 1 = SMSC LAN95xx
net_addr:           .skip 4
net_ctrl_iface:     .skip 4
net_data_iface:     .skip 4
net_in_ep:          .skip 4
net_out_ep:         .skip 4
net_mps:            .skip 4
net_toggle_in:      .skip 4
net_toggle_out:     .skip 4
net_promisc:        .skip 4
net_mac:            .skip 8
@ IP configuration.
net_ip:             .skip 4
net_mask:           .skip 4
net_gw:             .skip 4
net_dns:            .skip 4
@ DHCP temporary values.
net_dhcp_xid:       .skip 4
net_offer:          .skip 4
net_server:         .skip 4
net_offer_mask:     .skip 4
net_offer_gw:       .skip 4
net_offer_dns:      .skip 4
@ ARP cache and DNS state.
net_arp_valid:      .skip 4
net_arp_ip:         .skip 4
net_arp_mac:        .skip 8
net_dns_next_hop:   .skip 4
net_dns_id:         .skip 4
net_dns_answer:     .skip 4
@ Packet buffers.
.balign 8
net_tx_buf:         .skip 2048
net_rx_buf:         .skip 2048
net_dns_buf:        .skip 512
net_smsc_tx_buf:    .skip 1600
net_reg_buf:        .skip 8

.section .data
.balign 4
.global networkdevice_class, usbnetworkdevice_class, network_class
.global networkconnection_class, internetconnection_class
.global internetpacket_class, tcppacket_class, udppacket_class
.global ipaddress_class, macaddress_class

networkdevice_class:
        .word   cn_NetDevice, 13, device_class, netdev_imeth, 0, 0, 0, 0
usbnetworkdevice_class:
        .word   cn_UsbNetDevice, 16, networkdevice_class, 0, 0, 0, 0, 0
network_class:
        .word   cn_Network, 7, 0, network_imeth, 0, 0, 0, 0
networkconnection_class:
        .word   cn_NetConn, 17, 0, netconn_imeth, 0, 0, 0, 0
internetconnection_class:
        .word   cn_InetConn, 18, 0, inetconn_imeth, 0, 0, 0, 0
internetpacket_class:
        .word   cn_InetPacket, 14, 0, inetpacket_imeth, inetpacket_smeth, 0, 0, 0
tcppacket_class:
        .word   cn_TcpPacket, 9, internetpacket_class, tcppacket_imeth, tcppacket_smeth, 0, 0, 0
udppacket_class:
        .word   cn_UdpPacket, 9, internetpacket_class, udppacket_imeth, udppacket_smeth, 0, 0, 0
ipaddress_class:
        .word   cn_IPAddress, 9, 0, ipaddress_imeth, ipaddress_smeth, 0, 0, 0
macaddress_class:
        .word   cn_MacAddress, 10, 0, macaddress_imeth, macaddress_smeth, 0, 0, 0

network_data:
        .word   str_ethernet, 8, 100, 0

.section .rodata
.balign 4
cn_NetDevice:       .ascii "NetworkDevice"
cn_UsbNetDevice:    .ascii "UsbNetworkDevice"
cn_Network:         .ascii "Network"
cn_NetConn:         .ascii "NetworkConnection"
cn_InetConn:        .ascii "InternetConnection"
cn_InetPacket:      .ascii "InternetPacket"
cn_TcpPacket:       .ascii "TcpPacket"
cn_UdpPacket:       .ascii "UdpPacket"
cn_IPAddress:       .ascii "IPAddress"
cn_MacAddress:      .ascii "MacAddress"

str_ethernet:       .ascii "Ethernet"
str_arrow:          .asciz " -> "
str_net_name:       .ascii "network"
str_netdev_name:    .ascii "USB Ethernet Adapter"
str_netconn_text:   .ascii "network connection"
str_inetconn_text:  .ascii "internet connection"
hex_digits:         .ascii "0123456789ABCDEF"
str_default_mac:    .byte 2,0,0,0,0,1

txt_not_supported_n: .asciz "Not supported on this platform"
txt_no_internet:    .asciz "No internet connection"
txt_no_dns:         .asciz "No DNS server"
txt_host_not_found: .asciz "Host not found"
txt_ip_len:         .asciz "IP address must be 4 or 6 bytes"
txt_mac_len:        .asciz "MAC address must be 6 bytes"
txt_data_big:       .asciz "Packet data is too large"
txt_send_failed:    .asciz "Network send failed"
txt_conn_closed:    .asciz "Connection is closed"
txt_bad_network:    .asciz "Network is not available"
txt_bad_password:   .asciz "Invalid password"

n_Enable:           .ascii "Enable"
n_GetHardwareAddress: .ascii "GetHardwareAddress"
n_GetNetworks:      .ascii "GetNetworks"
n_Connect:          .ascii "Connect"
n_EnablePromiscuousMode: .ascii "EnablePromiscuousMode"
n_DisablePromiscuousMode: .ascii "DisablePromiscuousMode"
n_GetName:          .ascii "GetName"
n_GetSignalStrength: .ascii "GetSignalStrength"
n_GetVirtualNetworkId: .ascii "GetVirtualNetworkId"
n_ToString:         .ascii "ToString"
n_GetClass:         .ascii "GetClass"
n_Send:             .ascii "Send"
n_Receive:          .ascii "Receive"
n_Close:            .ascii "Close"
n_GetInternetConnection: .ascii "GetInternetConnection"
n_GetNetworkConnection: .ascii "GetNetworkConnection"
n_GetIPAddress4:    .ascii "GetIPAddress4"
n_GetIPAddress6:    .ascii "GetIPAddress6"
n_GetGatewayAddress4: .ascii "GetGatewayAddress4"
n_GetGatewayAddress6: .ascii "GetGatewayAddress6"
n_GetDnsAddress:    .ascii "GetDnsAddress"
n_GetAddress:       .ascii "GetAddress"
n_GetSourceAddress: .ascii "GetSourceAddress"
n_GetDestinationAddress: .ascii "GetDestinationAddress"
n_GetData:          .ascii "GetData"
n_GetSourcePort:    .ascii "GetSourcePort"
n_GetDestinationPort: .ascii "GetDestinationPort"
n_GetBytes:         .ascii "GetBytes"
n_Create:           .ascii "Create"

.balign 4
netdev_imeth:
        MENT n_Enable, 6, h_netdev_enable
        MENT n_GetHardwareAddress, 18, h_netdev_gethw
        MENT n_GetNetworks, 11, h_netdev_getnetworks
        MENT n_Connect, 7, h_netdev_connect
        MENT n_EnablePromiscuousMode, 21, h_netdev_enable_promisc
        MENT n_DisablePromiscuousMode, 22, h_netdev_disable_promisc
        .word 0, 0, 0
network_imeth:
        MENT n_GetName, 7, h_network_getname
        MENT n_GetSignalStrength, 17, h_network_getsignal
        MENT n_GetVirtualNetworkId, 19, h_network_getvid
        MENT n_ToString, 8, h_network_getname
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
netconn_imeth:
        MENT n_Send, 4, h_netconn_send
        MENT n_Receive, 7, h_netconn_receive
        MENT n_Close, 5, h_netconn_close
        MENT n_GetInternetConnection, 21, h_netconn_getinternet
        MENT n_ToString, 8, h_netconn_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
inetconn_imeth:
        MENT n_GetNetworkConnection, 20, h_inet_getnetworkconn
        MENT n_GetIPAddress4, 13, h_inet_getip4
        MENT n_GetIPAddress6, 13, h_not_supported
        MENT n_GetGatewayAddress4, 18, h_inet_getgw4
        MENT n_GetGatewayAddress6, 18, h_not_supported
        MENT n_GetDnsAddress, 13, h_inet_getdns
        MENT n_Send, 4, h_not_supported
        MENT n_Receive, 7, h_not_supported
        MENT n_GetAddress, 10, h_inet_getaddress
        MENT n_ToString, 8, h_inet_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
inetpacket_imeth:
        MENT n_GetSourceAddress, 16, h_packet_getsrc
        MENT n_GetDestinationAddress, 21, h_packet_getdst
        MENT n_GetData, 7, h_packet_getdata
        MENT n_ToString, 8, h_packet_tostring
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
inetpacket_smeth:
        MENT n_Create, 6, h_internetpacket_create
        .word 0, 0, 0
tcppacket_imeth:
        MENT n_GetSourcePort, 13, h_packet_getsrcport
        MENT n_GetDestinationPort, 18, h_packet_getdstport
        .word 0, 0, 0
tcppacket_smeth:
        MENT n_Create, 6, h_tcppacket_create
        .word 0, 0, 0
udppacket_imeth:
        MENT n_GetSourcePort, 13, h_packet_getsrcport
        MENT n_GetDestinationPort, 18, h_packet_getdstport
        .word 0, 0, 0
udppacket_smeth:
        MENT n_Create, 6, h_udppacket_create
        .word 0, 0, 0
ipaddress_imeth:
        MENT n_ToString, 8, h_ipaddress_tostring
        MENT n_GetBytes, 8, h_ipaddress_getbytes
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
ipaddress_smeth:
        MENT n_Create, 6, h_ipaddress_create
        .word 0, 0, 0
macaddress_imeth:
        MENT n_ToString, 8, h_macaddress_tostring
        MENT n_GetBytes, 8, h_macaddress_getbytes
        MENT n_GetClass, 8, h_get_class
        .word 0, 0, 0
macaddress_smeth:
        MENT n_Create, 6, h_macaddress_create
        .word 0, 0, 0

.section .text

@ ---------------------------------------------------------------
@ Small helpers.
@ r0=dst, r1=src, r2=len.
memcpy_bytes:
        mov     r3, #0
1:      cmp     r3, r2
        bhs     2f
        ldrb    r12, [r1, r3]
        strb    r12, [r0, r3]
        add     r3, r3, #1
        b       1b
.ltorg
2:      bx      lr

@ r0=class, r1=src bytes, r2=len.  Returns object with a copy of the bytes.
make_obj_copy:
        push    {r4-r7, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, r2
        mov     r0, r6
        bl      data_alloc
        mov     r7, r0
        mov     r0, r7
        mov     r1, r5
        mov     r2, r6
        bl      memcpy_bytes
        mov     r0, r4
        mov     r1, r7
        mov     r2, r6
        bl      make_object_span
        pop     {r4-r7, pc}
.ltorg

@ r0=src 4 bytes.  Returns IPAddress object.
make_ip_obj_ptr:
        push    {r4, lr}
        mov     r1, r0
        ldr     r0, =ipaddress_class
        mov     r2, #4
        bl      make_obj_copy
        pop     {r4, pc}
.ltorg

@ r0=src 6 bytes.  Returns MacAddress object.
make_mac_obj_ptr:
        push    {r4, lr}
        mov     r1, r0
        ldr     r0, =macaddress_class
        mov     r2, #6
        bl      make_obj_copy
        pop     {r4, pc}
.ltorg

@ r0=src, r1=len.  Returns ByteArray object copy.
make_bytearray_ptr:
        push    {r4, lr}
        mov     r2, r1
        mov     r1, r0
        ldr     r0, =bytearray_class
        bl      make_obj_copy
        pop     {r4, pc}
.ltorg

@ r0=addr bytes ptr, r1=len (4 or 6).  Appends text to msg_buf.
append_ip_text:
        push    {r4-r8, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, #0
ait_loop:
        cmp     r6, r5
        bhs     ait_done
        ldrb    r7, [r4, r6]
        cmp     r5, #4
        beq     ait_v4
        @ two uppercase hex digits
        lsr     r0, r7, #4
        ldr     r1, =hex_digits
        ldrb    r0, [r1, r0]
        bl      msg_append_char
        and     r0, r7, #15
        ldr     r1, =hex_digits
        ldrb    r0, [r1, r0]
        bl      msg_append_char
        b       ait_sep
.ltorg
ait_v4:
        mov     r0, r7
        bl      int_to_dec
        bl      msg_append_bytes
ait_sep:
        add     r6, r6, #1
        cmp     r6, r5
        bhs     ait_done
        cmp     r5, #4
        moveq   r0, #'.'
        movne   r0, #':'
        bl      msg_append_char
        b       ait_loop
.ltorg
ait_done:
        pop     {r4-r8, pc}
.ltorg

@ r0=IPAddress/MacAddress object.  Appends its text to msg_buf.
append_ip_object:
        push    {r4, lr}
        ldr     r1, [r0, #OBJ_LEN]
        ldr     r0, [r0, #OBJ_DATA]
        bl      append_ip_text
        pop     {r4, pc}
.ltorg

@ r0=unsigned value.  Appends decimal text to msg_buf.
append_dec:
        push    {r4, lr}
        bl      int_to_dec
        bl      msg_append_bytes
        pop     {r4, pc}
.ltorg

@ r0=object, r1=class pointer.  Returns r0=1 when object has that class.
obj_is_class:
        ldr     r2, [r0, #OBJ_CLASS]
        cmp     r2, r1
        moveq   r0, #1
        movne   r0, #0
        bx      lr
.ltorg

@ r0=index, r1=argc, r2=args.  Returns r0=obj, r1=status
@ 0 ok, 1 missing, 2 wrong type.
get_ip_arg:
        push    {r4, lr}
        bl      get_arg
        cmp     r0, #0
        beq     gia_missing
        ldr     r2, [r0, #OBJ_CLASS]
        ldr     r3, =ipaddress_class
        cmp     r2, r3
        bne     gia_type
        ldr     r2, [r0, #OBJ_LEN]
        cmp     r2, #4
        beq     gia_ok
        cmp     r2, #6
        bne     gia_type
 gia_ok:
        mov     r1, #0
        pop     {r4, pc}
.ltorg
gia_missing:
        mov     r1, #1
        pop     {r4, pc}
.ltorg
gia_type:
        mov     r1, #2
        pop     {r4, pc}
.ltorg

@ r0=index, r1=argc, r2=args.  Returns r0=obj, r1=status
@ 0 ok, 1 missing, 2 wrong type, 3 too large
get_bytes_arg:
        push    {r4, lr}
        bl      get_arg
        cmp     r0, #0
        beq     gba_missing
        ldr     r2, [r0, #OBJ_CLASS]
        ldr     r3, =bytearray_class
        cmp     r2, r3
        bne     gba_type
        ldr     r2, [r0, #OBJ_LEN]
        ldr     r3, =65507
        cmp     r2, r3
        bhi     gba_big
        mov     r1, #0
        pop     {r4, pc}
.ltorg
gba_missing:
        mov     r1, #1
        pop     {r4, pc}
.ltorg
gba_type:
        mov     r1, #2
        pop     {r4, pc}
.ltorg
gba_big:
        mov     r1, #3
        pop     {r4, pc}
.ltorg

@ r0=index, r1=argc, r2=args.  Returns r0=port value, r1=status
@ 0 ok, 1 missing, 2 wrong type, 3 range.
get_port_arg:
        push    {r4, lr}
        bl      get_arg
        cmp     r0, #0
        beq     gpa_missing
        bl      int16_value
        cmp     r1, #0
        beq     gpa_type
        cmp     r0, #0
        blt     gpa_range
        mov     r1, #0
        pop     {r4, pc}
.ltorg
gpa_missing:
        mov     r1, #1
        pop     {r4, pc}
.ltorg
gpa_type:
        mov     r1, #2
        pop     {r4, pc}
.ltorg
gpa_range:
        mov     r1, #3
        pop     {r4, pc}
.ltorg

@ Map an argument status in r1 to an error object in r0.
arg_status_error:
        cmp     r1, #1
        beq     error_arg_missing
        cmp     r1, #2
        beq     error_arg_type
        b       error_index_range
.ltorg

@ ---------------------------------------------------------------
@ IPAddress / MacAddress.
h_ipaddress_create:
        push    {r4-r8, lr}
        mov     r5, r1
        mov     r6, r2
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     ipc_missing
        ldr     r1, =bytearray_class
        mov     r4, r0
        bl      obj_is_class
        cmp     r0, #0
        beq     ipc_type
        ldr     r7, [r4, #OBJ_LEN]
        cmp     r7, #4
        beq     ipc_ok
        cmp     r7, #6
        beq     ipc_ok
        ldr     r0, =txt_ip_len
        bl      make_error_z
        b       ipc_done
.ltorg
ipc_ok:
        ldr     r0, =ipaddress_class
        ldr     r1, [r4, #OBJ_DATA]
        mov     r2, r7
        bl      make_obj_copy
        b       ipc_done
.ltorg
ipc_missing:
        bl      error_arg_missing
        b       ipc_done
.ltorg
ipc_type:
        bl      error_arg_type
ipc_done:
        pop     {r4-r8, pc}
.ltorg

h_macaddress_create:
        push    {r4-r8, lr}
        mov     r5, r1
        mov     r6, r2
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     mac_missing
        ldr     r1, =bytearray_class
        mov     r4, r0
        bl      obj_is_class
        cmp     r0, #0
        beq     mac_type
        ldr     r7, [r4, #OBJ_LEN]
        cmp     r7, #6
        beq     mac_ok
        ldr     r0, =txt_mac_len
        bl      make_error_z
        b       mac_done
.ltorg
mac_ok:
        ldr     r0, =macaddress_class
        ldr     r1, [r4, #OBJ_DATA]
        mov     r2, r7
        bl      make_obj_copy
        b       mac_done
.ltorg
mac_missing:
        bl      error_arg_missing
        b       mac_done
.ltorg
mac_type:
        bl      error_arg_type
mac_done:
        pop     {r4-r8, pc}
.ltorg

h_ipaddress_getbytes:
        push    {r4, lr}
        ldr     r1, [r0, #OBJ_LEN]
        ldr     r0, [r0, #OBJ_DATA]
        bl      make_bytearray_ptr
        pop     {r4, pc}
.ltorg

h_macaddress_getbytes:
        push    {r4, lr}
        ldr     r1, [r0, #OBJ_LEN]
        ldr     r0, [r0, #OBJ_DATA]
        bl      make_bytearray_ptr
        pop     {r4, pc}
.ltorg

h_ipaddress_tostring:
        h_macaddress_tostring:
        push    {r4, lr}
        mov     r4, r0
        bl      msg_clear
        mov     r0, r4
        bl      append_ip_object
        ldr     r0, =msg_buf
        ldr     r1, =msg_len
        ldr     r1, [r1]
        bl      make_string
        pop     {r4, pc}
.ltorg

@ ---------------------------------------------------------------
@ InternetPacket, TcpPacket, UdpPacket.
h_internetpacket_create:
        push    {r4-r10, lr}
        mov     r5, r1
        mov     r6, r2
        ldr     r7, =internetpacket_class
        mov     r9, #0
        b       packet_common
.ltorg
h_tcppacket_create:
        push    {r4-r10, lr}
        mov     r5, r1
        mov     r6, r2
        ldr     r7, =tcppacket_class
        mov     r9, #1
        b       packet_common
.ltorg
h_udppacket_create:
        push    {r4-r10, lr}
        mov     r5, r1
        mov     r6, r2
        ldr     r7, =udppacket_class
        mov     r9, #1
        b       packet_common
.ltorg

@ r5=argc, r6=args, r7=class, r9=with_ports.
packet_common:
        sub     sp, sp, #24
        str     r7, [sp, #20]
        @ source address arg 0
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_ip_arg
        cmp     r1, #0
        bne     pc_arg_error
        str     r0, [sp, #0]
        @ destination address arg 1 or 2
        cmp     r9, #0
        moveq   r0, #1
        movne   r0, #2
        mov     r1, r5
        mov     r2, r6
        bl      get_ip_arg
        cmp     r1, #0
        bne     pc_arg_error
        str     r0, [sp, #4]
        @ data arg 2 or 4
        cmp     r9, #0
        moveq   r0, #2
        movne   r0, #4
        mov     r1, r5
        mov     r2, r6
        bl      get_bytes_arg
        cmp     r1, #0
        beq     pc_data_ok
        cmp     r1, #3
        bne     pc_arg_error
        ldr     r0, =txt_data_big
        bl      make_error_z
        b       pc_return
.ltorg
pc_data_ok:
        str     r0, [sp, #8]
        cmp     r9, #0
        beq     pc_build
        @ source port arg 1
        mov     r0, #1
        mov     r1, r5
        mov     r2, r6
        bl      get_port_arg
        cmp     r1, #0
        bne     pc_arg_error
        str     r0, [sp, #12]
        @ destination port arg 3
        mov     r0, #3
        mov     r1, r5
        mov     r2, r6
        bl      get_port_arg
        cmp     r1, #0
        bne     pc_arg_error
        str     r0, [sp, #16]
pc_build:
        mov     r0, #24
        bl      data_alloc
        mov     r10, r0
        ldr     r0, [sp, #0]
        str     r0, [r10, #0]
        ldr     r0, [sp, #4]
        str     r0, [r10, #4]
        ldr     r0, [sp, #8]
        str     r0, [r10, #8]
        mov     r0, #0
        str     r0, [r10, #12]
        str     r0, [r10, #16]
        cmp     r9, #0
        beq     pc_make
        ldr     r0, [sp, #12]
        str     r0, [r10, #12]
        ldr     r0, [sp, #16]
        str     r0, [r10, #16]
pc_make:
        ldr     r0, [sp, #20]
        mov     r1, r10
        mov     r2, #24
        bl      make_object_span
        b       pc_return
.ltorg
pc_arg_error:
        mov     r0, r1
        @ r1 holds status; map to error
        cmp     r0, #1
        beq     pc_missing
        cmp     r0, #2
        beq     pc_type
        bl      error_index_range
        b       pc_return
.ltorg
pc_missing:
        bl      error_arg_missing
        b       pc_return
.ltorg
pc_type:
        bl      error_arg_type
pc_return:
        add     sp, sp, #24
        pop     {r4-r10, pc}
.ltorg

h_packet_getsrc:
        ldr     r0, [r0, #OBJ_DATA]
        ldr     r0, [r0, #0]
        bx      lr
.ltorg
h_packet_getdst:
        ldr     r0, [r0, #OBJ_DATA]
        ldr     r0, [r0, #4]
        bx      lr
.ltorg
h_packet_getdata:
        ldr     r0, [r0, #OBJ_DATA]
        ldr     r0, [r0, #8]
        bx      lr
.ltorg
h_packet_getsrcport:
        ldr     r0, [r0, #OBJ_DATA]
        ldr     r0, [r0, #12]
        b       make_int16
.ltorg
h_packet_getdstport:
        ldr     r0, [r0, #OBJ_DATA]
        ldr     r0, [r0, #16]
        b       make_int16
.ltorg

h_packet_tostring:
        push    {r4-r8, lr}
        mov     r4, r0
        ldr     r0, [r4, #OBJ_CLASS]
        ldr     r1, =internetpacket_class
        cmp     r0, r1
        moveq   r5, #0
        movne   r5, #1                  @ has ports
        ldr     r6, [r4, #OBJ_DATA]
        bl      msg_clear
        ldr     r0, [r6, #0]
        bl      append_ip_object
        cmp     r5, #0
        beq     hpt_arrow
        mov     r0, #':'
        bl      msg_append_char
        ldr     r0, [r6, #12]
        bl      append_dec
hpt_arrow:
        ldr     r0, =str_arrow
        bl      msg_append_z
        ldr     r0, [r6, #4]
        bl      append_ip_object
        cmp     r5, #0
        beq     hpt_done
        mov     r0, #':'
        bl      msg_append_char
        ldr     r0, [r6, #16]
        bl      append_dec
hpt_done:
        ldr     r0, =msg_buf
        ldr     r1, =msg_len
        ldr     r1, [r1]
        bl      make_string
        pop     {r4-r8, pc}
.ltorg

@ ---------------------------------------------------------------
@ NetworkDevice, Network, NetworkConnection, InternetConnection.
@ r0=this.  Returns r0=0 open, or r0=1 and r1=Error object when closed.
net_conn_check_open:
        ldr     r1, [r0, #OBJ_DATA]
        cmp     r1, #0
        beq     ncco_closed
        ldr     r2, [r1]
        cmp     r2, #0
        beq     ncco_closed
        mov     r0, #0
        bx      lr
.ltorg
ncco_closed:
        push    {r4, lr}
        ldr     r0, =txt_conn_closed
        bl      make_error_z
        mov     r1, r0
        mov     r0, #1
        pop     {r4, pc}
.ltorg

@ Returns a new open NetworkConnection object in r0.
make_connection_obj:
        push    {r4, lr}
        mov     r0, #4
        bl      data_alloc
        mov     r1, #1
        str     r1, [r0]
        mov     r1, r0
        mov     r2, #4
        ldr     r0, =networkconnection_class
        bl      make_object_span
        pop     {r4, pc}
.ltorg

h_netdev_enable:
        push    {r4, lr}
        bl      make_connection_obj
        pop     {r4, pc}
.ltorg

h_netdev_gethw:
        ldr     r0, =net_mac
        b       make_mac_obj_ptr
.ltorg

h_netdev_getnetworks:
        push    {r4-r6, lr}
        ldr     r0, =network_class
        ldr     r1, =network_data
        mov     r2, #16
        bl      make_object_span
        mov     r4, r0                  @ Network object
        mov     r0, #1
        bl      make_list
        mov     r5, r0                  @ ObjectList
        mov     r0, r5
        mov     r1, r4
        bl      list_add
        mov     r0, r5
        pop     {r4-r6, pc}
.ltorg

h_netdev_connect:
        push    {r4-r8, lr}
        mov     r5, r1
        mov     r6, r2
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     ndc_missing
        mov     r4, r0
        ldr     r1, =network_class
        bl      obj_is_class
        cmp     r0, #0
        beq     ndc_bad_network
        mov     r0, #1
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     ndc_missing
        mov     r4, r0
        ldr     r1, =null_class
        bl      obj_is_class
        cmp     r0, #0
        bne     ndc_make
        mov     r0, r4
        ldr     r1, =string_class
        bl      obj_is_class
        cmp     r0, #0
        beq     ndc_type
ndc_make:
        bl      make_connection_obj
        pop     {r4-r8, pc}
.ltorg
ndc_missing:
        bl      error_arg_missing
        b       ndc_done
.ltorg
ndc_bad_network:
        ldr     r0, =txt_bad_network
        bl      make_error_z
        b       ndc_done
.ltorg
ndc_type:
        bl      error_arg_type
ndc_done:
        pop     {r4-r8, pc}
.ltorg

h_netdev_enable_promisc:
        push    {r4, lr}
        mov     r4, r0
        mov     r0, #1
        bl      net_set_promisc
        mov     r0, r4
        pop     {r4, pc}
.ltorg

h_netdev_disable_promisc:
        push    {r4, lr}
        mov     r4, r0
        mov     r0, #0
        bl      net_set_promisc
        mov     r0, r4
        pop     {r4, pc}
.ltorg

h_network_getname:
        b       h_device_getname
.ltorg
h_network_getsignal:
        ldr     r0, [r0, #OBJ_DATA]
        ldr     r0, [r0, #8]
        b       make_int16
.ltorg
h_network_getvid:
        ldr     r0, [r0, #OBJ_DATA]
        ldr     r0, [r0, #12]
        b       make_int16
.ltorg

h_netconn_send:
        push    {r4-r8, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, r2
        bl      net_conn_check_open
        cmp     r0, #0
        bne     ncs_closed
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     ncs_missing
        mov     r7, r0
        ldr     r1, =bytearray_class
        bl      obj_is_class
        cmp     r0, #0
        beq     ncs_type
        ldr     r8, [r7, #OBJ_LEN]
        cmp     r8, #0
        beq     ncs_bad
        ldr     r1, =1518
        cmp     r8, r1
        bhi     ncs_bad
        ldr     r0, [r7, #OBJ_DATA]
        mov     r1, r8
        bl      net_raw_send
        cmp     r0, #0
        bne     ncs_bad
        mov     r0, r4
        pop     {r4-r8, pc}
.ltorg
ncs_closed:
        mov     r0, r1
        pop     {r4-r8, pc}
.ltorg
ncs_missing:
        bl      error_arg_missing
        pop     {r4-r8, pc}
.ltorg
ncs_type:
        bl      error_arg_type
        pop     {r4-r8, pc }
ncs_bad:
        ldr     r0, =txt_send_failed
        bl      make_error_z
        pop     {r4-r8, pc}
.ltorg

h_netconn_receive:
        push    {r4-r6, lr}
        mov     r4, r0
        bl      net_conn_check_open
        cmp     r0, #0
        bne     ncr_closed
        ldr     r0, =net_rx_buf
        mov     r1, #2048
        bl      net_raw_receive
        cmp     r0, #0
        bne     ncr_have
        ldr     r0, =null_obj
        ldr     r0, [r0]
        pop     {r4-r6, pc}
.ltorg
ncr_have:
        mov     r1, r0
        ldr     r0, =net_rx_buf
        bl      make_bytearray_ptr
        pop     {r4-r6, pc}
.ltorg
ncr_closed:
        mov     r0, r1
        pop     {r4-r6, pc}
.ltorg

h_netconn_close:
        push    {r4, lr}
        mov     r4, r0
        ldr     r0, [r4, #OBJ_DATA]
        cmp     r0, #0
        beq     1f
        mov     r1, #0
        str     r1, [r0]
1:      mov     r0, r4
        pop     {r4, pc}
.ltorg

h_netconn_tostring:
        ldr     r0, =str_netconn_text
        mov     r1, #18
        b       make_string
.ltorg

h_netconn_getinternet:
        push    {r4, lr}
        mov     r4, r0
        bl      net_conn_check_open
        cmp     r0, #0
        bne     nci_closed
        bl      net_dhcp_acquire
        cmp     r0, #0
        bne     nci_fail
        mov     r0, #8
        bl      data_alloc
        mov     r1, #1
        str     r1, [r0]
        str     r4, [r0, #4]
        mov     r1, r0
        mov     r2, #8
        ldr     r0, =internetconnection_class
        bl      make_object_span
        pop     {r4, pc}
.ltorg
nci_closed:
        mov     r0, r1
        pop     {r4, pc}
.ltorg
nci_fail:
        ldr     r0, =txt_no_internet
        bl      make_error_z
        pop     {r4, pc}
.ltorg

h_inet_getnetworkconn:
        ldr     r0, [r0, #OBJ_DATA]
        ldr     r0, [r0, #4]
        bx      lr
.ltorg
h_inet_getip4:
        ldr     r0, =net_ip
        b       make_ip_obj_ptr
.ltorg
h_inet_getgw4:
        ldr     r0, =net_gw
        b       make_ip_obj_ptr
.ltorg
h_inet_getdns:
        ldr     r1, =net_dns
        ldr     r0, [r1]
        cmp     r0, #0
        bne     1f
        ldr     r0, =txt_no_dns

        b       make_error_z
.ltorg
1:      mov     r0, r1
        b       make_ip_obj_ptr
.ltorg

h_inet_tostring:
        ldr     r0, =str_inetconn_text
        mov     r1, #19
        b       make_string
.ltorg

h_inet_getaddress:
        push    {r4-r8, lr}
        mov     r5, r1
        mov     r6, r2
        mov     r0, #0
        mov     r1, r5
        mov     r2, r6
        bl      get_arg
        cmp     r0, #0
        beq     iga_missing
        mov     r4, r0
        ldr     r1, =string_class
        bl      obj_is_class
        cmp     r0, #0
        beq     iga_type
        ldr     r7, [r4, #OBJ_DATA]
        ldr     r8, [r4, #OBJ_LEN]
        cmp     r8, #0
        beq     iga_notfound
        cmp     r8, #253
        bhi     iga_notfound
        mov     r0, r7
        mov     r1, r8
        bl      net_resolve_name
        cmp     r0, #0
        beq     iga_ok
        cmp     r0, #1
        beq     iga_nodns
        b       iga_notfound
.ltorg
iga_ok:
        ldr     r0, =net_dns_answer
        bl      make_ip_obj_ptr
        pop     {r4-r8, pc}
.ltorg
iga_missing:
        bl      error_arg_missing
        pop     {r4-r8, pc}
.ltorg
iga_type:
        bl      error_arg_type
        pop     {r4-r8, pc}
.ltorg
iga_notfound:
        ldr     r0, =txt_host_not_found
        bl      make_error_z
        pop     {r4-r8, pc}
.ltorg
iga_nodns:
        ldr     r0, =txt_no_dns
        bl      make_error_z
        pop     {r4-r8, pc}
.ltorg

@ ---------------------------------------------------------------
@ SMSC LAN95xx register access, PHY/MDIO, EEPROM MAC and init.
@ smsc_read_reg: r0 = register.  Returns r0 = 32-bit value.
smsc_read_reg:
        push    {r4-r6, lr}
        mov     r4, r0
        ldr     r0, =usb_cur_addr
        ldr     r1, =net_addr
        ldr     r1, [r1]
        str     r1, [r0]
        mov     r0, #0xC0
        mov     r1, #0xA1
        mov     r2, #0
        mov     r3, r4
        mov     r4, #4
        ldr     r5, =net_reg_buf
        mov     r6, #1
        bl      usb_ctrl_msg
        ldr     r0, =net_reg_buf
        ldr     r0, [r0]
        pop     {r4-r6, pc}
.ltorg

@ smsc_write_reg: r0 = register, r1 = 32-bit value.
smsc_write_reg:
        push    {r4-r6, lr}
        mov     r4, r0
        ldr     r0, =net_reg_buf
        str     r1, [r0]
        ldr     r0, =usb_cur_addr
        ldr     r1, =net_addr
        ldr     r1, [r1]
        str     r1, [r0]
        mov     r0, #0x40
        mov     r1, #0xA0
        mov     r2, #0
        mov     r3, r4
        mov     r4, #4
        ldr     r5, =net_reg_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        pop     {r4-r6, pc}
.ltorg

@ smsc_mdio_read: r0 = PHY register (PHY address 1).  Returns u16.
smsc_mdio_read:
        push    {r4-r6, lr}
        mov     r4, r0
        mov     r5, #100
1:      mov     r0, #0x114
        bl      smsc_read_reg
        tst     r0, #1
        beq     2f
        subs    r5, r5, #1
        bne     1b
        mov     r0, #0
        pop     {r4-r6, pc}
2:      mov     r1, r4, lsl #6
        orr     r1, r1, #0x0800         @ PHY 1, read
        mov     r0, #0x114
        bl      smsc_write_reg
        mov     r5, #100
3:      mov     r0, #0x114
        bl      smsc_read_reg
        tst     r0, #1
        beq     4f
        subs    r5, r5, #1
        bne     3b
        mov     r0, #0
        pop     {r4-r6, pc}
4:      mov     r0, #0x118
        bl      smsc_read_reg
        ldr     r1, =0xFFFF
        and     r0, r0, r1
        pop     {r4-r6, pc}
.ltorg

@ smsc_mdio_write: r0 = PHY register, r1 = u16 value.
smsc_mdio_write:
        push    {r4-r6, lr}
        mov     r4, r0
        mov     r5, r1
        mov     r6, #100
1:      mov     r0, #0x114
        bl      smsc_read_reg
        tst     r0, #1
        beq     2f
        subs    r6, r6, #1
        bne     1b
        b       smw_done
2:      mov     r0, #0x118
        mov     r1, r5
        bl      smsc_write_reg
        mov     r1, r4, lsl #6
        orr     r1, r1, #0x0800         @ PHY 1, write
        orr     r1, r1, #0x0002         @ busy
        mov     r0, #0x114
        bl      smsc_write_reg
        mov     r6, #100
3:      mov     r0, #0x114
        bl      smsc_read_reg
        tst     r0, #1
        beq     smw_done
        subs    r6, r6, #1
        bne     3b
smw_done:
        pop     {r4-r6, pc}
.ltorg

@ Read 6-byte MAC from EEPROM offset 1 into net_mac.  Returns 0 ok, -1 fail.
smsc_read_eeprom_mac:
        push    {r4-r6, lr}
        mov     r6, #1000
1:      mov     r0, #0x30
        bl      smsc_read_reg
        tst     r0, #0x80000000
        beq     2f
        subs    r6, r6, #1
        bne     1b
        mvn     r0, #0
        pop     {r4-r6, pc}
2:      mov     r4, #0                  @ i
3:      cmp     r4, #6
        bhs     srem_ok
        add     r1, r4, #1              @ EEPROM byte offset 1 + i
        ldr     r0, =0x80000000
        orr     r1, r1, r0
        mov     r0, #0x30
        bl      smsc_write_reg
        mov     r6, #1000
4:      mov     r0, #0x30
        bl      smsc_read_reg
        tst     r0, #0x400              @ timeout
        bne     srem_fail
        tst     r0, #0x80000000         @ busy
        beq     5f
        subs    r6, r6, #1
        bne     4b
        b       srem_fail
5:      mov     r0, #0x34
        bl      smsc_read_reg
        ldr     r1, =net_mac
        strb    r0, [r1, r4]
        add     r4, r4, #1
        b       3b
srem_ok:
        mov     r0, #0
        pop     {r4-r6, pc}
.ltorg
srem_fail:
        mvn     r0, #0
        pop     {r4-r6, pc}
.ltorg

@ Validate net_mac: non-zero, not broadcast, unicast.  Returns r0 = 1 valid.
smsc_mac_valid:
        ldr     r1, =net_mac
        ldrb    r0, [r1, #0]
        tst     r0, #1                  @ multicast
        bne     smv_bad
        mov     r2, #0                  @ OR of all bytes
        mov     r3, #0xFF               @ AND of all bytes
        mov     r12, #0
1:      ldrb    r0, [r1, r12]
        orr     r2, r2, r0
        and     r3, r3, r0
        add     r12, r12, #1
        cmp     r12, #6
        blo     1b
        cmp     r2, #0                  @ all zero?
        beq     smv_bad
        ldr     r0, =0xFF
        cmp     r3, r0                  @ all 0xFF?
        beq     smv_bad
        mov     r0, #1
        bx      lr
smv_bad:
        mov     r0, #0
        bx      lr
.ltorg

@ Initialise the LAN95xx Ethernet function.  net_addr/endpoints/MAC default
@ are already set by net_usb_attach.
smsc_init:
        push    {r4-r9, lr}
        @ 1. Lite reset via HW_CFG.LRST.
        mov     r0, #0x14
        mov     r1, #0x08
        bl      smsc_write_reg
        mov     r6, #100
1:      mov     r0, #0x14
        bl      smsc_read_reg
        tst     r0, #0x08
        beq     2f
        mov     r0, #10
        bl      delay_ms
        subs    r6, r6, #1
        bne     1b
2:      @ 2. PHY reset via PM_CTRL.PHY_RST.
        mov     r0, #0x20
        mov     r1, #0x10
        bl      smsc_write_reg
        mov     r6, #100
3:      mov     r0, #0x20
        bl      smsc_read_reg
        tst     r0, #0x10
        beq     4f
        mov     r0, #10
        bl      delay_ms
        subs    r6, r6, #1
        bne     3b
4:      @ 3. MAC address: EEPROM first, then ADDRL/ADDRH, else default.
        bl      smsc_read_eeprom_mac
        cmp     r0, #0
        bne     si_try_reg_mac
        bl      smsc_mac_valid
        cmp     r0, #0
        bne     si_have_mac
si_try_reg_mac:
        mov     r0, #0x108               @ ADDRL
        bl      smsc_read_reg
        ldr     r1, =net_mac
        strb    r0, [r1, #0]
        lsr     r2, r0, #8
        strb    r2, [r1, #1]
        lsr     r2, r0, #16
        strb    r2, [r1, #2]
        lsr     r2, r0, #24
        strb    r2, [r1, #3]
        mov     r0, #0x104               @ ADDRH
        bl      smsc_read_reg
        ldr     r1, =net_mac
        strb    r0, [r1, #4]
        lsr     r2, r0, #8
        strb    r2, [r1, #5]
        bl      smsc_mac_valid
        cmp     r0, #0
        bne     si_have_mac
        @ Restore default MAC.
        ldr     r1, =net_mac
        ldr     r0, =str_default_mac
        ldrb    r2, [r0, #0]
        strb    r2, [r1, #0]
        ldrb    r2, [r0, #1]
        strb    r2, [r1, #1]
        ldrb    r2, [r0, #2]
        strb    r2, [r1, #2]
        ldrb    r2, [r0, #3]
        strb    r2, [r1, #3]
        ldrb    r2, [r0, #4]
        strb    r2, [r1, #4]
        ldrb    r2, [r0, #5]
        strb    r2, [r1, #5]
si_have_mac:
        @ Program ADDRL / ADDRH from net_mac.
        ldr     r4, =net_mac
        ldrb    r0, [r4, #0]
        ldrb    r1, [r4, #1]
        orr     r0, r0, r1, lsl #8
        ldrb    r1, [r4, #2]
        orr     r0, r0, r1, lsl #16
        ldrb    r1, [r4, #3]
        orr     r0, r0, r1, lsl #24
        mov     r1, r0
        mov     r0, #0x108
        bl      smsc_write_reg
        ldrb    r0, [r4, #4]
        ldrb    r1, [r4, #5]
        orr     r0, r0, r1, lsl #8
        mov     r1, r0
        mov     r0, #0x104
        bl      smsc_write_reg
        @ 4. Burst cap: 5 for high speed (MPS 512), 33 for full speed.
        ldr     r0, =net_mps
        ldr     r0, [r0]
        cmp     r0, #512
        moveq   r1, #5
        movne   r1, #33
        mov     r0, #0x38
        bl      smsc_write_reg
        @ 5. Bulk in delay.
        mov     r0, #0x6C
        ldr     r1, =0x2000
        bl      smsc_write_reg
        @ 6. HW_CFG: clear RX offset and keep single-frame transfers
        @    (MEF/BCE off, LRST off).
        mov     r0, #0x14
        bl      smsc_read_reg
        ldr     r1, =0x0622
        bic     r0, r0, r1
        mov     r1, r0
        mov     r0, #0x14
        bl      smsc_write_reg
        @ 7. Clear interrupt status.
        mov     r0, #0x08
        mvn     r1, #0
        bl      smsc_write_reg
        @ 8. LEDs.
        mov     r0, #0x24
        ldr     r1, =0x01110000
        bl      smsc_write_reg
        @ 9. Flow control off, default AFC.
        mov     r0, #0x11C
        mov     r1, #0
        bl      smsc_write_reg
        mov     r0, #0x2C
        ldr     r1, =0x00F830A1
        bl      smsc_write_reg
        @ 10. MAC control: clear promiscuous/multicast/hash filter bits.
        mov     r0, #0x100
        bl      smsc_read_reg
        ldr     r1, =0x000C2000
        bic     r8, r0, r1
        @ 11. VLAN tag 802.1Q.
        mov     r0, #0x120
        ldr     r1, =0x8100
        bl      smsc_write_reg
        @ 12. Disable checksum offload engines.
        mov     r0, #0x130
        bl      smsc_read_reg
        ldr     r1, =0x00010001
        bic     r0, r0, r1
        mov     r1, r0
        mov     r0, #0x130
        bl      smsc_write_reg
        @ 13. PHY init: reset, advertise, interrupts, restart autoneg.
        mov     r0, #0
        ldr     r1, =0x8000
        bl      smsc_mdio_write
        mov     r0, #100
        bl      delay_ms
        mov     r0, #4
        ldr     r1, =0x0DE1
        bl      smsc_mdio_write
        mov     r0, #29
        bl      smsc_mdio_read
        mov     r0, #30
        mov     r1, #0x0050
        bl      smsc_mdio_write
        mov     r0, #0
        bl      smsc_mdio_read
        tst     r0, #0x1000
        beq     si_autoneg_done
        orr     r1, r0, #0x0200
        mov     r0, #0
        bl      smsc_mdio_write
si_autoneg_done:
        @ 14. Enable PHY interrupt endpoint.
        mov     r0, #0x68
        bl      smsc_read_reg
        orr     r1, r0, #0x8000
        mov     r0, #0x68
        bl      smsc_write_reg
        @ 15. Start TX.
        orr     r8, r8, #0x08
        mov     r1, r8
        mov     r0, #0x100
        bl      smsc_write_reg
        mov     r0, #0x10
        mov     r1, #0x04
        bl      smsc_write_reg
        @ 16. Start RX.
        orr     r8, r8, #0x04
        mov     r1, r8
        mov     r0, #0x100
        bl      smsc_write_reg
        pop     {r4-r9, pc}
.ltorg

@ ---------------------------------------------------------------
@ USB network attach/detach and raw frame I/O.
.global net_usb_attach, net_usb_detach
net_usb_attach:
        push    {r4-r11, lr}
        mov     r11, r0                 @ usb entry

        @ Select driver: SMSC LAN95xx if VID 0424 and a LAN95xx PID.
        ldr     r0, [r11, #16]
        ldr     r1, =0x0424
        cmp     r0, r1
        bne     nua_drv_cdc
        ldr     r0, [r11, #20]
        ldr     r1, =0xec00
        cmp     r0, r1
        beq     nua_drv_smsc
        ldr     r1, =0x9500
        cmp     r0, r1
        beq     nua_drv_smsc
        ldr     r1, =0x9730
        cmp     r0, r1
        beq     nua_drv_smsc
        ldr     r1, =0x9900
        cmp     r0, r1
        beq     nua_drv_smsc
        ldr     r1, =0x9e00
        cmp     r0, r1
        beq     nua_drv_smsc
nua_drv_cdc:
        mov     r0, #0
        b       nua_drv_set
nua_drv_smsc:
        mov     r0, #1
nua_drv_set:
        ldr     r1, =net_driver
        str     r0, [r1]

        @ Save endpoint fields into network state.
        ldr     r1, =net_addr
        ldr     r0, [r11, #8]
        str     r0, [r1]
        ldr     r1, =net_ctrl_iface
        ldr     r0, [r11, #28]
        str     r0, [r1]
        ldr     r1, =net_data_iface
        ldr     r0, [r11, #108]
        str     r0, [r1]
        ldr     r1, =net_in_ep
        ldr     r0, [r11, #112]
        str     r0, [r1]
        ldr     r1, =net_mps
        ldr     r0, [r11, #116]
        str     r0, [r1]
        ldr     r1, =net_out_ep
        ldr     r0, [r11, #120]
        str     r0, [r1]
        ldr     r1, =net_toggle_in
        mov     r0, #0
        str     r0, [r1]
        ldr     r1, =net_toggle_out
        str     r0, [r1]
        ldr     r1, =net_promisc
        str     r0, [r1]
        ldr     r1, =net_arp_valid
        str     r0, [r1]
        ldr     r1, =net_ip
        str     r0, [r1]
        str     r0, [r1, #4]
        str     r0, [r1, #8]
        str     r0, [r1, #12]
        @ Fallback MAC 02:00:00:00:00:01.
        ldr     r1, =net_mac
        ldr     r0, =str_default_mac
        ldrb    r2, [r0, #0]
        strb    r2, [r1, #0]
        ldrb    r2, [r0, #1]
        strb    r2, [r1, #1]
        ldrb    r2, [r0, #2]
        strb    r2, [r1, #2]
        ldrb    r2, [r0, #3]
        strb    r2, [r1, #3]
        ldrb    r2, [r0, #4]
        strb    r2, [r1, #4]
        ldrb    r2, [r0, #5]
        strb    r2, [r1, #5]
        @ Select the adapter for control transfers.
        ldr     r0, =usb_cur_addr
        ldr     r1, =net_addr
        ldr     r1, [r1]
        str     r1, [r0]
        @ SET_CONFIGURATION(cfg).
        mov     r0, #0
        mov     r1, #9
        ldr     r2, [r11, #124]
        mov     r3, #0
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        @ Dispatch SMSC LAN95xx init after SET_CONFIGURATION.
        ldr     r0, =net_driver
        ldr     r0, [r0]
        cmp     r0, #1
        bne     nua_cdc_setup
        bl      smsc_init
        b       nua_mac_done
nua_cdc_setup:
        @ SET_INTERFACE(data, alt 1).
        ldr     r1, =net_data_iface
        ldr     r3, [r1]
        mov     r0, #1
        mov     r1, #0x0B
        mov     r2, #1
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        @ SET_ETHERNET_PACKET_FILTER(0x0C).
        ldr     r1, =net_ctrl_iface
        ldr     r3, [r1]
        mov     r0, #0x21
        mov     r1, #0x43
        mov     r2, #0x0C
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        @ Fetch MAC address string if iMACAddress was present.
        ldr     r7, [r11, #40]          @ iMACAddress string index
        cmp     r7, #0
        beq     nua_mac_done
        mov     r0, #0x80
        mov     r1, #6
        ldr     r2, =0x0300
        orr     r2, r2, r7
        ldr     r3, =0x0409
        mov     r4, #255
        ldr     r5, =usb_string_buf
        mov     r6, #1
        bl      usb_ctrl_msg
        cmp     r0, #0
        bne     nua_mac_done
        ldr     r0, =usb_cfg_buf
        mov     r1, #64
        bl      usb_parse_string
        mov     r8, r0                  @ ascii length
        ldr     r4, =usb_cfg_buf
        mov     r5, #0                  @ char index
        mov     r7, #0                  @ byte index
        mov     r10, #0                 @ high nibble pending flag
nua_mac_loop:
        cmp     r5, r8
        bhs     nua_mac_check
        ldrb    r0, [r4, r5]
        add     r5, r5, #1
        cmp     r0, #'0'
        blo     nua_mac_loop
        cmp     r0, #'9'
        bls     nua_mac_digit
        cmp     r0, #'A'
        blo     nua_mac_lower
        cmp     r0, #'F'
        bhi     nua_mac_lower
        sub     r0, r0, #'A'
        add     r0, r0, #10
        b       nua_mac_got
.ltorg
nua_mac_lower:
        cmp     r0, #'a'
        blo     nua_mac_loop
        cmp     r0, #'f'
        bhi     nua_mac_loop
        sub     r0, r0, #'a'
        add     r0, r0, #10
        b       nua_mac_got
.ltorg
nua_mac_digit:
        sub     r0, r0, #'0'
nua_mac_got:
        cmp     r7, #6
        bhs     nua_mac_loop
        cmp     r10, #0
        bne     nua_mac_low
        mov     r9, r0, lsl #4
        mov     r10, #1
        b       nua_mac_loop
.ltorg
nua_mac_low:
        orr     r9, r9, r0
        ldr     r1, =net_mac
        strb    r9, [r1, r7]
        add     r7, r7, #1
        mov     r10, #0
        b       nua_mac_loop
.ltorg
nua_mac_check:
        cmp     r7, #6
        beq     nua_mac_done
        @ Parse failed: restore default MAC.
        ldr     r1, =net_mac
        ldr     r0, =str_default_mac
        ldrb    r2, [r0, #0]
        strb    r2, [r1, #0]
        ldrb    r2, [r0, #1]
        strb    r2, [r1, #1]
        ldrb    r2, [r0, #2]
        strb    r2, [r1, #2]
        ldrb    r2, [r0, #3]
        strb    r2, [r1, #3]
        ldrb    r2, [r0, #4]
        strb    r2, [r1, #4]
        ldrb    r2, [r0, #5]
        strb    r2, [r1, #5]
nua_mac_done:
        ldr     r1, =net_present
        mov     r0, #1
        str     r0, [r1]
        @ The heap is not ready when usb_init runs, so create the device
        @ object only when the heap exists; pi_devices_init calls
        @ net_update_device later to finish the job.
        ldr     r0, =cell_heap
        ldr     r0, [r0]
        cmp     r0, #0
        beq     nua_no_obj
        bl      net_make_device
nua_no_obj:
        pop     {r4-r11, pc}
.ltorg

@ Create the UsbNetworkDevice object when the network adapter is present.
.global net_make_device, net_update_device
net_make_device:
        push    {r4, lr}
        mov     r0, #16
        bl      data_alloc
        mov     r1, r0
        ldr     r2, =str_netdev_name
        str     r2, [r1, #0]
        mov     r2, #20
        str     r2, [r1, #4]
        ldr     r2, =str_net_name
        str     r2, [r1, #8]
        mov     r2, #7
        str     r2, [r1, #12]
        mov     r2, #16
        ldr     r0, =usbnetworkdevice_class
        bl      make_object_span
        ldr     r1, =dev_net_obj
        str     r0, [r1]
        pop     {r4, pc}
.ltorg
net_update_device:
        push    {r4, lr}
        ldr     r0, =net_present
        ldr     r0, [r0]
        cmp     r0, #0
        beq     nud_done
        ldr     r0, =dev_net_obj
        ldr     r0, [r0]
        cmp     r0, #0
        bne     nud_done
        bl      net_make_device
nud_done:
        pop     {r4, pc}
.ltorg

net_usb_detach:
        push    {r4, lr}
        ldr     r0, =net_present
        mov     r1, #0
        str     r1, [r0]
        ldr     r0, =dev_net_obj
        str     r1, [r0]
        pop     {r4, pc}
.ltorg

@ r0 = 0 (normal) or 1 (promiscuous).
net_set_promisc:
        push    {r4-r8, lr}
        mov     r4, r0
        ldr     r1, =net_promisc
        str     r0, [r1]
        ldr     r1, =net_present
        ldr     r1, [r1]
        cmp     r1, #0
        beq     nsp_done
        ldr     r1, =net_driver
        ldr     r1, [r1]
        cmp     r1, #1
        beq     nsp_smsc
        ldr     r1, =net_ctrl_iface
        ldr     r3, [r1]
        mov     r0, #0x21
        mov     r1, #0x43
        cmp     r4, #0
        moveq   r2, #0x0C
        movne   r2, #0x0F
        mov     r4, #0
        ldr     r5, =usb_dummy_buf
        mov     r6, #0
        bl      usb_ctrl_msg
        b       nsp_done
nsp_smsc:
        mov     r0, #0x100               @ MAC_CR
        bl      smsc_read_reg
        cmp     r4, #0
        orreq   r0, r0, #0x00040000      @ PRMS
        bicne   r0, r0, #0x00040000
        mov     r1, r0
        mov     r0, #0x100
        bl      smsc_write_reg
nsp_done:
        pop     {r4-r8, pc}
.ltorg

@ r0 = frame ptr, r1 = length.  Returns 0 ok, -1 fail.
net_raw_send:
        push    {r4-r8, lr}
        mov     r4, r0
        mov     r5, r1
        ldr     r0, =net_present
        ldr     r0, [r0]
        cmp     r0, #0
        beq     nrs_fail
        ldr     r0, =net_driver
        ldr     r0, [r0]
        cmp     r0, #1
        beq     nrs_smsc
        ldr     r0, =net_addr
        ldr     r0, [r0]
        ldr     r1, =net_out_ep
        ldr     r1, [r1]
        ldr     r2, =net_mps
        ldr     r2, [r2]
        ldr     r3, =net_toggle_out
        mov     r4, r4
        mov     r5, r5
        bl      usb_bulk_out
        cmp     r0, #0
        bne     nrs_fail
        @ Send zero-length packet when length is a multiple of mps.
        cmp     r5, #0
        beq     nrs_ok
        ldr     r2, =net_mps
        ldr     r2, [r2]
        mov     r3, r5
1:      cmp     r3, r2
        blo     2f
        sub     r3, r3, r2
        b       1b
.ltorg
2:      cmp     r3, #0
        bne     nrs_ok
        ldr     r0, =net_addr
        ldr     r0, [r0]
        ldr     r1, =net_out_ep
        ldr     r1, [r1]
        ldr     r3, =net_toggle_out
        mov     r4, r5                  @ any valid pointer
        mov     r5, #0
        bl      usb_bulk_out
        cmp     r0, #0
        bne     nrs_fail
nrs_ok:
        mov     r0, #0
        pop     {r4-r8, pc}
.ltorg
nrs_smsc:
        @ LAN95xx TX: 8-byte command header followed by the Ethernet frame.
        ldr     r1, =net_smsc_tx_buf
        add     r2, r1, #8
        mov     r3, #0
1:      cmp     r3, r5
        bhs     2f
        ldrb    r0, [r4, r3]
        strb    r0, [r2, r3]
        add     r3, r3, #1
        b       1b
.ltorg
2:      orr     r0, r5, #0x3000         @ FIRST_SEG | LAST_SEG
        str     r0, [r1, #0]
        str     r5, [r1, #4]
        add     r7, r5, #8              @ total transfer length
        ldr     r0, =net_addr
        ldr     r0, [r0]
        ldr     r1, =net_out_ep
        ldr     r1, [r1]
        ldr     r2, =net_mps
        ldr     r2, [r2]
        ldr     r3, =net_toggle_out
        ldr     r4, =net_smsc_tx_buf
        mov     r5, r7
        bl      usb_bulk_out
        cmp     r0, #0
        bne     nrs_fail
        @ Send zero-length packet when length is a multiple of mps.
        ldr     r2, =net_mps
        ldr     r2, [r2]
        mov     r3, r7
3:      cmp     r3, r2
        blo     4f
        sub     r3, r3, r2
        b       3b
.ltorg
4:      cmp     r3, #0
        bne     nrs_ok
        ldr     r0, =net_addr
        ldr     r0, [r0]
        ldr     r1, =net_out_ep
        ldr     r1, [r1]
        ldr     r2, =net_mps
        ldr     r2, [r2]
        ldr     r3, =net_toggle_out
        ldr     r4, =net_smsc_tx_buf
        mov     r5, #0
        bl      usb_bulk_out
        cmp     r0, #0
        bne     nrs_fail
        b       nrs_ok
.ltorg
nrs_fail:
        mvn     r0, #0
        pop     {r4-r8, pc}
.ltorg

@ r0 = buffer, r1 = max length.  Returns bytes received, 0 if none.
net_raw_receive:
        push    {r4-r8, lr}
        mov     r4, r0
        mov     r5, r1
        ldr     r0, =net_present
        ldr     r0, [r0]
        cmp     r0, #0
        beq     nrr_none
        ldr     r0, =net_driver
        ldr     r0, [r0]
        cmp     r0, #1
        beq     nrr_smsc
        ldr     r0, =net_addr
        ldr     r0, [r0]
        ldr     r1, =net_in_ep
        ldr     r1, [r1]
        ldr     r2, =net_mps
        ldr     r2, [r2]
        ldr     r3, =net_toggle_in
        mov     r4, r4
        mov     r5, r5
        bl      usb_bulk_in
        cmp     r0, #0
        blt     nrr_none
        pop     {r4-r8, pc}
.ltorg
nrr_smsc:
        ldr     r0, =net_addr
        ldr     r0, [r0]
        ldr     r1, =net_in_ep
        ldr     r1, [r1]
        ldr     r2, =net_mps
        ldr     r2, [r2]
        ldr     r3, =net_toggle_in
        bl      usb_bulk_in
        cmp     r0, #0
        ble     nrr_none
        cmp     r0, #4
        blo     nrr_none
        @ 4-byte RX status word; frame length includes the 4-byte FCS.
        ldr     r1, [r4, #0]
        tst     r1, #0x8000              @ error summary
        bne     nrr_none
        lsr     r2, r1, #16
        ldr     r3, =0x3FFF
        and     r2, r2, r3
        subs    r2, r2, #4               @ strip FCS
        blo     nrr_none
        sub     r3, r0, #4
        cmp     r2, r3
        bhi     nrr_none
        @ Shift frame left over the status word.
        mov     r6, #0
1:      cmp     r6, r2
        bhs     2f
        add     r3, r4, r6
        ldrb    r1, [r3, #4]
        strb    r1, [r3]
        add     r6, r6, #1
        b       1b
.ltorg
2:      mov     r0, r2
        pop     {r4-r8, pc}
.ltorg
nrr_none:
        mov     r0, #0
        pop     {r4-r8, pc}
.ltorg

@ ---------------------------------------------------------------
@ Internet checksum over a 20-byte IPv4 header at r0.
ip_checksum:
        push    {r4-r6, lr}
        mov     r4, r0
        mov     r5, #0
        mov     r1, #0
1:      cmp     r1, #20
        bhs     2f
        add     r3, r4, r1
        ldrb    r2, [r3, #0]
        ldrb    r3, [r3, #1]
        orr     r2, r3, r2, lsl #8
        add     r5, r5, r2
        add     r1, r1, #2
        b       1b
.ltorg
2:      ldr     r3, =0xFFFF
        mov     r2, r5, lsr #16
        and     r5, r5, r3
        add     r5, r5, r2
        mov     r2, r5, lsr #16
        and     r5, r5, r3
        add     r5, r5, r2
        mvn     r5, r5
        and     r5, r5, r3
        lsr     r2, r5, #8
        strb    r2, [r4, #10]
        strb    r5, [r4, #11]
        pop     {r4-r6, pc}
.ltorg

@ r0 = DHCP message type (1 discover, 3 request).  Returns frame length.
dhcp_build:
        push    {r4-r10, lr}
        mov     r4, r0
        ldr     r5, =net_tx_buf
        @ zero 400 bytes
        mov     r1, #0
        mov     r2, #0
1:      strb    r2, [r5, r1]
        add     r1, r1, #1
        cmp     r1, #400
        blo     1b
        @ Ethernet destination broadcast.
        mov     r1, #0
        mov     r2, #0xFF
2:      strb    r2, [r5, r1]
        add     r1, r1, #1
        cmp     r1, #6
        blo     2b
        @ Source MAC.
        ldr     r6, =net_mac
        mov     r1, #0
3:      ldrb    r2, [r6, r1]
        add     r3, r1, #6
        strb    r2, [r5, r3]
        add     r1, r1, #1
        cmp     r1, #6
        blo     3b
        mov     r2, #8
        strb    r2, [r5, #12]
        mov     r2, #0
        strb    r2, [r5, #13]
        @ IPv4 header.
        mov     r2, #0x45
        strb    r2, [r5, #14]
        mov     r2, #64
        strb    r2, [r5, #22]
        mov     r2, #17
        strb    r2, [r5, #23]
        mov     r2, #0xFF
        strb    r2, [r5, #30]
        strb    r2, [r5, #31]
        strb    r2, [r5, #32]
        strb    r2, [r5, #33]
        @ UDP ports 68 -> 67.
        mov     r2, #68
        strb    r2, [r5, #35]
        mov     r2, #67
        strb    r2, [r5, #37]
        @ BOOTP header.
        mov     r2, #1
        strb    r2, [r5, #42]
        strb    r2, [r5, #43]
        mov     r2, #6
        strb    r2, [r5, #44]
        mov     r2, #0x80
        strb    r2, [r5, #52]
        ldr     r1, =net_dhcp_xid
        ldr     r0, [r1]
        mov     r2, r0, lsr #24
        strb    r2, [r5, #46]
        mov     r2, r0, lsr #16
        strb    r2, [r5, #47]
        mov     r2, r0, lsr #8
        strb    r2, [r5, #48]
        strb    r0, [r5, #49]
        mov     r1, #0
4:      ldrb    r2, [r6, r1]
        add     r3, r1, #70
        strb    r2, [r5, r3]
        add     r1, r1, #1
        cmp     r1, #6
        blo     4b
        mov     r2, #0x63
        strb    r2, [r5, #278]
        mov     r2, #0x82
        strb    r2, [r5, #279]
        mov     r2, #0x53
        strb    r2, [r5, #280]
        mov     r2, #0x63
        strb    r2, [r5, #281]
        @ Options start at 282.
        ldr     r1, =282
        add     r9, r5, r1
        mov     r2, #53
        strb    r2, [r9, #0]
        mov     r2, #1
        strb    r2, [r9, #1]
        strb    r4, [r9, #2]
        add     r9, r9, #3
        cmp     r4, #1
        bne     dhcp_req_opts
        mov     r2, #55
        strb    r2, [r9, #0]
        mov     r2, #3
        strb    r2, [r9, #1]
        mov     r2, #1
        strb    r2, [r9, #2]
        mov     r2, #3
        strb    r2, [r9, #3]
        mov     r2, #6
        strb    r2, [r9, #4]
        add     r9, r9, #5
        b       dhcp_opt_end
.ltorg
dhcp_req_opts:
        mov     r2, #50
        strb    r2, [r9, #0]
        mov     r2, #4
        strb    r2, [r9, #1]
        ldr     r8, =net_offer
        mov     r1, #0
5:      ldrb    r2, [r8, r1]
        add     r3, r9, #2
        add     r3, r3, r1
        strb    r2, [r3, #0]
        add     r1, r1, #1
        cmp     r1, #4
        blo     5b
        add     r9, r9, #6
        mov     r2, #54
        strb    r2, [r9, #0]
        mov     r2, #4
        strb    r2, [r9, #1]
        ldr     r8, =net_server
        mov     r1, #0
6:      ldrb    r2, [r8, r1]
        add     r3, r9, #2
        add     r3, r3, r1
        strb    r2, [r3, #0]
        add     r1, r1, #1
        cmp     r1, #4
        blo     6b
        add     r9, r9, #6
        mov     r2, #55
        strb    r2, [r9, #0]
        mov     r2, #3
        strb    r2, [r9, #1]
        mov     r2, #1
        strb    r2, [r9, #2]
        mov     r2, #3
        strb    r2, [r9, #3]
        mov     r2, #6
        strb    r2, [r9, #4]
        add     r9, r9, #5
dhcp_opt_end:
        mov     r2, #255
        strb    r2, [r9, #0]
        add     r9, r9, #1
        sub     r7, r9, r5
        @ Lengths: IP total = frame len - 14, UDP = frame len - 34.
        sub     r0, r7, #14
        lsr     r1, r0, #8
        strb    r1, [r5, #16]
        strb    r0, [r5, #17]
        sub     r0, r7, #34
        lsr     r1, r0, #8
        strb    r1, [r5, #38]
        strb    r0, [r5, #39]
        mov     r8, r7
        add     r0, r5, #14
        bl      ip_checksum
        mov     r0, r8
        pop     {r4-r10, pc}
.ltorg

@ r0 = frame ptr, r1 = length.  Returns DHCP message type, or 0 if
@ the frame is not a matching DHCP reply.  Fills net_offer and options.
dhcp_parse_reply:
        push    {r4-r11, lr}
        mov     r4, r0
        mov     r5, r1
        ldr     r0, =282
        cmp     r5, r0
        blo     dpr_reject
        ldrb    r0, [r4, #12]
        cmp     r0, #8
        bne     dpr_reject
        ldrb    r0, [r4, #13]
        cmp     r0, #0
        bne     dpr_reject
        ldrb    r0, [r4, #23]
        cmp     r0, #17
        bne     dpr_reject
        ldrb    r0, [r4, #14]
        and     r0, r0, #0x0F
        mov     r0, r0, lsl #2
        cmp     r0, #20
        blo     dpr_reject
        add     r7, r4, #14
        add     r7, r7, r0              @ UDP header ptr
        add     r0, r7, #8
        add     r0, r0, #240
        add     r8, r4, r5              @ frame end
        cmp     r0, r8
        bhi     dpr_reject
        ldrb    r0, [r7, #2]
        cmp     r0, #0
        bne     dpr_reject
        ldrb    r0, [r7, #3]
        cmp     r0, #0x44
        bne     dpr_reject
        add     r9, r7, #8              @ DHCP message ptr
        ldrb    r0, [r9, #236]
        cmp     r0, #0x63
        bne     dpr_reject
        ldrb    r0, [r9, #237]
        cmp     r0, #0x82
        bne     dpr_reject
        ldrb    r0, [r9, #238]
        cmp     r0, #0x53
        bne     dpr_reject
        ldrb    r0, [r9, #239]
        cmp     r0, #0x63
        bne     dpr_reject
        ldrb    r0, [r9, #0]
        cmp     r0, #2
        bne     dpr_reject
        @ xid
        ldr     r1, =net_dhcp_xid
        ldr     r0, [r1]
        ldrb    r2, [r9, #4]
        mov     r3, r0, lsr #24
        cmp     r2, r3
        bne     dpr_reject
        ldrb    r2, [r9, #5]
        mov     r3, r0, lsr #16
        and     r3, r3, #0xFF
        cmp     r2, r3
        bne     dpr_reject
        ldrb    r2, [r9, #6]
        mov     r3, r0, lsr #8
        and     r3, r3, #0xFF
        cmp     r2, r3
        bne     dpr_reject
        ldrb    r2, [r9, #7]
        and     r3, r0, #0xFF
        cmp     r2, r3
        bne     dpr_reject
        @ chaddr matches MAC
        ldr     r1, =net_mac
        mov     r2, #0
1:      ldrb    r0, [r1, r2]
        add     r3, r9, #28
        ldrb    r3, [r3, r2]
        cmp     r0, r3
        bne     dpr_reject
        add     r2, r2, #1
        cmp     r2, #6
        blo     1b
        @ clear parsed fields
        ldr     r1, =net_offer
        mov     r0, #0
        str     r0, [r1, #0]
        str     r0, [r1, #4]
        str     r0, [r1, #8]
        str     r0, [r1, #12]
        str     r0, [r1, #16]
        @ yiaddr -> net_offer
        ldr     r1, =net_offer
        mov     r2, #0
2:      add     r3, r9, #16
        ldrb    r0, [r3, r2]
        strb    r0, [r1, r2]
        add     r2, r2, #1
        cmp     r2, #4
        blo     2b
        mov     r11, #0                 @ message type
        add     r10, r9, #240           @ options ptr
        @ End of options: frame end
        mov     r8, r4
        add     r8, r8, r5
dpr_opt_loop:
        cmp     r10, r8
        bhs     dpr_opt_done
        ldrb    r0, [r10]
        cmp     r0, #0
        bne     3f
        add     r10, r10, #1
        b       dpr_opt_loop
.ltorg
3:      cmp     r0, #255
        beq     dpr_opt_done
        add     r1, r10, #1
        cmp     r1, r8
        bhs     dpr_opt_done
        ldrb    r6, [r10, #1]
        add     r1, r10, #2
        add     r2, r1, r6
        cmp     r2, r8
        bhi     dpr_opt_done
        cmp     r0, #53
        beq     dpr_opt_type
        cmp     r0, #1
        beq     dpr_opt_mask
        cmp     r0, #3
        beq     dpr_opt_gw
        cmp     r0, #6
        beq     dpr_opt_dns
        cmp     r0, #54
        beq     dpr_opt_server
        b       dpr_opt_next
.ltorg
dpr_opt_type:
        cmp     r6, #1
        blo     dpr_opt_next
        ldrb    r11, [r1]
        b       dpr_opt_next
.ltorg
dpr_opt_mask:
        cmp     r6, #4
        blo     dpr_opt_next
        ldr     r3, =net_offer_mask
        b       dpr_copy4
.ltorg
dpr_opt_gw:
        cmp     r6, #4
        blo     dpr_opt_next
        ldr     r3, =net_offer_gw
        b       dpr_copy4
.ltorg
dpr_opt_dns:
        cmp     r6, #4
        blo     dpr_opt_next
        ldr     r3, =net_offer_dns
        b       dpr_copy4
.ltorg
dpr_opt_server:
        cmp     r6, #4
        blo     dpr_opt_next
        ldr     r3, =net_server
dpr_copy4:
        mov     r0, #0
4:      ldrb    r5, [r1, r0]
        strb    r5, [r3, r0]
        add     r0, r0, #1
        cmp     r0, #4
        blo     4b
dpr_opt_next:
        mov     r10, r2
        b       dpr_opt_loop
.ltorg
dpr_opt_done:
        cmp     r11, #0
        beq     dpr_reject
        mov     r0, r11
        pop     {r4-r11, pc}
.ltorg
dpr_reject:
        mov     r0, #0
        pop     {r4-r11, pc}
.ltorg

@ ---------------------------------------------------------------
@ DHCP acquire.  Returns 0 success, -1 failure.
net_dhcp_acquire:
        push    {r4-r8, lr}
        ldr     r0, =net_present
        ldr     r0, [r0]
        cmp     r0, #0
        beq     nda_fail
        ldr     r4, =net_dhcp_xid
        ldr     r0, [r4]
        add     r0, r0, #0x100
        str     r0, [r4]
        mov     r0, #1
        bl      dhcp_build
        mov     r1, r0
        ldr     r0, =net_tx_buf
        bl      net_raw_send
        cmp     r0, #0
        bne     nda_fail
        bl      platform_ticks
        mov     r5, r0
nda_wait_offer:
        ldr     r0, =net_rx_buf
        mov     r1, #2048
        bl      net_raw_receive
        cmp     r0, #0
        beq     nda_wo_time
        mov     r1, r0
        ldr     r0, =net_rx_buf
        bl      dhcp_parse_reply
        cmp     r0, #2
        beq     nda_got_offer
nda_wo_time:
        bl      platform_ticks
        sub     r0, r0, r5
        ldr     r1, =3000000
        cmp     r0, r1
        bhs     nda_fail
        b       nda_wait_offer
.ltorg
nda_got_offer:
        mov     r0, #3
        bl      dhcp_build
        mov     r1, r0
        ldr     r0, =net_tx_buf
        bl      net_raw_send
        cmp     r0, #0
        bne     nda_fail
        bl      platform_ticks
        mov     r5, r0
nda_wait_ack:
        ldr     r0, =net_rx_buf
        mov     r1, #2048
        bl      net_raw_receive
        cmp     r0, #0
        beq     nda_wa_time
        mov     r1, r0
        ldr     r0, =net_rx_buf
        bl      dhcp_parse_reply
        cmp     r0, #5
        beq     nda_got_ack
        cmp     r0, #6
        beq     nda_fail
nda_wa_time:
        bl      platform_ticks
        sub     r0, r0, r5
        ldr     r1, =3000000
        cmp     r0, r1
        bhs     nda_fail
        b       nda_wait_ack
.ltorg
nda_got_ack:
        @ Copy offer -> ip, mask, gateway, dns.
        ldr     r4, =net_ip
        ldr     r6, =net_offer
        mov     r1, #0
1:      ldrb    r0, [r6, r1]
        strb    r0, [r4, r1]
        add     r1, r1, #1
        cmp     r1, #4
        blo     1b
        ldr     r4, =net_mask
        ldr     r6, =net_offer_mask
        mov     r1, #0
2:      ldrb    r0, [r6, r1]
        strb    r0, [r4, r1]
        add     r1, r1, #1
        cmp     r1, #4
        blo     2b
        ldr     r0, [r4]
        cmp     r0, #0
        bne     3f
        mov     r0, #0xFF
        strb    r0, [r4, #0]
        strb    r0, [r4, #1]
        strb    r0, [r4, #2]
        mov     r0, #0
        strb    r0, [r4, #3]
3:      ldr     r4, =net_gw
        ldr     r6, =net_offer_gw
        mov     r1, #0
4:      ldrb    r0, [r6, r1]
        strb    r0, [r4, r1]
        add     r1, r1, #1
        cmp     r1, #4
        blo     4b
        ldr     r4, =net_dns
        ldr     r6, =net_offer_dns
        mov     r1, #0
5:      ldrb    r0, [r6, r1]
        strb    r0, [r4, r1]
        add     r1, r1, #1
        cmp     r1, #4
        blo     5b
        ldr     r0, =net_arp_valid
        mov     r1, #0
        str     r1, [r0]
        mov     r0, #0
        pop     {r4-r8, pc}
.ltorg
nda_fail:
        mvn     r0, #0
        pop     {r4-r8, pc}
.ltorg

@ ---------------------------------------------------------------
@ ARP resolve next hop for r0 = target IP ptr.  Returns 0 ok, -1 fail.
net_arp_resolve:
        push    {r4-r11, lr}
        mov     r4, r0                  @ target ptr
        @ Check cache.
        ldr     r0, =net_arp_valid
        ldr     r0, [r0]
        cmp     r0, #0
        beq     nar_no_cache
        ldr     r1, =net_arp_ip
        mov     r2, #0
1:      ldrb    r0, [r4, r2]
        ldrb    r3, [r1, r2]
        cmp     r0, r3
        bne     nar_no_cache
        add     r2, r2, #1
        cmp     r2, #4
        blo     1b
        mov     r0, #0
        pop     {r4-r11, pc}
.ltorg
nar_no_cache:
        @ Choose target or gateway as next hop.
        ldr     r1, =net_mask
        ldr     r2, =net_ip
        ldr     r3, =net_gw
        mov     r5, #0                  @ same subnet?
        mov     r6, #1                  @ still same
2:      ldrb    r0, [r4, r5]
        ldrb    r7, [r1, r5]
        and     r0, r0, r7
        ldrb    r8, [r2, r5]
        and     r8, r8, r7
        cmp     r0, r8
        movne   r6, #0
        add     r5, r5, #1
        cmp     r5, #4
        blo     2b
        ldr     r9, =net_dns_next_hop
        cmp     r6, #0
        bne     nar_use_target
        @ Need gateway; fail when gateway is zero.
        ldr     r0, [r3]
        cmp     r0, #0
        beq     nar_fail
        mov     r2, #0
3:      ldrb    r0, [r3, r2]
        strb    r0, [r9, r2]
        add     r2, r2, #1
        cmp     r2, #4
        blo     3b
        b       nar_build
.ltorg
nar_use_target:
        mov     r2, #0
4:      ldrb    r0, [r4, r2]
        strb    r0, [r9, r2]
        add     r2, r2, #1
        cmp     r2, #4
        blo     4b
nar_build:
        ldr     r5, =net_tx_buf
        mov     r1, #0
        mov     r2, #0
5:      strb    r2, [r5, r1]
        add     r1, r1, #1
        cmp     r1, #60
        blo     5b
        mov     r1, #0
        mov     r2, #0xFF
6:      strb    r2, [r5, r1]
        add     r1, r1, #1
        cmp     r1, #6
        blo     6b
        ldr     r10, =net_mac
        mov     r1, #0
7:      ldrb    r2, [r10, r1]
        add     r3, r1, #6
        strb    r2, [r5, r3]
        add     r3, r1, #22
        ldrb    r2, [r10, r1]
        strb    r2, [r5, r3]
        add     r1, r1, #1
        cmp     r1, #6
        blo     7b
        mov     r2, #8
        strb    r2, [r5, #12]
        mov     r2, #6
        strb    r2, [r5, #13]
        mov     r2, #1
        strb    r2, [r5, #15]
        mov     r2, #8
        strb    r2, [r5, #16]
        mov     r2, #6
        strb    r2, [r5, #18]
        mov     r2, #4
        strb    r2, [r5, #19]
        mov     r2, #1
        strb    r2, [r5, #21]
        ldr     r1, =net_ip
        mov     r2, #0
8:      ldrb    r0, [r1, r2]
        add     r3, r2, #28
        strb    r0, [r5, r3]
        add     r2, r2, #1
        cmp     r2, #4
        blo     8b
        mov     r2, #0
9:      ldrb    r0, [r9, r2]
        add     r3, r2, #38
        strb    r0, [r5, r3]
        add     r2, r2, #1
        cmp     r2, #4
        blo     9b
        mov     r1, #60
        mov     r0, r5
        bl      net_raw_send
        cmp     r0, #0
        bne     nar_fail
        bl      platform_ticks
        mov     r5, r0
nar_wait:
        ldr     r0, =net_rx_buf
        mov     r1, #2048
        bl      net_raw_receive
        cmp     r0, #0
        beq     nar_time
        mov     r11, r0
        cmp     r11, #42
        blo     nar_time
        ldr     r6, =net_rx_buf
        ldrb    r0, [r6, #12]
        cmp     r0, #8
        bne     nar_time
        ldrb    r0, [r6, #13]
        cmp     r0, #6
        bne     nar_time
        ldrb    r0, [r6, #20]
        cmp     r0, #0
        bne     nar_time
        ldrb    r0, [r6, #21]
        cmp     r0, #2
        bne     nar_time
        ldr     r1, =net_dns_next_hop
        mov     r2, #0
10:     add     r3, r6, #28
        add     r3, r3, r2
        ldrb    r0, [r3, #0]
        ldrb    r7, [r1, r2]
        cmp     r0, r7
        bne     nar_time
        add     r2, r2, #1
        cmp     r2, #4
        blo     10b
        @ Copy SHA and SPA to ARP cache. 
        ldr     r0, =net_arp_mac
        mov     r2, #0
11:     add     r3, r6, #22
        add     r3, r3, r2
        ldrb    r7, [r3, #0]
        strb    r7, [r0, r2]
        add     r2, r2, #1
        cmp     r2, #6
        blo     11b
        ldr     r0, =net_arp_ip
        mov     r2, #0
12:     ldrb    r7, [r1, r2]
        strb    r7, [r0, r2]
        add     r2, r2, #1
        cmp     r2, #4
        blo     12b
        ldr     r0, =net_arp_valid
        mov     r1, #1
        str     r1, [r0]
        mov     r0, #0
        pop     {r4-r11, pc}
.ltorg
nar_time:
        bl      platform_ticks
        sub     r0, r0, r5
        ldr     r1, =1000000
        cmp     r0, r1
        bhs     nar_fail
        b       nar_wait
.ltorg
nar_fail:
        mvn     r0, #0
        pop     {r4-r11, pc}
.ltorg

@ ---------------------------------------------------------------
@ Skip a DNS name at r0, bounded by r1 (end).  Returns r0=new ptr, r1=0 ok/1 bad.
dns_skip_name:
        mov     r2, r0
dsn_loop:
        cmp     r2, r1
        bhs     dsn_bad
        ldrb    r3, [r2]
        cmp     r3, #0
        beq     dsn_term
        and     r12, r3, #0xC0
        cmp     r12, #0xC0
        beq     dsn_ptr
        cmp     r12, #0
        bne     dsn_bad
        add     r2, r2, #1
        add     r2, r2, r3
        b       dsn_loop
.ltorg
dsn_ptr:
        add     r2, r2, #2
        cmp     r2, r1
        bhi     dsn_bad
        mov     r0, r2
        mov     r1, #0
        bx      lr
.ltorg
dsn_term:
        add     r2, r2, #1
        cmp     r2, r1
        bhi     dsn_bad
        mov     r0, r2
        mov     r1, #0
        bx      lr
.ltorg
dsn_bad:
        mov     r0, r2
        mov     r1, #1
        bx      lr
.ltorg

@ r0 = frame ptr, r1 = length.  Returns 0 ignore, 1 answer found, 2 final fail.
dns_parse_reply:
        push    {r4-r11, lr}
        mov     r4, r0
        mov     r5, r1
        cmp     r5, #54
        blo     dsr_ignore
        ldrb    r0, [r4, #12]
        cmp     r0, #8
        bne     dsr_ignore
        ldrb    r0, [r4, #13]
        cmp     r0, #0
        bne     dsr_ignore
        ldrb    r0, [r4, #23]
        cmp     r0, #17
        bne     dsr_ignore
        ldrb    r0, [r4, #14]
        and     r0, r0, #0x0F
        mov     r0, r0, lsl #2
        cmp     r0, #20
        blo     dsr_ignore
        add     r6, r4, #14
        add     r6, r6, r0              @ UDP header ptr
        add     r10, r4, r5             @ frame end
        add     r0, r6, #8
        add     r0, r0, #12
        cmp     r0, r10
        bhi     dsr_ignore
        ldrb    r0, [r6, #0]
        cmp     r0, #0
        bne     dsr_ignore
        ldrb    r0, [r6, #1]
        cmp     r0, #53
        bne     dsr_ignore
        ldrb    r0, [r6, #2]
        cmp     r0, #0x9C
        bne     dsr_ignore
        ldrb    r0, [r6, #3]
        cmp     r0, #0x40
        bne     dsr_ignore
        add     r9, r6, #8              @ DNS header ptr
        @ Transaction ID check.
        ldr     r1, =net_dns_id
        ldr     r0, [r1]
        ldr     r2, =0xFFFF
        and     r0, r0, r2
        mov     r2, r0, lsr #8
        ldrb    r3, [r9, #0]
        cmp     r2, r3
        bne     dsr_ignore
        ldrb    r3, [r9, #1]
        and     r2, r0, #0xFF
        cmp     r2, r3
        bne     dsr_ignore
        @ QR flag and RCODE.
        ldrb    r0, [r9, #2]
        tst     r0, #0x80
        beq     dsr_ignore
        ldrb    r0, [r9, #3]
        and     r0, r0, #0x0F
        cmp     r0, #0
        bne     dsr_fail
        @ Question count and answer count.
        ldrb    r0, [r9, #4]
        ldrb    r1, [r9, #5]
        orr     r6, r1, r0, lsl #8
        ldrb    r0, [r9, #6]
        ldrb    r1, [r9, #7]
        orr     r7, r1, r0, lsl #8
        add     r8, r9, #12
        @ Skip questions.
dsr_q_loop:
        cmp     r6, #0
        beq     dsr_answers
        mov     r0, r8
        mov     r1, r10
        bl      dns_skip_name
        cmp     r1, #0
        bne     dsr_ignore
        mov     r8, r0
        add     r2, r8, #4
        cmp     r2, r10
        bhi     dsr_ignore
        mov     r8, r2
        sub     r6, r6, #1
        b       dsr_q_loop
.ltorg
dsr_answers:
        cmp     r7, #0
        beq     dsr_fail
        mov     r0, r8
        mov     r1, r10
        bl      dns_skip_name
        cmp     r1, #0
        bne     dsr_ignore
        mov     r8, r0
        add     r2, r8, #10
        cmp     r2, r10
        bhi     dsr_ignore
        ldrb    r0, [r8, #0]
        ldrb    r1, [r8, #1]
        orr     r6, r1, r0, lsl #8
        ldrb    r0, [r8, #2]
        ldrb    r1, [r8, #3]
        orr     r11, r1, r0, lsl #8
        ldrb    r0, [r8, #8]
        ldrb    r1, [r8, #9]
        orr     r1, r1, r0, lsl #8
        @ r1 = RDLENGTH
        cmp     r6, #1
        bne     dsr_next_ans
        cmp     r11, #1
        bne     dsr_next_ans
        cmp     r1, #4
        bne     dsr_next_ans
        add     r3, r8, #10
        add     r0, r3, #4
        cmp     r0, r10
        bhi     dsr_ignore
        ldr     r2, =net_dns_answer
        mov     r6, #0
1:      ldrb    r0, [r3, r6]
        strb    r0, [r2, r6]
        add     r6, r6, #1
        cmp     r6, #4
        blo     1b
        mov     r0, #1
        pop     {r4-r11, pc}
.ltorg
dsr_next_ans:
        add     r2, r8, #10
        add     r2, r2, r1
        cmp     r2, r10
        bhi     dsr_ignore
        mov     r8, r2
        sub     r7, r7, #1
        b       dsr_answers
.ltorg
dsr_ignore:
        mov     r0, #0
        pop     {r4-r11, pc}
.ltorg
dsr_fail:
        mov     r0, #2
        pop     {r4-r11, pc}
.ltorg

@ r0 = host name ptr, r1 = name length.  Returns 0 found, 1 no DNS, 2 not found.
net_resolve_name:
        push    {r4-r11, lr}
        mov     r4, r0
        mov     r5, r1
        ldr     r0, =net_dns
        ldr     r0, [r0]
        cmp     r0, #0
        bne     nrn_have_dns
        mov     r0, #1
        pop     {r4-r11, pc}
.ltorg
nrn_have_dns:
        @ Pick next hop: DNS server when on the local subnet, else gateway.
        ldr     r1, =net_mask
        ldr     r2, =net_ip
        ldr     r3, =net_dns
        mov     r6, #0
        mov     r7, #1                  @ same subnet
2:      ldrb    r0, [r3, r6]
        ldrb    r8, [r1, r6]
        and     r0, r0, r8
        ldrb    r9, [r2, r6]
        and     r9, r9, r8
        cmp     r0, r9
        movne   r7, #0
        add     r6, r6, #1
        cmp     r6, #4
        blo     2b
        cmp     r7, #0
        bne     nrn_target_dns
        ldr     r0, =net_gw
        ldr     r1, [r0]
        cmp     r1, #0
        beq     nrn_notfound
        b       nrn_arp
.ltorg
nrn_target_dns:
        ldr     r0, =net_dns
nrn_arp:
        bl      net_arp_resolve
        cmp     r0, #0
        bne     nrn_notfound
        @ Build DNS query in net_dns_buf.
        ldr     r7, =net_dns_buf
        mov     r1, #0
        mov     r2, #0
3:      strb    r2, [r7, r1]
        add     r1, r1, #1
        cmp     r1, #400
        blo     3b
        ldr     r1, =net_arp_mac
        mov     r2, #0
4:      ldrb    r0, [r1, r2]
        strb    r0, [r7, r2]
        add     r2, r2, #1
        cmp     r2, #6
        blo     4b
        ldr     r1, =net_mac
        mov     r2, #0
5:      ldrb    r0, [r1, r2]
        add     r3, r2, #6
        strb    r0, [r7, r3]
        add     r2, r2, #1
        cmp     r2, #6
        blo     5b
        mov     r0, #8
        strb    r0, [r7, #12]
        mov     r0, #0
        strb    r0, [r7, #13]
        mov     r0, #0x45
        strb    r0, [r7, #14]
        mov     r0, #64
        strb    r0, [r7, #22]
        mov     r0, #17
        strb    r0, [r7, #23]
        ldr     r1, =net_ip
        mov     r2, #0
6:      ldrb    r0, [r1, r2]
        add     r3, r2, #26
        strb    r0, [r7, r3]
        add     r2, r2, #1
        cmp     r2, #4
        blo     6b
        ldr     r1, =net_dns
        mov     r2, #0
7:      ldrb    r0, [r1, r2]
        add     r3, r2, #30
        strb    r0, [r7, r3]
        add     r2, r2, #1
        cmp     r2, #4
        blo     7b
        mov     r0, #0x9C
        strb    r0, [r7, #34]
        mov     r0, #0x40
        strb    r0, [r7, #35]
        mov     r0, #53
        strb    r0, [r7, #37]
        @ DNS header.
        ldr     r1, =net_dns_id
        ldr     r0, [r1]
        add     r0, r0, #1
        ldr     r2, =0xFFFF
        and     r0, r0, r2
        str     r0, [r1]
        mov     r2, r0, lsr #8
        strb    r2, [r7, #42]
        strb    r0, [r7, #43]
        mov     r0, #1
        strb    r0, [r7, #44]
        strb    r0, [r7, #47]
        @ Encode name starting at offset 54.
        add     r8, r7, #54
        mov     r9, r4                  @ source
        mov     r10, r5                 @ remaining
nrn_enc_loop:
        cmp     r10, #0
        beq     nrn_enc_done
        mov     r11, r8                 @ label start
        mov     r0, #0
        strb    r0, [r8]
        add     r8, r8, #1
        mov     r6, #0                  @ label length
nrn_enc_char:
        cmp     r10, #0
        beq     nrn_enc_end_label
        ldrb    r0, [r9]
        cmp     r0, #'.'
        beq     nrn_enc_dot
        add     r6, r6, #1
        cmp     r6, #63
        bhi     nrn_notfound
        strb    r0, [r8]
        add     r8, r8, #1
        add     r9, r9, #1
        sub     r10, r10, #1
        b       nrn_enc_char
.ltorg
nrn_enc_dot:
        add     r9, r9, #1
        sub     r10, r10, #1
        cmp     r6, #0
        beq     nrn_notfound
        strb    r6, [r11]
        b       nrn_enc_loop
.ltorg
nrn_enc_end_label:
        cmp     r6, #0
        beq     nrn_notfound
        strb    r6, [r11]
        b       nrn_enc_loop
.ltorg
nrn_enc_done:
        mov     r0, #0
        strb    r0, [r8]
        add     r8, r8, #1
        strb    r0, [r8]
        add     r8, r8, #1
        mov     r0, #1
        strb    r0, [r8]
        add     r8, r8, #1
        mov     r0, #0
        strb    r0, [r8]
        add     r8, r8, #1
        mov     r0, #1
        strb    r0, [r8]
        add     r8, r8, #1
        @ Lengths.
        sub     r6, r8, r7
        sub     r0, r6, #14
        lsr     r1, r0, #8
        strb    r1, [r7, #16]
        strb    r0, [r7, #17]
        sub     r0, r6, #34
        lsr     r1, r0, #8
        strb    r1, [r7, #38]
        strb    r0, [r7, #39]
        cmp     r6, #60
        bhs     nrn_no_pad
        mov     r0, #0
nrn_pad:
        strb    r0, [r7, r6]
        add     r6, r6, #1
        cmp     r6, #60
        blo     nrn_pad
nrn_no_pad:
        add     r0, r7, #14
        bl      ip_checksum
        mov     r0, r7
        mov     r1, r6
        bl      net_raw_send
        cmp     r0, #0
        bne     nrn_notfound
        bl      platform_ticks
        mov     r5, r0
nrn_wait:
        ldr     r0, =net_rx_buf
        mov     r1, #2048
        bl      net_raw_receive
        cmp     r0, #0
        beq     nrn_time
        mov     r1, r0
        ldr     r0, =net_rx_buf
        bl      dns_parse_reply
        cmp     r0, #1
        beq     nrn_found
        cmp     r0, #2
        beq     nrn_notfound
nrn_time:
        bl      platform_ticks
        sub     r0, r0, r5
        ldr     r1, =3000000
        cmp     r0, r1
        bhs     nrn_notfound
        b       nrn_wait
.ltorg
nrn_found:
        mov     r0, #0
        pop     {r4-r11, pc}
.ltorg
nrn_notfound:
        mov     r0, #2
        pop     {r4-r11, pc}
.ltorg


.ltorg
