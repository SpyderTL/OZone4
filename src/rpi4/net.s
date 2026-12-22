// OZone4 - Raspberry Pi 4 network classes and stack (onboard GENET).
// Implements the network classes from the C64 reference over the BCM2711
// GENET Ethernet controller: DHCP, ARP, DNS lookup and InternetPacket/IPAddress/MacAddress.

.arch armv8-a
.include "defs.inc"

.macro MENT name, len, fn
        .quad   \name
        .quad   \len
        .quad   \fn
.endm

.equ NCM_IP,        0
.equ NCM_MASK,      4
.equ NCM_GW,        8
.equ NCM_DNS,       12
.equ NCM_OFFER,     16
.equ NCM_SERVER,    20
.equ NCM_DHW,       24
.equ NCM_DGW,       28
.equ NCM_DDNS,      32
.equ NCM_NEXT,      36
.equ NCM_ARPIP,     40
.equ NCM_ARPMAC,    44
.equ NCM_ANSWER,    50
.equ NCM_STATE_LEN, 72

.equ PKT_SRC,       0
.equ PKT_DST,       8
.equ PKT_DATA,      16
.equ PKT_SPORT,     24
.equ PKT_DPORT,     32
.equ PKT_SPAN,      40

.equ DHCP_FRAME_LEN, 342
.equ DNS_PORT_HI,   0x9c
.equ DNS_PORT_LO,   0x40

.data
.balign 8
.global networkdevice_class, usbnetworkdevice_class, network_class
.global networkconnection_class, internetconnection_class
.global internetpacket_class, tcppacket_class, udppacket_class
.global ipaddress_class, macaddress_class

networkdevice_class:
        .quad   cn_NetworkDevice, 13, device_class, netdev_imeth, 0, 0, 0
usbnetworkdevice_class:
        .quad   cn_UsbNetworkDevice, 16, networkdevice_class, 0, 0, 0, 0
network_class:
        .quad   cn_Network, 7, 0, network_imeth, 0, 0, 0
networkconnection_class:
        .quad   cn_NetworkConnection, 17, 0, netconn_imeth, 0, 0, 0
internetconnection_class:
        .quad   cn_InternetConnection, 18, 0, inetconn_imeth, 0, 0, 0
internetpacket_class:
        .quad   cn_InternetPacket, 14, 0, inetpkt_imeth, inetpkt_smeth, 0, 0
tcppacket_class:
        .quad   cn_TcpPacket, 9, internetpacket_class, tcppkt_imeth, tcppkt_smeth, 0, 0
udppacket_class:
        .quad   cn_UdpPacket, 9, internetpacket_class, udppkt_imeth, udppkt_smeth, 0, 0
ipaddress_class:
        .quad   cn_IPAddress, 9, 0, ipaddr_imeth, ipaddr_smeth, 0, 0
macaddress_class:
        .quad   cn_MacAddress, 10, 0, macaddr_imeth, macaddr_smeth, 0, 0

.section .rodata
.balign 8
cn_NetworkDevice:      .ascii "NetworkDevice"
cn_UsbNetworkDevice:   .ascii "UsbNetworkDevice"
cn_Network:            .ascii "Network"
cn_NetworkConnection:  .ascii "NetworkConnection"
cn_InternetConnection: .ascii "InternetConnection"
cn_InternetPacket:     .ascii "InternetPacket"
cn_TcpPacket:          .ascii "TcpPacket"
cn_UdpPacket:          .ascii "UdpPacket"
cn_IPAddress:          .ascii "IPAddress"
cn_MacAddress:         .ascii "MacAddress"

nm_Enable:     .ascii "Enable"
nm_GetHardwareAddress: .ascii "GetHardwareAddress"
nm_GetNetworks: .ascii "GetNetworks"
nm_Connect:    .ascii "Connect"
nm_EnablePromisc: .ascii "EnablePromiscuousMode"
nm_DisablePromisc: .ascii "DisablePromiscuousMode"
nm_GetName:    .ascii "GetName"
nm_GetSignal:  .ascii "GetSignalStrength"
nm_GetVirtual: .ascii "GetVirtualNetworkId"
nm_ToString:   .ascii "ToString"
nm_GetClass:   .ascii "GetClass"
nm_Send:       .ascii "Send"
nm_Receive:    .ascii "Receive"
nm_Close:      .ascii "Close"
nm_GetInternet: .ascii "GetInternetConnection"
nm_GetNetworkConnection: .ascii "GetNetworkConnection"
nm_GetIP4:     .ascii "GetIPAddress4"
nm_GetIP6:     .ascii "GetIPAddress6"
nm_GetGW4:     .ascii "GetGatewayAddress4"
nm_GetGW6:     .ascii "GetGatewayAddress6"
nm_GetDNS:     .ascii "GetDnsAddress"
nm_GetAddress: .ascii "GetAddress"
nm_Create:     .ascii "Create"
nm_GetSource:  .ascii "GetSourceAddress"
nm_GetDest:    .ascii "GetDestinationAddress"
nm_GetData:    .ascii "GetData"
nm_GetSourcePort: .ascii "GetSourcePort"
nm_GetDestPort: .ascii "GetDestinationPort"
nm_GetBytes:   .ascii "GetBytes"

txt_net_dev_name: .ascii "Ethernet Adapter"
txt_net_kind:     .ascii "network"
txt_eth_name:     .ascii "Ethernet"
txt_no_internet:  .asciz "No internet connection"
txt_no_dns:       .asciz "No DNS server"
txt_host_not_found: .asciz "Host not found"
txt_send_failed:  .asciz "Network send failed"
txt_conn_closed:  .asciz "Connection is closed"
txt_unknown_network: .asciz "Network is not available"
txt_bad_password: .asciz "Invalid password"
txt_ip_len:       .asciz "IP address must be 4 or 6 bytes"
txt_mac_len:      .asciz "MAC address must be 6 bytes"
txt_data_big:     .asciz "Packet data is too large"
txt_net_conn_str: .ascii "network connection"
txt_inet_conn_str: .ascii "internet connection"
net_hex_digits:   .ascii "0123456789ABCDEF"

.text
.global net_init, dev_net_obj
.global h_netdev_enable, h_netdev_connect, h_netdev_gethwaddr
.global h_netdev_getnetworks, h_netdev_enable_promisc, h_netdev_disable_promisc
.global h_network_getname, h_network_getsignal, h_network_getvirtual, h_network_tostring
.global h_netconn_send, h_netconn_receive, h_netconn_close, h_netconn_getinternet
.global h_netconn_tostring, h_inetconn_tostring
.global h_inetconn_getnetworkconn
.global h_inetconn_getip4, h_inetconn_getgw4, h_inetconn_getdns, h_inetconn_getaddress
.global h_ipaddr_create, h_ipaddr_tostring, h_ipaddr_getbytes
.global h_macaddr_create, h_macaddr_tostring, h_macaddr_getbytes
.global h_inetpkt_create, h_tcppkt_create, h_udppkt_create
.global h_inetpkt_getsource, h_inetpkt_getdest, h_inetpkt_getdata
.global h_inetpkt_tostring, h_pkt_getsourceport, h_pkt_getdestport

// Method tables.
netdev_imeth:
        MENT nm_Enable, 6, h_netdev_enable
        MENT nm_GetHardwareAddress, 18, h_netdev_gethwaddr
        MENT nm_GetNetworks, 11, h_netdev_getnetworks
        MENT nm_Connect, 7, h_netdev_connect
        MENT nm_EnablePromisc, 21, h_netdev_enable_promisc
        MENT nm_DisablePromisc, 22, h_netdev_disable_promisc
        .quad 0, 0, 0
network_imeth:
        MENT nm_GetName, 7, h_network_getname
        MENT nm_GetSignal, 17, h_network_getsignal
        MENT nm_GetVirtual, 19, h_network_getvirtual
        MENT nm_ToString, 8, h_network_tostring
        MENT nm_GetClass, 8, h_get_class
        .quad 0, 0, 0
netconn_imeth:
        MENT nm_Send, 4, h_netconn_send
        MENT nm_Receive, 7, h_netconn_receive
        MENT nm_Close, 5, h_netconn_close
        MENT nm_GetInternet, 21, h_netconn_getinternet
        MENT nm_ToString, 8, h_netconn_tostring
        MENT nm_GetClass, 8, h_get_class
        .quad 0, 0, 0
inetconn_imeth:
        MENT nm_GetNetworkConnection, 20, h_inetconn_getnetworkconn
        MENT nm_GetIP4, 13, h_inetconn_getip4
        MENT nm_GetIP6, 13, h_not_supported
        MENT nm_GetGW4, 18, h_inetconn_getgw4
        MENT nm_GetGW6, 18, h_not_supported
        MENT nm_GetDNS, 13, h_inetconn_getdns
        MENT nm_Send, 4, h_not_supported
        MENT nm_Receive, 7, h_not_supported
        MENT nm_GetAddress, 10, h_inetconn_getaddress
        MENT nm_ToString, 8, h_inetconn_tostring
        MENT nm_GetClass, 8, h_get_class
        .quad 0, 0, 0
inetpkt_imeth:
        MENT nm_GetSource, 16, h_inetpkt_getsource
        MENT nm_GetDest, 21, h_inetpkt_getdest
        MENT nm_GetData, 7, h_inetpkt_getdata
        MENT nm_ToString, 8, h_inetpkt_tostring
        MENT nm_GetClass, 8, h_get_class
        .quad 0, 0, 0
inetpkt_smeth:
        MENT nm_Create, 6, h_inetpkt_create
        .quad 0, 0, 0
tcppkt_imeth:
        MENT nm_GetSourcePort, 13, h_pkt_getsourceport
        MENT nm_GetDestPort, 18, h_pkt_getdestport
        MENT nm_ToString, 8, h_inetpkt_tostring
        MENT nm_GetClass, 8, h_get_class
        .quad 0, 0, 0
tcppkt_smeth:
        MENT nm_Create, 6, h_tcppkt_create
        .quad 0, 0, 0
udppkt_imeth:
        MENT nm_GetSourcePort, 13, h_pkt_getsourceport
        MENT nm_GetDestPort, 18, h_pkt_getdestport
        MENT nm_ToString, 8, h_inetpkt_tostring
        MENT nm_GetClass, 8, h_get_class
        .quad 0, 0, 0
udppkt_smeth:
        MENT nm_Create, 6, h_udppkt_create
        .quad 0, 0, 0
ipaddr_imeth:
        MENT nm_ToString, 8, h_ipaddr_tostring
        MENT nm_GetBytes, 8, h_ipaddr_getbytes
        MENT nm_GetClass, 8, h_get_class
        .quad 0, 0, 0
ipaddr_smeth:
        MENT nm_Create, 6, h_ipaddr_create
        .quad 0, 0, 0
macaddr_imeth:
        MENT nm_ToString, 8, h_macaddr_tostring
        MENT nm_GetBytes, 8, h_macaddr_getbytes
        MENT nm_GetClass, 8, h_get_class
        .quad 0, 0, 0
macaddr_smeth:
        MENT nm_Create, 6, h_macaddr_create
        .quad 0, 0, 0

// ---------------------------------------------------------------
// Error / allocation helpers.
err_out_of_memory:
        b       error_out_of_memory

// x0 = src, x1 = len -> x0 = ByteArray object copy.
net_bytearray_copy:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x0, x20
        bl      data_alloc
        mov     x21, x0
        mov     x2, #0
1:      cmp     x2, x20
        b.hs    2f
        ldrb    w3, [x19, x2]
        strb    w3, [x21, x2]
        add     x2, x2, #1
        b       1b
2:      ldr     x0, =bytearray_class
        mov     x1, x21
        mov     x2, x20
        bl      make_object_span
        RESTORE_ALL

// x0 = src 4 bytes -> IPAddress object.
net_make_ipaddress:
        SAVE_ALL
        mov     x19, x0
        mov     x0, #4
        bl      data_alloc
        mov     x20, x0
        mov     x1, #0
1:      ldrb    w2, [x19, x1]
        strb    w2, [x20, x1]
        add     x1, x1, #1
        cmp     x1, #4
        b.ne    1b
        ldr     x0, =ipaddress_class
        mov     x1, x20
        mov     x2, #4
        bl      make_object_span
        RESTORE_ALL

// x0 = src 6 bytes -> MacAddress object.
net_make_macaddress:
        SAVE_ALL
        mov     x19, x0
        mov     x0, #6
        bl      data_alloc
        mov     x20, x0
        mov     x1, #0
1:      ldrb    w2, [x19, x1]
        strb    w2, [x20, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    1b
        ldr     x0, =macaddress_class
        mov     x1, x20
        mov     x2, #6
        bl      make_object_span
        RESTORE_ALL

// x0 = byte -> append decimal text to msg buffer.
net_append_dec:
        SAVE_ALL
        bl      int_to_dec
        bl      msg_append_bytes
        RESTORE_ALL

// x0 = ptr, x1 = len.  Appends address text to msg buffer.
net_append_addr_bytes:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, #0
        cmp     x20, #4
        b.eq    naab_v4
        cmp     x20, #6
        b.eq    naab_v6
        b       naab_done
naab_v4:
naab_v4_loop:
        ldrb    w0, [x19, x21]
        bl      net_append_dec
        add     x21, x21, #1
        cmp     x21, x20
        b.hs    naab_done
        mov     x0, #'.'
        bl      msg_append_char
        b       naab_v4_loop
naab_v6:
naab_v6_loop:
        ldrb    w22, [x19, x21]
        lsr     w23, w22, #4
        ldr     x24, =net_hex_digits
        ldrb    w0, [x24, x23]
        bl      msg_append_char
        and     w23, w22, #0x0F
        ldrb    w0, [x24, x23]
        bl      msg_append_char
        add     x21, x21, #1
        cmp     x21, x20
        b.hs    naab_done
        mov     x0, #':'
        bl      msg_append_char
        b       naab_v6_loop
naab_done:
        RESTORE_ALL

// x0 = ptr, x1 = len -> String object of address text.
net_addr_to_string:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        bl      msg_clear
        mov     x0, x19
        mov     x1, x20
        bl      net_append_addr_bytes
        ldr     x0, =msg_buf
        ldr     x1, =msg_len
        ldr     x1, [x1]
        bl      make_string
        RESTORE_ALL

// x0 = object -> append its address bytes to msg buffer.
net_append_addr_object:
        SAVE_ALL
        mov     x19, x0
        ldr     x0, [x19, #OBJ_DATA]
        ldr     x1, [x19, #OBJ_LEN]
        bl      net_append_addr_bytes
        RESTORE_ALL

// x0 = this, x1 = class ptr.  Returns 0 when this is of that class.
net_check_class:
        ldr     x2, [x0, #OBJ_CLASS]
        cmp     x2, x1
        cset    x0, ne
        ret

// Create a NetworkConnection-like object with open flag.
// x0 = class, x1 = initial flag value.  Returns object.
net_make_connection:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x0, #16
        bl      data_alloc
        str     x20, [x0]
        str     xzr, [x0, #8]
        mov     x1, x0
        mov     x0, x19
        mov     x2, #16
        bl      make_object_span
        RESTORE_ALL

// x0 = connection this.  Returns 0 open, else Error object.
net_check_open:
        SAVE_ALL
        mov     x19, x0
        ldr     x20, [x19, #OBJ_DATA]
        cbz     x20, nco_closed
        ldr     x0, [x20]
        cbz     x0, nco_closed
        mov     x0, #0
        RESTORE_ALL
nco_closed:
        ldr     x0, =txt_conn_closed
        bl      make_error_z
        RESTORE_ALL

// ---------------------------------------------------------------
// NetworkDevice.
h_netdev_enable:
        HP
        ldr     x0, =networkconnection_class
        mov     x1, #1
        bl      net_make_connection
        HR

h_netdev_connect:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hnc_missing
        mov     x22, x0
        ldr     x1, =network_class
        bl      net_check_class
        cbz     x0, hnc_net_ok
        ldr     x0, =txt_unknown_network
        bl      make_error_z
        HR
hnc_net_ok:
        mov     x0, #1
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hnc_missing
        mov     x23, x0
        ldr     x1, =null_class
        bl      net_check_class
        cbz     x0, hnc_pass_ok
        mov     x0, x23
        ldr     x1, =string_class
        bl      net_check_class
        cbz     x0, hnc_pass_ok
        bl      error_arg_type
        HR
hnc_pass_ok:
        ldr     x0, =networkconnection_class
        mov     x1, #1
        bl      net_make_connection
        HR
hnc_missing:
        bl      error_arg_missing
        HR

h_netdev_gethwaddr:
        HP
        ldr     x0, =genet_mac
        bl      net_make_macaddress
        HR

h_netdev_getnetworks:
        HP
        mov     x0, #4
        bl      make_list
        mov     x22, x0
        mov     x0, #32
        bl      data_alloc
        mov     x23, x0
        ldr     x1, =txt_eth_name
        str     x1, [x23, #0]
        mov     x1, #8
        str     x1, [x23, #8]
        mov     x1, #100
        str     x1, [x23, #16]
        str     xzr, [x23, #24]
        ldr     x0, =network_class
        mov     x1, x23
        mov     x2, #32
        bl      make_object_span
        mov     x1, x0
        mov     x0, x22
        bl      list_add
        HR

h_netdev_enable_promisc:
        HP
        ldr     x1, =net_promisc
        ldr     x0, [x1]
        cbnz    x0, hnp_done
        mov     x0, #1
        str     x0, [x1]
        mov     x0, #1
        bl      genet_set_promisc
hnp_done:
        mov     x0, x19
        HR

h_netdev_disable_promisc:
        HP
        ldr     x1, =net_promisc
        ldr     x0, [x1]
        cbz     x0, hnd_done
        str     xzr, [x1]
        mov     x0, #0
        bl      genet_set_promisc
hnd_done:
        mov     x0, x19
        HR

// ---------------------------------------------------------------
// Network.
h_network_getname:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #0]
        ldr     x1, [x22, #8]
        bl      make_string
        HR
h_network_tostring:
        b       h_network_getname
h_network_getsignal:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #16]
        bl      make_int16
        HR
h_network_getvirtual:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #24]
        bl      make_int16
        HR

// ---------------------------------------------------------------
// NetworkConnection.
h_netconn_send:
        HP
        mov     x0, x19
        bl      net_check_open
        cbnz    x0, hns_ret
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hns_missing
        mov     x22, x0
        ldr     x1, =bytearray_class
        bl      net_check_class
        cbnz    x0, hns_type
        ldr     x23, [x22, #OBJ_LEN]
        cbz     x23, hns_fail
        cmp     x23, #1518
        b.hi    hns_fail
        ldr     x0, [x22, #OBJ_DATA]
        mov     x1, x23
        bl      genet_tx
        cbnz    x0, hns_fail
        mov     x0, x19
hns_ret:
        HR
hns_missing:
        bl      error_arg_missing
        HR
hns_type:
        bl      error_arg_type
        HR
hns_fail:
        ldr     x0, =txt_send_failed
        bl      make_error_z
        HR

h_netconn_receive:
        HP
        mov     x0, x19
        bl      net_check_open
        cbnz    x0, hnr_ret
        ldr     x0, =net_frame_rx
        mov     x1, #1600
        bl      genet_rx
        cmp     x0, #0
        b.le    hnr_none
        mov     x22, x0
        ldr     x0, =net_frame_rx
        mov     x1, x22
        bl      net_bytearray_copy
hnr_ret:
        HR
hnr_none:
        ldr     x0, =null_obj
        ldr     x0, [x0]
        HR

h_netconn_close:
        HP
        ldr     x1, [x19, #OBJ_DATA]
        cbz     x1, hnc_close_done
        str     xzr, [x1]
hnc_close_done:
        mov     x0, x19
        HR

h_netconn_getinternet:
        HP
        mov     x0, x19
        bl      net_check_open
        cbnz    x0, hni_ret
        bl      dhcp_acquire
        cbnz    x0, hni_fail
        ldr     x0, =internetconnection_class
        mov     x1, #1
        bl      net_make_connection
        ldr     x1, [x0, #OBJ_DATA]
        str     x19, [x1, #8]
hni_ret:
        HR
hni_fail:
        ldr     x0, =txt_no_internet
        bl      make_error_z
        HR

h_netconn_tostring:
        HP
        ldr     x0, =txt_net_conn_str
        mov     x1, #18
        bl      make_string
        HR
h_inetconn_tostring:
        HP
        ldr     x0, =txt_inet_conn_str
        mov     x1, #19
        bl      make_string
        HR

// ---------------------------------------------------------------
// InternetConnection.
h_inetconn_getnetworkconn:
        HP
        ldr     x0, [x19, #OBJ_DATA]
        ldr     x0, [x0, #8]
        HR
h_inetconn_getip4:
        HP
        ldr     x0, =net_ip
        bl      net_make_ipaddress
        HR
h_inetconn_getgw4:
        HP
        ldr     x0, =net_gateway
        bl      net_make_ipaddress
        HR
h_inetconn_getdns:
        HP
        ldr     x0, =net_dns
        ldr     w1, [x0]
        cbnz    w1, hid_ok
        ldr     x0, =txt_no_dns
        bl      make_error_z
        HR
hid_ok:
        ldr     x0, =net_dns
        bl      net_make_ipaddress
        HR

// GetAddress(name).
h_inetconn_getaddress:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hga_missing
        mov     x22, x0
        ldr     x1, =string_class
        bl      net_check_class
        cbnz    x0, hga_type
        ldr     x23, [x22, #OBJ_DATA]     // name ptr
        ldr     x24, [x22, #OBJ_LEN]      // name len
        cbz     x24, hga_notfound
        cmp     x24, #253
        b.hi    hga_notfound
        ldr     x0, =net_dns
        ldr     w1, [x0]
        cbnz    w1, hga_have_dns
        ldr     x0, =txt_no_dns
        bl      make_error_z
        HR
hga_have_dns:
        // next hop: dns if same subnet, else gateway (or dns).
        ldr     x25, =net_dns_next_hop
        mov     x26, #0
hga_nh_cmp:
        ldr     x0, =net_dns
        ldrb    w1, [x0, x26]
        ldr     x2, =net_ip
        ldrb    w3, [x2, x26]
        eor     w1, w1, w3
        ldr     x2, =net_mask
        ldrb    w3, [x2, x26]
        and     w1, w1, w3
        cbnz    w1, hga_nh_gw
        add     x26, x26, #1
        cmp     x26, #4
        b.ne    hga_nh_cmp
        // same subnet: copy dns
        ldr     x0, =net_dns
        mov     x26, #0
hga_nh_dns:
        ldrb    w1, [x0, x26]
        strb    w1, [x25, x26]
        add     x26, x26, #1
        cmp     x26, #4
        b.ne    hga_nh_dns
        b       hga_nh_done
hga_nh_gw:
        ldr     x0, =net_gateway
        ldr     w1, [x0]
        cbz     w1, hga_nh_gw_fallback
        mov     x26, #0
hga_nh_gw_copy:
        ldrb    w1, [x0, x26]
        strb    w1, [x25, x26]
        add     x26, x26, #1
        cmp     x26, #4
        b.ne    hga_nh_gw_copy
        b       hga_nh_done
hga_nh_gw_fallback:
        ldr     x0, =net_dns
        mov     x26, #0
hga_nh_dns2:
        ldrb    w1, [x0, x26]
        strb    w1, [x25, x26]
        add     x26, x26, #1
        cmp     x26, #4
        b.ne    hga_nh_dns2
hga_nh_done:
        ldr     x0, =net_dns_next_hop
        bl      net_arp_resolve
        cbnz    x0, hga_notfound
        mov     x0, x23
        mov     x1, x24
        bl      net_dns_build_query
        cmp     x0, #0
        b.le    hga_notfound
        mov     x25, x0                   // query length
        ldr     x0, =net_frame_tx
        mov     x1, x25
        bl      genet_tx
        cbnz    x0, hga_notfound
        bl      platform_ticks
        ldr     x1, =2000000
        add     x25, x0, x1               // 2 second deadline
hga_poll:
        ldr     x0, =net_frame_rx
        mov     x1, #1600
        bl      genet_rx
        cmp     x0, #0
        b.le    hga_poll_tick
        mov     x1, x0
        ldr     x0, =net_frame_rx
        bl      net_dns_parse_reply
        cmp     x0, #0
        b.eq    hga_found
        cmp     x0, #1
        b.eq    hga_notfound
hga_poll_tick:
        bl      platform_ticks
        subs    w0, w0, w25
        b.lo    hga_poll
hga_notfound:
        ldr     x0, =txt_host_not_found
        bl      make_error_z
        HR
hga_found:
        ldr     x0, =net_dns_answer
        bl      net_make_ipaddress
        HR
hga_missing:
        bl      error_arg_missing
        HR
hga_type:
        bl      error_arg_type
        HR

// ---------------------------------------------------------------
// IPAddress / MacAddress.
h_ipaddr_create:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hica_missing
        mov     x22, x0
        ldr     x1, =bytearray_class
        bl      net_check_class
        cbnz    x0, hica_type
        ldr     x23, [x22, #OBJ_LEN]
        cmp     x23, #4
        b.eq    hica_len_ok
        cmp     x23, #6
        b.eq    hica_len_ok
        ldr     x0, =txt_ip_len
        bl      make_error_z
        HR
hica_len_ok:
        mov     x0, x23
        bl      data_alloc
        mov     x24, x0
        ldr     x25, [x22, #OBJ_DATA]
        mov     x1, #0
1:      cmp     x1, x23
        b.hs    2f
        ldrb    w2, [x25, x1]
        strb    w2, [x24, x1]
        add     x1, x1, #1
        b       1b
2:      ldr     x0, =ipaddress_class
        mov     x1, x24
        mov     x2, x23
        bl      make_object_span
        HR
hica_missing:
        bl      error_arg_missing
        HR
hica_type:
        bl      error_arg_type
        HR

h_ipaddr_tostring:
h_macaddr_tostring:
        HP
        ldr     x0, [x19, #OBJ_DATA]
        ldr     x1, [x19, #OBJ_LEN]
        bl      net_addr_to_string
        HR
h_ipaddr_getbytes:
h_macaddr_getbytes:
        HP
        ldr     x0, [x19, #OBJ_DATA]
        ldr     x1, [x19, #OBJ_LEN]
        bl      net_bytearray_copy
        HR

h_macaddr_create:
        HP
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, hmca_missing
        mov     x22, x0
        ldr     x1, =bytearray_class
        bl      net_check_class
        cbnz    x0, hmca_type
        ldr     x23, [x22, #OBJ_LEN]
        cmp     x23, #6
        b.eq    hmca_len_ok
        ldr     x0, =txt_mac_len
        bl      make_error_z
        HR
hmca_len_ok:
        mov     x0, #6
        bl      data_alloc
        mov     x24, x0
        ldr     x25, [x22, #OBJ_DATA]
        mov     x1, #0
1:      ldrb    w2, [x25, x1]
        strb    w2, [x24, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    1b
        ldr     x0, =macaddress_class
        mov     x1, x24
        mov     x2, #6
        bl      make_object_span
        HR
hmca_missing:
        bl      error_arg_missing
        HR
hmca_type:
        bl      error_arg_type
        HR

// ---------------------------------------------------------------
// InternetPacket / TcpPacket / UdpPacket.
// Validate arg index x0 as IPAddress.  Returns x1 = object, x0 = 0 ok / Error.
net_get_ip_arg:
        SAVE_ALL
        mov     x19, x0
        mov     x1, x20
        mov     x2, x21
        mov     x0, x19
        bl      get_arg
        cbz     x0, ngipa_missing
        mov     x22, x0
        ldr     x1, =ipaddress_class
        bl      net_check_class
        cbnz    x0, ngipa_type
        mov     x0, #0
        mov     x1, x22
        RESTORE_ALL
ngipa_missing:
        bl      error_arg_missing
        mov     x1, #0
        RESTORE_ALL
ngipa_type:
        bl      error_arg_type
        mov     x1, #0
        RESTORE_ALL

// Validate arg index x0 as unsigned port.  Returns x0 = 0 ok / Error, x1 = value.
net_get_port_arg:
        SAVE_ALL
        mov     x19, x0
        mov     x1, x20
        mov     x2, x21
        mov     x0, x19
        bl      get_arg
        cbz     x0, ngopa_missing
        bl      int16_value
        cbz     x1, ngopa_type
        cmp     x0, #0
        b.lt    ngopa_range
        mov     x1, x0
        mov     x0, #0
        RESTORE_ALL
ngopa_missing:
        bl      error_arg_missing
        mov     x1, #0
        RESTORE_ALL
ngopa_type:
        bl      error_arg_type
        mov     x1, #0
        RESTORE_ALL
ngopa_range:
        bl      error_index_range
        mov     x1, #0
        RESTORE_ALL

// Validate arg index x0 as ByteArray with length <= 65507.
net_get_ba_arg:
        SAVE_ALL
        mov     x19, x0
        mov     x1, x20
        mov     x2, x21
        mov     x0, x19
        bl      get_arg
        cbz     x0, ngoba_missing
        mov     x22, x0
        ldr     x1, =bytearray_class
        bl      net_check_class
        cbnz    x0, ngoba_type
        ldr     x1, [x22, #OBJ_LEN]
        ldr     x2, =65507
        cmp     x1, x2
        b.hi    ngoba_big
        mov     x0, #0
        mov     x1, x22
        RESTORE_ALL
ngoba_missing:
        bl      error_arg_missing
        mov     x1, #0
        RESTORE_ALL
ngoba_type:
        bl      error_arg_type
        mov     x1, #0
        RESTORE_ALL
ngoba_big:
        ldr     x0, =txt_data_big
        bl      make_error_z
        mov     x1, #0
        RESTORE_ALL

h_inetpkt_create:
        HP
        mov     x0, #0
        bl      net_get_ip_arg
        cbnz    x0, hipc_ret
        mov     x22, x1
        mov     x0, #1
        bl      net_get_ip_arg
        cbnz    x0, hipc_ret
        mov     x23, x1
        mov     x0, #2
        bl      net_get_ba_arg
        cbnz    x0, hipc_ret
        mov     x24, x1
        mov     x0, #PKT_SPAN
        bl      data_alloc
        mov     x25, x0
        str     x22, [x25, #PKT_SRC]
        str     x23, [x25, #PKT_DST]
        str     x24, [x25, #PKT_DATA]
        str     xzr, [x25, #PKT_SPORT]
        str     xzr, [x25, #PKT_DPORT]
        ldr     x0, =internetpacket_class
        mov     x1, x25
        mov     x2, #PKT_SPAN
        bl      make_object_span
hipc_ret:
        HR

// x0 = class pointer for tcp/udp create.  HP already saved registers.
net_port_packet_create:
        mov     x19, x0                   // class
        // args 0..4
        mov     x0, #0
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, ppc_missing
        mov     x22, x0
        ldr     x1, =ipaddress_class
        bl      net_check_class
        cbnz    x0, ppc_type
        mov     x0, #1
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, ppc_missing
        bl      int16_value
        cbz     x1, ppc_type
        cmp     x0, #0
        b.lt    ppc_range
        mov     x23, x0                   // sport
        mov     x0, #2
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, ppc_missing
        mov     x24, x0
        ldr     x1, =ipaddress_class
        bl      net_check_class
        cbnz    x0, ppc_type
        mov     x0, #3
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, ppc_missing
        bl      int16_value
        cbz     x1, ppc_type
        cmp     x0, #0
        b.lt    ppc_range
        mov     x25, x0                   // dport
        mov     x0, #4
        mov     x1, x20
        mov     x2, x21
        bl      get_arg
        cbz     x0, ppc_missing
        mov     x26, x0
        ldr     x1, =bytearray_class
        bl      net_check_class
        cbnz    x0, ppc_type
        ldr     x27, [x26, #OBJ_LEN]
        ldr     x1, =65507
        cmp     x27, x1
        b.hi    ppc_big
        mov     x0, #PKT_SPAN
        bl      data_alloc
        mov     x28, x0
        str     x22, [x28, #PKT_SRC]
        str     x24, [x28, #PKT_DST]
        str     x26, [x28, #PKT_DATA]
        str     x23, [x28, #PKT_SPORT]
        str     x25, [x28, #PKT_DPORT]
        mov     x0, x19
        mov     x1, x28
        mov     x2, #PKT_SPAN
        bl      make_object_span
        RESTORE_ALL
ppc_missing:
        bl      error_arg_missing
        RESTORE_ALL
ppc_type:
        bl      error_arg_type
        RESTORE_ALL
ppc_range:
        bl      error_index_range
        RESTORE_ALL
ppc_big:
        ldr     x0, =txt_data_big
        bl      make_error_z
        RESTORE_ALL

h_tcppkt_create:
        HP
        ldr     x0, =tcppacket_class
        b       net_port_packet_create
h_udppkt_create:
        HP
        ldr     x0, =udppacket_class
        b       net_port_packet_create

h_inetpkt_getsource:
        HP
        ldr     x0, [x19, #OBJ_DATA]
        ldr     x0, [x0, #PKT_SRC]
        HR
h_inetpkt_getdest:
        HP
        ldr     x0, [x19, #OBJ_DATA]
        ldr     x0, [x0, #PKT_DST]
        HR
h_inetpkt_getdata:
        HP
        ldr     x0, [x19, #OBJ_DATA]
        ldr     x0, [x0, #PKT_DATA]
        HR

h_pkt_getsourceport:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #PKT_SPORT]
        bl      make_int16
        HR
h_pkt_getdestport:
        HP
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #PKT_DPORT]
        bl      make_int16
        HR

h_inetpkt_tostring:
        HP
        bl      msg_clear
        ldr     x22, [x19, #OBJ_DATA]
        ldr     x0, [x22, #PKT_SRC]
        bl      net_append_addr_object
        // ports if class is not InternetPacket
        ldr     x0, [x19, #OBJ_CLASS]
        ldr     x1, =internetpacket_class
        cmp     x0, x1
        b.eq    hipt_arrow
        mov     x0, #':'
        bl      msg_append_char
        ldr     x0, [x22, #PKT_SPORT]
        bl      net_append_dec
hipt_arrow:
        ldr     x0, =txt_arrow
        mov     x1, #4
        bl      msg_append_bytes
        ldr     x0, [x22, #PKT_DST]
        bl      net_append_addr_object
        ldr     x0, [x19, #OBJ_CLASS]
        ldr     x1, =internetpacket_class
        cmp     x0, x1
        b.eq    hipt_finish
        mov     x0, #':'
        bl      msg_append_char
        ldr     x0, [x22, #PKT_DPORT]
        bl      net_append_dec
hipt_finish:
        ldr     x0, =msg_buf
        ldr     x1, =msg_len
        ldr     x1, [x1]
        bl      make_string
        HR

.section .rodata
.balign 8
txt_arrow: .ascii " -> "

.text
// ---------------------------------------------------------------
// Network state accessors.
// x0 = dest ptr, x1 = src ptr, copy 4 bytes.
net_copy4:
        mov     x2, #0
1:      ldrb    w3, [x1, x2]
        strb    w3, [x0, x2]
        add     x2, x2, #1
        cmp     x2, #4
        b.ne    1b
        ret

// x0 = ptr.  Store 16-bit big-endian value w1.
net_store_be16:
        lsr     w2, w1, #8
        strb    w2, [x0]
        strb    w1, [x0, #1]
        ret
// x0 = ptr, w1 = value.  Store 32-bit big-endian.
net_store_be32:
        lsr     w2, w1, #24
        strb    w2, [x0]
        lsr     w2, w1, #16
        strb    w2, [x0, #1]
        lsr     w2, w1, #8
        strb    w2, [x0, #2]
        strb    w1, [x0, #3]
        ret
// x0 = ptr -> w0 = 16-bit big-endian value.
net_load_be16:
        ldrb    w1, [x0]
        ldrb    w2, [x0, #1]
        lsl     w1, w1, #8
        orr     w0, w1, w2
        ret
// x0 = ptr -> w0 = 32-bit big-endian value.
net_load_be32:
        ldrb    w1, [x0]
        ldrb    w2, [x0, #1]
        ldrb    w3, [x0, #2]
        ldrb    w4, [x0, #3]
        lsl     w1, w1, #24
        lsl     w2, w2, #16
        lsl     w3, w3, #8
        orr     w0, w1, w2
        orr     w0, w0, w3
        orr     w0, w0, w4
        ret

// Zero x1 bytes at x0.
net_zero:
        mov     x2, #0
1:      cmp     x2, x1
        b.hs    2f
        strb    wzr, [x0, x2]
        add     x2, x2, #1
        b       1b
2:      ret

// x0 = frame ptr.  Compute IP header checksum over 20 bytes at +14,
// store at offsets 24/25.
net_ip_checksum:
        mov     x1, #14
        mov     x2, #10
        mov     w3, #0
1:      ldrb    w4, [x0, x1]
        lsl     w4, w4, #8
        add     x5, x1, #1
        ldrb    w6, [x0, x5]
        orr     w4, w4, w6
        add     w3, w3, w4
        add     x1, x1, #2
        subs    x2, x2, #1
        b.ne    1b
        lsr     w4, w3, #16
        and     w5, w3, #0xFFFF
        add     w3, w4, w5
        lsr     w4, w3, #16
        add     w3, w3, w4
        and     w3, w3, #0xFFFF
        mvn     w3, w3
        and     w3, w3, #0xFFFF
        lsr     w4, w3, #8
        strb    w4, [x0, #24]
        strb    w3, [x0, #25]
        ret

// ---------------------------------------------------------------
// DHCP client.
// Build DISCOVER (x0=1) or REQUEST (x0=3) in net_frame_tx; x1=1 for request.
dhcp_build:
        SAVE_ALL
        mov     x19, x0                  // message type
        mov     x20, x1                  // is request
        ldr     x21, =net_frame_tx
        mov     x0, x21
        mov     x1, #352
        bl      net_zero
        ldr     x22, =genet_mac
        // eth dst broadcast
        mov     x0, #0xFF
        mov     x1, #0
1:      strb    w0, [x21, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    1b
        // eth src
        mov     x1, #0
2:      ldrb    w2, [x22, x1]
        add     x3, x21, #6
        strb    w2, [x3, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    2b
        mov     x0, #0x08
        strb    w0, [x21, #12]
        strb    wzr, [x21, #13]
        // IP header
        mov     x0, #0x45
        strb    w0, [x21, #14]
        mov     x0, #0x01
        strb    w0, [x21, #16]
        mov     x0, #0x48
        strb    w0, [x21, #17]
        mov     x0, #64
        strb    w0, [x21, #22]
        mov     x0, #17
        strb    w0, [x21, #23]
        mov     x0, #0xFF
        mov     x1, #30
3:      strb    w0, [x21, x1]
        add     x1, x1, #1
        cmp     x1, #34
        b.ne    3b
        // UDP
        mov     x0, #0x44
        strb    w0, [x21, #35]
        mov     x0, #0x43
        strb    w0, [x21, #37]
        mov     x0, #0x01
        strb    w0, [x21, #38]
        mov     x0, #0x34
        strb    w0, [x21, #39]
        // BOOTP
        mov     x0, #1
        strb    w0, [x21, #42]
        strb    w0, [x21, #43]
        mov     x0, #6
        strb    w0, [x21, #44]
        // xid (big endian)
        ldr     x0, =net_dhcp_xid
        ldr     w1, [x0]
        add     x0, x21, #46
        bl      net_store_be32
        mov     x0, #0x80
        strb    w0, [x21, #52]
        // chaddr at 70
        mov     x1, #0
4:      ldrb    w2, [x22, x1]
        add     x3, x21, #70
        strb    w2, [x3, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    4b
        // magic cookie at 278
        mov     x0, #0x63
        strb    w0, [x21, #278]
        mov     x0, #0x82
        strb    w0, [x21, #279]
        mov     x0, #0x53
        strb    w0, [x21, #280]
        mov     x0, #0x63
        strb    w0, [x21, #281]
        // options at 282
        add     x23, x21, #282
        mov     x0, #53
        strb    w0, [x23]
        mov     x0, #1
        strb    w0, [x23, #1]
        strb    w19, [x23, #2]
        add     x23, x23, #3
        cbz     x20, dhcp_opt_55
        mov     x0, #50
        strb    w0, [x23]
        mov     x0, #4
        strb    w0, [x23, #1]
        ldr     x0, =net_dhcp_offer
        add     x1, x23, #2
        mov     x2, #0
5:      ldrb    w3, [x0, x2]
        strb    w3, [x1, x2]
        add     x2, x2, #1
        cmp     x2, #4
        b.ne    5b
        add     x23, x23, #6
        mov     x0, #54
        strb    w0, [x23]
        mov     x0, #4
        strb    w0, [x23, #1]
        ldr     x0, =net_dhcp_server
        add     x1, x23, #2
        mov     x2, #0
6:      ldrb    w3, [x0, x2]
        strb    w3, [x1, x2]
        add     x2, x2, #1
        cmp     x2, #4
        b.ne    6b
        add     x23, x23, #6
dhcp_opt_55:
        mov     x0, #55
        strb    w0, [x23]
        mov     x0, #3
        strb    w0, [x23, #1]
        mov     x0, #1
        strb    w0, [x23, #2]
        mov     x0, #3
        strb    w0, [x23, #3]
        mov     x0, #6
        strb    w0, [x23, #4]
        mov     x0, #0xFF
        strb    w0, [x23, #5]
        // checksum
        ldr     x0, =net_frame_tx
        bl      net_ip_checksum
        mov     x0, #DHCP_FRAME_LEN
        RESTORE_ALL

// x0 = frame ptr, x1 = len -> w0 = DHCP message type or 0.
// Fills net_dhcp_offer, server, mask, router, dns.
dhcp_parse_reply:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        cmp     x20, #282
        b.lo    dpr_bad
        ldrb    w0, [x19, #12]
        cmp     w0, #0x08
        b.ne    dpr_bad
        ldrb    w0, [x19, #13]
        cbnz    w0, dpr_bad
        // IP protocol
        ldrb    w0, [x19, #23]
        cmp     w0, #17
        b.ne    dpr_bad
        ldrb    w0, [x19, #14]
        and     w0, w0, #0x0F
        lsl     w0, w0, #2
        add     x21, x19, #14
        add     x21, x21, x0              // udp ptr
        add     x22, x21, #8              // bootp ptr
        // src port 67, dst 68
        mov     x0, x21
        bl      net_load_be16
        cmp     w0, #67
        b.ne    dpr_bad
        add     x0, x21, #2
        bl      net_load_be16
        cmp     w0, #68
        b.ne    dpr_bad
        // op reply
        ldrb    w0, [x22]
        cmp     w0, #2
        b.ne    dpr_bad
        // xid
        add     x0, x22, #4
        bl      net_load_be32
        ldr     x1, =net_dhcp_xid
        ldr     w1, [x1]
        cmp     w0, w1
        b.ne    dpr_bad
        // magic cookie at bootp+236
        add     x23, x22, #236
        ldrb    w0, [x23]
        cmp     w0, #0x63
        b.ne    dpr_bad
        ldrb    w0, [x23, #1]
        cmp     w0, #0x82
        b.ne    dpr_bad
        ldrb    w0, [x23, #2]
        cmp     w0, #0x53
        b.ne    dpr_bad
        ldrb    w0, [x23, #3]
        cmp     w0, #0x63
        b.ne    dpr_bad
        // clear option fields
        ldr     x0, =net_dhcp_mask
        mov     x1, #12
        bl      net_zero
        ldr     x0, =net_dhcp_offer
        add     x0, x0, #0
        // copy yiaddr bootp+16 -> offer
        add     x1, x22, #16
        bl      net_copy4
        // parse options at bootp+240
        add     x23, x22, #240
        add     x24, x19, x20             // end
        mov     x25, #0                   // message type
dhcp_opt_loop:
        cmp     x23, x24
        b.hs    dhcp_opt_done
        ldrb    w0, [x23]
        cbz     w0, dhcp_opt_zero
        cmp     w0, #255
        b.eq    dhcp_opt_done
        add     x1, x23, #1
        cmp     x1, x24
        b.hs    dhcp_opt_done
        ldrb    w2, [x1]                  // option len
        add     x3, x23, #2
        add     x4, x3, x2
        cmp     x4, x24
        b.hi    dhcp_opt_done
        cmp     w0, #53
        b.eq    dhcp_c_53
        cmp     w0, #54
        b.eq    dhcp_c_54
        cmp     w0, #1
        b.eq    dhcp_c_1
        cmp     w0, #3
        b.eq    dhcp_c_3
        cmp     w0, #6
        b.eq    dhcp_c_6
        b       dhcp_opt_adv
dhcp_c_53:
        cmp     w2, #1
        b.lo    dhcp_opt_adv
        ldrb    w25, [x3]
        b       dhcp_opt_adv
dhcp_c_54:
        cmp     w2, #4
        b.lo    dhcp_opt_adv
        ldr     x5, =net_dhcp_server
        mov     x0, x5
        mov     x1, x3
        bl      net_copy4
        b       dhcp_opt_adv
dhcp_c_1:
        cmp     w2, #4
        b.lo    dhcp_opt_adv
        ldr     x5, =net_dhcp_mask
        mov     x0, x5
        mov     x1, x3
        bl      net_copy4
        b       dhcp_opt_adv
dhcp_c_3:
        cmp     w2, #4
        b.lo    dhcp_opt_adv
        ldr     x5, =net_dhcp_router
        mov     x0, x5
        mov     x1, x3
        bl      net_copy4
        b       dhcp_opt_adv
dhcp_c_6:
        cmp     w2, #4
        b.lo    dhcp_opt_adv
        ldr     x5, =net_dhcp_dns
        mov     x0, x5
        mov     x1, x3
        bl      net_copy4
dhcp_opt_adv:
        ldrb    w2, [x23, #1]
        add     x23, x23, #2
        add     x23, x23, x2
        b       dhcp_opt_loop
dhcp_opt_zero:
        add     x23, x23, #1
        b       dhcp_opt_loop
dhcp_opt_done:
        cbz     w25, dpr_bad
        mov     w0, w25
        RESTORE_ALL
dpr_bad:
        mov     w0, #0
        RESTORE_ALL

// Run DHCP DISCOVER/REQUEST.  Returns 0 on success, -1 on failure.
dhcp_acquire:
        SAVE_ALL
        ldr     x0, =net_dhcp_xid
        ldr     w1, [x0]
        add     w1, w1, #1
        str     w1, [x0]
        mov     x0, #1
        mov     x1, #0
        bl      dhcp_build
        mov     x1, x0
        ldr     x0, =net_frame_tx
        bl      genet_tx
        cbnz    x0, dha_fail
        bl      platform_ticks
        ldr     x1, =2000000
        add     x19, x0, x1
dha_offer_poll:
        ldr     x0, =net_frame_rx
        mov     x1, #1600
        bl      genet_rx
        cmp     x0, #0
        b.le    dha_offer_tick
        mov     x1, x0
        ldr     x0, =net_frame_rx
        bl      dhcp_parse_reply
        cmp     w0, #2
        b.eq    dha_got_offer
        cmp     w0, #6
        b.eq    dha_fail
dha_offer_tick:
        bl      platform_ticks
        subs    w0, w0, w19
        b.lo    dha_offer_poll
        b       dha_fail
dha_got_offer:
        mov     x0, #3
        mov     x1, #1
        bl      dhcp_build
        mov     x1, x0
        ldr     x0, =net_frame_tx
        bl      genet_tx
        cbnz    x0, dha_fail
        bl      platform_ticks
        ldr     x1, =2000000
        add     x19, x0, x1
dha_ack_poll:
        ldr     x0, =net_frame_rx
        mov     x1, #1600
        bl      genet_rx
        cmp     x0, #0
        b.le    dha_ack_tick
        mov     x1, x0
        ldr     x0, =net_frame_rx
        bl      dhcp_parse_reply
        cmp     w0, #5
        b.eq    dha_ack
        cmp     w0, #6
        b.eq    dha_fail
dha_ack_tick:
        bl      platform_ticks
        subs    w0, w0, w19
        b.lo    dha_ack_poll
        b       dha_fail
dha_ack:
        // copy offer -> ip, mask, router -> gateway, dns
        ldr     x0, =net_ip
        ldr     x1, =net_dhcp_offer
        bl      net_copy4
        ldr     x0, =net_mask
        ldr     x1, =net_dhcp_mask
        bl      net_copy4
        ldr     x0, =net_gateway
        ldr     x1, =net_dhcp_router
        bl      net_copy4
        ldr     x0, =net_dns
        ldr     x1, =net_dhcp_dns
        bl      net_copy4
        ldr     x0, =net_has_ip
        mov     x1, #1
        str     w1, [x0]
        ldr     x0, =net_arp_valid
        str     wzr, [x0]
        mov     x0, #0
        RESTORE_ALL
dha_fail:
        mov     x0, #-1
        RESTORE_ALL

// ---------------------------------------------------------------
// ARP.
// x0 = destination IP ptr (4 bytes).  Returns 0 when MAC in net_arp_mac.
net_arp_resolve:
        SAVE_ALL
        mov     x19, x0
        // cache check
        ldr     x0, =net_arp_valid
        ldr     w0, [x0]
        cbz     w0, arp_send
        ldr     x1, =net_arp_ip
        mov     x2, #0
1:      ldrb    w3, [x1, x2]
        ldrb    w4, [x19, x2]
        cmp     w3, w4
        b.ne    arp_send
        add     x2, x2, #1
        cmp     x2, #4
        b.ne    1b
        mov     x0, #0
        RESTORE_ALL
arp_send:
        ldr     x21, =net_frame_tx
        mov     x0, x21
        mov     x1, #60
        bl      net_zero
        mov     x0, #0xFF
        mov     x1, #0
2:      strb    w0, [x21, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    2b
        ldr     x22, =genet_mac
        mov     x1, #0
3:      ldrb    w2, [x22, x1]
        add     x3, x21, #6
        strb    w2, [x3, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    3b
        mov     x0, #0x08
        strb    w0, [x21, #12]
        mov     x0, #0x06
        strb    w0, [x21, #13]
        mov     x0, #1
        strb    w0, [x21, #15]
        mov     x0, #0x08
        strb    w0, [x21, #16]
        mov     x0, #6
        strb    w0, [x21, #18]
        mov     x0, #4
        strb    w0, [x21, #19]
        mov     x0, #1
        strb    w0, [x21, #21]
        // sha
        mov     x1, #0
4:      ldrb    w2, [x22, x1]
        add     x3, x21, #22
        strb    w2, [x3, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    4b
        // spa net_ip at 28
        add     x3, x21, #28
        ldr     x0, =net_ip
        mov     x1, #0
5:      ldrb    w2, [x0, x1]
        strb    w2, [x3, x1]
        add     x1, x1, #1
        cmp     x1, #4
        b.ne    5b
        // tpa at 38
        add     x3, x21, #38
        mov     x1, #0
6:      ldrb    w2, [x19, x1]
        strb    w2, [x3, x1]
        add     x1, x1, #1
        cmp     x1, #4
        b.ne    6b
        mov     x0, x21
        mov     x1, #60
        bl      genet_tx
        cbnz    x0, arp_fail
        bl      platform_ticks
        ldr     x1, =1000000
        add     x23, x0, x1
arp_poll:
        ldr     x0, =net_frame_rx
        mov     x1, #1600
        bl      genet_rx
        cmp     x0, #0
        b.le    arp_tick
        mov     x24, x0
        ldr     x0, =net_frame_rx
        cmp     x24, #42
        b.lo    arp_tick
        ldrb    w1, [x0, #12]
        cmp     w1, #0x08
        b.ne    arp_tick
        ldrb    w1, [x0, #13]
        cmp     w1, #0x06
        b.ne    arp_tick
        ldrb    w1, [x0, #20]
        cbnz    w1, arp_tick
        ldrb    w1, [x0, #21]
        cmp     w1, #2
        b.ne    arp_tick
        // spa matches destination?
        add     x1, x0, #28
        mov     x2, #0
7:      ldrb    w3, [x1, x2]
        ldrb    w4, [x19, x2]
        cmp     w3, w4
        b.ne    arp_tick
        add     x2, x2, #1
        cmp     x2, #4
        b.ne    7b
        // copy sha at 22 and destination IP
        ldr     x1, =net_arp_mac
        ldr     x0, =net_frame_rx
        add     x0, x0, #22
        mov     x2, #0
8:      ldrb    w3, [x0, x2]
        strb    w3, [x1, x2]
        add     x2, x2, #1
        cmp     x2, #6
        b.ne    8b
        ldr     x0, =net_arp_ip
        mov     x1, x19
        bl      net_copy4
        ldr     x0, =net_arp_valid
        mov     x1, #1
        str     w1, [x0]
        mov     x0, #0
        RESTORE_ALL
arp_tick:
        bl      platform_ticks
        subs    w0, w0, w23
        b.lo    arp_poll
arp_fail:
        mov     x0, #-1
        RESTORE_ALL

// ---------------------------------------------------------------
// DNS.
// Encode name into output buffer.  x0=name, x1=len, x2=dst -> x0=end ptr or 0.
net_dns_encode_name:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        mov     x21, x2
        mov     x22, #0
nd_name_label:
        cmp     x22, x20
        b.hs    nd_name_fail
        mov     x23, x21                  // length byte position
        strb    wzr, [x23]
        add     x21, x21, #1
        mov     x24, #0
nd_name_char:
        cmp     x22, x20
        b.hs    nd_name_end
        ldrb    w0, [x19, x22]
        cmp     w0, #'.'
        b.eq    nd_name_dot
        cmp     x24, #63
        b.hs    nd_name_fail
        strb    w0, [x21]
        add     x21, x21, #1
        add     x24, x24, #1
        add     x22, x22, #1
        b       nd_name_char
nd_name_dot:
        add     x22, x22, #1
        cbz     x24, nd_name_fail
        strb    w24, [x23]
        b       nd_name_label
nd_name_end:
        cbz     x24, nd_name_fail
        strb    w24, [x23]
        strb    wzr, [x21]
        add     x0, x21, #1
        RESTORE_ALL
nd_name_fail:
        mov     x0, #0
        RESTORE_ALL

// Build DNS A query for name.  Returns frame length or -1.
net_dns_build_query:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        ldr     x21, =net_frame_tx
        mov     x0, x21
        mov     x1, #600
        bl      net_zero
        // eth header
        ldr     x22, =net_arp_mac
        mov     x1, #0
1:      ldrb    w2, [x22, x1]
        strb    w2, [x21, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    1b
        ldr     x22, =genet_mac
        mov     x1, #0
2:      ldrb    w2, [x22, x1]
        add     x3, x21, #6
        strb    w2, [x3, x1]
        add     x1, x1, #1
        cmp     x1, #6
        b.ne    2b
        mov     x0, #0x08
        strb    w0, [x21, #12]
        strb    wzr, [x21, #13]
        // IP header
        mov     x0, #0x45
        strb    w0, [x21, #14]
        mov     x0, #64
        strb    w0, [x21, #22]
        mov     x0, #17
        strb    w0, [x21, #23]
        ldr     x22, =net_ip
        add     x3, x21, #26
        mov     x1, #0
3:      ldrb    w2, [x22, x1]
        strb    w2, [x3, x1]
        add     x1, x1, #1
        cmp     x1, #4
        b.ne    3b
        ldr     x22, =net_dns
        add     x3, x21, #30
        mov     x1, #0
4:      ldrb    w2, [x22, x1]
        strb    w2, [x3, x1]
        add     x1, x1, #1
        cmp     x1, #4
        b.ne    4b
        // UDP header
        mov     x0, #DNS_PORT_HI
        strb    w0, [x21, #34]
        mov     x0, #DNS_PORT_LO
        strb    w0, [x21, #35]
        strb    wzr, [x21, #36]
        mov     x0, #53
        strb    w0, [x21, #37]
        // DNS header
        ldr     x0, =net_dns_id
        ldrh    w1, [x0]
        add     w1, w1, #1
        strh    w1, [x0]
        add     x0, x21, #42
        bl      net_store_be16
        mov     x0, #1
        strb    w0, [x21, #44]            // RD flag high byte
        strb    w0, [x21, #47]            // QDCOUNT low
        // name at 54
        add     x2, x21, #54
        mov     x0, x19
        mov     x1, x20
        bl      net_dns_encode_name
        cbz     x0, ndb_fail
        mov     x23, x0                   // end of name
        mov     x0, #1
        strb    wzr, [x23]
        strb    w0, [x23, #1]             // QTYPE A
        strb    wzr, [x23, #2]
        strb    w0, [x23, #3]             // QCLASS IN
        add     x23, x23, #4
        subs    x24, x23, x21             // frame length
        // IP total = len - 14; UDP len = len - 34
        sub     w1, w24, #14
        add     x0, x21, #16
        bl      net_store_be16
        sub     w1, w24, #34
        add     x0, x21, #38
        bl      net_store_be16
        ldr     x0, =net_frame_tx
        bl      net_ip_checksum
        mov     x0, x24
        cmp     x0, #60
        b.hs    ndb_ok
        mov     x0, #60
ndb_ok:
        RESTORE_ALL
ndb_fail:
        mov     x0, #-1
        RESTORE_ALL

// Skip a DNS name at x0, bounded by x1=end.  Returns next ptr or 0.
net_dns_skip_name:
        mov     x2, x0
1:      cmp     x2, x1
        b.hs    9f
        ldrb    w3, [x2]
        cbz     w3, 2f
        and     w4, w3, #0xC0
        cmp     w4, #0xC0
        b.eq    3f
        cbnz    w4, 9f
        add     x2, x2, w3, uxtw
        add     x2, x2, #1
        b       1b
2:      add     x0, x2, #1
        ret
3:      add     x2, x2, #2
        cmp     x2, x1
        b.hi    9f
        mov     x0, x2
        ret
9:      mov     x0, #0
        ret

// Parse DNS reply.  x0=buf, x1=len -> returns 0 found (IP in net_dns_answer),
// 1 final failure, -1 ignore.
net_dns_parse_reply:
        SAVE_ALL
        mov     x19, x0
        mov     x20, x1
        cmp     x20, #54
        b.lo    ndp_ignore
        ldrb    w0, [x19, #12]
        cmp     w0, #0x08
        b.ne    ndp_ignore
        ldrb    w0, [x19, #13]
        cbnz    w0, ndp_ignore
        ldrb    w0, [x19, #23]
        cmp     w0, #17
        b.ne    ndp_ignore
        ldrb    w0, [x19, #14]
        and     w0, w0, #0x0F
        lsl     w0, w0, #2
        add     x21, x19, #14
        add     x21, x21, x0              // udp
        add     x0, x21, #8
        cmp     x0, x19
        b.lo    ndp_ignore
        add     x22, x21, #8              // dns
        add     x0, x22, #12
        add     x1, x19, x20
        cmp     x0, x1
        b.hi    ndp_ignore
        // src port 53, dst port 0x9c40
        mov     x0, x21
        bl      net_load_be16
        cmp     w0, #53
        b.ne    ndp_ignore
        add     x0, x21, #2
        bl      net_load_be16
        ldr     w1, =0x9c40
        cmp     w0, w1
        b.ne    ndp_ignore
        // ID
        mov     x0, x22
        bl      net_load_be16
        ldr     x1, =net_dns_id
        ldrh    w1, [x1]
        cmp     w0, w1
        b.ne    ndp_ignore
        // QR bit
        ldrb    w0, [x22, #2]
        tst     w0, #0x80
        b.eq    ndp_ignore
        // rcode
        ldrb    w0, [x22, #3]
        and     w0, w0, #0x0F
        cbnz    w0, ndp_final
        // qd, an
        add     x0, x22, #4
        bl      net_load_be16
        mov     x23, x0                   // qd
        add     x0, x22, #6
        bl      net_load_be16
        mov     x24, x0                   // an
        cbz     x24, ndp_final
        add     x25, x22, #12
        add     x26, x19, x20             // end
ndp_q_loop:
        cbz     x23, ndp_a_loop
        mov     x0, x25
        mov     x1, x26
        bl      net_dns_skip_name
        cbz     x0, ndp_ignore
        add     x25, x0, #4
        cmp     x25, x26
        b.hi    ndp_ignore
        sub     x23, x23, #1
        b       ndp_q_loop
ndp_a_loop:
        cbz     x24, ndp_final
        mov     x0, x25
        mov     x1, x26
        bl      net_dns_skip_name
        cbz     x0, ndp_ignore
        mov     x25, x0
        add     x0, x25, #10
        cmp     x0, x26
        b.hi    ndp_ignore
        mov     x0, x25
        bl      net_load_be16             // type
        mov     x27, x0
        add     x0, x25, #2
        bl      net_load_be16             // class
        mov     x28, x0
        add     x0, x25, #8
        bl      net_load_be16             // rdlength
        mov     x29, x0
        cmp     w27, #1
        b.ne    ndp_next_a
        cmp     w28, #1
        b.ne    ndp_next_a
        cmp     w29, #4
        b.ne    ndp_next_a
        add     x0, x25, #10
        add     x1, x0, #4
        cmp     x1, x26
        b.hi    ndp_ignore
        ldr     x2, =net_dns_answer
        mov     x3, #0
1:      ldrb    w4, [x0, x3]
        strb    w4, [x2, x3]
        add     x3, x3, #1
        cmp     x3, #4
        b.ne    1b
        mov     x0, #0
        RESTORE_ALL
ndp_next_a:
        add     x25, x25, #10
        add     x25, x25, x29
        cmp     x25, x26
        b.hi    ndp_ignore
        sub     x24, x24, #1
        b       ndp_a_loop
ndp_ignore:
        mov     x0, #-1
        RESTORE_ALL
ndp_final:
        mov     x0, #1
        RESTORE_ALL

// ---------------------------------------------------------------
// Device object creation at boot.
net_init:
        PROLOG
        bl      genet_init
        ldr     x0, =genet_present
        ldr     w0, [x0]
        cbz     w0, ni_done
        ldr     x0, =dev_net_obj
        ldr     x1, [x0]
        cbnz    x1, ni_done
        mov     x0, #32
        bl      data_alloc
        mov     x19, x0
        ldr     x1, =txt_net_dev_name
        str     x1, [x19, #0]
        mov     x1, #16
        str     x1, [x19, #8]
        ldr     x1, =txt_net_kind
        str     x1, [x19, #16]
        mov     x1, #7
        str     x1, [x19, #24]
        ldr     x0, =usbnetworkdevice_class
        mov     x1, x19
        mov     x2, #32
        bl      make_object_span
        ldr     x1, =dev_net_obj
        str     x0, [x1]
ni_done:
        EPILOG

// ---------------------------------------------------------------
// State.
.bss
.balign 8
dev_net_obj:        .skip 8
net_promisc:        .skip 4
net_ip:             .skip 4
net_mask:           .skip 4
net_gateway:        .skip 4
net_dns:            .skip 4
net_dhcp_offer:     .skip 4
net_dhcp_server:    .skip 4
net_dhcp_mask:      .skip 4
net_dhcp_router:    .skip 4
net_dhcp_dns:       .skip 4
net_dns_next_hop:   .skip 4
net_arp_ip:         .skip 4
net_arp_mac:        .skip 6
.balign 4
net_dns_answer:     .skip 4
net_has_ip:         .skip 4
net_arp_valid:      .skip 4
net_dhcp_xid:       .skip 4
net_dns_id:         .skip 2
.balign 8
net_frame_tx:       .skip 1600
net_frame_rx:       .skip 1600
