// The sizes are glibc's, because AWS-LC was built for it.
#pragma once
typedef union { char room[56]; long whole; } pthread_rwlock_t;
typedef union { char room[48]; long whole; } pthread_mutex_t;
typedef long pthread_rwlockattr_t;
typedef int pthread_once_t;
typedef unsigned pthread_key_t;
#define PTHREAD_ONCE_INIT 0
