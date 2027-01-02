# Unsafe code in Ironworks

Blood checks ordinary code: a list can't be read past its end, and memory can't be used after it's
freed. The code below goes around that, by using memory at an address, so a mistake in it can damage
anything. The whole kernel shares one memory, so nothing contains the damage. Programs in `/bin` are
the exception: they have memory of their own, and the CPU keeps them in it.

`run.sh` stops if a file has unsafe code and isn't listed here. `./unsafe.sh list` counts the places.

## Rules

1. Use `kernel/memory/checked.blood`. A `Memory` knows its size, and `get32`, `set32` and the others
   stop the thread, with a message, rather than go outside it.
2. If that can't work, keep the unsafe part small, and add the file here with the reason.
3. Never trust a number from a device, a disk or the network as an address or a size. `part_or_none` and
   `registers_or_none` check it and give back nothing if it's wrong, so a driver can give up on the device.
4. Never use an address from a program directly. The kernel may use memory that the program may not, so it would
   do the program's trespassing for it. `find_in_program` says where the memory is, or that it isn't theirs.
5. Don't use checked memory while holding a lock, unless you're sure it's inside. A thread that stops
   keeps its locks.

A check compares numbers that the caller already has, and nothing is shared between cores. In
Parallels, 3 million reads took about 4 ms with or without it, and disks, downloads and 3D were as fast
as before.

## Where it is

| File | Why |
|---|---|
| `boot/start.S` | The first instructions, before Blood can run |
| `boot/uefi.S` | Starting from the firmware, before Blood can run |
| `boot/cpu.S` | The helpers that everything below goes through, and controlling the CPU |
| `boot/memory.S` | Copies, fills and compares memory at whatever addresses it gets. Blood's own code relies on it |
| `boot/programs.S` | Holds the programs that come with Ironworks, as data |
| `kernel/memory/checked.blood` | **The checks themselves.** Every read and write here goes through `place_in` |
| `kernel/memory/heap.blood` | Keeps its notes in the memory it hands out |
| `kernel/memory/pieces.blood` | Keeps its notes in the memory that programs get, when they aren't using it |
| `kernel/memory/map.blood` | Reads the machine's description of its memory, and keeps the list of free areas |
| `kernel/memory/mmu.blood` | Fills in the CPU's page tables |
| `kernel/hardware/cpu.blood` | Says what the assembly helpers are |
| `kernel/hardware/cores.blood` | Wakes the other cores |
| `kernel/hardware/interrupts.blood` | Interrupt controller registers |
| `kernel/hardware/timer.blood` | Each core's own record |
| `kernel/hardware/console.blood` | Serial port registers |
| `kernel/hardware/keyboard.blood` | Serial port registers |
| `kernel/hardware/machine.blood` | Reads the firmware's tables |
| `kernel/hardware/screen.blood` | Draws straight into the screen's memory |
| `kernel/hardware/disks/disks.blood` | Says what its thread function is |
| `kernel/hardware/graphics/card.blood` | Says what its thread functions are |
| `kernel/hardware/graphics/gpu_screen.blood` | Reads a copy of the terminals' text |
| `kernel/hardware/sound/controller.blood` | Says what its thread function is |
| `kernel/hardware/usb/devices.blood` | Says what its thread function is |
| `kernel/threads/scheduler.blood` | Threads' records and stacks |
| `kernel/threads/thread.blood` | Threads' records and stacks |
| `kernel/threads/turns.blood` | A number that several cores change |
| `kernel/windows/desktop.blood` | The desktop's record, which every core uses |
| `kernel/windows/terminal.blood` | Terminals' text and keys, which every core uses |
| `kernel/windows/history.blood` | Terminals' records, like `terminal.blood`. The older rows themselves are checked memory |
| `kernel/windows/pictures.blood` | The fields that it keeps in terminals' records, and filling a new picture quickly. The pictures themselves are checked memory |
| `kernel/windows/draw.blood` | Reads a copy of the two above |
| `kernel/windows/form.blood` | The login box is kept in a terminal's record, like `terminal.blood`. Its size is checked before it's put there, and again when it's read |
| `kernel/windows/menus.blood` | A program's menus are kept in a terminal's record, like `terminal.blood`. Their size is checked before they're put there, and again when they're read |
| `kernel/network/network.blood` | The network's record, which every core uses |
| `kernel/network/inbox.blood` | Packets waiting for a thread |
| `kernel/network/dhcp.blood` | The network's record |
| `kernel/network/names.blood` | The network's record |
| `kernel/network/tcp.blood` | The network's record |
| `kernel/network/packets.blood` | Hands a finished packet to the card |
| `kernel/network/time_server.blood` | Says what its thread functions are |
| `kernel/windows/settings.blood` | Says what its thread functions are |
| `kernel/trace/probes.blood` | The record that says whether tracing is on. What it counts is in checked memory |
| `kernel/files/held_changes.blood` | Asks whether its thread is running a program. What it holds is in checked memory |
| `kernel/files/fat32.blood` | The record of the disk with files. The rest is checked |
| `kernel/programs/program_memory.blood` | Page tables of programs, and finding their memory |
| `kernel/programs/events.blood` | Keeps a program's registers when it comes back into the kernel |
| `kernel/programs/program_threads.blood` | Threads' and programs' records, which every core uses |
| `kernel/programs/children.blood` | Records of programs that programs start, which both of their threads use |
| `kernel/programs/full_screen.blood` | The terminal's record, which every core and the scheduler use |
| `kernel/programs/connections.blood` | The program's and the network's records. Its own are checked |
| `kernel/programs/login.blood` | The records of programs, terminals and the network card, and its own lock. Names and passwords from programs go through checked memory |
| `kernel/programs/overview.blood` | The records of other programs, while it has the turn that keeps them there. Their handles are checked |
| `kernel/programs/change_rights.blood` | Reads a program's record and marks the terminal that asks, both by address, as `login.blood` does. What the program sent is copied and checked first |
| `kernel/programs/people.blood` | The records of programs and terminals, for who they belong to. What's copied between them is checked memory |
| `kernel/programs/grants.blood` | The program's record, to note what it wanted |
| `kernel/programs/handles.blood` | The program's record. The handles themselves are checked |
| `kernel/programs/calls.blood` | The program's record |
| `kernel/programs/run.blood` | The programs that come with Ironworks, for `install`. Program files are checked |
| `kernel/runtime/format.blood` | C text and arguments from Blood's runtime |
| `kernel/runtime/system.blood` | What Blood's runtime expects of an operating system |
| `kernel/start.blood` | Clears memory at startup |
| `kernel/shell/shell.blood` | Hands a command's text to its thread, and says what its functions are |
| `kernel/shell/network_commands.blood` | Reads the network's record |
| `kernel/shell/file_commands.blood` | Reads which command to run |
| `kernel/shell/disk_commands.blood` | Says what its thread function is |
| `kernel/shell/demo.blood` | Says what its thread functions are |
| `kernel/editor/editor.blood` | Says what its thread function is |
| `kernel/runtime/runtime.blood` | Says what the functions of Blood's runtime are |
| `kernel/runtime/keep.blood` | Lists functions that only the linker uses |
