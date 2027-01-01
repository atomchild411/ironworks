#!/bin/bash
# Builds Ironworks and boots it in QEMU, in this terminal. Use
#   ./run.sh window   for a window with a keyboard, mouse, disks and network, started by UEFI firmware
#   ./run.sh build    to build only
#   ./run.sh debug    to build with debug info and wait for a debugger on port 12399
# See parallels.sh for running it in Parallels.
# Set CORES=1 (up to 8, or more with `window`) to change how many CPU cores it has, and MEMORY=4 (up to 63) for gigabytes of memory.
# Our own compiler builds everything but `debug`, and compiler.sh makes it first if it has to.
# Set BLOOD=/path/to/blood to use another, such as BLOOD=$PWD/toolchain/blood for the official one, which uses LLVM.
# `debug` needs LLVM and Rust. LLVM_BIN=/path/to/llvm/bin says where LLVM is.
set -euo pipefail
cd "$(dirname "$0")"
MODE=${1:-run}
case $MODE in
  run|build|window) OUT=build; BLOODFLAGS=() ;;
  debug) OUT=build/debug; BLOODFLAGS=(--dev --symbols) ;;
  *) echo "usage: run.sh [window|build|debug]" >&2; exit 2 ;;
esac
mkdir -p $OUT
OFFICIAL=$PWD/toolchain/blood
OWN=$PWD/toolchain/own/blood
# What Blood keeps between builds stays in this folder.
mkdir -p build/cache
export XDG_CACHE_HOME=${XDG_CACHE_HOME:-$PWD/build/cache}
QEMU=${QEMU:-qemu-system-aarch64}
need() { command -v "$1" >/dev/null || { echo "Ironworks needs '$1', which isn't here" >&2; exit 1; }; }
need "$OFFICIAL"
if [ -z "${BLOOD:-}" ] && [ $MODE = debug ]; then BLOOD=$OFFICIAL; fi # our compiler doesn't write debug information
if [ -z "${BLOOD:-}" ]; then
  SOURCE=${BLOOD_SOURCE:-$PWD/../blood-ironworks}
  if [ ! -x "$OWN" ] || [ -n "$(find "$SOURCE/compiler" "$SOURCE/std" -name '*.blood' -newer "$OWN" 2>/dev/null | head -1)" ]; then ./compiler.sh; fi
  BLOOD=$OWN
  # Blood's own generator writes all the code. If there's something it can't write, the build stops and says so.
  export BLOOD_NATIVE_ARM64=1
fi
need "$BLOOD"
[ $MODE = build ] || need "$QEMU"

./unsafe.sh

# Our own assembler and linker, which are written in Blood. They're Mac programs, so the official Blood makes them.
BUILDER=$PWD/build/builder
if [ -n "$(find tools/builder toolchain/blood -newer $BUILDER 2>/dev/null || echo new)" ]; then
  (cd tools/builder && env -u BLOOD_NATIVE_ARM64 "$OFFICIAL" build builder.main -o "$BUILDER")
fi

# Blood has no bare-metal target, so build an ARM Linux library and link it without Linux.
(cd kernel && "$BLOOD" build ironworks.main ${BLOODFLAGS[@]+"${BLOODFLAGS[@]}"} --emit staticlib \
  --target aarch64-unknown-linux-musl -o ../$OUT/libironworks.a)

# The programs that run outside the kernel. They're all in one library, and each links its own part of it.
mkdir -p $OUT/programs
(cd programs && "$BLOOD" build programs.main --emit staticlib --target aarch64-unknown-linux-musl -o ../$OUT/libprograms.a)
"$BUILDER" assemble boot/memory.S $OUT/memory.o
"$BUILDER" assemble programs/start.S $OUT/programs/start.o
for p in $(sed -n 's/^program \([a-z]*\)$/\1/p' boot/programs.S); do
  "$BUILDER" program programs/program.ld $OUT/programs/$p.elf $OUT/programs/start.o $OUT/memory.o $OUT/libprograms.a program_main=program_$p
done

# The machine's clock says what time it is in UTC. Tell the kernel how far this Mac is from that, in minutes.
Z=$(date +%z)
ZONE_MINUTES=$(( ${Z:0:1}(10#${Z:1:2} * 60 + 10#${Z:3:2}) ))
KERNEL=()
if [ $MODE = debug ]; then
  # Our linker leaves out what a debugger needs, so this one still comes from LLVM's tools.
  CLANG=${LLVM_BIN:-/opt/homebrew/opt/llvm@23/bin}/clang
  need "$CLANG"; need rustc
  LLD=$(rustc --print sysroot)/lib/rustlib/$(rustc -vV | sed -n 's/^host: //p')/bin/rust-lld
  for f in "$PWD"/boot/{start,cpu,programs,memory}.S; do
    o=$OUT/$(basename "${f%.*}").o
    "$CLANG" --target=aarch64-none-elf "-DZONE_MINUTES=($ZONE_MINUTES)" -Wa,-I,$OUT -g -c "$f" -o "$o"
    KERNEL+=("$o")
  done
  "$LLD" -flavor gnu -T boot/link.ld --gc-sections "${KERNEL[@]}" $OUT/libironworks.a -o $OUT/ironworks.elf
else
  for f in start cpu programs memory; do
    "$BUILDER" assemble boot/$f.S $OUT/$f.o -I$OUT "-DZONE_MINUTES=($ZONE_MINUTES)"
    KERNEL+=($OUT/$f.o)
  done
  "$BUILDER" link boot/link.ld $OUT/ironworks.elf "${KERNEL[@]}" $OUT/libironworks.a
  # The same kernel inside a UEFI program, for machines with firmware, such as Parallels.
  "$BUILDER" memory boot/link.ld $OUT/ironworks.bin "${KERNEL[@]}" $OUT/libironworks.a
  "$BUILDER" assemble boot/uefi.S $OUT/uefi.o -I$OUT
  mkdir -p $OUT/disk/EFI/BOOT
  "$BUILDER" efi $OUT/uefi.o $OUT/disk/EFI/BOOT/BOOTAA64.EFI
fi
echo "built $OUT/ironworks.elf"
[ $MODE = build ] && exit 0
if [ $MODE = window ]; then
  FIRMWARE=${FIRMWARE:-$(dirname "$(dirname "$(command -v "$QEMU")")")/share/qemu/edk2-aarch64-code.fd}
  [ -f "$FIRMWARE" ] || { echo "Ironworks needs QEMU's UEFI firmware, which isn't at $FIRMWARE" >&2; exit 1; }
  # Two disks to use, which keep what's on them. Ironworks itself starts from a third, made from build/disk.
  mkdir -p disks
  for d in blk scsi; do [ -f disks/$d.img ] || dd if=/dev/zero of=disks/$d.img bs=1 count=0 seek=8g 2>/dev/null; done
  # The highmem settings put every device where Ironworks can reach it.
  exec "$QEMU" -M virt,gic-version=3,highmem-ecam=off,highmem-mmio=off -cpu max -smp ${CORES:-4} -m ${MEMORY:-0.5}G -bios "$FIRMWARE" -no-reboot \
    -monitor none -serial stdio -netdev ${NETDEV:-user},id=net -device virtio-net-pci,netdev=net -device virtio-gpu-pci -device qemu-xhci -device usb-kbd -device usb-tablet \
    -drive if=none,id=boot,format=raw,file=fat:rw:$OUT/disk -device virtio-blk-pci,drive=boot,bootindex=0 \
    -drive if=none,id=blk,format=raw,file=disks/blk.img -device virtio-blk-pci,drive=blk \
    -drive if=none,id=scsi,format=raw,file=disks/scsi.img -device virtio-scsi-pci -device scsi-hd,drive=scsi \
    ${QEMU_EXTRA:-}
fi
EXTRA=()
if [ $MODE = debug ]; then
  EXTRA=(-S -gdb tcp:127.0.0.1:12399)
  (sleep 1; echo "waiting for the debugger on port 12399") &
fi
exec "$QEMU" -M virt -cpu max -smp ${CORES:-4} -m ${MEMORY:-0.25}G -nographic -no-reboot -monitor none -serial stdio -kernel $OUT/ironworks.elf ${EXTRA[@]+"${EXTRA[@]}"}
