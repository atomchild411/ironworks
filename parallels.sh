#!/bin/bash
# Builds Ironworks and boots it in Parallels Desktop, with this terminal as its serial port.
# Use `./parallels.sh connect` to reconnect to one that's already running.
# Use `./parallels.sh files` to open its disk in Finder, and `./parallels.sh grow 32` to move to a disk of 32 GB.
# Use `./parallels.sh token FILE` to keep the GitHub access token in FILE on that disk, for `git push`.
# Set CORES=1 to change how many CPU cores it has. MEMORY=4 gives it 4 GB of memory, from then on.
# DISK=16 makes the disk 16 GB instead of 8, the first time only.
set -euo pipefail
cd "$(dirname "$0")"
NAME=${VM_NAME:-Ironworks}
FILES=$PWD/parallels
SERIAL=$FILES/serial.sock
command -v prlctl >/dev/null || { echo "Ironworks needs Parallels Desktop's 'prlctl', which isn't here" >&2; exit 1; }

connect() {
  # Send each key straight away, and let Ironworks do the echoing.
  if [ -t 0 ]; then
    TERMINAL=$(stty -g)
    trap 'stty "$TERMINAL"; echo' EXIT
    trap 'exit 0' INT
    stty -icanon -echo
  fi
  for _ in $(seq 1 100); do [ -S "$SERIAL" ] && break; sleep 0.1; done
  [ -S "$SERIAL" ] || { echo "$NAME isn't running, or has no serial port" >&2; exit 1; }
  echo "connected to $NAME's serial port (Ctrl-C disconnects)"
  nc -U "$SERIAL"
}

# Ironworks's own disk, as a Mac disk image. Only one of the two may use it at a time.
data_image() { find "$FILES/data.hdd" -name '*.hds' 2>/dev/null | head -1; }
is_open_here() { local image; image=$(data_image); [ -n "$image" ] && [[ "$(hdiutil info)" == *"$image"* ]]; }
is_stopped() { [[ "$(prlctl list -i "$NAME")" == *"State: stopped"* ]]; }

open_files() {
  [ -n "$(data_image)" ] || { echo "there is no disk yet; run ./parallels.sh first" >&2; exit 1; }
  is_stopped || { echo "Ironworks is using its disk; type off in it first" >&2; exit 1; }
  is_open_here && { echo "it's already open; look for it in Finder"; exit; }
  local place
  place=$(hdiutil attach -imagekey diskimage-class=CRawDiskImage "$(data_image)" 2>/dev/null | sed -n 's|.*/Volumes/||p' | head -1)
  [ -n "$place" ] || { echo "the Mac can't read that disk; format it in Ironworks first" >&2; exit 1; }
  echo "it's in Finder as $place; eject it there before starting Ironworks again"
}

# Mounts a disk image, and says where.
mount_image() { hdiutil attach -nobrowse "${@:2}" -imagekey diskimage-class=CRawDiskImage "$1" 2>/dev/null | sed -n 's|.*\(/Volumes/.*\)|\1|p' | head -1; }

# Moves everything to a bigger disk. The old one stays, in case something goes wrong.
grow() {
  local size=${1:-} old=$FILES/data.hdd new=$FILES/data-new.hdd kept=$FILES/data-old.hdd image device sectors from to
  [[ "$size" =~ ^[1-9][0-9]{0,3}$ ]] && [ "$size" -le 2000 ] || { echo "say how many GB, such as: parallels.sh grow 32" >&2; exit 2; }
  [ -n "$(data_image)" ] || { echo "there is no disk yet; DISK=$size ./parallels.sh makes one that big" >&2; exit 1; }
  is_stopped || { echo "Ironworks is using its disk; type off in it first" >&2; exit 1; }
  refuse_if_open
  [ ! -e "$new" ] && [ ! -e "$kept" ] || { echo "there's a disk left from last time; move or delete $new or $kept first" >&2; exit 1; }
  [ $((size * 1000000000)) -gt "$(stat -f %z "$(data_image)")" ] || { echo "the disk is that big already" >&2; exit 1; }

  prl_disk_tool create --hdd "$new" --size "${size}G" --alloc-policy sparse >/dev/null
  image=$(find "$new" -name '*.hds' | head -1)
  sectors=8; [ "$size" -le 8 ] || sectors=16; [ "$size" -le 16 ] || sectors=32; [ "$size" -le 32 ] || sectors=64
  device=$(hdiutil attach -nomount -imagekey diskimage-class=CRawDiskImage "$image" 2>/dev/null | awk 'NR == 1 {print $1}')
  newfs_msdos -F 32 -c $sectors -v IRONWORKS "$device" >/dev/null
  hdiutil detach -quiet "$device"

  from=$(mount_image "$(data_image)" -readonly) to=$(mount_image "$image")
  [ -n "$from" ] && [ -n "$to" ] || { echo "the Mac can't read one of the disks, so nothing changed; the new one is $new" >&2; exit 1; }
  # Not the Mac's own hidden files. It leaves a ._ file next to everything it writes here.
  rsync -rt --exclude '._*' --exclude .Trashes --exclude .fseventsd --exclude .Spotlight-V100 "$from/" "$to/"
  find "$to" -name '._*' -type f -delete
  diff -r -x '._*' -x .Trashes -x .fseventsd -x .Spotlight-V100 "$from" "$to" >/dev/null ||
    { echo "the copy isn't the same, so nothing changed; the new disk is $new" >&2; hdiutil detach -quiet "$from"; hdiutil detach -quiet "$to"; exit 1; }
  hdiutil detach -quiet "$from"; hdiutil detach -quiet "$to"
  mv "$old" "$kept"; mv "$new" "$old"
  echo "Ironworks's disk is $size GB now, with the same files. The old one is $kept; delete it when you're happy"
}

# Puts an access token on the disk for atom, where Ironworks's git looks for it. Never shows it.
keep_token() {
  local file=${1:-} host=${2:-github.com} token place
  [ -f "$file" ] || { echo "say which file the token is in, such as: parallels.sh token ~/token" >&2; exit 2; }
  token=$(tr -d '\r\n' < "$file")
  [[ "$token" =~ ^[A-Za-z0-9_]{20,255}$ ]] || { echo "that file doesn't have just a token in it" >&2; exit 1; }
  [ -n "$(data_image)" ] || { echo "there is no disk yet; run ./parallels.sh first" >&2; exit 1; }
  is_stopped || { echo "Ironworks is using its disk; type off in it first" >&2; exit 1; }
  refuse_if_open
  place=$(mount_image "$(data_image)")
  [ -n "$place" ] || { echo "the Mac can't read that disk; format it in Ironworks first" >&2; exit 1; }
  if mkdir -p "$place/home/atom" && printf '%s %s\n' "$host" "$token" > "$place/home/atom/token.txt"; then
    hdiutil detach -quiet "$place"
    echo "atom's git push in Ironworks uses that token for $host now. You can delete $file"
  else
    hdiutil detach -quiet "$place"; echo "the token couldn't be saved on that disk" >&2; exit 1
  fi
}

refuse_if_open() {
  if is_open_here; then echo "the Mac has Ironworks's disk open; eject it in Finder first" >&2; exit 1; fi
}

case ${1:-run} in
  connect) connect; exit ;;
  files) open_files; exit ;;
  grow) grow "${2:-}"; exit ;;
  token) keep_token "${2:-}" "${3:-}"; exit ;;
  run) ;;
  *) echo "usage: parallels.sh [connect|files|grow GB|token FILE]" >&2; exit 2 ;;
esac

refuse_if_open

./run.sh build
mkdir -p "$FILES"

if ! prlctl list -i "$NAME" >/dev/null 2>&1; then
  echo "making a virtual machine called $NAME"
  prlctl create "$NAME" -d linux --no-hdd --dst "$FILES" >/dev/null
  prl_disk_tool create --hdd "$FILES/disk.hdd" --size 60M --alloc-policy prealloc >/dev/null
  prlctl set "$NAME" --memsize 1024 >/dev/null
  prlctl set "$NAME" --device-add hdd --image "$FILES/disk.hdd" >/dev/null
  prlctl set "$NAME" --device-add serial --socket "$SERIAL" --socket-mode server >/dev/null
  prlctl set "$NAME" --device-set serial0 --connect >/dev/null
elif [[ "$(prlctl list -i "$NAME")" != *"$FILES/"* ]]; then
  echo "there is already another virtual machine called $NAME; set VM_NAME to use a different name" >&2
  exit 1
fi

# A second disk, for Ironworks to use. It keeps what's on it. On the Mac it only takes up what's been written to it.
if [ ! -d "$FILES/data.hdd" ]; then
  is_stopped || prlctl stop "$NAME" --kill >/dev/null
  prl_disk_tool create --hdd "$FILES/data.hdd" --size "${DISK:-8}G" --alloc-policy sparse >/dev/null
  prlctl set "$NAME" --device-add hdd --image "$FILES/data.hdd" --iface nvme >/dev/null
fi

# If it's running, just switch it off. Anything written to the disk is already safely there.
is_stopped || prlctl stop "$NAME" --kill >/dev/null
rm -f "$SERIAL"
prlctl set "$NAME" --cpus "${CORES:-4}" >/dev/null
prlctl set "$NAME" --smooth-scrolling on >/dev/null # or a trackpad only sends whole steps
[ -z "${MEMORY:-}" ] || prlctl set "$NAME" --memsize $((MEMORY * 1024)) >/dev/null

# The disk is a plain one, so its one data file has the same layout as a disk image.
rm -f build/disk.cdr
hdiutil create -quiet -size 60m -fs "MS-DOS FAT16" -volname IRONWORKS -srcfolder build/disk \
  -layout GPTSPUD -format UDTO build/disk
dd if=build/disk.cdr of="$(ls "$FILES"/disk.hdd/*.hds)" conv=notrunc bs=1m 2>/dev/null

refuse_if_open # building took a while
prlctl start "$NAME" >/dev/null
connect; exit # on one line, so that changing this file while it runs is safe
