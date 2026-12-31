#!/bin/bash
# Builds BloodOS and boots it in QEMU, in this terminal. Use
#   ./run.sh window   for a window with a keyboard, mouse, disks and network, started by UEFI firmware
#   ./run.sh build    to build only
#   ./run.sh debug    to build with debug info and wait for a debugger on port 12399
# See parallels.sh for running it in Parallels.
# Set CORES=1 (up to 8, or more with `window`) to change how many CPU cores it has, and MEMORY=4 (up to 63) for gigabytes of memory.
# Set BLOOD=/path/to/blood or LLVM_BIN=/path/to/llvm/bin to override the tools.
set -euo pipefail
cd "$(dirname "$0")"
MODE=${1:-run}
case $MODE in
  run|build|window) OUT=build; BLOODFLAGS=() ;;
  debug) OUT=build/debug; BLOODFLAGS=(--dev --symbols) ;;
  *) echo "usage: run.sh [window|build|debug]" >&2; exit 2 ;;
esac
mkdir -p $OUT
BLOOD=${BLOOD:-$PWD/toolchain/blood}
CLANG=${LLVM_BIN:-/opt/homebrew/opt/llvm@23/bin}/clang
QEMU=${QEMU:-qemu-system-aarch64}
for t in "$BLOOD" "$CLANG" rustc "$QEMU"; do
  command -v "$t" >/dev/null || { echo "BloodOS needs '$t', which isn't here" >&2; exit 1; }
done
RUST=$(rustc --print sysroot)/lib/rustlib
LLD=$RUST/$(rustc -vV | sed -n 's/^host: //p')/bin/rust-lld
BUILTINS=$(ls "$RUST"/aarch64-unknown-none/lib/libcompiler_builtins-*.rlib 2>/dev/null | head -1 || true)
[ -n "$BUILTINS" ] || { echo "run: rustup target add aarch64-unknown-none" >&2; exit 1; }

./unsafe.sh

# Blood has no bare-metal target, so build an ARM Linux library and link it without Linux.
(cd kernel && "$BLOOD" build bloodos.main ${BLOODFLAGS[@]+"${BLOODFLAGS[@]}"} --emit staticlib \
  --target aarch64-unknown-linux-musl -o ../$OUT/libbloodos.a)

# The programs that run outside the kernel. They're all in one library, and each links its own part of it.
mkdir -p $OUT/programs
(cd programs && "$BLOOD" build programs.main --emit staticlib --target aarch64-unknown-linux-musl -o ../$OUT/libprograms.a)
"$CLANG" --target=aarch64-none-elf -c programs/start.S -o $OUT/programs/start.o
for p in $(sed -n 's/^program \([a-z]*\)$/\1/p' boot/programs.S); do
  "$LLD" -flavor gnu -T programs/program.ld --gc-sections --defsym=program_main=program_$p -z max-page-size=4096 \
    $OUT/programs/start.o $OUT/libprograms.a "$BUILTINS" -o $OUT/programs/$p.elf
  printf '\xb1' | dd of=$OUT/programs/$p.elf bs=1 seek=7 conv=notrunc 2>/dev/null # the mark that says it's for BloodOS
done

OBJECTS=()
# The machine's clock says what time it is in UTC. Tell the kernel how far this Mac is from that, in minutes.
Z=$(date +%z)
ZONE_MINUTES=$(( ${Z:0:1}(10#${Z:1:2} * 60 + 10#${Z:3:2}) ))
for f in "$PWD"/boot/{start,cpu,programs}.S; do
  o=$OUT/$(basename "${f%.*}").o
  "$CLANG" --target=aarch64-none-elf "-DZONE_MINUTES=($ZONE_MINUTES)" -Wa,-I,$OUT -g -c "$f" -o "$o"
  OBJECTS+=("$o")
done
"$LLD" -flavor gnu -T boot/link.ld --gc-sections "${OBJECTS[@]}" \
  $OUT/libbloodos.a "$BUILTINS" -o $OUT/bloodos.elf
# The same kernel inside a UEFI program, for machines with firmware, such as Parallels.
"${CLANG%clang}llvm-objcopy" -O binary $OUT/bloodos.elf $OUT/bloodos.bin
"$CLANG" --target=aarch64-unknown-windows -Wa,-I,$OUT -c boot/uefi.S -o $OUT/uefi.o
mkdir -p $OUT/disk/EFI/BOOT
"$LLD" -flavor link -subsystem:efi_application -entry:efi_main -nodefaultlib \
  -out:$OUT/disk/EFI/BOOT/BOOTAA64.EFI $OUT/uefi.o
echo "built $OUT/bloodos.elf"
[ $MODE = build ] && exit 0
if [ $MODE = window ]; then
  FIRMWARE=${FIRMWARE:-$(dirname "$(dirname "$(command -v "$QEMU")")")/share/qemu/edk2-aarch64-code.fd}
  [ -f "$FIRMWARE" ] || { echo "BloodOS needs QEMU's UEFI firmware, which isn't at $FIRMWARE" >&2; exit 1; }
  # Two disks to use, which keep what's on them. BloodOS itself starts from a third, made from build/disk.
  mkdir -p disks
  for d in blk scsi; do [ -f disks/$d.img ] || dd if=/dev/zero of=disks/$d.img bs=1 count=0 seek=64m 2>/dev/null; done
  # The highmem settings put every device where BloodOS can reach it.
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
exec "$QEMU" -M virt -cpu max -smp ${CORES:-4} -m ${MEMORY:-0.25}G -nographic -no-reboot -monitor none -serial stdio -kernel $OUT/bloodos.elf ${EXTRA[@]+"${EXTRA[@]}"}
