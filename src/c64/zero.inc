; OZone4 - C64 port.
; Zero page layout, object layout and helper macros.
; BASIC and KERNAL are off, so $02-$FF is free for the OS.

.ifndef ZERO_INC
ZERO_INC = 1

; console cursor
zpX         = $02
zpY         = $03

; evaluator
zpThis      = $04
zpResult    = $06
zpPos       = $08
zpName      = $0A
zpNameLen   = $0C
zpDepth     = $0D
zpTmp       = $0E

; general temporaries
zpA         = $10
zpB         = $12
zpC         = $14
zpD         = $16
zpE         = $18
zpF         = $1A
zpG         = $1C
zpCount     = $1E
zpJsr       = $20
zpPtr       = $22
zpArg       = $24
zpClass     = $26
zpSave1     = $28
zpSave2     = $2A

zpHeapCell  = $2C
zpHeapData  = $2E

; keyboard and shell
zpHeld      = $30
zpShift     = $31
zpScan      = $32
zpKey       = $33
zpMode      = $34
zpLineLen   = $35
zpHistSel   = $3b          ; 0 = not browsing, 1.. = steps back from newest
zpHistCount = $3c
zpLineRow   = $3d          ; screen row where the current prompt line starts
zpTabLen    = $3e          ; auto-complete: length of the typed prefix (0 = none)
zpTabPos    = $3f          ; auto-complete: class index of the current match

; method name auto-complete state (uses scratch space of zpArgv, which is
; only needed while the evaluator runs)
zpmLen      = $40          ; length of the method prefix (0 = none)
zpmMode     = $41          ; 1 = static table, 2 = instance table, 3 = all instance tables
zpmPos      = $42          ; class index of the current method table
zpmOff      = $43          ; entry offset in that table
zpmDot      = $44          ; position of the '.' in the line

; array printing temporaries (used while a result is written to the console)
zpArrPtr    = $64
zpArrLen    = $66

; IEC bus scan (devices2)
zpIecByte   = $68
zpIecDevice = $69
zpIecCount  = $6a
zpDriveObjects = $98         ; four drive object pointers, one per drive 8 to 11

; input events that are not ASCII characters
KEY_NONE    = $ff
KEY_UP      = $80          ; up arrow: recall an older command
KEY_UP_FWD  = $81          ; shift + up arrow: move forward again
KEY_STOP    = $82          ; Run/Stop: return to text mode

; command history: 8 entries of 128 bytes (length byte, then text)
HISTSLOTS   = 8

; screen code keeps its own pointers
zpScreen    = $36
zpScreen2   = $38
zpxChar     = $3a

; argument frames: 4 frames of 4 arguments (16-bit each)
zpArgv      = $40          ; $40-$5F
argCounts   = $60          ; $60-$63

; object layout: class pointer first, then the memory span
OBJ_CLASS   = 0
OBJ_START   = 2
OBJ_LEN     = 4
OBJ_SIZE    = 16

; class layout
CLS_NAME    = 0
CLS_NAMELEN = 2
CLS_PARENT  = 4
CLS_IMETH   = 6
CLS_SMETH   = 8
CLS_SIZE    = 10
CLS_OBJ     = 12
CLS_LEN     = 16

; method table entry
ME_NAME     = 0
ME_LEN      = 2
ME_FUNC     = 3
ME_SIZE     = 5

; heap: object cells, then the byte area for data
.ifdef PRG_BUILD
; PRG build: use RAM under the BASIC ROM, which is free after start.
CELLBASE    = $a000
CELLEND     = $b000
DATABASE    = $b000
DATAEND     = $c000
.else
CELLBASE    = $6000
CELLEND     = $7000
DATABASE    = $7000
DATAEND     = $8000
.endif

; fixed buffers: in the PRG build, keep them clear of the code at $0810
.ifdef PRG_BUILD
HISTBUF     = $7800
LINEBUF     = $7c00
LINEMAX     = 127
MSGBUF      = $7d00
MSGSIZE     = 128
DECBUF      = $7d80
GRAPH_SCREEN = $c000
BITMAP      = $e000
GRAPH_BANK  = $00
BSSBUF      = $c400
.else
HISTBUF     = $1000
LINEBUF     = $0900
LINEMAX     = 127
MSGBUF      = $0b00
MSGSIZE     = 128
DECBUF      = $0b80
GRAPH_SCREEN = $8000
BITMAP      = $a000
GRAPH_BANK  = $01
BSSBUF      = $e000
.endif

.macro PTR_INC ptr
        inc ptr
        bne :+
        inc ptr+1
:
.endmacro

.macro COUNT_DEC
        lda zpCount
        bne :+
        dec zpCount+1
:
        dec zpCount
.endmacro

.endif
