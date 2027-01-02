#!/bin/bash
# Makes two programs for Ironworks with the engine of Blood Browser: `browser`, which shows pages in a window, and `browse`, which shows their
# text in the terminal. They end up in build/secure. Takes about five minutes and 10 GB of memory. With a name behind it, it makes only that one.
# Run tools/secure/build.sh first. Set AWSLC as for that, and BROWSER to a copy of Blood Browser's source at this commit:
COMMIT=e620d273edb9c3a8bbf650cd7b25762217600e07 # of https://github.com/context-dot-dev/blood-browser
# engine.patch has what the engine needs to work with a newer Blood and on Ironworks. netio/tls.blood and direct.blood use AWS-LC for secure
# connections instead of the browser's own code, which nobody has checked yet.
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
WHICH=${1:-browser browse}

mkdir -p "$OUT/pkg" "$OUT/programs"
for package in net netio engine extract fonts jsjit layout base dom html css paint raster unorm webcrypto webgl vp8 avif uniconf; do
    rsync -a --delete --delete-excluded --exclude '*_tests.blood' --exclude probe "$BROWSER/pkg/$package/" "$OUT/pkg/$package/"
done
for package in brotli image xml regex color schedule; do rsync -a --delete --delete-excluded --exclude '*_tests.blood' "$SOURCE/pkg/$package/" "$OUT/pkg/$package/"; done
rsync -a --delete --delete-excluded --exclude '*_tests.blood' --exclude h3 --exclude refusals --exclude html.blood "$SOURCE/pkg/http/" "$OUT/pkg/http/" # without what needs Blood's own html, since the browser has another
rsync -a --delete "$SECURE/pkg/tls/" "$OUT/pkg/tls/"
# Leaves out what only the tests need.
find "$OUT/pkg" -name package.blood -exec perl -0pi -e 's/[ \t]*test_deps:\s*(\[(?:[^\[\]]|(?1))*\]),?[ \t]*\n?//gs' {} +
patch -s -d "$OUT" -p1 < "$HERE/engine.patch"
cp "$HERE/direct.blood" "$OUT/pkg/tls/awslc/"
cp "$HERE/netio/tls.blood" "$HERE/netio/tabs.blood" "$OUT/pkg/netio/"
cp "$HERE/window/page_films.blood" "$HERE/window/media_source.blood" "$OUT/pkg/engine/web/"
cp "$HERE/window/hooks.blood" "$OUT/pkg/engine/web/"
cp "$HERE/window/kept.blood" "$OUT/pkg/paint/"
rsync -a --delete "$SOURCE/std/" "$OUT/std/"
rsync -a --delete "$HERE/browse/" "$OUT/browse/"
rsync -a --delete programs/runtime "$OUT/programs/"
cp programs/system.blood tools/on-ironworks/{files,sockets,keep_files,arguments}.blood tools/secure/links.blood "$OUT/programs/"
echo 'Package { name: "programs", caps: [.Env, .Fs, .Random, .Scheduler, .Clock, .Net, .Process], deps: [Dep { name: "netio", allow_ffi: true, caps: [.Clock, .Fs, .Net, .Process, .Env, .Random, .Scheduler] }, Dep { name: "browse", caps: [.Scheduler] }, Dep { name: "net" }, Dep { name: "tls", caps: [.Fs] }, Dep { name: "tls.awslc", allow_ffi: true, caps: [.Fs, .Random] }, Dep { name: "engine" }, Dep { name: "raster" }, Dep { name: "base" }, Dep { name: "fonts" }, Dep { name: "dom" }], ffi: Ffi { symbols: ["system_*", "program_*", "blood_*", "memcpy", "memset"] } }' > "$OUT/programs/package.blood"
echo 'Workspace { members: ["std", "pkg/**", "browse", "programs"] }' > "$OUT/workspace.blood"

for name in $WHICH; do
    rm -f "$OUT"/programs/{films,fed_films,film_controls,film_view,film_parts,mp4,mp4_parts,bits,aac,aac_tables}.blood "$OUT"/programs/h264*.blood
    if [ $name = browser ]; then
        cp "$HERE/window/browser.blood" "$OUT/programs/main.blood"
        cp "$HERE"/window/{films,fed_films,film_controls}.blood programs/{film_view,film_parts}.blood programs/video/*.blood "$OUT/programs/"
    else cp tools/secure/browse.blood "$OUT/programs/main.blood"; fi
    (cd "$OUT" && "$HERE/../../toolchain/own/blood" build programs.main --emit staticlib --target aarch64-unknown-linux-musl -o "$OUT/$name.a")
    build/builder program "$UNIX/unix.ld" "$SECURE/$name.elf" "$UNIX/start.o" "$UNIX/memory.o" "$UNIX/unix.o" "$SECURE/c_functions.o" "$SECURE/tls_shim.o" \
        "$OUT/$name.a" "$AWSLC/lib/libanomaly_awslc_ssl.a" "$AWSLC/lib/libanomaly_awslc_crypto.a" program_main=program_$name
    echo "made build/secure/$name.elf"
done
