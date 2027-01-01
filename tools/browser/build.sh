#!/bin/bash
# Makes the program `browse` for Ironworks, build/secure/browse.elf, with the engine of Blood Browser. Takes about three minutes and 10 GB
# of memory. Run tools/secure/build.sh first. Set AWSLC as for that, and BROWSER to a copy of Blood Browser's source at this commit:
COMMIT=e620d273edb9c3a8bbf650cd7b25762217600e07 # of https://github.com/context-dot-dev/blood-browser
# engine.patch has what the engine needs to work with a newer Blood, and without the browser's own network code.
set -euo pipefail
cd "$(dirname "$0")/../.."
HERE=$PWD/tools/browser
SOURCE=${BLOOD_SOURCE:-$PWD/../blood-ironworks}
SECURE=$PWD/build/secure
UNIX=$PWD/build/on-ironworks
OUT=$PWD/build/browser
[ -d "${AWSLC:-}/lib" ] || { echo "set AWSLC to the folder with AWS-LC's include and lib" >&2; exit 1; }
[ -f "$SECURE/tls_shim.o" ] || { echo "run tools/secure/build.sh first" >&2; exit 1; }
[ "$(git -C "${BROWSER:-}" rev-parse HEAD 2>/dev/null)" = $COMMIT ] || { echo "set BROWSER to Blood Browser's source at commit $COMMIT" >&2; exit 1; }
export XDG_CACHE_HOME=${XDG_CACHE_HOME:-$PWD/build/cache} BLOOD_NATIVE_ARM64=1
unset BLOOD_PACK BLOOD_STD_STORE

mkdir -p "$OUT/pkg" "$OUT/programs"
for package in net engine extract fonts jsjit layout base dom html css paint raster unorm webcrypto webgl vp8 avif uniconf; do
    rsync -a --delete --exclude '*_tests.blood' --exclude probe "$BROWSER/pkg/$package/" "$OUT/pkg/$package/"
done
patch -s -d "$OUT" -p1 < "$HERE/engine.patch"
for package in brotli image xml regex color; do rsync -a --delete --exclude '*_tests.blood' "$SOURCE/pkg/$package/" "$OUT/pkg/$package/"; done
rsync -a --delete "$SECURE/pkg/tls/" "$OUT/pkg/tls/"
find "$OUT/pkg" -name package.blood -exec sed -i '' '/test_deps/d' {} +
rsync -a --delete "$SOURCE/std/" "$OUT/std/"
rsync -a --delete "$HERE/browse/" "$OUT/browse/"
rsync -a --delete programs/runtime "$OUT/programs/"
cp programs/system.blood tools/on-ironworks/{files,keep_files,arguments}.blood tools/secure/links.blood "$OUT/programs/"
cp tools/secure/browse.blood "$OUT/programs/main.blood"
echo 'Package { name: "programs", caps: [.Env, .Fs, .Random, .Scheduler, .Clock], deps: [Dep { name: "browse", caps: [.Scheduler] }, Dep { name: "net" }, Dep { name: "tls", caps: [.Fs] }, Dep { name: "tls.awslc", allow_ffi: true, caps: [.Fs, .Random] }], ffi: Ffi { symbols: ["system_*", "program_*", "blood_*", "memcpy", "memset"] } }' > "$OUT/programs/package.blood"
echo 'Workspace { members: ["std", "pkg/**", "browse", "programs"] }' > "$OUT/workspace.blood"

(cd "$OUT" && "$HERE/../../toolchain/own/blood" build programs.main --emit staticlib --target aarch64-unknown-linux-musl -o "$OUT/browse.a")
build/builder program "$UNIX/unix.ld" "$SECURE/browse.elf" "$UNIX/start.o" "$UNIX/memory.o" "$UNIX/unix.o" "$SECURE/c_functions.o" "$SECURE/tls_shim.o" \
    "$OUT/browse.a" "$AWSLC/lib/libanomaly_awslc_ssl.a" "$AWSLC/lib/libanomaly_awslc_crypto.a" program_main=program_browse
echo "made build/secure/browse.elf"
