ENTRY(_start)
MEMORY { BRAM (rwx) : ORIGIN = 0, LENGTH = 32K }
SECTIONS {
    .text : { KEEP(*(.text.startup)) *(.text .text.*) *(.rodata .rodata.* .srodata .srodata.*) } > BRAM
    .data : { . = ALIGN(4); *(.data .data.* .sdata .sdata.*) } > BRAM
    .bss (NOLOAD) : { . = ALIGN(4); __bss_start = .; *(.bss .bss.* .sbss .sbss.* COMMON); . = ALIGN(4); __bss_end = .; } > BRAM
    _stack_top = ORIGIN(BRAM) + LENGTH(BRAM);
    ASSERT(__bss_end <= _stack_top - 2048, "Firmware/datos exceden BRAM con pila de 2 KiB")
}
