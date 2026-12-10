/* linker.ld : mapa de memoria del programa (Lab 4)
 * La RAM del SoC (Memory.v) tiene 8192 palabras de 32 bits = 32 KB, empezando en 0x0000_0000.
 */
ENTRY(_start)

MEMORY
{
    RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 32K
}

SECTIONS
{
    .text : {
        KEEP(*(.text.init))
        *(.text*)
    } > RAM

    .rodata : { *(.rodata*) } > RAM
    .data   : { *(.data*) }   > RAM
    .bss    : { *(.bss*) *(COMMON) } > RAM
}
