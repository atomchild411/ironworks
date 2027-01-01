#!/bin/bash
# Makes the compiler that builds Ironworks: our own copy of Blood's, whose ARM code generator writes every
# object file itself. It goes into toolchain/own, with a standard library to match. `run.sh` calls this when
# the compiler's source has changed. It takes about a minute and a half, and 2 GB with what it keeps for next time.
# The official Blood in toolchain/ compiles it, and that step still uses LLVM.
# Set BLOOD_SOURCE=/path/to/source if our compiler's source isn't next to this folder, in blood-ironworks.
set -euo pipefail
cd "$(dirname "$0")"
SOURCE=${BLOOD_SOURCE:-$PWD/../blood-ironworks}
OFFICIAL=$PWD/toolchain/blood
NEW=$PWD/toolchain/own-new
[ -d "$SOURCE/compiler" ] || { echo "our compiler's source isn't at $SOURCE; set BLOOD_SOURCE to where it is" >&2; exit 1; }
[ -x "$OFFICIAL" ] || { echo "the official Blood isn't at $OFFICIAL; the README says where to get it" >&2; exit 1; }
mkdir -p build/cache
export XDG_CACHE_HOME=${XDG_CACHE_HOME:-$PWD/build/cache}
unset BLOOD_NATIVE_ARM64 BLOOD_PACK BLOOD_STD_STORE

# Everything is made next to the old one, which stays in use until this has worked.
rm -rf "$NEW"
mkdir -p "$NEW"
echo "making the compiler (about a minute and a half)"
(cd "$SOURCE" && "$OFFICIAL" build blood.drive.main -o "$NEW/blood")
(cd "$SOURCE" && "$NEW/blood" build --std-store "$NEW/std-store")
rm -rf toolchain/own
mv "$NEW" toolchain/own
