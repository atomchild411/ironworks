# Programs outside the kernel: a draft

This is a plan, and its first three steps are done: programs in `/bin` run outside the kernel, use files through
handles, and are ordinary Blood. Every other command is still part of the kernel, so any of them could damage anything. This is about programs that can't.

## Decided

- Ironworks has **its own system calls**, designed for it and not copied from Unix.
- Other systems can be added later as **personalities**: Linux, FreeBSD, Darwin, Solaris, IRIX. Each lets
  programs made for that system run here.
- Ours must never conflict with theirs.

Everything below is a proposal.

## How they stay out of each other's way

Different numbers aren't enough. A program makes a system call with one CPU instruction, `svc`, and a number
in a register. Linux and FreeBSD use the same instruction and the same register, so number 4 from one looks
exactly like number 4 from the other.

| System | Instruction | Where the number goes |
|---|---|---|
| Linux | `svc #0` | `x8` |
| FreeBSD | `svc #0` | `x8` |
| Darwin | `svc #0x80` | `x16`; below zero means a Mach call |

So **the process decides, not the number**. Every process has one personality, chosen when it starts from
what its program file says it is. The kernel looks at that first, then uses that personality's own table.
Two systems can use the same numbers and never meet.

Ours also gets an `svc` number of its own, `0xb10`, as a second check. A program for another system that ends up
running as one of ours by mistake is stopped at its first call, instead of doing something random.

```
program ── svc ──> which personality? ──┬── Ironworks ──────────────┐
                                        ├── Linux: translate ─────┼──> the same kernel functions,
                                        └── FreeBSD: translate ───┘    with the same checks
```

- **A personality only translates.** It has no way round the checks, so it can't do more than one of our own
  programs could.
- **A process can't mix them.** A Linux program can't make Ironworks calls. That keeps each one simple to
  reason about. We can relax it later; taking it away later would break programs.

## Our own calls

They follow [users-and-rights.md](users-and-rights.md): a program can only use what it was handed.

- **Everything is a handle.** A handle is a number that stands for one thing, such as a file, a folder, some
  memory or another program, along with what you may do with it.
- **No call takes a name out of nowhere.** To open a file, a program needs a handle for a folder it's in. A
  program that was given only `/notes` can't even ask about anything else.
- **Handles can be passed on**, with the same rights or fewer, never more.

| About | Calls |
|---|---|
| Handles | close, copy with fewer rights |
| Memory | make, map, unmap |
| Programs | start one, stop one, end this one |
| Threads | start, end |
| Messages | make a channel, send, receive. Handles can go in a message |
| Files | open in a folder, read, write, list, make, move, delete |
| Waiting | wait for any of several things, with a time limit |
| Time | read the clock |

The number goes in `x8` and the rest from `x0` on. The answer comes back in two parts: `x0` says what went wrong,
or 0, and `x1` has the result. So a result can never be mistaken for a problem.

There are 55 so far: end, write, read, open, close, share, ask, list, make a folder, delete, get memory,
return memory, clear memory but keep the addresses, start a thread, end a thread, wait for a number to change, wake whoever waits, ask about the machine, start a program, wait for a program, stop a program,
move a file or folder, set a file's size, look at a file without opening it, list many files at once, get random numbers, connect to another computer, wait for a connection or for any of them, look up an address, show a picture, hear what happened in the window, describe the window, and three for a shell: go to another folder, keep going after Ctrl-C, and ask which folder it's in. Three make a pipe, get a single key, and ask for the terminal's size. The newest seventeen ask who the program is for, get and keep a password, log somebody in and out, switch the machine off, ask about the network, ping, show the box to log in, see who may do what and what's running, ask to change that, get the letters that the desktop uses, say when the screensaver starts and the screen locks, change what the screen looks like, change the volume, start playing sound, and ask how much of it is still to be heard:
`kernel/programs/calls.blood` has their numbers. Numbers are never reused, and a call never changes what it means. If one turns out wrong, it
gets a replacement with a new number.

## Programs that start programs

- **A program hands on what it holds**, with the same rights or fewer. The new one gets nothing else, so together they can
  do no more than the first could alone. It has to be able to read the new one's file.
- **It gets a handle for what it started**, to wait for it or stop it. That handle can't be handed on.
- **Nothing is orphaned.** A program ends when the one that started it does, or when the last handle for it is closed.
- **An open file is handed on as a copy** of what the first program sees. If both change it, the last to close it wins.
- **Limits, for the whole machine:** 240 programs started this way, and 1024 busy threads.

- **A shell hands on a folder by words.** The new program gets the whole disk by name, but only the files that its words name. The kernel works
  that out, the same way as at its own prompt, so the shell can't get it wrong.
- **`>` is a handle for a file in place of the terminal**, which only allows adding. Handle 5 is then the real terminal, for saying what went wrong.

They can talk while they run through a pipe: `kernel/programs/pipes.blood`. Making one gives a handle for each end, and either can be
handed to a program that's started. Up to 128 KB waits in it. When it's full, writing waits, so a fast program can't fill the memory.
Reading says it's the end once nobody can write any more, so the shell closes its own ends after starting the programs. A program that
prints to a pipe nobody reads is ended, without a message: that's how `cat big.txt | head -1` stops early. A pipe needs no grant. It
only carries what a program could have printed anyway.

What comes in is handle 6, after the terminal for errors, which is 5. Messages between programs, as in the list above, are still to do.

## Programs that use the whole terminal

`vi` is one: `programs/editor/`. Asking for a single key takes the terminal until the program ends, and `kernel/programs/full_screen.blood`
has the rules. Ctrl-C is then a key like any other. If the program hasn't read the last one, a second stops it. The wheel sends arrow
keys. When the window is closed, the program hears of it and gets 5 seconds to save, and so does the shell that started it. After that
they're ended.

Naming a file also allows that name with `.save` after it, which is where `vi` keeps your changes then. `kernel/editor/` has the same editor
as part of the kernel. It can go once the program has proved itself.

## What personalities need from us

Leaving room for these now is cheap. Adding them afterwards isn't.

| They need | So from the start |
|---|---|
| `fork`: copying a running program | Pages of memory can be shared until one side writes to them |
| Signals: interrupting a program | The kernel can make a thread carry on somewhere else |
| Their own path names and numbered files | Kept by the personality, on top of handles |
| 16 KB memory pages, for Darwin | Nothing outside the memory code assumes 4 KB |
| Low addresses, where many Linux programs insist on being | The kernel is there now, so it has to move to the top first |

Our own programs don't get `fork` or signals. Starting a program and sending messages do the same jobs
more simply.

## Which ones are realistic

| Personality | On this CPU | Verdict |
|---|---|---|
| Linux | Lots of ARM programs, and stable, documented calls | **First.** Blood's own compiler comes as an ARM Linux program, so this could be how Blood runs on Ironworks |
| FreeBSD | ARM programs exist, and the source is open | Second. Much is shared with Linux |
| Darwin | ARM programs exist, but they go through Apple's own libraries, which we can't hand out | Command-line programs at most, and hard |
| Solaris | illumos, its open descendant, is still being moved to ARM | Wait for that |
| IRIX | Only ever ran on MIPS CPUs | Needs a MIPS emulator as well. A fun project of its own |

A personality is never finished: Linux has hundreds of calls. The way to do it is to pick one program, make
it run, then pick the next.

## Program files

ELF, the format Linux and the BSDs use. Blood already produces it, and it has a field that says which system
a file is for. Ours get a mark of their own, and a file without any mark we know doesn't run.

## Steps

Each one works on its own and can be tried before the next.

1. **One program outside the kernel. Done.** It has its own memory, prints a line and ends. If it crashes or
   reaches for the kernel's memory, only it stops.
2. **Handles and files. Done.** Programs live in `/bin` on the disk, and typing a name in a terminal runs one. It gets
   a handle for its terminal, one for the folder you're in and one for `/bin`, and opens files through those. What they
   lead to depends on what it's [granted](users-and-rights.md).
3. **Blood programs. Done.** Blood's runtime works outside the kernel, with threads, so programs are ordinary Blood.
4. **Move commands out**, one at a time, starting with `cat` and `ls`. **Started:** the shell `sh` and the everyday commands are programs. The kernel's versions
   stay for repairs.
5. **The first personality.** A small Linux program runs without being changed.

## Building Ironworks and Blood on Ironworks

Decided: Ironworks will build its own kernel and Blood's compiler, with no outside
tools. That rules out LLVM, clang and lld as the end state. Using them on the Mac
to get there is fine.

What the Mac needs today, with Blood 0.0.28:

| | Time | Memory |
|---|---|---|
| The kernel, all in Blood, one job | 12 s | 1.3 GB |
| The compiler, through LLVM, six jobs | 97 s | 8 to 11 GB |
| The compiler, through Blood's own ARM generator, six jobs | 85 s | 9 to 17 GB |

Blood's own ARM generator is further along than expected. It wrote about 44,800 of
the compiler's functions and turned down 20: 18 with very large stack frames, one
that takes the address of a C function, and one exported to C. One more function,
a check for encryption hardware, had to be stubbed out by hand. The compiler it
made runs, and built an Ironworks kernel that boots and passes `demo`.

That is not yet a build without LLVM. About 28,900 standard library functions and
the runtime still came from clang, the generator only makes Mac programs, and the
kernel in that test was itself compiled through LLVM.

What is missing, in order:

1. **Blood's runtime outside the kernel**, with threads. **Done:** this was step 3 above.
2. **Room for a compiler.** **Done.** One program can use most of the machine's memory, files
   can be up to 4 GB, and disks as big as FAT32 allows. Programs can start other programs.
3. **ARM code for Ironworks. Done.** In our copy of the compiler, Blood writes every object
   file for the kernel and the programs itself. LLVM makes none of them.
4. **Faster code from Blood's generator. Done.** It keeps values in registers, drops work that isn't needed, uses
   16-byte instructions for short runs of bytes, and places small functions where they're used. Most things
   take one to two times as long as with LLVM. What could still be gained is listed under "Speed work".
5. **An assembler and a linker in Blood. Done.** `tools/builder` turns our assembly files into object files,
   links the kernel and the programs, and makes the UEFI file. `run.sh` uses it for every build but `debug`.
6. **Build the kernel on Ironworks. Done.** Blood's compiler, and our assembler and linker, run there as programs. They
   build Ironworks's programs, its kernel and the UEFI file, byte for byte the same as on the Mac, and that kernel starts.
7. **Build the compiler on Ironworks. Done.** Ironworks compiles the whole compiler and links it. The result is the same,
   byte for byte, as the compiler that built it, and as the one the Mac makes. It takes about 9 minutes in QEMU with 8 cores.
   See "How to build the compiler on Ironworks".

Steps 3 to 6 change Blood's compiler, so they need our own copy of it.

### Where steps 3 to 5 stand

Our copy of the compiler is `blood-ironworks`, next to this folder, on the branch `ironworks`. Setting
`BLOOD_NATIVE_ARM64=1` turns the generator on. Without it, the compiler writes exactly what an unchanged one
does. `run.sh` turns it on, so this is how Ironworks is built every day. `compiler.sh` makes the compiler from its source
when that has changed.

With it on, Blood makes all 58 object files of the kernel's library and all 39 of the programs'. A batch
of code that has something new in it stops the build, with a message saying what Blood can't write yet.
`BLOOD_PACK=log` lets LLVM make such a batch and lists them. `BLOOD_PACK=0` gives LLVM every batch.

clang, lld and Rust's library are no longer used, but for the `debug` build. `memcpy` and friends are in `boot/memory.S`.
The compiler no longer looks LLVM up either, and it bundles object files itself, which `llvm-ar` used to do. With LLVM,
clang, Xcode's tools and Rust all blocked, it makes the same kernel, byte for byte.

On the Mac, two things are still made with tools from outside, both only when their source changes: the compiler itself, which
the official Blood builds through LLVM, and `tools/builder`, a Mac program that needs the Mac's linker. Ironworks needs
neither: it builds its own compiler, which starts from one that was made on a Mac.

The assembler and linker know only what Ironworks uses, and stop with a message at anything else. They were compared with
LLVM's: every assembly file gives the same bytes as clang, and the kernel and programs made by Blood's generator are
the same as from lld, byte for byte. Code that LLVM made is linked a little differently, because ours doesn't need a table of
addresses. There, each address was checked against lld's. Linking the kernel takes about a tenth of a second.

What they don't do yet:
- Debug information, so `./run.sh debug` still needs clang and lld.

The code uses ARM's newer atomic instructions, so it needs ARMv8.1 or later. Every Apple silicon Mac has them.

| In Parallels, kernel and programs | LLVM | Blood |
|---|---|---|
| `primes 4000000`, one thread | 310 to 381 ms | 325 to 411 ms |
| `primes 4000000`, 4 cores | 87 to 90 ms | 99 to 101 ms |
| `sort 1000000` | 7 to 25 ms | 18 to 36 ms |
| Read a list by number | 0.9 ns | 1.1 ns |
| Sort with a rule of your own, each thing | 43 ns | 126 ns |
| A short list, made and dropped | 9 to 10 ns | 27 ns |
| Put text together | 31 to 33 ns | 76 ns |
| Look something up in a map | 7 to 8 ns | 23 ns |
| The spinning cube | 60 frames a second | 60 frames a second |
| The kernel, with its programs | 6.2 MB | 7.8 MB |

The five rows in ns are for one thing each, from a small test program that isn't part of Ironworks. Before step 4, the same kernel was 17.5 MB, and on QEMU `sort 1000000` took 82 ms instead of 16.

What makes the code faster is in `compiler/emit/direct/tidy*.blood`. It works on finished machine code, so it has to
know which parts of a function's stack memory belong together. The generator lists them. If a function uses a place that
isn't on the list, or an instruction that isn't known, it keeps its plain code. A few dozen do, such as the
ones that report crashes.

### How to build Ironworks on Ironworks

`tools/on-ironworks/build.sh` makes the two programs on the Mac: `build/on-ironworks/blood.elf` and `builder.elf`. On an
Ironworks disk they go in `bin`, as `blood` and `builder`. The disk also needs our compiler's source and Ironworks's own, for
example in `/src` and `/os`, and 6 GB of memory is plenty.

Once for each new compiler, Ironworks makes the standard library: `cd /src`, then `blood build --std-store /here/store`,
then `mv store /bin/std-store`. To compile single files, put `build/on-ironworks/library` in `/bin` too. After that, `tools/on-ironworks/commands.sh` prints the commands that build Ironworks. There are
about twenty, because Ironworks can't run a list of commands from a file yet.

### How a few files become a program

`blood game.blood board.blood` copies those files and `/bin/library` into `.blood/one/game`, builds there, links, and moves the
result to where you are. So other files next to them don't matter, and mistakes have the file's own name and line numbers.
Two files can't have the same name, even in different folders. `tools/on-ironworks/source_files.blood` does this. Only that form is special: with a `workspace.blood`, `blood build` works as on the Mac.

In each new folder, the compiler would first check all of Blood's library again. That took 18 seconds, and more than 1 GB of
memory. So what it found out can be kept in `/bin/library/cache`, where it looks for anything that isn't in the folder's own
`.blood/cache`. Once for each new compiler: compile a file in a new folder, then copy `k2-std` and `objs` from its
`.blood/cache/blood` to `/bin/library/cache/blood`. Nothing else from there: the rest changes, and belongs to one folder.

### How to build the compiler on Ironworks

`build.sh` also leaves the source this needs in `build/on-ironworks/blood`. Copy that folder onto the disk as `/blood`. Make a
folder `out` in it, and put `start.o`, `memory.o`, `unix.o` and `unix.ld` from `build/on-ironworks` there. The library has to be made first, as above. Then, with 16 GB of memory:

    cd /blood
    blood build programs.main --emit staticlib --target aarch64-unknown-linux-musl -o out/blood.a
    builder program out/unix.ld out/blood.elf out/start.o out/memory.o out/unix.o out/blood.a program_main=program_blood

`out/blood.elf` is the new compiler. If its source hasn't changed, it's the same file as `/bin/blood`.

| In QEMU on an Apple silicon Mac, 8 cores | Before | Now |
|---|---|---|
| Ironworks's kernel | over 55 s | 22 s. With its programs and all the linking, 15 s if the library has been checked before |
| The standard library, once for each compiler | not noted | 50 s |
| The compiler | not tried | about 9 minutes |

On average 5 of the 8 cores are busy while it builds the compiler, and 3 while it builds the kernel.
What it waits for now is mostly its own threads taking turns, not the disk. `trace` shows it.

### What the compiler gets from Ironworks

The compiler expects Unix: files with numbers, paths, and about a hundred C functions. `tools/on-ironworks/files.blood` gives
it those, inside the program, on top of handles. So it can't reach more than the folder it was started in, which it
sees as `/here`, and `/bin`. What's simpler than on Unix:

- A file is saved when it's closed, not before, even if the program asks.
- There are no links, and a locked file isn't locked for other programs.
- It does one thing at once for each GB of memory, up to the number of cores. By itself the compiler would want 2 GB for each.
- 54 functions, such as the ones for the network, only print their name and fail.
- Only release builds work, because that's all the library is made for.
- `/` can be opened, but not listed. It only leads to the folders above.

#### Speed work

The goal was for Ironworks to use Blood's generator every day. Timed in QEMU on the same evening, in tenths of a
nanosecond for each step:

| | Before inlining | Now | LLVM |
|---|---|---|---|
| Sort with a rule of your own | 1138-1202 | 430-448 | 534-546 |
| Sort numbers | 123-137 | 94-98 | 58-59 |
| Short list | 266 | 119-122 | 74-79 |
| Text with numbers in it | 725-741 | 388-412 | 202-226 |
| Map, add and look up | 218 | 110 | 76 |
| Add to a list | 44-45 | 32-38 | 27-29 |
| Read a list by number | 7 | 7 | 4 |
| Bytes | 37 | 41 | 38 |
| Primes | not noted | 24-25 | 22-23 |

What made the difference: small functions are placed inline, also from other files. A function with one or two
callers can be bigger, and one that calls what it's given can be much bigger, because then a sort's rule becomes
part of the sort. Tables that never change are read where they are.

What could still be gained:

- Loops over lists and plain sorting: LLVM handles several steps at once, and this generator doesn't.
- Text: the small functions that join pieces are still called one after another.
- The kernel file is 7.3 MB, against 6.3 MB with LLVM.
- A clean build takes about 4 seconds, much like the official compiler.
- About 50 functions aren't fully optimised. Nearly all of them only run when something has crashed.
- Vectors: they stay in registers now, and each step is one instruction. Before, every step went through memory, and the film decoder was
  three times slower with vectors than without. Steps that the generator still does one number at a time are the less common ones, such as
  shifting 4 or 8 numbers at once. Hashing with plain numbers, which the library does for Ironworks since then, hasn't been compared again.
- A function that reads two constant tables may still copy them to the stack first, because the generator gives both the same place. Make
  them one table if it matters.
- For the network, see below. For the disks, and for anything else that's slow, there's `trace`: see `tracing.md`.

`parallels.sh` builds again before it starts, so to run LLVM's version there, set `BLOOD` for it too.

`BLOOD_NATIVE_ARM64=half0` and `half1` are for testing. Each gives half the functions to LLVM, so the two
kinds of code call each other all the time.

## The network, for programs

A program gets a handle for the network, next to its terminal and its folder. Writing with it means connecting, and reading means
looking up addresses, so a program can be given one, both or neither. A connection is a handle too: you read, write and close it like a
file. What arrives waits in the kernel, and the other side is told to hold on when there's no more room. That starts at 256 KB in each
direction, and grows to 4 MB while a program keeps up.

There can be a connection for each 4 MB of memory, so 768 with 3 GB, and one program can have about 1,000 files and connections open. A program can't
wait for others to connect to it yet.

Connections used to have a thread each and room for 64 KB, and waited for a confirmation after every few packets. Now the network thread hands each packet
straight to its connection, and TCP follows today's standards. `kernel/network/tcp.blood` lists them. In Parallels with 8 cores, megabytes a second, every byte checked:

| | Before | Now |
| --- | --- | --- |
| Down, one connection | 11 | 100 |
| Up, one connection | 2 | 91 |
| Down, 20 connections | 59 | 1,618 |
| Up, 20 connections, with 4 cores | not measured | 67 |
| To the Mac itself, 5 connections | not measured | 917 down, 1,396 up |

The first four go through what Parallels puts between its machines and the world. That has a small TCP of its own, which allows 32 KB on the way, and loses
packets when more than about 256 come at once. With 2% of packets lost in both directions on purpose, everything still arrives right, at 5 to 29 MB a second
for one connection.

The network card can't wake us yet, so we look for packets ourselves: 5,000 times a second while there's traffic, and 250 times when it's quiet.

Addresses of names are remembered for as long as they're valid, but at most an hour and never on the disk. So are the cards of computers nearby, for a minute.

Random numbers come from the kernel. Parallels has no device for them, so they come from tiny differences in how long things take,
mixed with SHA-256. `kernel/hardware/random.blood` says how, and how much they were measured to be worth. If they look too regular, there
are none, and secure connections say they can't start.

## Secure connections (TLS)

AWS-LC does the cryptography, which is what Blood's README recommends for real use, through its `tls.awslc` package. Blood's own
TLS isn't finished or audited. It runs in the program that uses it, never in the kernel. It bends the rule about outside tools,
which is fine for now: we need something, and security code isn't the place to start from nothing.

It comes ready-made for Linux, and our linker reads that. `tools/secure/c_functions.c` has the C functions it expects. Those and
Blood's own small C file are compiled on the Mac with clang, because Ironworks has no C compiler. So programs that use
secure connections can't be built on Ironworks yet.

`tools/secure/links.blood` has the connections and asks for pages. It only speaks TLS 1.3. (The browser also knows TLS 1.2: see below.) It refuses a certificate that has run
out, isn't valid yet, is for another name, or comes from a company that isn't on Mozilla's list, which is in
`/bin/library/certificates.pem`. An answer that was cut off is refused too, and so is going from a secure address to an
insecure one.

Not done: a time limit for a server that stays silent (Ctrl-C works), TLS 1.2 for these programs, and using the CPU's own instructions for
encryption. Without those it reached about 16 MB a second in Parallels.

## Programs with a window

A program can draw in the window of the terminal it runs in. `kernel/windows/pictures.blood` does the kernel's side.

- **It sends a picture, or only the part that changed.** The kernel keeps a copy, so a program that's busy or stuck still has a window that
  can be moved and covered. When the program ends, the terminal's text is back.
- **It asks for what happened**: the window's size, the desktop's colours, the mouse, the wheel (in 120ths of a step, as trackpads send small parts) and keys. If it doesn't ask for a while, old mouse
  moves are dropped, but never the last size or colours.
- **It gets every key**, also Ctrl-C. The red button always ends it, whatever it's doing.
- **It only hears about its own window**, and only draws there. The title bar is ours.

`system.blood` has `show_in_window`, `next_window_events`, `set_window_title` and `set_window_pointer`.

## The browser

`browser` and `browse` use the engine of [Blood Browser](https://github.com/context-dot-dev/blood-browser), which is written in Blood. The engine reads
pages, runs their scripts and draws them, but it can't reach the network or a file by itself. It sends a message for everything it wants.

- For `browse`, `tools/browser/browse/browse.blood` answers: pages and style sheets, and nothing else.
- For `browser`, Blood Browser's own network code does, in a second thread: pictures, scripts, cookies and so on. It refuses addresses of files.
  `tools/browser/window/browser.blood` is the rest: the bar at the top, the mouse, the keys and the window.

Blood Browser comes with encryption of its own that nobody has checked. We use AWS-LC instead: `tools/browser/netio/tls.blood` takes its place. The network
code was made for Linux, so `tools/on-ironworks/sockets.blood` turns what it asks for into our calls. Names are looked up by the kernel when it connects.

Some servers know nothing newer than TLS 1.2, such as xkcd.com and the ones with Vimeo's films. The browser talks to those too, but only with fresh keys
for every connection (ECDHE) and ciphers that notice changes (AES-GCM and ChaCha20-Poly1305). Everything about certificates is checked as before. A server
that knows TLS 1.3 gets that, and if someone in between tries to talk the two down to 1.2, the browser refuses. It was tried in Parallels with 28 servers:
good ones, and ones with TLS 1.0 and 1.1, old ciphers, wrong, expired and made-up certificates, and one in between that changed what the browser offered.

The browser keeps the last picture of a page (`tools/browser/window/kept.blood`). Scrolling moves that and draws only the strip that came
into view. An animation, a pinned header or a box that scrolls draws only its own place. Drawing everything for each step was fine for text, but
pictures, shadows and blurs took up to a third of a second. If it isn't sure what changed, it draws the whole window: so a page
whose script changes its content all the time still is as slow as it was. With the mouse over an embedded page that has nothing
to scroll, such as a video, the page around it scrolls.

Its makers use Blood 0.0.21. `tools/browser/engine.patch` has the changes for ours and for Ironworks. Our own generator and linker make all of it, 360,000
lines and a 44 MB program. That takes too much memory to do on Ironworks for now.

Everything of a page is in one program, with the rights of that program: the network and its window. A mistake in the engine
could give those to a page. It can't reach your files. A folder of its own, and a program for each page, come later: see
[users-and-rights.md](users-and-rights.md).

**For later:** make `browse` and `browser` one program, called `browser`, that can also show a page as text. Both have nearly the whole engine
in them, 42 and 44 MB, so that saves 42 MB on the disk.

## Git

`tools/git` is a Git of our own. Blood's `git` package does the reading, and this adds the rest: new commits, downloading, sending,
and putting files in the folder. It knows `init`, `clone`, `status`, `diff`, `add`, `commit`, `log`, `branch`, `switch`, `merge`,
`pull`, `push` and `config`.

What comes from another computer isn't trusted. Every object in a download is unpacked and its name worked out again before any of
it is used. Names that could reach outside the folder or into `.git` are refused, also the ways around that which FAT allows.

`push` asks for an access token each time, doesn't show it, doesn't save it, and only sends it over a secure connection.
If `/home/atom/token.txt` has a token for that place, atom's `git` uses that and doesn't ask. Only programs that are granted `token` can read
that file, and that's just `git`. `add` refuses a file with one of these tokens in it, so that it can't be sent by mistake.

`merge` and `pull` work everything out before they touch a file. So a merge that can't be done changes nothing. They write down
what they're about to change first, so if the power goes halfway, `git merge --abort` puts it all back. Nothing that isn't in a
commit is overwritten: `switch`, `merge` and `pull` stop and name the file. Lines are combined by Blood's `diff` package. Its
results were the same as the real Git's in 687 random merges.

Not done: noticing that a file was renamed. If one side renames a file and the other changes it, that's a conflict. If two branches
were merged into each other both ways, only one of their common commits is used, where the real Git combines them.
FAT has no links and doesn't know which files are programs. Links become small files with the address in them. Both are
kept as they were when you commit.

## Known gaps

- When a program fills the memory with busy copies of itself, a new window prints "Restarting the command prompt."
  over and over until there's room. Once in eight tries, a single Ctrl-C didn't register then.
- Blood's runtime only makes a mistake visible if it uses a blocked address. It asks to block freed memory with `mprotect`,
  which does nothing in programs yet.
- A program keeps some memory it has finished with, to use again: tens of MB after it has used a lot. Blood's runtime
  has caches of its own on top of that, up to 64 MB for each thread.
- A program keeps an open file in memory, all in one stretch, and saves it whole when it closes it. So it can't open
  files that don't fit there, and a file being written can take up to three times its size for a moment. If
  two programs change one file at once, the last to close it wins.
- A handle for a folder is really its path. If the folder is moved and another takes its name, the handle means that one.
- In Parallels, programs can read the CPU's cycle counter, though Ironworks forbids it. QEMU does stop them. It gives
  away timing, not memory.
- Tricks that work out the kernel's memory from timing, like Meltdown, aren't dealt with. On CPUs that have
  that problem, the kernel can't stay in a program's page tables.

## Not decided

- Whether personalities stay in the kernel. Inside is simpler and faster, and is what FreeBSD does for Linux.
  Outside, a mistake in one couldn't hurt the kernel. I'd start inside, in a folder of its own, using only
  the functions our own calls use, so that it can move later.
- Whether the window system and drivers move out of the kernel too, and when.
- What our programs are called. "ELF file with an Ironworks mark" isn't a name.
