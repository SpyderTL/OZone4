/* OZone4 - Raspberry Pi 1 raw kernel link script.
   The firmware loads kernel.img at 0x8000 and starts it in ARM mode. */
ENTRY(_start)

SECTIONS
{
    . = 0x8000;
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
