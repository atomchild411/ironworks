# Tracing

Ironworks has probes built in, in the spirit of DTrace: they're always there, and cost next to nothing until you turn them on.
This is how we find out why something is slow. Code that times one thing and is taken out again helps once. A probe
helps every time after that, and for everyone.

## Use it

| Type | To trace |
|---|---|
| `trace sort 1000000` | One command, with everything that happens meanwhile |
| `trace on`, and later `trace off` | Everything in between |

The report has up to four parts:

1. **How many cores were busy at once.** If it's mostly one, more cores won't help, so look at what that one does.
2. **Each probe**: how often, how long in total, how long usually and at most, and how many MB. Totals add up over
   all threads, so they can be more than the time that passed. A wait inside another is in both.
3. **Where the cores were**, from looking 100 times a second on each. The second column only counts moments when a single core was busy.
   That's usually the one to make faster first. A program's functions have names if its file in `/bin` has them.
   The kernel's are addresses: look them up with `llvm-nm -n build/ironworks.elf`.

4. **Where a program was stopped**, if it broke a rule while it was traced: the function it was in, the one that called that,
   and so on. So if something crashes, type `trace` in front of it and do it again. It follows the notes that each function leaves on the stack, so if
   the program damaged those, the list is short.

## How it works

`kernel/trace/probes.blood` has the probes. Each core counts in an area of its own, so they don't need a lock and cores don't wait for
each other. The memory for that is taken the first time, about 210 KB for each core, and kept. With tracing off, a probe reads one
number and returns.

"Usually" is the middle one: each probe counts how many took less than 2 ticks of the clock, less than 4, less than 8
and so on. So it's right to within a factor of 2, which is enough to tell a disk from a lock.

To add one, take a number in `probes.blood`, name it in `probe_name` in `report.blood`, and put this around the code:

    let since = probe_start()
    ...
    probe_end(PROBE_DISK_WRITE, since)

`probe_amount` adds how many bytes it was about. System calls have probes already, with the same numbers as the calls.

Some things are always counted, for the page Running now in System Settings: how long each core was busy and worked for each program (`charge_time` in
`scheduler.blood`), and how many bytes went through the disks and the network (`count_activity` in `probes.blood`). Start there to find out which program is
the busy one. Then trace it.

## What it can't do yet

- Nothing can be asked while it runs, such as "only writes that took longer than 10 ms". DTrace has a language for that.
- For where the time went, it doesn't say who called a function, only which one it was.
- Code that runs with interrupts off isn't seen until they're on again, so it counts for what comes right after it.

## What it found first

Building the kernel on Ironworks took over 55 seconds, with one core busy most of the time. The probes said why:

- Every `look` at a file read its folders from the disk again. Now `known_folders.blood` remembers them.
- Each saved file made the disk confirm that it was safe several times, about 4,900 in all. Now `held_changes.blood` does many files at once,
  and it's under 200.
- A thread that waited for another slept for 10 ms, even if the other was done sooner. Now it tries for a moment first.
- One core calculated checksums while the others waited. The code for that used vectors, which our compiler was slow at then. Plain numbers
  are almost three times as fast.

The same build now takes 22 seconds. Each fix showed what was slow next, so measure again after every one.

Later, Running now showed the browser using a quarter of a core for a page where nothing moved, and a whole one for another. A trace said that it was
drawing. The engine keeps animations that have ended, and the window took those for a reason to draw again. Now only running ones count, and both pages
take next to nothing.
