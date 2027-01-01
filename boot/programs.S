// The programs that come with Ironworks. They're only data to the kernel, for `install` to put on the disk.
// run.sh builds one for each line below that starts with `program`.

.macro program name
.pushsection .rodata.programs, "a"
.balign 16
1:  .incbin "programs/\name\().elf"
2:
.popsection
3:  .asciz  "\name"
    .skip   32 - (. - 3b)
    .quad   1b, 2b - 1b
.endm

.section .data.programs, "aw"
.balign 8
.global cpu_programs
cpu_programs:                       // for each: its name, in 32 bytes, then where it is and its size
program hello
program wc
program tree
program tee
program primes
program time
program trespass
    .skip   48                      // no more
