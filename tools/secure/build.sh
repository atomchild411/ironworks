#!/bin/bash
# Makes the programs for Ironworks that use secure connections or passwords, in build/secure: get.elf, git.elf, login.elf, and library/certificates.pem.
# AWS-LC, which does the cryptography, comes ready-made from the makers of Blood. It's in C, so this needs clang. Set CLANG to
# where it is, and AWSLC to the folder with AWS-LC's `include` and `lib`.
set -euo pipefail
cd "$(dirname "$0")/../.."
HERE=tools/secure
SOURCE=${BLOOD_SOURCE:-$PWD/../blood-ironworks}
BLOOD=$PWD/toolchain/own/blood
BUILDER=$PWD/build/builder
UNIX=$PWD/build/on-ironworks # tools/on-ironworks/build.sh makes this
OUT=$PWD/build/secure
CLANG=${CLANG:-/opt/homebrew/opt/llvm/bin/clang}
[ -d "${AWSLC:-}/lib" ] || { echo "set AWSLC to the folder with AWS-LC's include and lib" >&2; exit 1; }
[ -f "$UNIX/unix.o" ] || { echo "run tools/on-ironworks/build.sh first" >&2; exit 1; }
export XDG_CACHE_HOME=${XDG_CACHE_HOME:-$PWD/build/cache} BLOOD_NATIVE_ARM64=1
unset BLOOD_PACK BLOOD_STD_STORE
mkdir -p "$OUT/programs" "$OUT/library"

C="--target=aarch64-unknown-linux-gnu -nostdlibinc -isystem $HERE/include -isystem $AWSLC/include -O2 -Wall -Wextra -mno-outline-atomics -ffunction-sections -fdata-sections"
"$CLANG" $C -std=c11 -c "$SOURCE/pkg/tls/awslc/tls_shim.c" -o "$OUT/tls_shim.o"
"$CLANG" $C -std=gnu11 -fno-builtin -fno-stack-protector -c $HERE/c_functions.c -o "$OUT/c_functions.o"

# One package with all of it. Blood would fetch and build AWS-LC itself, but for Linux, so that part of its package is left out.
mkdir -p "$OUT/pkg"
rsync -a --delete "$SOURCE/std/" "$OUT/std/"
rsync -a --delete --exclude '*_tests.blood' "$SOURCE/pkg/tls/" "$OUT/pkg/tls/"
sed -i '' -e '/^        archives: \[/,/^        \]/d' -e '/^        common: Link {/,/^        }/d' -e '/^        windows: Link {/,/^        }/d' "$OUT/pkg/tls/awslc/package.blood"
for package in git diff walk; do rsync -a --delete --exclude '*_tests.blood' "$SOURCE/pkg/$package/" "$OUT/pkg/$package/"; done
rsync -a --delete tools/git/ "$OUT/gittool/"
rsync -a --delete programs/runtime "$OUT/programs/"
cp programs/system.blood tools/on-ironworks/{files,sockets,keep_files,arguments}.blood $HERE/links.blood "$OUT/programs/"
echo 'Package { name: "programs", caps: [.Env, .Fs, .Random, .Scheduler, .Clock], deps: [Dep { name: "gittool", caps: [.Env, .Fs], allow_ffi: true }, Dep { name: "tls", caps: [.Fs] }, Dep { name: "tls.awslc", allow_ffi: true, caps: [.Fs, .Random] }], ffi: Ffi { symbols: ["anomaly_awslc_EVP_PBE_scrypt", "system_*", "program_*", "blood_*", "memcpy", "memset"] } }' > "$OUT/programs/package.blood"
echo 'Workspace { members: ["std", "pkg/**", "gittool", "programs"] }' > "$OUT/workspace.blood"

# Mozilla's list of the companies that say who a computer belongs to, as curl's makers publish it. Or set CERTIFICATES to a file.
CERTIFICATES=${CERTIFICATES:-/opt/homebrew/etc/ca-certificates/cert.pem}
[ -f "$CERTIFICATES" ] || { echo "set CERTIFICATES to a file with trusted certificates, such as cacert.pem from https://curl.se/docs/caextract.html" >&2; exit 1; }
cp "$CERTIFICATES" "$OUT/library/certificates.pem"

for name in ${*:-get git login}; do
    cp $HERE/"$name".blood "$OUT/programs/main.blood"
    (cd "$OUT" && "$BLOOD" build programs.main --emit staticlib --target aarch64-unknown-linux-musl -o "$OUT/$name.a")
    "$BUILDER" program "$UNIX/unix.ld" "$OUT/$name.elf" "$UNIX/start.o" "$UNIX/memory.o" "$UNIX/unix.o" "$OUT/c_functions.o" "$OUT/tls_shim.o" \
        "$OUT/$name.a" "$AWSLC/lib/libanomaly_awslc_ssl.a" "$AWSLC/lib/libanomaly_awslc_crypto.a" "program_main=program_$name"
    echo "made build/secure/$name.elf"
done
