// The parts of Ironworks that Blood can't express: single CPU instructions, functions that take any
// number of arguments, and space for the kernel's variables. start.S explains the basics.

// ---- Reading and writing memory ----
// x0 is the address. w1 is the low half of x1.

.text
.global cpu_load8, cpu_load16, cpu_load32, cpu_load64
.global cpu_store8, cpu_store16, cpu_store32, cpu_store64
cpu_load8:
    ldrb    w0, [x0]
    ret
cpu_load16:
    ldrh    w0, [x0]
    ret
cpu_load32:
    ldr     w0, [x0]
    ret
cpu_load64:
    ldr     x0, [x0]
    ret
cpu_store8:
    strb    w1, [x0]
    ret
cpu_store16:
    strh    w1, [x0]
    ret
cpu_store32:
    str     w1, [x0]
    ret
cpu_store64:
    str     x1, [x0]
    ret

// Makes sure other cores and devices see everything written so far before anything after this, and
// that nothing after it is read early.
.global cpu_finish_writes
cpu_finish_writes:
    dsb     sy
    ret


// ---- CPU control ----

// cpu_start_mmu(table, memory_types, settings): see kernel/memory/mmu.blood. The settings are also
// kept for the other cores, which start with virtual memory off. A core in that state doesn't use
// the caches, so dc cvac sends the settings on to memory itself.
.global cpu_start_mmu, cpu_join_mmu
cpu_start_mmu:
    ldr     x3, =mmu_settings
    stp     x0, x1, [x3]
    str     x2, [x3, #16]
    dc      cvac, x3
    dsb     ish

// Sets up virtual memory with the settings from above. It uses no memory other than those, because
// what a core sees there differs while virtual memory is off.
cpu_join_mmu:
    ldr     x3, =mmu_settings
    ldp     x0, x1, [x3]
    ldr     x2, [x3, #16]
    mrs     x3, sctlr_el1
    bic     x4, x3, #1              // UEFI firmware leaves it on, with other tables
    msr     sctlr_el1, x4
    isb
    msr     mair_el1, x1
    msr     tcr_el1, x2
    msr     ttbr0_el1, x0
    dsb     ish                     // finish those writes...
    tlbi    vmalle1                 // ...and forget any old translations and instructions
    ic      iallu
    dsb     ish
    isb
    orr     x3, x3, #(1 << 0)       // virtual memory on
    orr     x3, x3, #(1 << 2)       // data cache on
    orr     x3, x3, #(1 << 12)      // instruction cache on
    bic     x3, x3, #(1 << 1)       // allow unaligned reads and writes
    bic     x3, x3, #(1 << 19)      // allow running code from memory that can be written
    bic     x3, x3, #(1 << 9)       // programs can't block interrupts...
    bic     x3, x3, #(1 << 26)      // ...or work on the caches,
    orr     x3, x3, #(1 << 14)      // but can clear memory quickly
    orr     x3, x3, #(1 << 15)      // and ask how big a cache line is
    msr     cntkctl_el1, xzr        // they can't use the timer, which is what lets us interrupt them
    mrs     x4, id_aa64dfr0_el1
    ubfx    x4, x4, #8, #4          // does this CPU have performance counters?
    cbz     x4, 1f
    cmp     x4, #15
    b.eq    1f
    msr     pmuserenr_el0, xzr      // those aren't for programs either
1:
    msr     sctlr_el1, x3
    isb
    ret

// cpu_use_tables(tables): switches to other page tables. They all have the kernel at the same addresses.
.global cpu_use_tables, cpu_forget_tables, cpu_finish_code
cpu_use_tables:
    mrs     x1, ttbr0_el1
    cmp     x0, x1
    b.eq    1f
    msr     ttbr0_el1, x0
    isb
1:  ret

// cpu_forget_tables(tables): makes every core forget what it remembers from these, by their number.
cpu_forget_tables:
    and     x0, x0, #0xffff000000000000
    dsb     ishst
    tlbi    aside1is, x0
    dsb     ish
    isb
    ret

// cpu_finish_code(address, size): the CPU fetches instructions through a cache of their own. After copying code
// somewhere, send it on to where that cache looks, and empty that cache.
cpu_finish_code:
    add     x1, x0, x1
1:  dc      cvau, x0
    add     x0, x0, #16             // no cache line is smaller
    cmp     x0, x1
    b.lo    1b
    dsb     ish
    ic      ialluis
    dsb     ish
    isb
    ret

// ---- Cores and locks ----

// The address of this core's own block of data.
.global cpu_this_core
cpu_this_core:
    mrs     x0, tpidr_el1
    ret

// What the hardware calls this core.
.global cpu_core_id
cpu_core_id:
    mrs     x0, mpidr_el1
    and     x0, x0, #0xffffffffff
    and     x0, x0, #0xffffffff00ffffff
    ret

// The running thread's record is kept in sp_el0, a register the kernel has no other use for.
.global cpu_this_thread, cpu_set_this_thread
cpu_this_thread:
    mrs     x0, sp_el0
    ret
cpu_set_this_thread:
    msr     sp_el0, x0
    ret

// cpu_request(request, value): asks the scheduler for something. svc causes an exception, so this
// arrives in start.S just as an interrupt does.
.global cpu_request
cpu_request:
    svc     #0
    ret

// Returns whether interrupts were blocked before, for cpu_restore_interrupts to put back.
.global cpu_block_interrupts, cpu_restore_interrupts
cpu_block_interrupts:
    mrs     x0, daif
    msr     daifset, #2
    ret
cpu_restore_interrupts:
    msr     daif, x0
    ret

// cpu_lock(lock): blocks interrupts on this core, then waits until no other core holds the lock.
// Returns whether interrupts were blocked before, for cpu_unlock to put back.
.global cpu_lock, cpu_unlock
cpu_lock:
    mrs     x3, daif
    msr     daifset, #2             // block interrupts
1:  ldaxr   w1, [x0]                // read the lock, and watch it for changes
    cbz     w1, 2f
    wfe                             // held: sleep until it changes, then look again
    b       1b
2:  mov     w1, #1
    stxr    w2, w1, [x0]            // take it, which fails if another core got in first
    cbnz    w2, 1b
    mov     x0, x3
    ret

// cpu_unlock(lock, interrupts)
cpu_unlock:
    stlr    wzr, [x0]               // other cores see our changes before they see it's free
    msr     daif, x1
    ret


// ---- Clock and interrupts ----

// The CPU's clock counts up at a fixed speed. cpu_clock reads it, cpu_clock_speed says how many
// counts make a second, and cpu_set_alarm(time) asks for an interrupt when it reaches `time`.
// cpu_cycles reads a counter of the CPU's own steps, which is much finer but changes speed. It's 0 if there is none.
.global cpu_clock, cpu_clock_speed, cpu_set_alarm, cpu_cycles
cpu_clock:
    isb                             // don't read it early
    mrs     x0, cntvct_el0
    ret
cpu_cycles:
    mrs     x0, id_aa64dfr0_el1
    ubfx    x0, x0, #8, #4          // which kind of counters it has: 0 is none, and so is 15
    cbz     x0, 1f
    cmp     x0, #15
    b.eq    1f
    mrs     x0, pmcr_el0
    orr     x0, x0, #1              // counters are on
    msr     pmcr_el0, x0
    mov     x0, #0x80000000         // and so is this one
    msr     pmcntenset_el0, x0
    isb
    mrs     x0, pmccntr_el0
    ret
1:  mov     x0, #0
    ret
cpu_clock_speed:
    mrs     x0, cntfrq_el0
    ret
cpu_set_alarm:
    msr     cntv_cval_el0, x0
    mov     x1, #1
    msr     cntv_ctl_el0, x1        // alarm on
    isb
    ret

.global cpu_allow_interrupts, cpu_wait_for_interrupt
cpu_allow_interrupts:
    msr     daifclr, #2             // they are blocked at startup
    ret
cpu_wait_for_interrupt:
    wfi                             // sleep until one arrives
    ret

// cpu_set_page_entry(entry, page, value): changes a page table entry. The CPU requires emptying it and
// making every core forget what it said about that page, before giving it a new value.
.global cpu_set_page_entry
cpu_set_page_entry:
    str     xzr, [x0]
    dsb     ishst
    tlbi    vaae1is, x1
    dsb     ish
    str     x2, [x0]
    dsb     ish
    isb
    ret

// Asks the machine to switch itself off, with a standard ARM request (PSCI SYSTEM_OFF).
.global cpu_power_off
cpu_power_off:
    ldr     w0, =0x84000008
    bl      cpu_firmware
1:  wfi                             // not reached
    b       1b

// cpu_firmware(request, a, b, c): asks the machine's firmware for something, and returns its answer.
.global cpu_firmware
cpu_firmware:
    ldr     x9, =cpu_machine
    ldr     x9, [x9, #48]           // FIRMWARE_CALL
    cbnz    x9, 1f
    hvc     #0
    ret
1:  smc     #0
    ret

// The interrupt controller's registers in the CPU, for version 3. See kernel/hardware/interrupts.blood.
.global cpu_start_interrupt_registers, cpu_take_interrupt, cpu_finish_interrupt, cpu_interrupt_other_cores
cpu_start_interrupt_registers:
    mrs     x0, icc_sre_el1
    orr     x0, x0, #1              // use registers, not memory
    msr     icc_sre_el1, x0
    isb
    mov     x0, #0xff
    msr     icc_pmr_el1, x0         // let every priority through
    msr     icc_ctlr_el1, xzr
    mov     x0, #1
    msr     icc_igrpen1_el1, x0     // on
    isb
    ret
cpu_take_interrupt:
    mrs     x0, icc_iar1_el1
    dsb     sy
    ret
cpu_finish_interrupt:
    msr     icc_eoir1_el1, x0
    isb
    ret
cpu_interrupt_other_cores:
    dsb     ishst                   // let them see our changes first
    mov     x0, #(1 << 40)          // interrupt 0, to all but this core
    msr     icc_sgi1r_el1, x0
    isb
    ret

// cpu_call(function, argument): calls the function at an address.
.global cpu_call
cpu_call:
    mov     x2, x0
    mov     x0, x1
    br      x2


// ---- printf ----
//
// snprintf and dprintf take any number of arguments, which a Blood function can't. The first eight
// arrive in x0-x7 and the rest on the stack. Saving x0-x7 just below those puts all of them in one
// row in memory, 8 bytes each, and Blood gets the address of the first one to print.

.macro save_arguments
    stp     x6, x7, [sp, #-16]!
    stp     x4, x5, [sp, #-16]!
    stp     x2, x3, [sp, #-16]!
    stp     x0, x1, [sp, #-16]!
    stp     x29, x30, [sp, #-16]!
    mov     x29, sp
.endm

.macro return_to_caller
    mov     sp, x29
    ldp     x29, x30, [sp], #16
    add     sp, sp, #64
    ret
.endm

// int snprintf(out, capacity, format, ...)
.global snprintf
snprintf:
    save_arguments
    add     x3, x29, #(16 + 3 * 8)  // the 4th argument is the first to print
    bl      k_snprintf
    return_to_caller

// int dprintf(file, format, ...)
.global dprintf
dprintf:
    save_arguments
    mov     x2, x1                  // the format
    add     x3, x29, #(16 + 2 * 8)  // the 3rd argument is the first to print
    sub     sp, sp, #1024           // scratch space for the text
    mov     x0, sp
    mov     x1, #1024
    bl      k_dprintf
    return_to_caller


// ---- The kernel's variables ----

.bss
.balign 4096
.global cpu_page_table, cpu_memory_areas, cpu_stack_room, cpu_free_blocks, cpu_free_areas, cpu_heap_lock, cpu_console_lock, cpu_scheduler_lock, cpu_keys_lock
.global cpu_first_core, cpu_first_thread
cpu_page_table: .skip 4096 * 65     // 1 first-level table, 63 second-level, 1 third-level: see kernel/memory/mmu.blood
cpu_memory_areas: .skip 64 * 24     // the machine's free memory: see kernel/memory/map.blood
cpu_stack_room: .skip 16            // where the next stack goes: see take_for_stack in kernel/memory/heap.blood

cpu_free_blocks: .skip 8 * 64       // for each block size, the first free block; 0 if none
cpu_free_areas:  .skip 24           // the first area that munmap gave back, or 0 if none, then how much memory is free, then the
                                    // first pool with a free piece: see kernel/memory/pieces.blood

// Locks: 1 while held. Each has 64 bytes to itself, the unit that cores pass between them, so
// using one doesn't slow down the other.
.balign 64
cpu_heap_lock:      .skip 64
cpu_console_lock:   .skip 64
cpu_scheduler_lock: .skip 64
cpu_keys_lock:      .skip 64

// The disks. kernel/hardware/disks/disks.blood says what's in it.
.global cpu_disks, cpu_disks_lock
cpu_disks:          .skip 64
cpu_disks_lock:     .skip 64

// Which numbers programs have. The CPU tells their memory apart by these: see kernel/programs/program_memory.blood.
.global cpu_program_numbers
cpu_program_numbers: .skip 2056

// The disk with files. kernel/files/fat32.blood says what's in it.
.global cpu_files
cpu_files:          .skip 192

// Whether tracing is on: see kernel/trace/probes.blood.
.global cpu_trace
cpu_trace:          .skip 64

// How much the disks and the network did since it started, and the lock for that: see count_activity in kernel/trace/probes.blood.
.balign 64
.global cpu_activity
cpu_activity:       .skip 128

// The desktop, then the terminals. See desktop.blood and terminal.blood in kernel/windows.
.global cpu_screen
cpu_screen:         .skip 552 + 16 * 47104
.balign 64
mmu_settings:       .skip 64

// For reporting a crash, when the thread's own stack may be the problem.
.balign 16
.global cpu_emergency_stack
                  .skip 4096
cpu_emergency_stack:

// The first core's own data. kernel/hardware/cpu.blood says what's in it.
cpu_first_core:     .skip 64

// The first thread's record. kernel/threads/thread.blood says what's in it.
cpu_first_thread:   .skip 128

// What hardware there is: see kernel/hardware/machine.blood. These are for QEMU's `virt` machine.
.data
.balign 8
.global cpu_machine
cpu_machine:
    .quad 0x09000000, 33            // serial port and its interrupt
    .quad 2, 0x08000000, 0x08010000, 0  // interrupt controller
    .quad 0                         // call the firmware with hvc
    .quad 0, 0, 0, 0                // no screen
    .quad 0, 0, 0                   // no PCI, keyboards or mice
    .quad 0, 0, 0                   // no graphics card
    .quad 0                         // no network card
    .quad 0x09010000                // the clock that keeps the date
    .quad 0, 0, 0                   // what the firmware says about the date
    .quad 0, 0, 0, 0                // the date isn't known
    .quad 1440 + ZONE_MINUTES       // the time zone, which run.sh fills in
    .quad 0, 0, 0                   // no map of memory from firmware
    .quad 0                         // no list of cores
    .quad 1                         // how many cores are running
    .quad 0                         // the first set of pictures on the graphics card
    .quad 0                         // no random numbers yet
    .quad 0                         // no programs' connections yet
    .quad 0                         // no windows that programs draw in yet
    .quad 0                         // no older rows of terminals yet
    .quad 0                         // nobody has logged in yet
    .quad 0                         // the wallpapers' shapes aren't ready yet
    .quad 0                         // no sound controller yet

// The list of environment variables: empty.
.balign 8
.global environ
environ:        .quad no_variables
no_variables:   .quad 0

// The letters for the screen. See kernel/hardware/font.blood.
.section .rodata
.balign 64
.global cpu_font
cpu_font:           .incbin "kernel/hardware/font.bin"
