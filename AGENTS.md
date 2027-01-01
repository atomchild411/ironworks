# Ironworks

An operating system for 64-bit ARM, written in Blood, that runs in Parallels and QEMU. `README.md` says what everything is and how
to use it. This is for whoever changes it, people and programs alike.

**Goal:** Ironworks builds itself and its compiler, with no outside tools. Until then the Mac helps. Don't add a new
thing we'd depend on without asking.

## Read first

- `README.md`: what each file is for, and the commands.
- `UNSAFE.md`: before you touch memory by address. It has the rules.
- `kernel/hardware/cpu.blood`, at the top: before you share data between cores.
- `docs/userland.md`: programs, system calls, and building Ironworks on Ironworks. Also what's decided and what isn't.
- `docs/tracing.md`: before you look into why something is slow.
- `docs/users-and-rights.md`: users, and what programs may do. Programs only get what they're granted; the rest is a design.

Our compiler is a fork of Blood, in `../blood-ironworks`, and has an `AGENTS.md` of its own. Its `skills/blood/SKILL.md` teaches the language.

## Build and run

    ./run.sh build                          # build; also checks UNSAFE.md
    ./run.sh                                # in this terminal, with QEMU. No disks
    ./parallels.sh                          # in Parallels, with its disk
    BLOOD=$PWD/toolchain/blood ./run.sh     # with the official compiler and LLVM, to compare

## Rules

- **Slow? Trace it.** Use `trace`, and add a probe if none fits. Don't add code to time something and take it out again.
- **Use checked memory** (`kernel/memory/checked.blood`). A new file with unsafe code goes in `UNSAFE.md`, with the reason.
- **Trust nothing from outside:** not a device, a disk, the network, or a program. Check sizes and addresses first.
- **Assume several cores.** Say what protects anything they share. Test with 1, 4 and 8.
- **Files survive power cuts.** The order of writes in `kernel/files/held_changes.blood` is there for that. If you change it, test it by
  playing back a log of every write and stopping at many points.
- **Detect, don't assume.** Memory, cores, disks and the screen's size come from the machine.
- **Our own system calls.** They don't copy Linux's or anyone's. Other systems would be layers on top, later.
- **It has to work in Parallels.** QEMU is handy for tests, but it isn't the goal.
- **Keep both ways to draw working:** with the graphics card, and without.

## Style

- Names are plain words: `wait_for_turn`, not `acquire_sem`. They have to be unique in the whole kernel, which is one namespace.
- Comments say why, in short sentences. Start each file with what it's for.
- Messages to the user say what happened and what to do, without jargon.
- Keep it small. No options that nobody asked for.

## When you're done

- Update `README.md` and the file in `docs/` that covers it, in the same commit.
- Say what you tested, and where: QEMU, Parallels, or both. Say what you didn't.
- This repository is public. Nothing private goes in: no real names, addresses, keys, or paths on your computer.
