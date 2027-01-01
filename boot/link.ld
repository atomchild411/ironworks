/* Where everything goes in memory. RAM starts at 0x40000000 on QEMU's `virt` machine. */
ENTRY(_start)

SECTIONS {
  . = 0x40200000; /* below this, QEMU leaves its description of the machine */
  __kernel_start = .;

  /* Code, with the startup code first */
  .text : { KEEP(*(.text.boot)) *(.text .text.*) }

  /* Constants */
  .rodata : { *(.rodata .rodata.*) }

  /* Setup functions, run by kernel/start.blood */
  .init_array : {
    __init_start = .;
    KEEP(*(SORT(.init_array.*))) KEEP(*(.init_array))
    __init_end = .;
  }

  /* Variables with starting values */
  .data : ALIGN(16) { *(.data .data.*) *(.got .got.*) }

  /* Thread-local variables: starting values, then ones that start at zero */
  .tdata : ALIGN(64) { __tdata_start = .; *(.tdata .tdata.*) __tdata_end = .; }
  .tbss : { *(.tbss .tbss.*) }

  __tls_end = ADDR(.tbss) + SIZEOF(.tbss);

  /* Variables that start at zero */
  __bss_start = ALIGN(64);
  .bss : ALIGN(64) { *(.bss .bss.*) *(COMMON) }

  /* 64 KiB for the first thread's own copy of its thread-local variables */
  . = ALIGN(4096);
  __tls_base = .;
  . += 0x10000;

  /* 1 MiB of stack, whose first page is blocked to catch overflows. The heap starts where it ends (see kernel/memory/heap.blood). */
  . = ALIGN(4096);
  __stack_end = .;
  . += 0x100000;
  __stack_top = .;

  /DISCARD/ : { *(.eh_frame*) *(.comment) *(.note*) }
}

/* C library names that Blood's runtime uses, and what answers them. Blood reserves these names,
   so the functions in kernel/ have a k_ in front. */
malloc = k_malloc;
free = k_free;
calloc = k_calloc;
realloc = k_realloc;
posix_memalign = k_posix_memalign;
mmap = k_mmap;
munmap = k_munmap;
memchr = k_memchr;
write = k_write;
_exit = k_exit;
__errno_location = k_errno_location;
getauxval = k_getauxval;
getpagesize = k_page_size;
pthread_key_create = k_key_create;

/* There are no files or system calls */
open = k_no_file;
fstat = k_no_file;
syscall = k_not_supported;
uname = k_not_supported;

/* Threads */
pthread_self = k_this_thread;
sched_yield = k_yield;
nanosleep = k_nanosleep;

/* One process */
getpid = k_one;

/* Nothing to do */
mprotect = k_zero;
madvise = k_zero;
read = k_zero;
close = k_zero;
fcntl = k_zero;
atexit = k_zero;
getppid = k_zero;
pthread_atfork = k_zero;
pthread_setspecific = k_zero;
dlsym = k_zero;
dlerror = k_zero;
