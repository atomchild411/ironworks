#!/bin/bash
# Builds BloodOS and boots it in Parallels Desktop, with this terminal as its serial port.
# Use `./parallels.sh connect` to reconnect to one that's already running.
# Set CORES=1 to change how many CPU cores it has. MEMORY=4 gives it 4 GB of memory, from then on.
set -euo pipefail
cd "$(dirname "$0")"
NAME=${VM_NAME:-BloodOS}
FILES=$PWD/parallels
SERIAL=$FILES/serial.sock
command -v prlctl >/dev/null || { echo "BloodOS needs Parallels Desktop's 'prlctl', which isn't here" >&2; exit 1; }

connect() {
  # Send each key straight away, and let BloodOS do the echoing.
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

# BloodOS's own disk, as a Mac disk image. Only one of the two may use it at a time.
data_image() { find "$FILES/data.hdd" -name '*.hds' 2>/dev/null | head -1; }
is_open_here() { local image; image=$(data_image); [ -n "$image" ] && [[ "$(hdiutil info)" == *"$image"* ]]; }
is_stopped() { [[ "$(prlctl list -i "$NAME")" == *"State: stopped"* ]]; }

open_files() {
  [ -n "$(data_image)" ] || { echo "there is no disk yet; run ./parallels.sh first" >&2; exit 1; }
  is_stopped || { echo "BloodOS is using its disk; type off in it first" >&2; exit 1; }
  is_open_here && { echo "it's already open; look for BLOODOS in Finder"; exit; }
  hdiutil attach -imagekey diskimage-class=CRawDiskImage "$(data_image)" >/dev/null ||
    { echo "the Mac can't read that disk; format it in BloodOS first" >&2; exit 1; }
  echo "it's in Finder as BLOODOS; eject it there before starting BloodOS again"
}

case ${1:-run} in
  connect) connect; exit ;;
  files) open_files; exit ;;
  run) ;;
  *) echo "usage: parallels.sh [connect|files]" >&2; exit 2 ;;
esac

refuse_if_open() {
  if is_open_here; then echo "the Mac has BloodOS's disk open; eject BLOODOS in Finder first" >&2; exit 1; fi
}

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

# A second disk, for BloodOS to use. It keeps what's on it.
if [ ! -d "$FILES/data.hdd" ]; then
  is_stopped || prlctl stop "$NAME" --kill >/dev/null
  prl_disk_tool create --hdd "$FILES/data.hdd" --size 64M --alloc-policy prealloc >/dev/null
  prlctl set "$NAME" --device-add hdd --image "$FILES/data.hdd" --iface nvme >/dev/null
fi

# If it's running, just switch it off. Anything written to the disk is already safely there.
is_stopped || prlctl stop "$NAME" --kill >/dev/null
rm -f "$SERIAL"
prlctl set "$NAME" --cpus "${CORES:-4}" >/dev/null
[ -z "${MEMORY:-}" ] || prlctl set "$NAME" --memsize $((MEMORY * 1024)) >/dev/null

# The disk is a plain one, so its one data file has the same layout as a disk image.
rm -f build/disk.cdr
hdiutil create -quiet -size 60m -fs "MS-DOS FAT16" -volname BLOODOS -srcfolder build/disk \
  -layout GPTSPUD -format UDTO build/disk
dd if=build/disk.cdr of="$(ls "$FILES"/disk.hdd/*.hds)" conv=notrunc bs=1m 2>/dev/null

refuse_if_open # building took a while
prlctl start "$NAME" >/dev/null
connect; exit # on one line, so that changing this file while it runs is safe
