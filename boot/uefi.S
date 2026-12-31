// Boots BloodOS through UEFI firmware, which is how Parallels and real computers start. The
// firmware loads this program, with the kernel inside it, and calls efi_main. It notes what only
// the firmware knows, tells the firmware to let go of the machine, puts the kernel where it expects
// to be, and jumps to it. start.S explains the assembly basics.
//
// Firmware functions are called through tables of addresses. The offsets below come from the UEFI
// specification.

#define SYSTEM_CONSOLE       64
#define SYSTEM_RUNTIME       88
#define SYSTEM_SERVICES      96
#define SYSTEM_TABLE_COUNT   104
#define SYSTEM_TABLES        112
#define CONSOLE_PRINT        8
#define GET_TIME             24
#define ALLOCATE_PAGES       40
#define GET_MEMORY_MAP       56
#define EXIT_BOOT_SERVICES   232
#define LOCATE_PROTOCOL      320

#define KERNEL_ADDRESS       0x40080000
#define RAM_END              0x50000000
#define MEMORY_MAP_SIZE      0x10000

.text
.global efi_main
efi_main:                           // x0: this program's handle, x1: the system table
    stp     x29, x30, [sp, #-16]!
    mov     x29, sp
    sub     sp, sp, #64
    mov     x19, x0
    mov     x20, x1
    ldr     x21, [x20, #SYSTEM_SERVICES]
    adrp    x22, boot_info
    add     x22, x22, :lo12:boot_info

    // Ask for the screen. Not having one is fine.
    adrp    x0, screen_id
    add     x0, x0, :lo12:screen_id
    mov     x1, #0
    mov     x2, sp
    ldr     x8, [x21, #LOCATE_PROTOCOL]
    blr     x8
    cbnz    x0, 1f
    ldr     x0, [sp]
    ldr     x0, [x0, #24]           // the current mode
    ldr     x1, [x0, #8]            // its details
    ldr     x2, [x0, #24]           // the address of its pixels; 0 if they can't be reached directly
    ldp     w3, w4, [x1, #4]        // width and height
    ldr     w5, [x1, #32]           // pixels from one line to the next
    stp     x2, x3, [x22]
    stp     x4, x5, [x22, #16]
1:
    // Ask what time it is, and note what our own clock says at that moment.
    ldr     x0, [x20, #SYSTEM_RUNTIME]
    ldr     x8, [x0, #GET_TIME]
    mov     x0, sp                  // where to put it
    mov     x1, #0                  // no need to say how exact it is
    blr     x8
    mrs     x2, cntvct_el0
    cbnz    x0, 1f                  // no clock is fine too
    ldp     x0, x1, [sp]
    stp     x0, x1, [x22, #40]
    str     x2, [x22, #56]
1:
    // Find the ACPI tables, which describe the hardware.
    ldr     x0, [x20, #SYSTEM_TABLE_COUNT]
    ldr     x1, [x20, #SYSTEM_TABLES]
    adrp    x2, acpi_id
    add     x2, x2, :lo12:acpi_id
    ldp     x2, x3, [x2]
2:  cbz     x0, 3f
    ldp     x4, x5, [x1]
    ldr     x6, [x1, #16]
    add     x1, x1, #24
    sub     x0, x0, #1
    cmp     x4, x2
    ccmp    x5, x3, #0, eq
    b.ne    2b
    str     x6, [x22, #32]
3:
    // Reserve the kernel's place, as memory that may hold code.
    adrp    x23, kernel
    add     x23, x23, :lo12:kernel
    ldr     x24, [x23, #8]          // how much memory it needs (start.S puts that there)
    ldr     x0, =KERNEL_ADDRESS
    str     x0, [sp]
    mov     x0, #2                  // at exactly this address
    mov     x1, #1                  // for a loaded program's code
    add     x2, x24, #4095
    lsr     x2, x2, #12             // in pages
    mov     x3, sp
    ldr     x8, [x21, #ALLOCATE_PAGES]
    blr     x8
    cbnz    x0, no_room

    // Get the memory map. The firmware only lets go if we show we've seen the latest one, so if
    // that fails, get it again.
    mov     x25, #5
4:  mov     x0, #MEMORY_MAP_SIZE
    str     x0, [sp]
    mov     x0, sp                  // its size
    adrp    x1, memory_map
    add     x1, x1, :lo12:memory_map
    add     x2, sp, #8              // which version it is
    add     x3, sp, #16             // the size of each entry
    add     x4, sp, #24
    ldr     x8, [x21, #GET_MEMORY_MAP]
    blr     x8
    cbnz    x0, no_room

    // The kernel uses everything up to RAM_END, so check the firmware isn't keeping any of it.
    // Kinds 1 to 4 and 7 are free once it lets go.
    adrp    x0, memory_map
    add     x0, x0, :lo12:memory_map
    ldr     x1, [sp]
    add     x1, x0, x1              // the end of the map
    ldr     x2, [sp, #16]
    ldr     x9, =KERNEL_ADDRESS
    ldr     x10, =RAM_END
5:  cmp     x0, x1
    b.hs    6f
    ldr     w3, [x0]                // its kind
    ldr     x4, [x0, #8]            // where it starts
    ldr     x5, [x0, #24]           // its size in pages
    add     x5, x4, x5, lsl #12
    add     x0, x0, x2
    cmp     x4, x10
    b.hs    5b
    cmp     x5, x9
    b.ls    5b
    mov     w6, #0x9e               // bits 1 to 4 and 7
    lsr     w6, w6, w3
    cmp     w3, #8
    b.hs    no_room
    tbz     w6, #0, no_room
    b       5b
6:
    mov     x0, x19
    ldr     x1, [sp, #8]
    ldr     x8, [x21, #EXIT_BOOT_SERVICES]
    blr     x8
    cbz     x0, 7f
    subs    x25, x25, #1
    b.ne    4b
    b       no_room

    // The machine is ours. Copy the kernel into place, and make sure it has reached memory itself,
    // not just this core's cache, because instructions are fetched separately.
7:  msr     daifset, #15
    ldr     x0, =KERNEL_ADDRESS
    mov     x1, x23
    adrp    x2, kernel_end
    add     x2, x2, :lo12:kernel_end
8:  ldp     x3, x4, [x1], #16
    stp     x3, x4, [x0]
    dc      cvac, x0
    add     x0, x0, #16
    cmp     x1, x2
    b.lo    8b
    dsb     ish
    ic      iallu
    dsb     ish
    isb
    mov     x0, x22
    ldr     x8, =KERNEL_ADDRESS + 4 // the second instruction is the way in from here
    br      x8

no_room:
    ldr     x0, [x20, #SYSTEM_CONSOLE]
    adrp    x1, no_room_text
    add     x1, x1, :lo12:no_room_text
    ldr     x8, [x0, #CONSOLE_PRINT]
    blr     x8
9:  wfi
    b       9b

.data
.balign 8
screen_id:      .long 0x9042a9de
                .short 0x23dc, 0x4a38
                .byte 0x96, 0xfb, 0x7a, 0xde, 0xd0, 0x80, 0x51, 0x6a
acpi_id:        .long 0x8868e871
                .short 0xe4f1, 0x11d3
                .byte 0xbc, 0x22, 0x00, 0x80, 0xc7, 0x3c, 0x88, 0x81
no_room_text:   .short 'B','l','o','o','d','O','S',':',' ','t','h','e',' ','m','e','m','o','r','y',' ','i','t',' ','n','e','e','d','s',' ','i','s',' ','t','a','k','e','n',13,10,0

// What the kernel is told: see kernel/hardware/machine.blood.
.balign 8
boot_info:      .skip 64

.balign 4096
kernel:         .incbin "bloodos.bin"
.balign 16
kernel_end:

.bss
.balign 16
memory_map:     .skip MEMORY_MAP_SIZE
