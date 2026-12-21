; OZone4 - Commodore disk file reading over the IEC bus.
; This code runs from $0C00 in the low memory area.

.include "zero.inc"

.export handler_file_open, handler_file_read, handler_file_close, handler_file_to_string
.export handler_storage_read_block, handler_filesystem_get_files

.import string_argument, integer_argument, return_this, span_get_this, object_new, set_span
.import allocate_bytes, string_class, file_class, bytearray_class
.import make_object_list, is_error, make_string
.import message_clear, message_add_zero_terminated, message_add_memory, message_buffer, message_pointer
.import error_message, error_index_range, error_out_of_memory
.import iec_send_command_byte, iec_release_bus, iec_delay_short
.import iec_wait_ack, iec_wait_clock_low

IEC_DD00 = $dd00
FILE_DEVICE_NUMBER = 8
FILE_CHANNEL = 0
DATA_END_HIGH = >DATAEND

; file state lives in the free zero page area
file_open_flag     = $a0
file_eoi_flag      = $a1
file_send_eoi      = $a2
file_bit_count     = $a3
file_iec_byte      = $a4
file_status_index  = $a5
file_status_buffer = $a6
file_path_pointer  = $a8
file_path_length   = $aa
file_send_pointer  = $ac
file_send_length   = $ae
file_read_start    = $b0
file_read_length   = $b2
file_temp_pointer  = $b4
file_temp_length   = $b6
block_index        = $b8
block_track        = $ba
block_sector       = $bb
block_sector_count = $bc
block_temp         = $bd
dir_list           = $be
dir_write          = $b0
dir_entry_ptr      = $b2
dir_name_ptr       = $b4
dir_name_len       = $b6
dir_count          = $b7
dir_name_copy      = $b8
dir_track          = $7e
dir_sector         = $7f
dir_next_track     = $96
dir_entries        = $bc

.segment "BSS"
dir_buffer:        .res 256

.segment "LOW"

string_file_open_failed: .byte "Open failed", 0
string_file_read_failed: .byte "File read failed", 0
block_command: .byte "U1 2 0 00 00"

.segment "EXTRA2"
string_file_prefix:      .byte "file ", 0

.segment "LOW"

; ---------------------------------------------------------------
; File.Open(path): open channel 0 on drive 8 for reading and check status.
handler_file_open:
        jsr string_argument
        bcc file_open_have_path
        rts
file_open_have_path:
        lda zpA
        sta file_path_pointer
        lda zpA+1
        sta file_path_pointer+1
        lda zpCount
        sta file_path_length
        lda zpCount+1
        sta file_path_length+1

        lda file_open_flag
        beq file_open_not_open
        jsr file_close_channel
        lda #0
        sta file_open_flag
file_open_not_open:
        lda #$28
        jsr iec_send_command_byte
        bcc :+
        jmp file_open_error
:
        lda #$f0
        jsr iec_send_command_byte
        bcc :+
        jmp file_open_error
:
        lda IEC_DD00
        and #$f7
        sta IEC_DD00

        lda file_path_pointer
        sta file_send_pointer
        lda file_path_pointer+1
        sta file_send_pointer+1
        lda file_path_length
        sta file_send_length
        lda file_path_length+1
        sta file_send_length+1
        jsr file_send_stream
        bcc :+
        jmp file_open_error
:
        lda #$3f
        jsr iec_send_command_byte
        bcc :+
        jmp file_open_error
:
        jsr iec_release_bus

        ; Read the status channel and require "00".
        jsr file_read_status
        bcs file_open_error

        lda #1
        sta file_open_flag
        lda #<file_class
        ldx #>file_class
        jsr object_new
        bcc :+
        jmp file_open_out_of_memory
:
        lda file_path_pointer
        sta zpC
        lda file_path_pointer+1
        sta zpC+1
        lda file_path_length
        sta zpCount
        lda file_path_length+1
        sta zpCount+1
        jmp set_span
file_open_out_of_memory:
        jsr file_close_channel
        lda #0
        sta file_open_flag
        jmp error_out_of_memory
file_open_error:
        jsr iec_release_bus
        lda #<string_file_open_failed
        ldx #>string_file_open_failed
        jmp error_message

; ---------------------------------------------------------------
; File.Read(): read bytes to end of stream and return a String.
handler_file_read:
        lda file_open_flag
        bne file_read_is_open
        jmp file_read_error
file_read_is_open:
        lda #$48
        jsr iec_send_command_byte
        bcc :+
        jmp file_read_failure
:
        lda #$60
        jsr iec_send_command_byte
        bcc :+
        jmp file_read_failure
:
        jsr file_prepare_to_read
        bcc :+
        jmp file_read_failure
:

        lda zpHeapData
        sta file_read_start
        lda zpHeapData+1
        sta file_read_start+1
        lda #0
        sta file_read_length
        sta file_read_length+1
file_read_loop:
        jsr iec_receive_byte
        bcc :+
        jmp file_read_failure
:
        lda zpHeapData+1
        cmp #DATA_END_HIGH
        bcc :+
        jmp file_read_failure
:
        lda file_iec_byte
        ldy #0
        sta (zpHeapData),y
        inc zpHeapData
        bne :+
        inc zpHeapData+1
:
        inc file_read_length
        bne :+
        inc file_read_length+1
:
        lda file_eoi_flag
        beq file_read_loop

        jsr file_close_channel
        lda #0
        sta file_open_flag
        lda #<string_class
        ldx #>string_class
        jsr object_new
        bcs file_read_out_of_memory
        lda file_read_start
        sta zpC
        lda file_read_start+1
        sta zpC+1
        lda file_read_length
        sta zpCount
        lda file_read_length+1
        sta zpCount+1
        jmp set_span
file_read_out_of_memory:
        jmp error_out_of_memory
file_read_failure:
        jsr file_close_channel
        lda #0
        sta file_open_flag
file_read_error:
        lda #<string_file_read_failed
        ldx #>string_file_read_failed
        jmp error_message

; ---------------------------------------------------------------
; StorageDevice.ReadBlock(index): read one 256-byte block with U1.
.segment "BLOCK"
handler_storage_read_block:
        jsr integer_argument
        bcc block_read_have_index
        rts
block_read_have_index:
        lda #21
        sta block_sector_count
        ldy #1
block_map_loop:
        lda zpF+1
        bne block_map_next
        lda zpF
        cmp block_sector_count
        bcc block_map_found
block_map_next:
        lda zpF
        sec
        sbc block_sector_count
        sta zpF
        bcs block_map_no_borrow
        dec zpF+1
block_map_no_borrow:
        iny
        cpy #36
        bcc block_map_track_ok
        jmp block_map_range
block_map_track_ok:
        lda #17
        cpy #31
        bcs block_map_set
        lda #18
        cpy #25
        bcs block_map_set
        lda #19
        cpy #18
        bcs block_map_set
        lda #21
block_map_set:
        sta block_sector_count
        jmp block_map_loop
block_map_found:
        tya
        sta block_track
        lda zpF
        sta block_sector
        jsr block_set_command

        lda #0
        sta zpCount
        lda #1
        sta zpCount+1
        jsr allocate_bytes
        bcc block_read_allocate_ok
        jmp error_out_of_memory
block_read_allocate_ok:
        lda zpC
        sta zpPtr
        lda zpC+1
        sta zpPtr+1
        jsr block_read_raw
        bcs block_read_failed
        lda #<bytearray_class
        ldx #>bytearray_class
        jsr object_new
        bcs block_read_object_failed
        jmp set_span
block_read_object_failed:
        jmp error_out_of_memory
block_read_failed:
        lda #<string_file_read_failed
        ldx #>string_file_read_failed
        jmp error_message
block_map_range:
        jmp error_index_range

; Add the directory entry at dir_entry_ptr as a File object in the list.
dir_add_entry:
        lda dir_entry_ptr
        clc
        adc #3
        sta dir_name_ptr
        lda dir_entry_ptr+1
        adc #0
        sta dir_name_ptr+1
        ldy #15
dir_trim_loop:
        lda (dir_name_ptr),y
        cmp #$a0
        bne dir_trim_done
        dey
        bpl dir_trim_loop
dir_trim_done:
        iny
        sty dir_name_len
        bne :+
        rts
:
        lda dir_name_len
        sta zpCount
        lda #0
        sta zpCount+1
        jsr allocate_bytes
        bcc :+
        jmp dir_out_of_memory
:
        lda zpC
        sta dir_name_copy
        lda zpC+1
        sta dir_name_copy+1
        lda dir_name_ptr
        sta zpA
        lda dir_name_ptr+1
        sta zpA+1
        lda dir_name_copy
        sta zpPtr
        lda dir_name_copy+1
        sta zpPtr+1
        ldx dir_name_len
dir_copy_loop:
        ldy #0
        lda (zpA),y
        and #$7f
        sta (zpPtr),y
        inc zpA
        bne :+
        inc zpA+1
:
        inc zpPtr
        bne :+
        inc zpPtr+1
:
        dex
        bne dir_copy_loop

        lda #<file_class
        ldx #>file_class
        jsr object_new
        bcc :+
        jmp dir_out_of_memory
:
        lda dir_name_copy
        sta zpC
        lda dir_name_copy+1
        sta zpC+1
        jsr set_span

        ldy #0
        lda zpResult
        sta (dir_write),y
        iny
        lda zpResult+1
        sta (dir_write),y
        lda dir_write
        clc
        adc #2
        sta dir_write
        bcc :+
        inc dir_write+1
:
        ldy #OBJ_LEN
        lda (dir_list),y
        clc
        adc #2
        sta (dir_list),y
        bcc :+
        iny
        lda (dir_list),y
        adc #0
        sta (dir_list),y
:
        rts

.segment "LOW"

; A = 0..99. Out: X = tens digit, A = ones digit, both ASCII.
block_two_digits:
        ldx #'0'
block_two_digits_loop:
        cmp #10
        bcc block_two_digits_done
        sbc #10
        inx
        bne block_two_digits_loop
block_two_digits_done:
        ora #'0'
        rts

; Fill block_command with block_track and block_sector.
block_set_command:
        lda block_track
        jsr block_two_digits
        stx block_command+7
        sta block_command+8
        lda block_sector
        jsr block_two_digits
        stx block_command+10
        sta block_command+11
        rts

; Read one 256-byte block into (zpPtr). Carry set on failure.
block_read_raw:
        lda #$f2
        jsr block_listen_channel
        bcs block_raw_fail
        lda #1
        sta file_send_eoi
        lda #'#'
        jsr iec_send_data_byte
        bcs block_raw_fail
        jsr block_unlisten_release
        lda #$6f
        jsr block_listen_channel
        bcs block_raw_fail
        lda #<block_command
        sta file_send_pointer
        lda #>block_command
        sta file_send_pointer+1
        lda #12
        sta file_send_length
        lda #0
        sta file_send_length+1
        jsr file_send_stream
        bcs block_raw_fail
        jsr block_unlisten_release
        jsr file_read_status
        bcs block_raw_fail
        lda #$48
        jsr iec_send_command_byte
        bcs block_raw_fail
        lda #$62
        jsr iec_send_command_byte
        bcs block_raw_fail
        jsr file_prepare_to_read
        lda #0
        sta block_temp
block_raw_receive_loop:
        jsr iec_receive_byte
        bcs block_raw_fail
        ldy #0
        sta (zpPtr),y
        inc zpPtr
        bne :+
        inc zpPtr+1
:
        inc block_temp
        bne block_raw_receive_loop
        lda #$5f
        jsr iec_send_command_byte
        jsr iec_release_bus
        lda #$e2
        jsr block_listen_channel
        jsr block_unlisten_release
        clc
        rts
block_raw_fail:
        jsr iec_release_bus
        sec
        rts
block_listen_channel:
        sta block_temp
        lda #$28
        jsr iec_send_command_byte
        bcs block_listen_fail
        lda block_temp
        jsr iec_send_command_byte
        bcs block_listen_fail
        lda IEC_DD00
        and #$f7
        sta IEC_DD00
        clc
        rts
block_listen_fail:
        sec
        rts
block_unlisten_release:
        lda #$3f
        jsr iec_send_command_byte
        jsr iec_release_bus
        clc
        rts

.segment "LOW"

.segment "CODE"

; ---------------------------------------------------------------
; CommodoreFileSystem.GetFiles() / GetAllFiles(): ObjectList of File objects.
handler_filesystem_get_files:
        lda #144
        sta zpE
        lda #0
        sta zpE+1
        jsr make_object_list
        jsr is_error
        bcc dir_have_list
        rts
dir_have_list:
        lda zpResult
        sta dir_list
        lda zpResult+1
        sta dir_list+1
        ldy #OBJ_START
        lda (dir_list),y
        sta dir_write
        iny
        lda (dir_list),y
        sta dir_write+1

        ; Read the BAM to find the first directory block.
        lda #18
        sta block_track
        lda #0
        sta block_sector
        jsr block_set_command
        lda #<dir_buffer
        sta zpPtr
        lda #>dir_buffer
        sta zpPtr+1
        jsr block_read_raw
        bcc :+
        jmp dir_read_failed
:
        lda dir_buffer
        sta dir_track
        lda dir_buffer+1
        sta dir_sector

dir_block_loop:
        lda dir_track
        bne :+
        jmp dir_done
:
        sta block_track
        lda dir_sector
        sta block_sector
        jsr block_set_command
        lda #<dir_buffer
        sta zpPtr
        lda #>dir_buffer
        sta zpPtr+1
        jsr block_read_raw
        bcc :+
        jmp dir_read_failed
:

        lda #<(dir_buffer+2)
        sta dir_entry_ptr
        lda #>(dir_buffer+2)
        sta dir_entry_ptr+1
        lda #8
        sta dir_entries
dir_entry_loop:
        ldy #0
        lda (dir_entry_ptr),y
        bne :+
        jmp dir_next_entry
:
        and #$0f
        bne :+
        jmp dir_next_entry
:
        jsr dir_add_entry

dir_next_entry:
        lda dir_entry_ptr
        clc
        adc #32
        sta dir_entry_ptr
        bcc :+
        inc dir_entry_ptr+1
:
        dec dir_entries
        beq :+
        jmp dir_entry_loop
:

        lda dir_buffer
        sta dir_track
        lda dir_buffer+1
        sta dir_sector
        jmp dir_block_loop

dir_done:
        lda dir_list
        sta zpResult
        lda dir_list+1
        sta zpResult+1
        clc
        rts
dir_out_of_memory:
        jmp error_out_of_memory
dir_read_failed:
        lda #<string_file_read_failed
        ldx #>string_file_read_failed
        jmp error_message

.segment "LOW"

; ---------------------------------------------------------------
; File.Close()
handler_file_close:
        lda file_open_flag
        beq file_close_done
        jsr file_close_channel
        lda #0
        sta file_open_flag
file_close_done:
        jmp return_this

; File.ToString(): "file " and the path.
handler_file_to_string:
        jsr message_clear
        lda #<string_file_prefix
        ldx #>string_file_prefix
        jsr message_add_zero_terminated
        jsr span_get_this
        lda zpCount
        sta zpD
        jsr message_add_memory
        lda #<message_buffer
        sta zpA
        lda #>message_buffer
        sta zpA+1
        lda message_pointer
        sta zpCount
        lda #0
        sta zpCount+1
        jmp make_string

; ---------------------------------------------------------------
; Send file_send_length bytes from file_send_pointer on the open
; listening channel.  The last byte is sent with EOI.  Carry set on failure.
file_send_stream:
        lda file_send_length+1
        bne file_send_stream_not_last
        lda file_send_length
        beq file_send_stream_done
        cmp #1
        bne file_send_stream_not_last
        lda #1
        sta file_send_eoi
        bne file_send_stream_byte
file_send_stream_not_last:
        lda #0
        sta file_send_eoi
file_send_stream_byte:
        ldy #0
        lda (file_send_pointer),y
        jsr iec_send_data_byte
        bcs file_send_stream_failed
        inc file_send_pointer
        bne :+
        inc file_send_pointer+1
:
        lda file_send_length
        bne :+
        dec file_send_length+1
:
        dec file_send_length
        jmp file_send_stream
file_send_stream_done:
        clc
file_send_stream_failed:
        rts

; ---------------------------------------------------------------
; Read the drive status channel through EOI and require the first two
; characters to be "00".  Carry set on failure.  Releases the bus.
file_read_status:
        lda #$48
        jsr iec_send_command_byte
        bcs file_read_status_failed
        lda #$6f
        jsr iec_send_command_byte
        bcs file_read_status_failed
        jsr file_prepare_to_read
        lda #0
        sta file_eoi_flag
        sta file_status_index
file_read_status_loop:
        jsr iec_receive_byte
        bcs file_read_status_failed
        ldy file_status_index
        cpy #2
        bcs file_read_status_no_store
        sta file_status_buffer,y
file_read_status_no_store:
        inc file_status_index
        lda file_eoi_flag
        beq file_read_status_loop
        lda #$5f
        jsr iec_send_command_byte
        jsr iec_release_bus
        lda file_status_index
        cmp #2
        bcc file_read_status_bad
        lda file_status_buffer
        cmp #'0'
        bne file_read_status_bad
        lda file_status_buffer+1
        cmp #'0'
        bne file_read_status_bad
        clc
        rts
file_read_status_bad:
        sec
        rts
file_read_status_failed:
        jsr iec_release_bus
        sec
        rts

; ---------------------------------------------------------------
; Send LISTEN 8 / CLOSE 0 / UNLISTEN and release the bus.
file_close_channel:
        lda #$28
        jsr iec_send_command_byte
        bcs file_close_release
        lda #$e0
        jsr iec_send_command_byte
        bcs file_close_release
        lda #$3f
        jsr iec_send_command_byte
file_close_release:
        jmp iec_release_bus

; Get the bus ready for the computer to receive bytes from the talker.
file_prepare_to_read:
        lda IEC_DD00
        ora #$20
        and #$f7
        sta IEC_DD00
        and #$ef
        sta IEC_DD00
file_prepare_wait_clock_low:
        jsr iec_wait_clock_low
        bcs file_prepare_wait_clock_low
        rts

; ---------------------------------------------------------------
; A = data byte.  Carry set on failure.
iec_send_data_byte:
        sta file_iec_byte
        lda IEC_DD00
        and #$df
        sta IEC_DD00
        and #$ef
        sta IEC_DD00
file_send_wait_ready:
        lda IEC_DD00
        and #$80
        beq file_send_wait_ready
        lda file_send_eoi
        beq file_send_no_eoi
file_send_eoi_low:
        lda IEC_DD00
        and #$80
        bne file_send_eoi_low
file_send_eoi_high:
        lda IEC_DD00
        and #$80
        beq file_send_eoi_high
file_send_no_eoi:
        lda IEC_DD00
        ora #$10
        sta IEC_DD00
        lda #8
        sta file_bit_count
file_send_bit_loop:
        lsr file_iec_byte
        lda IEC_DD00
        bcs file_send_bit_one
        ora #$20
        bne file_send_bit_store
file_send_bit_one:
        and #$df
file_send_bit_store:
        sta IEC_DD00
        jsr iec_delay_short
        and #$ef
        sta IEC_DD00
        jsr iec_delay_short
        ora #$10
        and #$df
        sta IEC_DD00
        jsr iec_delay_short
        dec file_bit_count
        bne file_send_bit_loop
        jmp iec_wait_ack

; ---------------------------------------------------------------
; Receive one data byte from the talker.  Out: A = byte, carry clear.
; file_eoi_flag is set when this byte is the last byte of the stream.
iec_receive_byte:
        lda #0
        sta file_eoi_flag
        lda IEC_DD00
        and #$ef
        sta IEC_DD00
file_receive_wait_clock_high:
        lda IEC_DD00
        and #$40
        beq file_receive_wait_clock_high
        lda IEC_DD00
        and #$df
        sta IEC_DD00
        ldy #16                 ; about 200 microseconds: EOI timeout
file_receive_wait_clock_low:
        lda IEC_DD00
        and #$40
        beq file_receive_have_clock_low
        dey
        bne file_receive_wait_clock_low
        ; No clock in time: pulse DATA low to acknowledge EOI, then retry.
        lda IEC_DD00
        ora #$20
        and #$ef
        sta IEC_DD00
        ldx #16                 ; hold DATA low for about 80 microseconds
file_receive_eoi_hold:
        dex
        bne file_receive_eoi_hold
        lda IEC_DD00
        and #$df
        sta IEC_DD00
        lda #1
        sta file_eoi_flag
        ldy #200
file_receive_wait_clock_low_eoi:
        lda IEC_DD00
        and #$40
        beq file_receive_have_clock_low
        dey
        bne file_receive_wait_clock_low_eoi
        sec
        rts
file_receive_have_clock_low:
        lda #0
        sta file_iec_byte
        lda #8
        sta file_bit_count
file_receive_bit_loop:
file_receive_wait_bit_high:
        lda IEC_DD00
        and #$40
        beq file_receive_wait_bit_high
        lda IEC_DD00
        asl a
        ror file_iec_byte
file_receive_wait_bit_low:
        lda IEC_DD00
        and #$40
        bne file_receive_wait_bit_low
        dec file_bit_count
        bne file_receive_bit_loop
        lda IEC_DD00
        ora #$20
        sta IEC_DD00
        lda file_eoi_flag
        beq file_receive_done
        jsr iec_release_bus
file_receive_done:
        lda file_iec_byte
        clc
        rts
