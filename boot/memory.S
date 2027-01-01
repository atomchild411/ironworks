// Copying, filling and comparing memory. The code that Blood's compiler makes calls these by their usual C names.
// They use the big vector registers (q), which the code they're called from doesn't expect to keep.
.section .text.memory, "ax"

// memcpy(to, from, size) and memmove(to, from, size), which is the same but for places that overlap. One does for both:
// everything up to 64 bytes is loaded before anything is stored, and longer ones go in the direction that's safe.
.balign 64
.global memcpy
.global memmove
memcpy:
memmove:
    add x4, x1, x2              // the end of each place
    add x5, x0, x2
    cmp x2, #16
    b.lo 2f
    cmp x2, #64
    b.hi 5f
    ldr q0, [x1]                // 16 to 64 bytes: from both ends, meeting in the middle
    ldr q1, [x4, #-16]
    cmp x2, #32
    b.ls 1f
    ldr q2, [x1, #16]
    ldr q3, [x4, #-32]
    str q2, [x0, #16]
    str q3, [x5, #-32]
1:  str q0, [x0]
    str q1, [x5, #-16]
    ret
2:  cmp x2, #8
    b.lo 3f
    ldr x6, [x1]                // 8 to 15
    ldr x7, [x4, #-8]
    str x6, [x0]
    str x7, [x5, #-8]
    ret
3:  cmp x2, #4
    b.lo 4f
    ldr w6, [x1]                // 4 to 7
    ldr w7, [x4, #-4]
    str w6, [x0]
    str w7, [x5, #-4]
    ret
4:  cbz x2, 9f                  // 1 to 3: the first, the middle and the last
    lsr x8, x2, #1
    add x9, x1, x8
    add x10, x0, x8
    ldrb w6, [x1]
    ldrb w7, [x9]
    ldrb w11, [x4, #-1]
    strb w6, [x0]
    strb w7, [x10]
    strb w11, [x5, #-1]
9:  ret

5:  sub x6, x0, x1
    cmp x6, x2
    b.lo 7f                     // `to` is inside `from`, so start at the end
    ldp q16, q17, [x4, #-64]    // the last 64 bytes, before anything can overwrite them
    ldp q18, q19, [x4, #-32]
    mov x3, x0
6:  ldp q0, q1, [x1], #32
    ldp q2, q3, [x1], #32
    stp q0, q1, [x3], #32
    stp q2, q3, [x3], #32
    sub x2, x2, #64
    cmp x2, #64
    b.hi 6b
    stp q16, q17, [x5, #-64]
    stp q18, q19, [x5, #-32]
    ret
7:  ldp q16, q17, [x1]          // the same, backwards
    ldp q18, q19, [x1, #32]
8:  ldp q0, q1, [x4, #-32]!
    ldp q2, q3, [x4, #-32]!
    stp q0, q1, [x5, #-32]!
    stp q2, q3, [x5, #-32]!
    sub x2, x2, #64
    cmp x2, #64
    b.hi 8b
    stp q16, q17, [x0]
    stp q18, q19, [x0, #32]
    ret

// memset(to, byte, size)
.balign 64
.global memset
memset:
    add x5, x0, x2              // the end
    cmp x2, #16
    b.lo 3f
    dup v0.16b, w1
    cmp x2, #64
    b.ls 2f
    mov x3, x0
1:  stp q0, q0, [x3], #32
    stp q0, q0, [x3], #32
    sub x2, x2, #64
    cmp x2, #64
    b.hi 1b
    stp q0, q0, [x5, #-64]
    stp q0, q0, [x5, #-32]
    ret
2:  str q0, [x0]                // 16 to 64
    str q0, [x5, #-16]
    cmp x2, #32
    b.ls 4f
    str q0, [x0, #16]
    str q0, [x5, #-32]
    ret
3:  cmp x0, x5                  // fewer, one at a time from the end
    b.eq 4f
    strb w1, [x5, #-1]!
    b 3b
4:  ret

// memcmp(a, b, size): below, at or above 0, and bcmp, which LLVM uses
.balign 64
.global memcmp
.global bcmp
memcmp:
bcmp:                           // only asks whether they differ
    cmp x2, #8
    b.lo 2f
1:  ldr x3, [x0], #8
    ldr x4, [x1], #8
    cmp x3, x4
    b.ne 4f
    sub x2, x2, #8
    cmp x2, #8
    b.hs 1b
2:  cbz x2, 3f
    ldrb w3, [x0], #1
    ldrb w4, [x1], #1
    sub x2, x2, #1
    subs w5, w3, w4
    b.eq 2b
    mov w0, w5
    ret
3:  mov w0, #0
    ret
4:  rev x3, x3                  // the first byte counts most
    rev x4, x4
    cmp x3, x4
    mov w0, #1
    mov w1, #-1
    csel w0, w0, w1, hi
    ret

// strlen(text): how many bytes come before the 0 at its end
.balign 16
.global strlen
strlen:
    mov x1, x0
1:  ldrb w2, [x1], #1
    cbnz w2, 1b
    sub x0, x1, x0
    sub x0, x0, #1
    ret
