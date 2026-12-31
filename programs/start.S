// Where every program starts, and the few things Blood can't do itself.
//
// BloodOS starts a program with everything it was given in x0: the handle of its terminal.

.section .text.start, "ax"
.global _start
_start:
    ldr     x1, =thread_locals_start - 64 // the CPU's thread register points a bit before these
    msr     tpidr_el0, x1
    bl      program_main            // the linker makes this mean program_hello, or whichever program it is
    mov     x0, #0
    mov     x8, #1                  // CALL_END
    svc     #0xB10

.text
// system_call(number, a, b, c): asks BloodOS for something. BloodOS wants the number in x8 and the rest
// from x0 on. It answers with a problem in x0, or 0 if there was none, and any result in x1.
.global system_call
system_call:
    mov     x8, x0
    mov     x0, x1
    mov     x1, x2
    mov     x2, x3
    svc     #0xB10                  // our own number, so that no other system's calls look like ours
    ret

.global system_load8, system_store8, system_space
system_load8:
    ldrb    w0, [x0]
    ret
system_store8:
    strb    w1, [x0]
    ret
system_space:                       // somewhere to put text before printing it
    ldr     x0, =space
    ret

.global program_failed
program_failed:
    brk     #1                      // BloodOS says that it failed a safety check

.bss
space: .skip 256
