# Unsafe code in BloodOS

Blood checks ordinary code: a list can't be read past its end, and memory can't be used after it's
freed. The code below goes around that, by using memory at an address, so a mistake in it can damage
anything. All of BloodOS shares one memory, so nothing contains the damage.

`run.sh` stops if a file has unsafe code and isn't listed here. `./unsafe.sh list` counts the places.

## Rules

1. Use `kernel/memory/checked.blood`. A `Memory` knows its size, and `get32`, `set32` and the others
   stop the thread, with a message, rather than go outside it.
2. If that can't work, keep the unsafe part small, and add the file here with the reason.
3. Never trust a number from a device, a disk or the network as an address or a size. Check it first.
4. Don't use checked memory while holding a lock, unless you're sure it's inside. A thread that stops
   keeps its locks.

A check compares numbers that the caller already has, and nothing is shared between cores. In
Parallels, 3 million reads took about 4 ms with or without it, and `testdisk` took the same time.

## Where it is

| File | Why |
|---|---|
| `boot/start.S` | The first instructions, before Blood can run |
| `boot/uefi.S` | Starting from the firmware, before Blood can run |
| `boot/cpu.S` | The helpers that everything below goes through, and controlling the CPU |
| `kernel/memory/checked.blood` | **The checks themselves.** Every read and write here goes through `place_in` |
| `kernel/memory/heap.blood` | Keeps its notes in the memory it hands out |
| `kernel/memory/mmu.blood` | Fills in the CPU's page tables |
| `kernel/hardware/cpu.blood` | Says what the assembly helpers are |
| `kernel/hardware/cores.blood` | Wakes the other cores |
| `kernel/hardware/interrupts.blood` | Interrupt controller registers |
| `kernel/hardware/timer.blood` | Each core's own record |
| `kernel/hardware/console.blood` | Serial port registers |
| `kernel/hardware/keyboard.blood` | Serial port registers |
| `kernel/hardware/machine.blood` | Reads the firmware's tables |
| `kernel/hardware/pci.blood` | Devices' settings |
| `kernel/hardware/virtio.blood` | Queues shared with devices, and their registers |
| `kernel/hardware/screen.blood` | Draws straight into the screen's memory |
| `kernel/hardware/disks/disks.blood` | The list of disks and each controller's record. Data goes through checked memory |
| `kernel/hardware/disks/nvme.blood` | Queues shared with the disk, and its registers |
| `kernel/hardware/disks/virtio_disks.blood` | Requests shared with the disk |
| `kernel/hardware/network/network_card.blood` | Packets and queues shared with the card |
| `kernel/hardware/graphics/card.blood` | Requests shared with the card |
| `kernel/hardware/graphics/gpu_screen.blood` | Pictures shared with the card |
| `kernel/hardware/usb/controller.blood` | Queues shared with the controller, and its registers |
| `kernel/hardware/usb/devices.blood` | Descriptions that devices send |
| `kernel/hardware/usb/keys.blood` | What a keyboard sends |
| `kernel/hardware/usb/mouse.blood` | What a mouse sends |
| `kernel/threads/scheduler.blood` | Threads' records and stacks |
| `kernel/threads/thread.blood` | Threads' records and stacks |
| `kernel/threads/turns.blood` | A number that several cores change |
| `kernel/windows/desktop.blood` | The desktop's record, which every core uses |
| `kernel/windows/terminal.blood` | Terminals' text and keys, which every core uses |
| `kernel/windows/draw.blood` | Reads a copy of the two above |
| `kernel/network/network.blood` | The network's record, which every core uses |
| `kernel/network/inbox.blood` | Packets waiting for a thread |
| `kernel/network/dhcp.blood` | The network's record |
| `kernel/network/names.blood` | The network's record |
| `kernel/network/tcp.blood` | The network's record |
| `kernel/network/packets.blood` | Hands a finished packet to the card |
| `kernel/files/fat32.blood` | The record of the disk with files. The rest is checked |
| `kernel/runtime/format.blood` | C text and arguments from Blood's runtime |
| `kernel/runtime/system.blood` | What Blood's runtime expects of an operating system |
| `kernel/start.blood` | Clears memory at startup |
| `kernel/shell/shell.blood` | Hands a command's text to its thread, and says what its functions are |
| `kernel/shell/network_commands.blood` | Reads the network's record |
| `kernel/shell/file_commands.blood` | Reads which command to run |
| `kernel/shell/disk_commands.blood` | Says what its thread function is |
| `kernel/shell/demo.blood` | Says what its thread functions are |
| `kernel/runtime/runtime.blood` | Says what the functions of Blood's runtime are |
| `kernel/runtime/keep.blood` | Lists functions that only the linker uses |
