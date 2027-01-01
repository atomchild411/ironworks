#!/bin/bash
# Makes Blood's compiler, and our assembler and linker, as programs that run on Ironworks. They go into
# build/on-ironworks as blood.elf and builder.elf, with the library for `blood FILE.blood`. It takes about two minutes, and 2 GB with what it keeps for next time.
# `docs/userland.md` says how to put them on a disk and build Ironworks there.
set -euo pipefail
cd "$(dirname "$0")/../.."
HERE=tools/on-ironworks
SOURCE=${BLOOD_SOURCE:-$PWD/../blood-ironworks}
BLOOD=$PWD/toolchain/own/blood
BUILDER=$PWD/build/builder
OUT=$PWD/build/on-ironworks
[ -d "$SOURCE/compiler" ] || { echo "our compiler's source isn't at $SOURCE; set BLOOD_SOURCE to where it is" >&2; exit 1; }
[ -x "$BLOOD" ] && [ -x "$BUILDER" ] || { echo "run ./run.sh build first" >&2; exit 1; }
export XDG_CACHE_HOME=${XDG_CACHE_HOME:-$PWD/build/cache} BLOOD_NATIVE_ARM64=1
unset BLOOD_PACK BLOOD_STD_STORE
mkdir -p "$OUT"

# Each is a package of its own, next to the code it starts. Blood wants real folders there, so they're copies.
CAPS="caps: [.Fs, .Net, .Process, .Env, .Stdio, .Tty, .Clock, .Random, .Db, .Scheduler]"
FFI='ffi: Ffi { symbols: ["system_*", "program_*", "blood_*", "memcpy", "memset"] }'
prepare() { # name, what it needs, its packages
    local to=$OUT/$1
    mkdir -p "$to/programs"
    rm -f "${to:?}"/programs/*.blood # one from last time may not be needed any more
    rsync -a --delete programs/runtime "$to/programs/"
    cp programs/system.blood $HERE/files.blood $HERE/sockets.blood $HERE/keep_files.blood $HERE/arguments.blood "$to/programs/"
    cp $HERE/"$1".blood "$to/programs/main.blood"
    if [ "$1" = blood ]; then cp $HERE/source_files.blood "$to/programs/"; fi
    echo "Package { name: \"programs\", $CAPS, deps: [$2], $FFI }" > "$to/programs/package.blood"
    echo "Workspace { members: [$3] }" > "$to/workspace.blood"
}
prepare blood 'Dep { name: "blood", caps: [.Net] }' '"std", "compiler", "pkg/**", "programs"'
for d in std compiler pkg; do rsync -a --delete "$SOURCE/$d/" "$OUT/blood/$d/"; done
prepare builder 'Dep { name: "builder", caps: [.Fs, .Env], allow_ffi: true }' '"builder", "programs"'
rsync -a --delete --exclude '*_tests.blood' tools/builder/ "$OUT/builder/builder/"

# The linker script is the usual one, with what files.blood provides.
awk -F' = ' 'NR == FNR { own[$1] = 1; next } !($1 in own)' $HERE/unix.ld programs/program.ld > "$OUT/unix.ld"
grep ' = ' $HERE/unix.ld >> "$OUT/unix.ld"
"$BUILDER" assemble programs/start.S "$OUT/start.o"
"$BUILDER" assemble boot/memory.S "$OUT/memory.o"
"$BUILDER" assemble $HERE/unix.S "$OUT/unix.o"

# What `blood FILE.blood` adds to a program. It goes in /bin/library.
rm -rf "$OUT/library"; mkdir -p "$OUT/library/ironworks"
cp -R programs/runtime programs/system.blood "$OUT/library/ironworks/"
cp programs/package.blood programs/program.ld "$OUT/start.o" "$OUT/memory.o" "$OUT/library/"

for name in ${*:-builder blood}; do
    (cd "$OUT/$name" && "$BLOOD" build programs.main --emit staticlib --target aarch64-unknown-linux-musl -o "$OUT/$name.a")
    "$BUILDER" program "$OUT/unix.ld" "$OUT/$name.elf" "$OUT/start.o" "$OUT/memory.o" "$OUT/unix.o" "$OUT/$name.a" "program_main=program_$name"
    echo "made build/on-ironworks/$name.elf"
done
