/* Where a program goes in its own memory. The kernel is far below, where no program can reach. */
ENTRY(_start)
PHDRS { code PT_LOAD FLAGS(5); constants PT_LOAD FLAGS(4); variables PT_LOAD FLAGS(6); thread_locals PT_TLS FLAGS(4); }
SECTIONS {
  . = 0x4000000000;
  .text : { *(.text.start) *(.text .text.*) } :code
  . = ALIGN(4096);
  .rodata : { *(.rodata .rodata.*) } :constants
  . = ALIGN(4096);
  .data : { *(.data .data.*) *(.got .got.*) } :variables
  .tdata : ALIGN(64) { thread_locals_start = .; *(.tdata .tdata.*) } :variables :thread_locals
  .tbss : { *(.tbss .tbss.*) } :variables :thread_locals
  .bss ALIGN(ADDR(.tbss) + SIZEOF(.tbss), 64) : { *(.bss .bss.*) *(COMMON) } :variables
  /DISCARD/ : { *(.eh_frame*) *(.comment) *(.note*) *(.init_array*) }
}

/* Blood's runtime expects a C library. It only gets this far when a program fails a safety check, so end it there. */
PROVIDE(dprintf = program_failed);
PROVIDE(snprintf = program_failed);
PROVIDE(write = program_failed);
PROVIDE(syscall = program_failed);
PROVIDE(_exit = program_failed);
PROVIDE(_longjmp = program_failed);
PROVIDE(malloc = program_failed);
PROVIDE(calloc = program_failed);
PROVIDE(realloc = program_failed);
PROVIDE(free = program_failed);
PROVIDE(mmap = program_failed);
PROVIDE(munmap = program_failed);
PROVIDE(__errno_location = program_failed);
PROVIDE(open = program_failed);
PROVIDE(read = program_failed);
PROVIDE(close = program_failed);
PROVIDE(getauxval = program_failed);
PROVIDE(fstat = program_failed);
