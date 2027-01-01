// What Blood's compiler and our linker need besides start.S.

// A function that gives the address of something.
.macro address name, of
    .global \name
\name:
    ldr     x0, =\of
    ret
.endm

.text
    address system_argument_count, __blood_argc
    address system_arguments, __blood_argv
    address system_files, files
    address system_variables, environ
    address system_own_variables, own_variables
.global fma, fmaf
fma:
    .long   0x1f410800              // fmadd d0, d0, d1, d2
    ret
fmaf:
    .long   0x1f010800              // fmadd s0, s0, s1, s2
    ret
.section .rodata
v1: .asciz "HOME=/cache/home"
v2: .asciz "XDG_CACHE_HOME=/cache"
v3: .asciz "TMPDIR=/tmp"
v4: .asciz "PATH=/bin"
v5: .asciz "BLOOD_NATIVE_ARM64=1"
v6: .asciz "NO_COLOR=1"
.data
v7: .asciz "BLOOD_JOBS=  "                  // getenv fills in how many
.section .rodata
.data
.balign 8
own_variables: .quad v1, v2, v3, v4, v5, v6, v7, 0
.bss
.balign 64
files: .skip 64 + 240 * 48

// Things Ironworks doesn't have. Each prints its name and fails, so it's clear what was missing.
.macro missing name
.section .rodata
name_\name: .asciz "[missing: \name]\n"
.text
.global \name
\name:
    ldr     x9, =name_\name
    b       say_missing
.endm
.text
    missing accept
    missing bind
    missing chdir
    missing clearenv
    missing connect
    missing dladdr
    missing dlclose
    missing dlinfo
    missing dlopen
    missing dup2
    missing dup3
    missing epoll_create1
    missing epoll_wait
    missing execve
    missing fmod
    missing fmodf
    missing fork
    missing getpgid
    missing getsid
    missing getsockopt
    missing ioctl
    missing kill
    missing listen
    missing pipe
    missing pipe2
    missing poll
    missing posix_spawn_file_actions_adddup2
    missing posix_spawn_file_actions_addopen
    missing posix_spawn_file_actions_destroy
    missing posix_spawn_file_actions_init
    missing posix_spawnattr_destroy
    missing posix_spawnattr_init
    missing posix_spawnattr_setflags
    missing posix_spawnattr_setpgroup
    missing posix_spawnattr_setsigdefault
    missing posix_spawnattr_setsigmask
    missing posix_spawnp
    missing prctl
    missing printf
    missing putchar
    missing raise
    missing recvmsg
    missing send
    missing sendmsg
    missing setenv
    missing setpgid
    missing setsid
    missing setsockopt
    missing sigtimedwait
    missing socket
    missing usleep
    missing wait4
    missing waitid
    missing waitpid
say_missing:
    stp x29, x30, [sp, #-32]!
    str x9, [sp, #16]
    mov x0, x9
    bl strlen
    mov x3, x0
    ldr x2, [sp, #16]
    mov x1, #1
    mov x0, #2
    mov x4, #0
    bl system_call
    mrs x9, tpidr_el0
    mov w10, #38
    str w10, [x9, #24]
    mov x0, #-1
    ldp x29, x30, [sp], #32
    ret
