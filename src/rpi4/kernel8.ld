/* OZone4 - Raspberry Pi 4 raw AArch64 kernel link script.
   The Raspberry Pi firmware loads kernel8.img at 0x80000. */
ENTRY(_start)

SECTIONS
{
    . = 0x80000;
    .text : {
        *(.text.start)
        *(.text*)
        *(.rodata*)
        . = ALIGN(8);
    }
    .data : {
        *(.data*)
        . = ALIGN(8);
    }
    __bss_start = .;
    .bss (NOLOAD) : {
        *(.bss*)
        *(COMMON)
        . = ALIGN(8);
    }
    __bss_end = .;
    /DISCARD/ : { *(.comment) *(.note*) }
}
