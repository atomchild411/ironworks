#!/bin/bash
# Prints the commands that build Ironworks on Ironworks, for the folder its source is in. What they make goes into `out`.
set -euo pipefail
cd "$(dirname "$0")/../.."
A="--emit staticlib --target aarch64-unknown-linux-musl"
offset=$(date +%z) # like -0930
minutes=$((${offset:0:1}(10#${offset:1:2} * 60 + 10#${offset:3:2})))
echo "echo 'Workspace { members: [\"programs\", \"kernel\"] }' > workspace.blood"
echo "mkdir out"
echo "mkdir out/programs"
echo "builder assemble programs/start.S out/programs/start.o"
echo "builder assemble boot/memory.S out/memory.o"
echo "blood build programs.main $A -o out/libprograms.a"
for p in $(sed -n 's/^program \([a-z]*\)$/\1/p' boot/programs.S); do
    echo "builder program programs/program.ld out/programs/$p.elf out/programs/start.o out/memory.o out/libprograms.a program_main=program_$p"
done
echo "blood build ironworks.main $A -o out/libironworks.a"
for f in start cpu programs; do echo "builder assemble boot/$f.S out/$f.o -Iout -DZONE_MINUTES=($minutes)"; done
PARTS="out/start.o out/cpu.o out/programs.o out/memory.o out/libironworks.a"
echo "builder link boot/link.ld out/ironworks.elf $PARTS"
echo "builder memory boot/link.ld out/ironworks.bin $PARTS"
echo "builder assemble boot/uefi.S out/uefi.o -Iout"
echo "builder efi out/uefi.o out/BOOTAA64.EFI"
