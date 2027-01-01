// The C functions that AWS-LC expects, for programs on Ironworks.
//
// AWS-LC does the cryptography for secure connections. It's written in C, and it's the one part of Ironworks that we don't
// write ourselves. We only give it memory to work on: the network and files are ours. So what it would use for files, sockets
// and terminals isn't here. Those functions say their name and end the program, because nothing should get to them.
#include <pthread.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <time.h>

long syscall(long number, ...);
long write(int file, const void *data, size_t size);
void _exit(int problem) __attribute__((noreturn));
enum { FUTEX = 98, GET_RANDOM = 278, WAIT = 128, WAKE = 129 };

static void say(const char *text) { write(2, text, strlen(text)); }
void abort(void) { say("the secure connection code found something wrong, and stopped\n"); _exit(1); }
void __stack_chk_fail(void) { say("something wrote past its place in memory, so this program stopped\n"); _exit(1); }

// Its functions check that nothing wrote past their variables, with a number that can't be guessed.
uintptr_t __stack_chk_guard = 0x00000aff0a0d0000;
__attribute__((constructor)) static void choose_guard(void) {
    uintptr_t number;
    if (syscall(GET_RANDOM, &number, sizeof number, 0) == sizeof number) __stack_chk_guard = number & ~(uintptr_t)0xff;
}

// ---- Locks. One number says who has it, and another how many are waiting. ----

typedef struct { int held, waiting; } Lock; // held: 0 is free, -1 is one writer, and more is how many readers

static void wait_while(Lock *lock, int held) {
    __atomic_fetch_add(&lock->waiting, 1, __ATOMIC_SEQ_CST);
    syscall(FUTEX, &lock->held, WAIT, held, 0);
    __atomic_fetch_sub(&lock->waiting, 1, __ATOMIC_SEQ_CST);
}
static void take(Lock *lock, int to_write) {
    for (;;) {
        int held = __atomic_load_n(&lock->held, __ATOMIC_SEQ_CST);
        if (to_write ? held != 0 : held < 0) { wait_while(lock, held); continue; }
        if (__atomic_compare_exchange_n(&lock->held, &held, to_write ? -1 : held + 1, 0, __ATOMIC_SEQ_CST, __ATOMIC_SEQ_CST)) return;
    }
}
static void let_go(Lock *lock) {
    int left = 0;
    if (__atomic_load_n(&lock->held, __ATOMIC_SEQ_CST) < 0) __atomic_store_n(&lock->held, 0, __ATOMIC_SEQ_CST);
    else left = __atomic_sub_fetch(&lock->held, 1, __ATOMIC_SEQ_CST);
    if (left == 0 && __atomic_load_n(&lock->waiting, __ATOMIC_SEQ_CST)) syscall(FUTEX, &lock->held, WAKE, 0x7fffffff, 0);
}
int pthread_mutex_lock(pthread_mutex_t *lock) { take((Lock *)lock, 1); return 0; }
int pthread_mutex_unlock(pthread_mutex_t *lock) { let_go((Lock *)lock); return 0; }
int pthread_rwlock_init(pthread_rwlock_t *lock, const pthread_rwlockattr_t *how) { (void)how; memset(lock, 0, sizeof *lock); return 0; }
int pthread_rwlock_destroy(pthread_rwlock_t *lock) { (void)lock; return 0; }
int pthread_rwlock_rdlock(pthread_rwlock_t *lock) { take((Lock *)lock, 0); return 0; }
int pthread_rwlock_wrlock(pthread_rwlock_t *lock) { take((Lock *)lock, 1); return 0; }
int pthread_rwlock_unlock(pthread_rwlock_t *lock) { let_go((Lock *)lock); return 0; }
int pthread_key_delete(pthread_key_t key) { (void)key; return 0; }

int pthread_once(pthread_once_t *once, void (*start)(void)) { // 0: not yet, 1: someone is at it, 2: done
    for (;;) {
        int state = __atomic_load_n(once, __ATOMIC_ACQUIRE);
        if (state == 2) return 0;
        if (state == 1) { syscall(FUTEX, once, WAIT, 1, 0); continue; }
        if (!__atomic_compare_exchange_n(once, &state, 1, 0, __ATOMIC_SEQ_CST, __ATOMIC_SEQ_CST)) continue;
        start();
        __atomic_store_n(once, 2, __ATOMIC_SEQ_CST);
        syscall(FUTEX, once, WAKE, 0x7fffffff, 0);
        return 0;
    }
}

// GCC's names for changing a number that cores share.
uint32_t __aarch64_cas4_acq_rel(uint32_t old, uint32_t new, uint32_t *at) {
    __atomic_compare_exchange_n(at, &old, new, 0, __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE);
    return old;
}
uint32_t __aarch64_ldadd4_relax(uint32_t more, uint32_t *at) { return __atomic_fetch_add(at, more, __ATOMIC_RELAXED); }

// ---- Numbers, text and lists ----

typedef unsigned __int128 Wide;
static Wide divide(Wide a, Wide b, Wide *left) {
    Wide whole = 0, rest = 0;
    for (int i = 127; i >= 0; i--) {
        int carry = (int)(rest >> 127);
        rest = rest << 1 | (a >> i & 1);
        if (carry || rest >= b) { rest -= b; whole |= (Wide)1 << i; }
    }
    *left = rest;
    return whole;
}
Wide __udivti3(Wide a, Wide b) { Wide left; return divide(a, b, &left); }
Wide __umodti3(Wide a, Wide b) { Wide left; divide(a, b, &left); return left; }

void *__memcpy_chk(void *to, const void *from, size_t size, size_t room) { if (size > room) __stack_chk_fail(); return memcpy(to, from, size); }
void *__memset_chk(void *to, int byte, size_t size, size_t room) { if (size > room) __stack_chk_fail(); return memset(to, byte, size); }
char *strchr(const char *text, int c) { for (;; text++) { if (*text == (char)c) return (char *)text; if (!*text) return 0; } }
int strcmp(const char *a, const char *b) { while (*a && *a == *b) a++, b++; return (unsigned char)*a - (unsigned char)*b; }
int strncmp(const char *a, const char *b, size_t size) {
    for (; size; size--, a++, b++) if (*a != *b || !*a) return (unsigned char)*a - (unsigned char)*b;
    return 0;
}

static void swap(char *a, char *b, size_t size) { while (size--) { char c = *a; *a++ = *b; *b++ = c; } }
static void sink(char *list, size_t at, size_t count, size_t size, int (*compare)(const void *, const void *)) {
    for (size_t next; (next = at * 2 + 1) < count; at = next) {
        if (next + 1 < count && compare(list + next * size, list + (next + 1) * size) < 0) next++;
        if (compare(list + at * size, list + next * size) >= 0) return;
        swap(list + at * size, list + next * size, size);
    }
}
void qsort(void *start, size_t count, size_t size, int (*compare)(const void *, const void *)) { // a heap sort
    char *list = start;
    for (size_t i = count / 2; i-- > 0;) sink(list, i, count, size, compare);
    for (size_t left = count; left > 1;) { left--; swap(list, list + left * size, size); sink(list, 0, left, size, compare); }
}

// Puts a text together, as printf does. It knows numbers, texts, letters and addresses, with a width and a precision.
int vsnprintf(char *to, size_t room, const char *how, va_list values) {
    size_t at = 0;
#define PUT(c) do { char c_ = (c); if (at + 1 < room) to[at] = c_; at++; } while (0)
    for (; *how; how++) {
        if (*how != '%') { PUT(*how); continue; }
        int left = 0, zeros = 0, width = 0, precision = -1, longs = 0;
        for (how++;; how++) { if (*how == '-') left = 1; else if (*how == '0') zeros = 1; else if (*how != '+' && *how != ' ' && *how != '#') break; }
        if (*how == '*') { width = va_arg(values, int); how++; } else while (*how >= '0' && *how <= '9') width = width * 10 + *how++ - '0';
        if (*how == '.') {
            precision = 0; how++;
            if (*how == '*') { precision = va_arg(values, int); how++; } else while (*how >= '0' && *how <= '9') precision = precision * 10 + *how++ - '0';
        }
        for (;; how++) { if (*how == 'l' || *how == 'z' || *how == 'j' || *how == 't') longs = 1; else if (*how != 'h') break; }
        char digits[24];
        const char *text = digits;
        size_t size = 0;
        int minus = 0;
        if (*how == 's') {
            text = va_arg(values, const char *);
            if (!text) text = "(none)";
            while ((precision < 0 || size < (size_t)precision) && text[size]) size++;
            zeros = 0;
        } else if (*how == 'c') { digits[0] = (char)va_arg(values, int); size = 1; zeros = 0; }
        else if (*how == '%') { digits[0] = '%'; size = 1; }
        else if (*how == 'd' || *how == 'i' || *how == 'u' || *how == 'x' || *how == 'X' || *how == 'p') {
            uint64_t number;
            if (*how == 'd' || *how == 'i') {
                int64_t n = longs ? va_arg(values, long) : va_arg(values, int);
                minus = n < 0;
                number = minus ? 0 - (uint64_t)n : (uint64_t)n;
            } else number = longs || *how == 'p' ? va_arg(values, unsigned long) : va_arg(values, unsigned);
            unsigned base = *how == 'x' || *how == 'X' || *how == 'p' ? 16 : 10;
            size_t from = sizeof digits;
            do { digits[--from] = (*how == 'X' ? "0123456789ABCDEF" : "0123456789abcdef")[number % base]; number /= base; } while (number);
            while (precision >= 0 && sizeof digits - from < (size_t)precision && from) digits[--from] = '0';
            text = digits + from;
            size = sizeof digits - from;
        } else abort();
        int space = width - (int)size - minus;
        if (!left && !zeros) while (space-- > 0) PUT(' ');
        if (minus) PUT('-');
        if (!left && zeros) while (space-- > 0) PUT('0');
        for (size_t i = 0; i < size; i++) PUT(text[i]);
        if (left) while (space-- > 0) PUT(' ');
    }
    if (room) to[at < room ? at : room - 1] = 0;
    return (int)at;
#undef PUT
}
int __vsnprintf_chk(char *to, size_t room, int flag, size_t real, const char *how, va_list values) {
    (void)flag;
    if (room > real) __stack_chk_fail();
    return vsnprintf(to, room, how, values);
}
int __snprintf_chk(char *to, size_t room, int flag, size_t real, const char *how, ...) {
    (void)flag;
    if (room > real) __stack_chk_fail();
    va_list values;
    va_start(values, how);
    int size = vsnprintf(to, room, how, values);
    va_end(values);
    return size;
}

// ---- The time ----

time_t time(time_t *to) {
    struct timespec now = {0, 0};
    clock_gettime(0, &now);
    if (to) *to = now.tv_sec;
    return now.tv_sec;
}
int gettimeofday(struct timeval *to, void *zone) {
    (void)zone;
    struct timespec now = {0, 0};
    clock_gettime(0, &now);
    to->tv_sec = now.tv_sec;
    to->tv_usec = now.tv_nsec / 1000;
    return 0;
}

// ---- What nothing here should use ----

const char *strerror(int error) { (void)error; return "an error"; }
#undef stdin
#undef stdout
#undef stderr
FILE *stdin, *stdout, *stderr;
#define NOT_HERE(name) void name(void) { say("the secure connection code wanted " #name ", which Ironworks doesn't have\n"); _exit(1); }
NOT_HERE(__fgets_chk) NOT_HERE(__fprintf_chk) NOT_HERE(__isoc99_sscanf) NOT_HERE(__sysv_signal) NOT_HERE(clearerr) NOT_HERE(closedir)
NOT_HERE(fclose) NOT_HERE(feof) NOT_HERE(ferror) NOT_HERE(fgets) NOT_HERE(fileno) NOT_HERE(fopen) NOT_HERE(fopen64) NOT_HERE(fputc)
NOT_HERE(fputs) NOT_HERE(fread) NOT_HERE(freeaddrinfo) NOT_HERE(fseek) NOT_HERE(ftell) NOT_HERE(fwrite) NOT_HERE(gai_strerror)
NOT_HERE(getaddrinfo) NOT_HERE(opendir) NOT_HERE(perror) NOT_HERE(readdir) NOT_HERE(recv) NOT_HERE(recvfrom) NOT_HERE(sendto)
NOT_HERE(shutdown) NOT_HERE(strpbrk) NOT_HERE(strtol) NOT_HERE(strtoul) NOT_HERE(tcgetattr) NOT_HERE(tcsetattr)
