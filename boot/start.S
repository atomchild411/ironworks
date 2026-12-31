// The first code that runs. The CPU starts at _start with no stack, no memory setup and nothing
// loaded in its registers that we can rely on.
//
// A few ARM basics:
//   x0-x30       general registers. x0, x1, x2... carry a function's arguments.
//   sp           the stack pointer
//   mrs / msr    read / write one of the CPU's control registers
//   bl name      call a function
//   ..._el1      a control register for "exception level 1", where kernels run

#define FRAME 816                   // the space to save a thread: 31 general registers, 5 special ones,
                                    // then 32 of 16 bytes, then a program's stack pointer
#define FRAME_PROGRAM_STACK 800
#define CORE_THREAD 24              // see kernel/hardware/cpu.blood
#define KEPT 176                    // what run_program keeps on the stack, right above a program's frame

.section .text.boot, "ax"
.global _start
_start:
    b       start_directly          // QEMU starts here
    b       start_from_uefi         // boot/uefi.S starts here, with the address of what it noted in x0
    .quad   __stack_top - _start    // how much memory boot/uefi.S should reserve

start_from_uefi:
    mov     x19, x0

    // QEMU clears the memory for variables that start at zero, but here it's up to us.
    ldr     x1, =__bss_start
    ldr     x2, =__stack_top
1:  stp     xzr, xzr, [x1], #16
    cmp     x1, x2
    b.lo    1b
    b       start

start_directly:
    mov     x19, #0

start:
    // Give Blood a stack. It grows down from __stack_top (see link.ld).
    ldr     x0, =__stack_top
    mov     sp, x0

    // Allow floating point and SIMD instructions, which are off at startup. Compiled code uses
    // them even without any decimal numbers, to copy memory quickly.
    mrs     x1, cpacr_el1
    orr     x1, x1, #(3 << 20)
    msr     cpacr_el1, x1

    // Tell the CPU where to jump when something goes wrong.
    adr     x1, vectors
    msr     vbar_el1, x1
    isb                             // make sure the changes above have taken effect

    // Point the thread register at the space for thread-local variables, which Blood uses.
    ldr     x0, =__tls_base
    msr     tpidr_el0, x0

    // Point another register at this core's own block of data (see kernel/hardware/cpu.blood).
    ldr     x0, =cpu_first_core
    msr     tpidr_el1, x0

    // And another at the record of the thread that is running, which is the first one.
    ldr     x0, =cpu_first_thread
    msr     sp_el0, x0

    cbz     x19, 1f
    mov     x0, x19
    bl      k_find_hardware         // kernel/hardware/machine.blood
1:
    bl      k_mmu_on                // kernel/memory/mmu.blood
    bl      k_main                  // kernel/start.blood; it switches the machine off when it's done

halt:
    wfi                             // sleep until an interrupt
    b       halt


// The other cores start here, when kernel/hardware/cores.blood asks for them. x0 is the address of
// the core's own block of data. Everything else that _start did for the first core, this does for
// one more, using the memory of its idle thread.
.global core_start
core_start:
    mov     x19, x0
    bl      cpu_join_mmu            // before touching anything the first core has written
    msr     tpidr_el1, x19
    mov     x0, x19
    ldr     x1, [x0, #16]           // CORE_IDLE_THREAD
    msr     sp_el0, x1              // that's the thread it is running
    ldr     x2, [x1]                // THREAD_STACK_POINTER: a frame at the top of its stack
    add     x2, x2, #FRAME          // its stack starts, and its thread-local variables are, here
    mov     sp, x2
    msr     tpidr_el0, x2

    mrs     x1, cpacr_el1           // allow floating point and SIMD
    orr     x1, x1, #(3 << 20)
    msr     cpacr_el1, x1
    adr     x1, vectors
    msr     vbar_el1, x1
    isb
    bl      k_core_main             // kernel/hardware/cores.blood
    b       halt


// The exception table. The CPU requires exactly 16 entries, 128 bytes apart, with the table
// aligned to 2048 bytes. Each entry is for a different kind of event. Entry 4 is for
// errors and requests made by the kernel itself, and entry 5 is for interrupts that arrive while it
// is running. Entries 8 and 9 are the same for programs, which run outside the kernel. BloodOS treats
// all the others as fatal errors.
.balign 2048
vectors:
.rept 4
    .balign 128
    b       fault
.endr
    .balign 128
    b       request_or_fault
    .balign 128
    b       interrupt
.rept 2
    .balign 128
    b       fault
.endr
    .balign 128
    b       program_event
    .balign 128
    b       program_interrupt
.rept 6
    .balign 128
    b       fault_in_program
.endr


// Saves everything but x0 and x1 in a frame, which sp already points to.
.macro save_registers
    stp     x2, x3, [sp, #16]
    stp     x4, x5, [sp, #32]
    stp     x6, x7, [sp, #48]
    stp     x8, x9, [sp, #64]
    stp     x10, x11, [sp, #80]
    stp     x12, x13, [sp, #96]
    stp     x14, x15, [sp, #112]
    stp     x16, x17, [sp, #128]
    stp     x18, x19, [sp, #144]
    stp     x20, x21, [sp, #160]
    stp     x22, x23, [sp, #176]
    stp     x24, x25, [sp, #192]
    stp     x26, x27, [sp, #208]
    stp     x28, x29, [sp, #224]
    mrs     x0, elr_el1             // where to carry on from
    mrs     x2, spsr_el1            // comparison results and other CPU state
    mrs     x3, fpsr                // floating point state
    mrs     x4, fpcr
    mrs     x5, tpidr_el0           // this thread's thread-local variables
    stp     x30, x0, [sp, #240]
    stp     x2, x3, [sp, #256]
    stp     x4, x5, [sp, #272]
    add     x4, sp, #288
    // The 32 floating point and SIMD registers. st1 stores four at once and moves x4 along.
    st1     {v0.2d-v3.2d}, [x4], #64
    st1     {v4.2d-v7.2d}, [x4], #64
    st1     {v8.2d-v11.2d}, [x4], #64
    st1     {v12.2d-v15.2d}, [x4], #64
    st1     {v16.2d-v19.2d}, [x4], #64
    st1     {v20.2d-v23.2d}, [x4], #64
    st1     {v24.2d-v27.2d}, [x4], #64
    st1     {v28.2d-v31.2d}, [x4]
.endm

// Programs can change registers that the kernel relies on, so give those the kernel's values again. The
// program's own are in the frame by now.
.macro back_to_kernel
    mrs     x0, sp_el0              // the program's stack pointer. In the kernel it's the running thread
    str     x0, [sp, #FRAME_PROGRAM_STACK]
    mrs     x0, tpidr_el1
    ldr     x0, [x0, #CORE_THREAD]
    msr     sp_el0, x0
    ldr     x0, [sp, #FRAME]        // run_program put the kernel's thread-local variables here
    msr     tpidr_el0, x0
    msr     fpcr, xzr
.endm

// An interrupt can arrive between any two instructions, and the code it interrupts must never
// notice. So save every register on the thread's stack, let Blood handle it, then put them all back
// and carry on. If Blood answers with a different thread's stack, it's that thread that carries on,
// from wherever it was interrupted: that is all a thread switch is.
request_or_fault:
    // The stack itself may be the problem, so don't touch it yet. Keep x0 in a spare CPU register.
    msr     tpidrro_el0, x0
    mrs     x0, esr_el1
    lsr     x0, x0, #26             // the kind of event...
    cmp     x0, #0x15               // ...which is 0x15 for svc, used by cpu_request
    b.ne    fault
    mrs     x0, tpidrro_el0
    msr     tpidrro_el0, xzr        // programs can read that one
    sub     sp, sp, #FRAME
    stp     x0, x1, [sp]
    mov     x1, #1                  // a request
    b       save_and_switch

interrupt:
    sub     sp, sp, #FRAME
    stp     x0, x1, [sp]
    mov     x1, #0                  // not a request

save_and_switch:
    save_registers

switch:
    mov     x0, sp
    bl      k_interrupt             // kernel/threads/scheduler.blood; x1 still says if it's a request
    mov     sp, x0                  // the stack of the thread to carry on with

    // Now that we're off the old stack, let other cores use the scheduler.
    ldr     x0, =cpu_scheduler_lock
    stlr    wzr, [x0]

// Puts back all the registers in the frame at sp, and carries on from there.
resume:
    ldr     x0, [sp, #256]
    tst     x0, #0xf                // is it a program?
    b.ne    1f
    mrs     x0, sp_el0              // note which thread this core is running, for back_to_kernel
    mrs     x1, tpidr_el1
    str     x0, [x1, #CORE_THREAD]
    ldr     x0, [sp, #FRAME_PROGRAM_STACK]
    msr     sp_el0, x0
1:
    add     x4, sp, #288
    ld1     {v0.2d-v3.2d}, [x4], #64
    ld1     {v4.2d-v7.2d}, [x4], #64
    ld1     {v8.2d-v11.2d}, [x4], #64
    ld1     {v12.2d-v15.2d}, [x4], #64
    ld1     {v16.2d-v19.2d}, [x4], #64
    ld1     {v20.2d-v23.2d}, [x4], #64
    ld1     {v24.2d-v27.2d}, [x4], #64
    ld1     {v28.2d-v31.2d}, [x4]
    ldp     x3, x4, [sp, #272]
    msr     tpidr_el0, x4
    ldp     x1, x2, [sp, #256]
    ldp     x30, x0, [sp, #240]
    msr     fpcr, x3
    msr     fpsr, x2
    msr     spsr_el1, x1
    msr     elr_el1, x0
    ldp     x28, x29, [sp, #224]
    ldp     x26, x27, [sp, #208]
    ldp     x24, x25, [sp, #192]
    ldp     x22, x23, [sp, #176]
    ldp     x20, x21, [sp, #160]
    ldp     x18, x19, [sp, #144]
    ldp     x16, x17, [sp, #128]
    ldp     x14, x15, [sp, #112]
    ldp     x12, x13, [sp, #96]
    ldp     x10, x11, [sp, #80]
    ldp     x8, x9, [sp, #64]
    ldp     x6, x7, [sp, #48]
    ldp     x4, x5, [sp, #32]
    ldp     x2, x3, [sp, #16]
    ldp     x0, x1, [sp]
    add     sp, sp, #FRAME
    eret                            // carry on with the thread

// The same for an interrupt that arrives while a program is running.
program_interrupt:
    sub     sp, sp, #FRAME
    stp     x0, x1, [sp]
    save_registers
    back_to_kernel
    mov     x1, #0                  // not a request
    b       switch

// A program asked for something, or did something it may not. kernel/programs/calls.blood handles it, on the
// same thread. By then this is ordinary kernel code, so interrupts can arrive.
program_event:
    sub     sp, sp, #FRAME
    stp     x0, x1, [sp]
    save_registers
    back_to_kernel
    mov     x0, sp
    mrs     x1, esr_el1             // the reason
    mrs     x2, far_el1             // the memory address it was using
    msr     daifclr, #2             // allow interrupts
    bl      k_program_event
    msr     daifset, #2
    b       resume

// cpu_run_program(start, stack, argument): runs a program outside the kernel, on the calling thread. It returns
// once the program has ended. Until then, whatever a function must keep for its caller waits on the stack.
.global cpu_run_program, cpu_leave_program
cpu_run_program:
    sub     sp, sp, #KEPT
    mrs     x3, tpidr_el0
    str     x3, [sp]
    stp     x19, x20, [sp, #16]
    stp     x21, x22, [sp, #32]
    stp     x23, x24, [sp, #48]
    stp     x25, x26, [sp, #64]
    stp     x27, x28, [sp, #80]
    stp     x29, x30, [sp, #96]
    stp     d8, d9, [sp, #112]
    stp     d10, d11, [sp, #128]
    stp     d12, d13, [sp, #144]
    stp     d14, d15, [sp, #160]

    // Make a frame for it with zeros in every register, so it learns nothing from what the kernel left there.
    msr     daifset, #2
    sub     sp, sp, #FRAME
    mov     x3, sp
    add     x4, sp, #FRAME
1:  stp     xzr, xzr, [x3], #16
    cmp     x3, x4
    b.lo    1b
    mov     x3, #0x340              // exception level 0, where programs run, with interrupts allowed
    str     x2, [sp]
    str     x0, [sp, #248]
    str     x3, [sp, #256]
    str     x1, [sp, #FRAME_PROGRAM_STACK]
    b       resume

// When a program ends, its thread carries on here instead: see stop_program in kernel/programs/calls.blood.
cpu_leave_program:
    ldr     x3, [sp]
    msr     tpidr_el0, x3
    msr     fpcr, xzr
    ldp     x19, x20, [sp, #16]
    ldp     x21, x22, [sp, #32]
    ldp     x23, x24, [sp, #48]
    ldp     x25, x26, [sp, #64]
    ldp     x27, x28, [sp, #80]
    ldp     x29, x30, [sp, #96]
    ldp     d8, d9, [sp, #112]
    ldp     d10, d11, [sp, #128]
    ldp     d12, d13, [sp, #144]
    ldp     d14, d15, [sp, #160]
    add     sp, sp, #KEPT
    ret

fault_in_program:
    mrs     x0, tpidr_el1
    ldr     x0, [x0, #CORE_THREAD]
    msr     sp_el0, x0

// Collect what happened and pass it to kfault in kernel/start.blood, which prints it.
fault:
    ldr     x0, =cpu_emergency_stack
    mov     sp, x0
    mrs     x0, esr_el1             // the reason
    mrs     x1, elr_el1             // the instruction that failed
    mrs     x2, far_el1             // the memory address it was using
    bl      k_fault
    b       halt


// int _setjmp(buffer) saves the current position in the program and returns 0.
//
// Blood uses this pair to get out of a function that fails a safety check. It saves only the
// registers that a function must preserve for its caller: x19-x30, sp and d8-d15.
.global _setjmp
_setjmp:
    stp     x19, x20, [x0]          // stp stores two registers at once
    stp     x21, x22, [x0, #16]
    stp     x23, x24, [x0, #32]
    stp     x25, x26, [x0, #48]
    stp     x27, x28, [x0, #64]
    stp     x29, x30, [x0, #80]     // x30 is the address to return to
    mov     x2, sp
    str     x2, [x0, #96]
    stp     d8, d9, [x0, #104]
    stp     d10, d11, [x0, #120]
    stp     d12, d13, [x0, #136]
    stp     d14, d15, [x0, #152]
    mov     w0, #0
    ret

// void _longjmp(buffer, value) jumps back to the matching _setjmp, which then returns `value`
// (or 1 if `value` is 0, so the caller can always tell the two cases apart).
.global _longjmp
_longjmp:
    ldp     x19, x20, [x0]          // ldp loads two registers at once
    ldp     x21, x22, [x0, #16]
    ldp     x23, x24, [x0, #32]
    ldp     x25, x26, [x0, #48]
    ldp     x27, x28, [x0, #64]
    ldp     x29, x30, [x0, #80]
    ldr     x2, [x0, #96]
    mov     sp, x2
    ldp     d8, d9, [x0, #104]
    ldp     d10, d11, [x0, #120]
    ldp     d12, d13, [x0, #136]
    ldp     d14, d15, [x0, #152]
    cmp     w1, #0
    csinc   w0, w1, wzr, ne         // w0 = value, or 1 if value is 0
    ret                             // returns to where _setjmp was called
