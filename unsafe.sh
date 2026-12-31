#!/bin/bash
# Checks that every file with unsafe code is in UNSAFE.md, and that nothing else is. run.sh runs this
# before each build. `./unsafe.sh list` also counts the places in each file.
set -euo pipefail
cd "$(dirname "$0")"

# Reading and writing memory at any address, or saying what a function outside Blood looks like.
UNSAFE='Cpu\.(load|store|copy|fill)[0-9]*\(|^extern service'
found=$( (grep -rlE "$UNSAFE" kernel --include='*.blood'; ls boot/*.S) | sort)
listed=$(sed -n 's/^| `\([^`]*\)` |.*/\1/p' UNSAFE.md | sort)

if [ "${1:-}" = list ]; then
  for f in $found; do case $f in *.blood) printf '%4d  %s\n' "$(grep -cE "$UNSAFE" "$f")" "$f" ;; esac; done | sort -rn
fi
new=$(comm -23 <(echo "$found") <(echo "$listed")); old=$(comm -13 <(echo "$found") <(echo "$listed"))
[ -z "$new" ] || { echo "new unsafe code, which UNSAFE.md doesn't list:" $new >&2; echo "use kernel/memory/checked.blood instead, or add it there and say why it can't" >&2; exit 1; }
[ -z "$old" ] || { echo "UNSAFE.md lists files that have no unsafe code any more:" $old >&2; exit 1; }
