/* Where a program goes in its own memory. The kernel is far below, where no program can reach. */
ENTRY(_start)
PHDRS { code PT_LOAD FLAGS(5); constants PT_LOAD FLAGS(4); variables PT_LOAD FLAGS(6); thread_locals PT_TLS FLAGS(4); }
SECTIONS {
  . = 0x4000000000;
  .text : { *(.text.start) *(.text .text.*) } :code
  . = ALIGN(4096);
  .rodata : { *(.rodata .rodata.*) } :constants
  .init_array : { __init_array_start = .; KEEP(*(SORT(.init_array.*))) KEEP(*(.init_array)) __init_array_end = .; } :constants
  . = ALIGN(4096);
  .data : { *(.data .data.*) *(.got .got.*) . = ALIGN(64); . += 64; } :variables /* the last 64 bytes are the first thread's: see start.S */
  .tdata : ALIGN(64) { thread_locals_start = .; *(.tdata .tdata.*) } :variables :thread_locals
  .tbss : { *(.tbss .tbss.*) } :variables :thread_locals
  .bss ALIGN(ADDR(.tbss) + SIZEOF(.tbss), 64) : { *(.bss .bss.*) *(COMMON) . = ALIGN(64); locals_start_values = .; . += SIZEOF(.tdata); } :variables
  /DISCARD/ : { *(.eh_frame*) *(.comment) *(.note*) }
}
thread_locals_filled = SIZEOF(.tdata);
thread_locals_size = 64 + ADDR(.tbss) + SIZEOF(.tbss) - ADDR(.tdata);

/* Blood's runtime expects a C library. These are its names for the functions in runtime/. */
malloc = program_malloc;
free = program_free;
calloc = program_calloc;
realloc = program_realloc;
posix_memalign = program_posix_memalign;
mmap = program_mmap;
munmap = program_munmap;
memchr = program_memchr;
write = program_write;
read = program_read;
_exit = program_exit;
atexit = program_at_exit;
__errno_location = program_errno_location;
getauxval = program_getauxval;
getpagesize = program_page_size;
sysconf = program_sysconf;
sched_getaffinity = program_cores;
clock_gettime = program_clock;
nanosleep = program_nanosleep;
sched_yield = program_yield;
syscall = program_linux_call;
pthread_create = program_thread_create;
pthread_join = program_thread_join;
pthread_detach = program_thread_detach;
pthread_self = program_thread_self;
pthread_attr_init = program_thread_settings;
pthread_attr_setstacksize = program_thread_stack_size;
pthread_key_create = program_key_create;
pthread_setspecific = program_set_key;

/* Files go through handles, not these. */
open = program_no_file;
fstat = program_no_file;
close = program_no_file;

/* Things that BloodOS doesn't have. */
epoll_ctl = program_not_supported;
eventfd = program_not_supported;
fcntl = program_not_supported;
madvise = program_not_supported;
uname = program_not_supported;
getrlimit = program_not_supported;
pthread_getcpuclockid = program_not_supported;

/* These have nothing to do here. */
mprotect = program_zero;
pthread_attr_destroy = program_zero;
pthread_attr_setguardsize = program_zero;
pthread_atfork = program_zero;
dlsym = program_zero;
dlerror = program_zero;
getppid = program_zero;
fflush = program_zero;
getpid = program_one;
