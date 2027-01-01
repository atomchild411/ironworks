// Only what AWS-LC's headers and our own two files need.
#pragma once
#include <stddef.h>
typedef struct File FILE;
extern FILE *stdin, *stdout, *stderr;
#include <stdarg.h>
int vsnprintf(char *to, size_t room, const char *how, va_list values);
