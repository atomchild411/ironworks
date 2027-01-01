// Where every program starts, and the few things Blood can't do itself.
//
// A thread's variables start 64 bytes past the CPU's thread register. The first 16 of those are kept free, and
// runtime/threads.blood uses the next 16.

.section .text.start, "ax"
.global _start
_start:
    // Ironworks starts a program with what it was handed in x0 to x3: see system.blood. Keep those for later.
    mov     x19, x0
    mov     x20, x1
    mov     x21, x2
    mov     x22, x3

    // Set the variables' starting values aside for later threads, before anything changes them.
    ldr     x0, =locals_start_values
    ldr     x1, =thread_locals_start
    ldr     x2, =thread_locals_filled
    bl      memcpy
    ldr     x9, =thread_locals_start - 64
    msr     tpidr_el0, x9
    ldr     x1, =first_thread
    str     x1, [x9, #16]           // THREAD_RECORD

    // Blood's own setup, a list of functions.
    ldr     x23, =__init_array_start
    ldr     x24, =__init_array_end
1:  cmp     x23, x24
    b.hs    2f
    ldr     x9, [x23], #8
    blr     x9
    b       1b

2:  mov     x0, x19
    mov     x1, x20
    mov     x2, x21
    mov     x3, x22
    bl      program_run             // runtime/runtime.blood. It answers with 0 if all went well
    mov     x8, #1                  // CALL_END
    svc     #0xB10

// A new thread starts here, with its thread register's value in x0.
.global system_thread_start_here
system_thread_start_here:
    msr     tpidr_el0, x0
    mov     x29, #0
    mov     x30, #0
    bl      program_run_thread
    brk     #1

.text
// system_call(number, a, b, c, d): asks Ironworks for something. Ironworks wants the number in x8 and the rest from x0
// on. It answers with what went wrong in x0, or 0, and the result in x1, which system_result returns.
.global system_call, system_result
system_call:
    mov     x8, x0
    mov     x0, x1
    mov     x1, x2
    mov     x2, x3
    mov     x3, x4
    svc     #0xB10                  // our own number, so that no other system's calls look like ours
    mrs     x9, tpidr_el0
    str     x1, [x9, #32]           // each thread has its own
    ret
system_result:
    mrs     x0, tpidr_el0
    ldr     x0, [x0, #32]
    ret

.global system_this_thread, system_call_function
system_this_thread:
    mrs     x0, tpidr_el0
    ret
system_call_function:
    mov     x9, x0
    mov     x0, x1
    mov     x1, x2
    mov     x2, x3
    mov     x3, x4
    br      x9

.global system_load8, system_load32, system_load64, system_store8, system_store32, system_store64
system_load8:
    ldrb    w0, [x0]
    ret
system_load32:
    ldar    w0, [x0]                // what another thread wrote before this, we see after it
    ret
system_load64:
    ldr     x0, [x0]
    ret
system_store8:
    strb    w1, [x0]
    ret
system_store32:
    str     w1, [x0]
    ret
system_store64:
    str     x1, [x0]
    ret

// system_lock(lock): a lock is 0 when free, 1 when held, and 2 when held while others may be waiting.
.global system_lock, system_unlock
system_lock:
    mov     x9, x0
    mov     w10, #1
1:  ldaxr   w11, [x9]
    cbnz    w11, 2f
    stxr    w12, w10, [x9]
    cbnz    w12, 1b
    ret
2:  mov     w10, #2                 // it's held. Say that we're waiting, unless it just became free
3:  ldaxr   w11, [x9]
    stxr    w12, w10, [x9]
    cbnz    w12, 3b
    cbz     w11, 4f
    mov     x0, x9
    mov     x1, #2
    mov     x2, #-1
    mov     x8, #15                 // CALL_WAIT, until it isn't 2
    svc     #0xB10
    b       3b
4:  ret
system_unlock:
    mov     x9, x0
1:  ldxr    w11, [x9]
    stlxr   w12, wzr, [x9]
    cbnz    w12, 1b
    cmp     w11, #2
    b.ne    2f
    mov     x0, x9
    mov     x1, #1
    mov     x8, #16                 // CALL_WAKE, one thread
    svc     #0xB10
2:  ret

// Addresses that Blood needs.
.macro address name, of
    .global \name
\name:
    ldr     x0, =\of
    ret
.endm
    address system_heap, heap
    address system_threads, threads
    address system_at_exit_list, at_exit_list
    address system_cpu_name, cpu_name
    address system_crashed_text, crashed_text
    address system_thread_start, system_thread_start_here
    address system_program_main, program_main // the linker makes this mean program_hello, or whichever program it is
    address system_locals_size, thread_locals_size

// system_set_up_locals(to): gives a new thread its variables. Its memory is all zeros.
.global system_set_up_locals
system_set_up_locals:
    add     x0, x0, #64
    ldr     x1, =locals_start_values
    ldr     x2, =thread_locals_filled
    b       memcpy

// int _setjmp(buffer) and void _longjmp(buffer, value): the same as in boot/start.S, which explains them.
.global _setjmp, _longjmp
_setjmp:
    stp     x19, x20, [x0]
    stp     x21, x22, [x0, #16]
    stp     x23, x24, [x0, #32]
    stp     x25, x26, [x0, #48]
    stp     x27, x28, [x0, #64]
    stp     x29, x30, [x0, #80]
    mov     x2, sp
    str     x2, [x0, #96]
    stp     d8, d9, [x0, #104]
    stp     d10, d11, [x0, #120]
    stp     d12, d13, [x0, #136]
    stp     d14, d15, [x0, #152]
    mov     w0, #0
    ret
_longjmp:
    ldp     x19, x20, [x0]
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
    csinc   w0, w1, wzr, ne
    ret

// snprintf and dprintf take any number of arguments, which a Blood function can't: see boot/cpu.S.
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
.global snprintf, dprintf
snprintf:
    save_arguments
    add     x3, x29, #(16 + 3 * 8)
    bl      program_snprintf
    return_to_caller
dprintf:
    save_arguments
    mov     x2, x1
    add     x3, x29, #(16 + 2 * 8)
    sub     sp, sp, #1024
    mov     x0, sp
    mov     x1, #1024
    bl      program_dprintf
    return_to_caller

.section .rodata
cpu_name:     .asciz "aarch64"
crashed_text: .ascii "The program crashed: \n"

.data
.balign 8
.global environ
environ:      .quad no_variables
no_variables: .quad 0

.bss
.balign 64
heap:         .skip 64 + 8 * 64
.balign 64
threads:      .skip 16 + 8 * 16
at_exit_list: .skip 8 + 8 * 32
.balign 16
first_thread: .skip 192             // T_SIZE
