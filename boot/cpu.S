// The parts of BloodOS that Blood can't express: single CPU instructions, functions that take any
// number of arguments, and space for the kernel's variables. start.S explains the basics.

// ---- Reading and writing memory ----
// x0 is the address. w1 is the low half of x1.

.text
.global cpu_load8, cpu_load32, cpu_load64, cpu_store8, cpu_store32, cpu_store64
cpu_load8:
    ldrb    w0, [x0]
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
cpu_store32:
    str     w1, [x0]
    ret
cpu_store64:
    str     x1, [x0]
    ret


// ---- CPU control ----

// cpu_start_mmu(table, memory_types, settings): see kernel/memory/mmu.blood.
.global cpu_start_mmu
cpu_start_mmu:
    msr     mair_el1, x1
    msr     tcr_el1, x2
    msr     ttbr0_el1, x0
    dsb     ish                     // finish those writes...
    tlbi    vmalle1                 // ...and forget any old translations
    dsb     ish
    isb
    mrs     x3, sctlr_el1
    orr     x3, x3, #(1 << 0)       // virtual memory on
    orr     x3, x3, #(1 << 2)       // data cache on
    orr     x3, x3, #(1 << 12)      // instruction cache on
    bic     x3, x3, #(1 << 1)       // allow unaligned reads and writes
    msr     sctlr_el1, x3
    isb
    ret

// ---- Cores and locks ----

// The address of this core's own block of data.
.global cpu_this_core
cpu_this_core:
    mrs     x0, tpidr_el1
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
.global cpu_clock, cpu_clock_speed, cpu_set_alarm
cpu_clock:
    isb                             // don't read it early
    mrs     x0, cntvct_el0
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

// cpu_clear_page_entry(entry, page): empties a page table entry, and makes every core forget what it
// said about that page.
.global cpu_clear_page_entry
cpu_clear_page_entry:
    str     xzr, [x0]
    dsb     ishst
    tlbi    vaae1is, x1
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
    hvc     #0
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
.global cpu_page_table, cpu_next_free, cpu_free_blocks, cpu_heap_lock, cpu_console_lock, cpu_scheduler_lock, cpu_keys_lock, cpu_keys
.global cpu_first_core, cpu_first_thread
cpu_page_table: .skip 4096 * 130    // 1 first-level table, 1 second-level, 128 third-level
cpu_next_free:  .skip 8             // where the next heap block goes; 0 before the first

cpu_free_blocks: .skip 8 * 64       // for each block size, the first free block; 0 if none

// Locks: 1 while held. Each has 64 bytes to itself, the unit that cores pass between them, so
// using one doesn't slow down the other.
.balign 64
cpu_heap_lock:      .skip 64
cpu_console_lock:   .skip 64
cpu_scheduler_lock: .skip 64
cpu_keys_lock:      .skip 64

// Keys typed but not read yet. kernel/hardware/keyboard.blood says how it works.
cpu_keys:           .skip 16 + 1024
.balign 64

// For reporting a crash, when the thread's own stack may be the problem.
.balign 16
.global cpu_emergency_stack
                  .skip 4096
cpu_emergency_stack:

// Each core's own data, for up to 8 cores. kernel/hardware/cpu.blood says what's in it.
cpu_first_core:     .skip 64 * 8

// The first thread's record. kernel/threads/thread.blood says what's in it.
cpu_first_thread:   .skip 64

// The list of environment variables: empty.
.data
.balign 8
.global environ
environ:        .quad no_variables
no_variables:   .quad 0
