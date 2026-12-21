/* OZone4 - Raspberry Pi 1 raw kernel link script for QEMU.
   QEMU's raspi1ap machine loads a raw kernel at 0x10000. */
ENTRY(_start)

SECTIONS
{
    . = 0x10000;
    .text : {
        *(.text.start)
        *(.text*)
        *(.rodata*)
        . = ALIGN(4);
    }
    .data : {
        *(.data*)
        . = ALIGN(4);
    }
    __bss_start = .;
    .bss (NOLOAD) : {
        *(.bss*)
        *(COMMON)
        . = ALIGN(4);
    }
    __bss_end = .;
    /DISCARD/ : { *(.comment) *(.ARM.attributes) *(.note*) }
}
