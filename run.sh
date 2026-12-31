#!/bin/bash
# Builds BloodOS and boots it in QEMU. Use `./run.sh build` to build only, or
# `./run.sh debug` to build with debug info and wait for a debugger on port 12399.
# See parallels.sh for running it in Parallels.
# Set CORES=1 (up to 8) to change how many CPU cores it has.
# Set BLOOD=/path/to/blood or LLVM_BIN=/path/to/llvm/bin to override the tools.
set -euo pipefail
cd "$(dirname "$0")"
MODE=${1:-run}
case $MODE in
  run|build) OUT=build; BLOODFLAGS=() ;;
  debug) OUT=build/debug; BLOODFLAGS=(--dev --symbols) ;;
  *) echo "usage: run.sh [build|debug]" >&2; exit 2 ;;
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

# Blood has no bare-metal target, so build an ARM Linux library and link it without Linux.
(cd kernel && "$BLOOD" build bloodos.main ${BLOODFLAGS[@]+"${BLOODFLAGS[@]}"} --emit staticlib \
  --target aarch64-unknown-linux-musl -o ../$OUT/libbloodos.a)
OBJECTS=()
for f in "$PWD"/boot/{start,cpu}.S; do
  o=$OUT/$(basename "${f%.*}").o
  "$CLANG" --target=aarch64-none-elf -g -c "$f" -o "$o"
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
EXTRA=()
if [ $MODE = debug ]; then
  EXTRA=(-S -gdb tcp:127.0.0.1:12399)
  (sleep 1; echo "waiting for the debugger on port 12399") &
fi
exec "$QEMU" -M virt -cpu max -smp ${CORES:-4} -m 256M -nographic -no-reboot -monitor none -serial stdio -kernel $OUT/bloodos.elf ${EXTRA[@]+"${EXTRA[@]}"}
