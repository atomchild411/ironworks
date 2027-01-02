# Ironworks

A tiny kernel in Blood and assembly, with no C, that boots on a 64-bit ARM virtual machine with no operating system.

![The Ironworks desktop in Sepia: the browser plays a film on blood.fast, next to System Settings with its graphs and a terminal](docs/looks/desktop.png)

    ./run.sh            # in QEMU, in this terminal
    ./run.sh window     # in QEMU, in a window with a keyboard, mouse and disks
    ./parallels.sh      # in Parallels Desktop
    CORES=8 MEMORY=4 ./parallels.sh    # with 8 CPU cores and 4 GB of memory (works for all three)
    ./parallels.sh grow 32    # moves your files to a 32 GB disk, and keeps the old one

Ironworks uses as many cores, disks and gigabytes as it finds. Plain `./run.sh` has at most 8 cores, because QEMU's older
interrupt controller does. In Parallels the machine keeps its amount of memory until you set another.

It starts a command prompt, here and in the first window on its screen: see Windows. Type `help` for
the commands, `demo` for a tour, and `off` or Ctrl-C to quit. Backspace works, Ctrl-U clears the line, and the up arrow brings back the last command.

| File | What it does |
|---|---|
| `kernel/main.blood` | The code behind `prime`, `sort`, `crash` and `demo`. Start here. |
| `kernel/start.blood` | Finishes setup, starts the command prompt and reports crashes |
| **`kernel/shell/`** | **The command prompt** |
| `shell.blood` | Reads what you type and runs commands |
| `demo.blood` | The `demo` command |
| `disk_commands.blood` | The commands for disks |
| `file_commands.blood` | The commands for files |
| `rights_command.blood` | The `rights` command: what programs are granted, and why, and what people may do |
| `fetch.blood` | The `fetch` command: gets web pages, and shows or saves them |
| `network_commands.blood` | The commands for the network |
| `cube.blood` | The `cube` command, which draws in 3D |
| `sound_command.blood` | The `sound` command, which plays three notes |
| **`kernel/files/`** | **Files** |
| `files.blood` | Reading, saving and deleting, for the rest of Ironworks |
| `folders.blood` | Folders and names |
| `fat32.blood` | How files are laid out on a disk |
| `known_folders.blood` | Remembers folders, so they aren't read from the disk each time |
| `held_changes.blood` | Holds back small changes while a program runs, to write many at once, in an order that a power cut can't spoil |
| **`kernel/windows/`** | **Windows** |
| `desktop.blood` | Opens, closes, moves and resizes windows |
| `terminal.blood` | Each terminal's text and keys, and which threads belong to it |
| `history.blood` | What scrolled off the top of a terminal, and the mouse wheel |
| `pictures.blood` | Windows that a program draws itself, and telling it about clicks and keys |
| `settings.blood` | Remembers the mode, resolution and wallpaper you picked, and when the screen locks |
| `lock.blood` | Locks the screen, and says when the screensaver starts |
| `draw.blood` | What the desktop looks like: colours, shapes and the mouse pointer |
| `form.blood` | The box where you log in or unlock the screen |
| `menus.blood` | The menus of the window in front, which programs can set |
| **`kernel/hardware/`** | **Devices and the CPU** |
| `machine.blood` | Finds out what hardware there is |
| `console.blood` | Prints to the right terminal, and the serial port |
| `screen.blood` | Draws the desktop if the graphics card can't |
| `font.blood`, `font.bin` | The letters: JetBrains Mono for terminals, Source Sans for titles and menus. `tools/make_font.swift` makes them from font files. `font_licences.txt` has their terms |
| `interrupts.blood` | The interrupt controller, versions 2 and 3 |
| `keyboard.blood` | Receives what you type over the serial port, unless it is off |
| `virtio.blood` | What all virtio devices have in common |
| `disks/disks.blood` | Finds disks, and reads and writes them |
| `disks/nvme.blood` | NVMe disks |
| `disks/virtio_disks.blood` | virtio-blk and virtio-scsi disks |
| `graphics/card.blood` | The virtio graphics card, and the fallbacks for showing the desktop |
| `graphics/gpu_screen.blood` | Draws the desktop with the graphics card |
| `graphics/screensaver.blood` | The screensaver: drops falling into a dark pool |
| `graphics/resolution.blood` | Changes the screen's resolution |
| `graphics/virgl.blood` | Drawing in 3D, by sending the card VirGL commands |
| `network/network_card.blood` | The virtio network card, in its old and new styles |
| `sound/controller.blood` | The sound controller: plays what we put in its memory |
| `sound/codec.blood` | Finds the speaker, and opens the way to it |
| `sound/volume.blood` | How loud it is: the slider, Mute and the volume keys |
| `sound/mixer.blood` | Lets programs play sound, several at a time |
| `sound/notes.blood` | Makes the notes that Ironworks plays itself |
| `pci.blood` | Finds devices that are plugged into the machine |
| `usb/controller.blood` | The USB controller: queues of commands and events |
| `usb/devices.blood` | Notices USB devices being plugged in and out, and sets them up |
| `usb/keys.blood`, `usb/mouse.blood` | USB keyboards and mice |
| `timer.blood` | A timer that ticks 100 times a second, and wakes a core with nothing to do as soon as a thread is due |
| `cores.blood` | Starts the other CPU cores |
| `cpu.blood` | Assembly helpers, fixed addresses, and the rules for sharing data between cores |
| **`kernel/network/`** | **The network** |
| `network.blood` | The network thread, finding other computers, and ping |
| `dhcp.blood` | Gets an address from the network and keeps it |
| `packets.blood` | Puts packets together and takes them apart |
| `inbox.blood` | Hands packets to the thread that waits for them |
| `names.blood` | Finds the address that belongs to a name (DNS) |
| `tcp.blood` | Connections that lose nothing and keep things in order |
| **`kernel/programs/`** | **Programs outside the kernel** |
| `children.blood` | Programs that programs start: what they're given, waiting for them, and stopping them |
| `run.blood` | Loads a program from the disk, and says why it stopped. Also `run` and `install` |
| `calls.blood` | Our system calls |
| `folder_calls.blood` | The ones about files that don't open them |
| `grants.blood` | What each program is granted, by the list in it and by `/rights.txt` |
| `people.blood` | Who a window and its programs belong to, and what that person may use. The `as` command |
| `overview.blood` | Who may do what, and what's running, for `admin` and `rights` to show |
| `change_rights.blood` | Lets `admin` ask for a change, which you have to agree to |
| `seal.blood` | The command `seal`, which takes the supervisor's power away for good |
| `login.blood` | The kernel's half of logging in: who is at the screen, the passwords, and what each window runs |
| `handles.blood` | What each program may use |
| `full_screen.blood` | For programs that use the whole terminal, such as `vi`: single keys, its size, and time to save |
| `pipes.blood` | What one program prints and another reads, for <code>&#124;</code> in the shell |
| `events.blood` | Where a program comes back into the kernel, and how it gets stopped |
| `program_memory.blood` | Gives each program memory of its own, and more when it asks |
| `program_threads.blood` | Threads of a program, and how they wait for each other |
| **`kernel/threads/`** | **Threads** |
| `thread.blood` | Starts threads and waits for them |
| `scheduler.blood` | Decides which thread runs next |
| `turns.blood` | Keeps commands in different windows out of each other's way |
| **`kernel/memory/`** | **Memory** |
| `heap.blood` | Hands out memory and takes it back |
| `pieces.blood` | Memory for programs, in small pieces that are quick to take and give back |
| `checked.blood` | Memory that knows its size, so mistakes can't reach outside it |
| `map.blood` | Finds out how much memory there is, and which parts are free |
| `mmu.blood` | Turns on virtual memory and caches, and blocks off single pages |
| **`kernel/trace/`** | **Finding out where time goes** |
| `probes.blood` | Counts and times what the kernel does, while tracing is on |
| `report.blood` | The `trace` command and its report |
| **`kernel/runtime/`** | **What Blood itself needs to run** |
| `runtime.blood` | Functions the runtime provides |
| `system.blood` | Stand-ins for operating system calls |
| `format.blood` | A small `printf` for Blood's error messages |
| `keep.blood` | Stops Blood leaving out functions that only its runtime calls |
| **`programs/`** | **The programs themselves.** `hello.blood` is the one to copy, and `system.blood` has what they can ask for. `shell.blood` is the shell, `editor/` is `vi`, and `file_programs.blood` and `text_programs.blood` have its commands. `admin/` is the window with the rights. `runtime/` is what Blood itself needs there |
| **`boot/`** | **Assembly** |
| `boot/start.S` | First instructions, and switching between threads |
| `boot/uefi.S` | Starts from UEFI firmware, as in Parallels |
| `boot/cpu.S` | Assembly helpers: memory access, CPU and clock control, `printf` arguments |
| `boot/programs.S` | The list of programs that come with Ironworks |
| `boot/memory.S` | Copying, filling and comparing memory, for the kernel and the programs |
| `boot/link.ld` | Memory layout, and which Blood function answers each C library name |
| `compiler.sh` | Makes the compiler that builds Ironworks. `run.sh` calls it when it has to |
| `toolchain/` | Blood 0.0.28 for Apple Silicon Macs (official release), and our own compiler in `toolchain/own` |
| `tools/builder/` | The assembler and linker that make the kernel, the programs and the UEFI file, in Blood |
| `tools/on-ironworks/` | Makes Blood's compiler, and that assembler and linker, run on Ironworks, so it can build itself. `docs/userland.md` says how |
| `tools/secure/` | Programs that use AWS-LC's cryptography: `get`, `git` and `login`. `build.sh` makes them, and says what it needs |
| `tools/browser/` | The programs `browser`, which shows web pages in a window, and `browse`, which shows their text. The engine is Blood Browser's, and isn't in here. `build.sh` says how to get it. Our changes contain pieces of it, so its MIT licence is in `LICENSE-blood-browser` |
| `tools/git/` | Our Git. It works on the Mac too, which is how it's checked against the real one |

Needs Homebrew's `qemu`, or Parallels, and two things that aren't in this repository:

1. **Our compiler.** It's a fork of Blood with a repository of its own. Put its source next to this folder:

       git clone -b ironworks https://github.com/atomchild411/blood ../blood-ironworks

2. **The official Blood, ready to run.** A compiler written in Blood needs a Blood compiler to build it the first time.
   Download `blood-0.0.28-macos-arm64.tar.gz` from
   <https://github.com/anomalyco/blood/releases/tag/v0.0.28> and unpack it into `toolchain/`. Git leaves that folder
   out: these are large programs that anyone can download or build again.

Our compiler writes all of Ironworks's code itself, without LLVM. The first `./run.sh` makes that compiler, which takes
about a minute and needs about 10 GB of memory. So does the next build after its source changes. On the Mac, that step
uses the official Blood, LLVM and the Mac's own linker. Ironworks can also build the compiler itself, with none of them:
see `docs/userland.md`.

`BLOOD=$PWD/toolchain/blood ./run.sh` builds with the official Blood and LLVM instead, to compare. `./run.sh debug`
always does, and also needs Homebrew's `llvm@23` and Rust: our compiler and linker leave out what a debugger uses.

## Windows

Ironworks starts by asking who you are: see People, below. After that, a terminal opens, and Ctrl-N opens more, up to 14.
`exit` closes it, and `logout` closes them all and asks again who you are.

The drop at the top left opens a menu: About Ironworks, System Settings (the program `admin`), New Terminal, Restart, Shut Down,
Lock Screen and Log Out. Restart, Shut Down and Log Out close every window first. An editor then keeps what you hadn't saved in a `.save` file. Next to the drop are
the menus of the window in front: a terminal, the browser or System Settings. `docs/app-menus.md` says how a program gets some.

| To | Do this |
|---|---|
| Move a window | Drag its title |
| Resize it | Drag its bottom right corner |
| Close it | Click the first circle, or Ctrl-W |
| Fill the screen, or go back | Click the second circle |
| Switch windows | Click one, or Ctrl-Tab |
| Switch to dark, or another mode | Click Light at the top right, and pick one. Night is all red, so your eyes stay used to the dark. Amber, Green, Cyan and Blue are one colour too |
| Change the screen's resolution | Click Displays at the top right, and pick one |
| Change the volume | Click the speaker at the top right, and drag the slider or pick Mute. A keyboard's volume keys work too, and so does the page Sound in System Settings |
| Change the wallpaper | Right-click the desktop, beside the windows, and pick Display Properties |
| See older text | Two fingers on a trackpad, or the mouse wheel. Each terminal keeps its last 1000 lines. Typing goes back to the end |
| Make the text bigger or smaller | Ctrl-plus or Ctrl-minus. Ctrl-0 goes back to the usual size |

Display Properties opens System Settings at its page Display, which has the modes and resolutions too. There are ten wallpapers, all about
blood, and a plain one. They're faint, and take their colour from the mode. The menu of a right click also has New Terminal and Lock Screen.

The screen can be from 1024 by 768 up to 3840 by 2160. Windows that no longer fit move back onto it.
Without a virtio graphics card, Ironworks can't change the resolution.

Ironworks keeps the mode, resolution, wallpaper and volume you pick, and when the screen locks, in `settings.txt`, in the main folder of the disk with your files. If you
ever pick a resolution that you can't use, type `rm /settings.txt` in the Mac terminal that you started Ironworks in, then
restart it. If the serial port is off too, switch Ironworks off, run `./parallels.sh files` on the Mac, and delete it there.

If nobody touches the keyboard or the mouse for 10 minutes, the screensaver starts and the screen locks. Any key or the mouse brings the
screen back, and that key does nothing else. Then it asks for the password of whoever is logged in. If that's empty, anyone can
unlock it. Programs keep running. To change either time or turn it off, pick System Settings in the drop's menu, then Lock Screen.
The times are for the whole machine. Without a graphics card that draws in 3D, the screensaver is only the time on a black screen.
The serial port's prompt doesn't lock.

The date and time at the top right are local time, in the Mac's time zone when you built Ironworks. Until Ironworks
knows the time, its name is there instead.

The Command key works like Ctrl for these, if your Mac lets it through.

The serial port has a command prompt of its own. What you do in a window doesn't show up there, and what you type there
doesn't show up in a window. If you start a program there that draws, such as `cube` or `browser`, it gets a window until
it's done. `serial off` closes that prompt, and `serial on` in a window brings it back. Ironworks remembers which, in
`settings.txt`. Startup messages and the reason for a crash of the whole machine go out the serial port either way.

What a thread prints goes to its terminal, which is that of the thread that started it. To change how
things look, edit `kernel/windows/draw.blood`; the colours of each mode are at the top.

## Debug it in VS Code

Open this folder in VS Code, click to the left of a line number in `kernel/main.blood` to set a
breakpoint, and press F5. Ironworks builds with debug info and starts in the Terminal panel. Type a
command there that reaches your breakpoint, such as `prime 1000`. This needs the CodeLLDB extension.

Numbers show their values. Text (`str`) shows as `<not available>`, and lists show only their
length and other internals: that is a current limit of Blood.

Every Blood file here is in the `ironworks` namespace, whatever its folder, so they can use each
other's functions without imports.

## Parallels

`./parallels.sh` makes a virtual machine called Ironworks the first time, puts the latest build on its
disk, starts it, and connects this terminal to its serial port, which has its own command prompt. In the Parallels
window you can open others, and use the mouse.

Ctrl-C disconnects the terminal and leaves Ironworks running. `./parallels.sh connect` reconnects.
The virtual machine's files are in `parallels/`. To remove it: `prlctl delete Ironworks`.

Parallels starts Ironworks through UEFI firmware, which loads `EFI/BOOT/BOOTAA64.EFI` from the disk.
The firmware's ACPI tables then say where the serial port and other hardware are.

## Disks

`disks` lists them. `write 0 100 hello` puts text in sector 100 of disk 0, `read 0 100` shows it, and
`testdisk 0` tests the disk, wiping its first 4 MB. Ironworks won't do either to a disk with files or
partitions, such as the one it starts from.

In Parallels the disk is an NVMe one, in `parallels/data.hdd`. A new one is 8 GB, but on the Mac it
only takes up what's been written to it. In a QEMU window there are a virtio-blk
and a virtio-scsi one, in `disks/`. They keep what's on them. `./run.sh` on its own has no disks,
because without UEFI firmware nothing gives PCI devices their addresses.

## Files

`format 0` makes disk 0 ready for files, once. If there's something on it already, that's lost, so it
asks you to type `format 0 erase`.

| Command | What it does |
|---|---|
| `files`, `files notes` | Lists the files, or the ones in a folder |
| `save notes.txt some text` | Creates or replaces a file |
| `add notes.txt more text` | Adds a line |
| `echo hello > notes.txt` | The same as `save`. With `>>` it's the same as `add`, and on its own it just prints |
| `edit notes.txt` | Edits a file, or a new one. See below |
| `show notes.txt` | Shows a file |
| `folder notes` | Makes a folder. A file in it is `notes/today.txt` |
| `delete notes.txt` | Deletes a file or an empty folder, for good |
| `copy notes.txt old.txt` | Copies a file, replacing any that's there |
| `move notes.txt letters` | Renames a file or folder, or moves it into a folder |
| `fetch example.com > page.html` | Saves a web page |

`ls`, `cat`, `mkdir`, `rm`, `cp` and `mv` do the same as `files`, `show`, `folder`, `delete`, `copy` and
`move`. `ls -l` also shows when files last changed. A `-` means nobody knew the date.

`cd notes` goes into a folder, `cd ..` goes back out, and `cd` alone goes to the main one. The prompt shows
where you are. Each terminal has its own folder, and a path that starts with `/` starts at the main one.

Files are on the first disk with FAT32, which Macs and Windows understand. To move files in or out, type
`off` in Ironworks, then run `./parallels.sh files`: its disk opens in Finder. Eject it before you start
Ironworks again. Macs leave hidden files whose names start with a dot, which `files` leaves out.

If the power goes while a file is being saved, you get the old one or the new one. At worst some space
is lost, which Disk Utility can get back. What you do at the prompt is on the disk when the prompt is back. While a
program runs, what it saved can take about 3 seconds to get there, or longer if it's saving something big. To use files in your own code, see the functions in
`kernel/files/files.blood`: `read_file`, `save_file`, `add_to_file`, `copy_file`, `move_file`, `delete_file`, `make_folder`, `change_folder` and `list_files`.

## Editor

`edit notes.txt`, or `vi notes.txt`, opens an editor with the keys of vi. It's written in Blood, in `kernel/editor/`.
If you're new to vi: press `i` to type, Escape when you're done, then type `:wq` and Enter to save and leave, or
`:q!` to leave without saving.

| Keys | What they do |
|---|---|
| `h` `j` `k` `l`, arrows, `w` `b` `e` `0` `^` `$` `gg` `G` `{` `}` `%` `f` `t` `;` | Move |
| `/text` `?text` `n` `N` | Search, for plain text |
| `i` `a` `I` `A` `o` `O` | Type |
| `d` `c` `y` and a move, `dd` `cc` `yy` `x` `s` `D` `C` | Delete, change or copy |
| `p` `P` `J` `r` `~` | Paste, join lines, replace a letter, switch its case |
| `u` Ctrl-R `.` | Undo, redo, repeat |
| Ctrl-F Ctrl-B Ctrl-D Ctrl-U `zz` | Scroll |
| `:w` `:q` `:wq` `:x` `:12` | Save, leave, go to a line |
| `:set number` `:set nonumber` | Show or hide line numbers. `:set nu` and `:set nonu` work too |

Numbers in front work, such as `3dd`. Visual mode, `:s`, named registers and patterns in searches don't yet. Files
can be up to 4 MB, and letters outside ASCII show as `?` but are kept. If you close a window with unsaved changes, they
go in a file with `.save` after its name. Ctrl-W closes the window here, so don't use it to delete a word.

## Network

Ironworks asks for an address with DHCP when it starts, and extends it before it runs out. `network`
shows it. `ping 1.1.1.1` checks that another computer answers, and Ironworks answers pings too, so in
Parallels you can ping it from the Mac.

`lookup example.com` finds the address that belongs to a name, and `fetch example.com` gets a web page.
It shows the start of the page as plain text, then its size and CRC-32, which you can compare with the
`crc32` command on a Mac. Any key stops it. Ironworks can start TCP connections but not accept them, and
there's no IPv6 yet. `fetch` is part of the kernel and has no encryption. For https there's a program:

    get https://example.com              # shows the page
    get https://example.com page.html    # saves it

It refuses to talk to a computer that can't prove who it is.

To surf the web in a window:

    browser                              # then type an address
    browser en.wikipedia.org/wiki/IRIX

Click links, scroll, fill in forms, and make the window any size. Anything you type at the top that isn't an address is looked up with
DuckDuckGo. Ctrl-L goes to the address, Alt-Left and Alt-Right go back and forward, Ctrl-R loads the page again, Ctrl-Plus and Ctrl-Minus
make everything bigger or smaller, and Ctrl-Q closes it. It runs scripts and follows the desktop's light or dark mode. It plays YouTube and Vimeo, and
films and sound that pages have as MP4 files: see [docs/films.md](docs/films.md). It can't do these yet: play protected films, save a
download, copy and paste, show Chinese, Japanese, Arabic or emoji. It forgets cookies when you close it.

Ctrl-T opens a tab, and Ctrl-W closes it. To open a link in a tab, click it with the middle button or with Ctrl held, or click it with the
right button and choose Open in New Tab. Ctrl-1 to Ctrl-8 go to a tab, Ctrl-9 to the last one, and Ctrl-Shift-] and Ctrl-Shift-[ to the next
and the previous. There can be 16. Each page takes about 30 MB, which the browser uses again after you close it.

To read a page as text in the terminal instead:

    browse news.ycombinator.com            # shows its text
    browse en.wikipedia.org/wiki/Iron iron.txt
    browse links example.com               # also says where the links go

It reads the page's styles too, so what a page hides stays hidden. It doesn't run scripts, so pages that are made by scripts come out
empty. `browser` shows those.

### Git

    git clone https://github.com/atomchild411/ironworks
    cd ironworks
    git status

Then `git add`, `git commit -m "What I did"`, `git log`, `git diff`, `git pull` and `git push`. Type `git` for the list. Commits need
your name and email address first: `git config user.name "Ada"` and `git config user.email ada@example.com`. They become part of every
commit, so anyone who can see the repository can see them.

To try something without touching `main`, work on a branch:

    git switch -c my-idea          # make a branch, and go to it
    git switch main                # go back
    git merge my-idea              # bring its commits in here

If both sides changed the same lines, `git merge` and `git pull` say which files need you. Look for the lines with `<<<<<<<`, make
them how they should be, then `git add` the file and `git commit`. `git merge --abort` puts everything back instead.

`git push` asks for an access token. On GitHub's website, make one under Settings, Developer settings, Fine-grained tokens. Let it
reach only the repository you need, with Contents set to "Read and write". Ironworks can't paste from the Mac in its own window. So put the
token in a file on the Mac, type `off` in Ironworks, and run `./parallels.sh token FILE`.

That keeps it in `/home/atom/token.txt` on Ironworks's disk, and atom's `git push` uses it for github.com only. Each person has their own, and the supervisor's would be in
`/home/supervisor`. No other program gets to read it, and `git add` refuses any file with your token in it. But the
commands that are part of the kernel do read it, and so does anyone with the disk. So use a token that can't do much. To remove it, type
`rm /home/atom/token.txt` at the kernel's prompt.

Without that file, `git push` asks for the token, doesn't show it and doesn't save it. In the Mac terminal that you started Ironworks from, you can paste it.

`get`, `git`, `login`, `browser` and `browse` aren't made by `./run.sh`. `tools/secure/build.sh` makes the first two and `login`, and `tools/browser/build.sh` the others. Put them in `/bin`, with `library/certificates.pem`.

`fetch.blood` is the example to copy: `take_connection`, `open_connection`, `add_to_send`, `take_arrived`, then `let_go_of_connection`. `docs/userland.md` says how fast it is.

Like disks, the network needs UEFI, so not plain `./run.sh`.

## Date and time

`date` shows them. Ironworks gets the time from the machine at startup, then asks a time server as soon as it's
on the network, and again every hour. It uses the server that the network suggests, or else pool.ntp.org.
`date sync` asks right away, and `date sync time.apple.com` asks that one.

The time zone is the one your Mac was in when Ironworks was built, which `run.sh` and `parallels.sh` do each time
they start it. It doesn't follow daylight saving while it runs. Someone on your network could fake a time
server's answer, so don't rely on it for security.

## 3D graphics

The Mac's own graphics hardware draws the screen: Ironworks sends VirGL commands to the virtual graphics
card, and the virtual machine passes them on. Each frame is the windows, with whatever a program
draws in 3D inside its own, then the mouse pointer. `cube` spins a cube until you press a key.

This works in Parallels. Homebrew's QEMU has no VirGL, so there, or if the graphics card stops
working, Ironworks draws the desktop itself, one pixel at a time, and `cube` isn't available.

`kernel/shell/cube.blood` is the example to copy: it makes a list of points, two small shader
programs, and a list of commands for each frame.

## Sound

`sound` plays three short, quiet notes: one on the left, one on the right and one on both sides. Ironworks uses the
"High Definition Audio" controller that Parallels and most PCs have. It starts with the line out plug, then tries a speaker, then
headphones.

Programs play sound too, if they and whoever started them have the right `sound`. `play song.wav` plays a WAV file. Several programs can play at
once, and Ironworks adds their sound up. `programs/play.blood` is the example to copy. The browser plays films and sound on pages.

The speaker at the top right sets the volume for everything. When you let go of its slider, a short note plays so that you hear how
loud it is. It starts at the loudest, because your Mac has a volume of its own. The speaker only shows if there's sound.
The page Sound in System Settings has the same slider and Mute, and says where the sound comes out.

Only one thing plays at a time, and the next one waits. Ironworks can't record yet.

## Threads

`start_thread` runs any `@export` function that takes one number, and `wait_for_thread` waits for it
to finish. Threads take turns, switching at least 100 times a second, so one that never pauses can't
block the others. If one fails a safety check, it reports the problem and only that thread ends.
Each has a 128 KiB stack. Overflowing it stops the machine with a message.

## CPU cores

Every core runs the scheduler for itself and takes the next thread that no other core is running, so
a thread can move between cores. Each core has its own block of data, and anything cores share (the
heap, the scheduler and the console) has a lock. The rules are in `kernel/hardware/cpu.blood`.

## Tracing

`trace` in front of a command says where its time went: `trace sort 1000000`, or `trace blood build ...`. It shows how many
cores were busy, how often each system call, disk request and wait happened and how long they took, and which
functions the cores were in. `trace on` and `trace off` do the same for everything in between.

The probes are always in the kernel, and do almost nothing while tracing is off. `docs/tracing.md` says how they work and how to
add one. When something is slow, use them, rather than adding code to time it and taking it out again.

## Unsafe code

[UNSAFE.md](UNSAFE.md) lists every file that uses memory directly, and why, with the rules for it. The
build stops if a new one isn't listed.

## Programs outside the kernel

Programs are files in `/bin` on the disk. `install` makes that folder and puts the ones that come with Ironworks
there, and after that you run one by typing its name. `run` lists them. A program somewhere else needs its path,
such as `./hello` or `/notes/hello`.

| Program | What it does |
|---|---|
| `wc notes.txt` | Counts the lines, words and bytes in files |
| `tree` | Shows what's in the folder you're in, and in the folders inside it. `tree work` starts there |
| `tee notes.txt` | Saves what you type, until Ctrl-D. In the shell, after a <code>&#124;</code>, it saves what comes in and passes it on |
| `primes 1000000` | Counts prime numbers with one thread, then on all cores, and says how long each took |
| `time primes 1000000` | Runs another program, and says how long it took |
| `sh` | A shell like the one on Unix: see below |
| `memory`, `network` | Shows how much memory is used, or the network address |
| `ping 1.1.1.1` | Checks that another computer answers. A name works too |
| `play song.wav` | Plays WAV files, one after the other. Ctrl-C stops it |
| `movie holiday.mp4` | Plays a film in the window. Space pauses, the arrows go back and forward, Escape stops. See [docs/films.md](docs/films.md) |
| `cube` | Spins a cube until you press a key. It draws its own pixels, without the graphics card |
| `off` | Switches the machine off |
| `hello` | The smallest there is |
| `trespass` | Tries to read the kernel's memory, and gets stopped |

A program has memory of its own, and can only ask the kernel for things. When it starts it gets its
terminal, `/bin` to read, and the files you name after it. `wc notes.txt` can use `notes.txt` and nothing else. Name a folder, and it
gets what's in there. They can be anywhere on the disk, such as `../notes.txt` or `/work/notes.txt`.

Anything more has to be granted. Ironworks grants its own programs what they need:

| Grant | What it's for | Who has it |
|---|---|---|
| `folder` | Everything in the folder you're in, to read and change | `blood`, `builder`, `git`, `time` |
| `folder:read` | The same, only to read | `ls`, `tree` |
| `network` | Other computers | `browse`, `browser`, `get`, `git`, `network`, `ping`, `time`, `sh` |
| `window` | Drawing in its window | `browser`, `cube`, `movie`, `time`, `sh` |
| `sound` | Playing sound | `browser`, `play`, `movie`, `time`, `sh` |
| `token` | Your access token for `git push` | `git`, `sh` |
| `shell` | Acting for you: the whole disk, and Ctrl-C only stops what it started | `sh` |
| `off` | Switching the machine off | `off`, `sh` |
| `login` | Checking passwords, and letting people in | `login`. Don't grant it to anything else |
| `names:read` | The other way round: the files you name are only to read | `cat`, `grep`, `head`, `ls`, `movie`, `play`, `sort`, `tail`, `tree`, `wc` |
| `rights` | Seeing who may do what, and what's running, and asking to change it | `admin`, `rights` |

If a program wants something it isn't granted, it's refused, and Ironworks tells you what to type to grant it. The `rights` command shows
all this, and changes it:

| Command | What it does |
|---|---|
| `rights` | Lists everything that's granted |
| `rights browser` | Shows what `browser` can use, and where each grant comes from |
| `rights give ./game window` | Lets your program `game` draw in its window |
| `rights take get network` | Takes the network away from `get` |

**To see it all in a window, pick System Settings in the drop's menu, or type `admin`.** On the left is a tree with people, running programs, devices, files and programs. Click
something, or use the arrow keys, and its rights are on the right, with where each comes from. For a running program, that's what it can use at that moment.
You see your own programs there, and the supervisor sees everyone's. It keeps itself up to date, and Esc closes it.

**To see how busy the machine is, click Running now.** There's a graph for each core, and for memory, the network and the disks, over the last minute. Below
that is a table of the programs: how much of a core each uses, how much memory, and how long it has been running. Click a column to sort by it, and again to
turn the order round, or press `s` and `r`. Click a program to see what it can use. A program's time includes what the kernel does for it.
What's in a program's memory but not counted there: files it has open, and the picture in its window.

**To change a right there, click its box**, or press Tab and then Enter. Ironworks asks first: yes or no if you're logged in as the supervisor, and the
supervisor's password if you're anyone else. Y and N work too, and Esc is no. What has a dot and no box can't be changed there: it comes from somewhere above, or it's one of
the supervisor's, or it's one that only the kernel's prompt may change, such as `shell`. Adding people or folders takes the command `rights` too.

Like when you run a program, a name alone is in `/bin`, and `./game` is in the folder you're in. A program that's running keeps what it
has until it ends. What you change is in `/rights.txt`, which you can also edit:

    # my own programs
    /projects        network
    /projects/new    filter window

That's a tree. Everything in `/projects` gets the network, but `filter` keeps that away from what's in `/projects/new`, which only gets
windows. Lines for one of Ironworks's own programs replace what's in the table, so `/bin/get` with nothing after it takes the network
away from `get`.

No program can change `/rights.txt`, `/sealed.txt` or anything in `/bin`, or read `/users.txt`, whatever it's granted. At the kernel's prompt, commands like `cp` and `vi` are part of the kernel, so they can.

#### People

A program also belongs to somebody, and can never do more than that person may. There are two so far:

| Person | May use |
|---|---|
| `supervisor` | Everything. This one looks after the machine |
| `atom` | `/home/atom` and `/shared`, the network, drawing in windows, their own access token, and switching off. This one is for everyday use |

Everyone may read `/bin`. The first time Ironworks starts with `login` in `/bin`, it asks you to choose both passwords. Atom's can be empty, and
then you just press Enter. After that there's a box for your name and password, and a button to shut down. Tab, the arrows or a click go to
the other field. Once you're in, each window has the shell, in your own folder. After three wrong passwords, each one makes you wait
longer, up to 30 seconds.

| In the shell | What it does |
|---|---|
| `password` | Changes your password |
| `supervisor` | Asks for the supervisor's password, and opens the kernel's prompt in this window. `exit` there goes back to the shell |
| `logout` | Closes all windows, and asks who is next. Save first: an editor only has time to put your changes in a `.save` file |

If you forget a password, type `login password supervisor` in the Mac terminal that you started Ironworks from. That's the serial port. Its
prompt is the kernel's and asks for no password, so close it with `serial off` if others can reach it. But then there's no way back in
without the password, except from the Mac: run `./parallels.sh files` and delete `settings.txt`, which opens the serial port again.

Without `login` and `/users.txt` on the disk, nobody is asked anything, and every window has the kernel's prompt. If only `login` is
missing, nobody gets in, and the serial port is where to repair it.

At the kernel's prompt:

| Command | What it does |
|---|---|
| `as atom` | From now on, what you start in this window is for atom. The prompt itself can still do everything. `as supervisor` goes back |
| `login password atom` | Sets a new password for atom, without asking for the old one |
| `rights atom` | Shows what `atom` may use |
| `rights give atom /music=folder:read` | Lets `atom` read everything in `/music`. With `=folder`, change it too |
| `rights take atom network` | Takes the network away from `atom` |
| `rights give /people/ann /home/ann=folder` | Adds `ann` |
| `seal` | Takes the supervisor's power away for good. See below |

#### Sealing a machine

The supervisor can always do everything. `rights` can't take that away, and a line about `supervisor` in `/rights.txt` doesn't count, so you
can't lock yourself out by mistake. For a machine that should stay as it is, such as a kiosk, there's one command that does it on purpose:
`seal`. Use it in a window, after `supervisor`. It explains what you lose, and takes a sentence to type and the supervisor's password. Then the
machine switches off, and from the next start:

- Nobody can log in as supervisor or open the kernel's prompt, not even on the serial port.
- Rights stay as they are, and nobody can add people or change what's in `/bin`.
- Everyone else can still log in, with the rights they had. They can change their own password, but nobody can help if they forget it.

**There's no command to undo it. But it only protects the running machine:** FAT32 can't keep another computer out. Whoever has the disk can
read it there, and take the seal away by deleting `/sealed.txt`. If the disk can't be read at startup, the machine counts as sealed.

In `/rights.txt`, those are lines such as `/people/atom /home/atom=folder network`. A line for `/people` counts for everyone. A new right
counts for programs that start after that.

A program can start others, and gives each one some of what it was handed itself: the same or less, never more. The new one
also has to be granted it, so `time` can't be used to get round this. It can
wait for them and stop them. When it ends, whatever it started is stopped too, and so it is with Ctrl-C. See
`programs/time.blood`.

Programs are ordinary Blood, with lists, maps and tasks. If one fails a safety check, it says where, and ends. It can have
256 threads, and ask for as much memory as there is. Memory only counts once it's used, and a little is kept back for the
kernel. What a program has finished with goes back while it runs, apart from some it keeps to use again.

What a program writes is saved when it closes the file or ends. If it crashes or you stop it first, the file stays as
it was. Ctrl-C in a window stops a program, and so does closing the window.

### The shell

Each window has it, once you've logged in. At the kernel's prompt, which is for looking after the machine and may do anything, type `sh`. The
shell is a program. It can only hand on what it's granted, and each command is a program too, with its own grants: `cat` can read
the files you name, and nothing else. `exit` or Ctrl-D leaves it, which closes the window.

| Type | What it does |
|---|---|
| `ls`, `ls -l`, `ls -a` | Lists a folder: with sizes and dates, or with hidden files too |
| `cat`, `head -n 5`, `tail -n 5` | Shows a file, or its first or last lines |
| `grep -i milk *.txt` | Shows the lines with `milk` in them. `-i` ignores capitals, `-n` numbers the lines, `-v` shows the others. It only looks for plain text |
| `sort`, `sort -r` | Sorts lines, or the other way round |
| `cp`, `mv`, `rm` | Copies, moves and deletes. `cp -r` and `rm -r` do whole folders |
| `mkdir`, `mkdir -p a/b`, `touch` | Makes folders, and empty files |
| `rights`, `rights browser` | Shows what you may do, or what `browser` can use when you start it |
| `echo`, `date`, `sleep 5` | Prints words, prints the time, waits |
| `vi notes.txt` | The editor, with the same keys as at the kernel's prompt |
| `cd`, `pwd`, `help` | Part of the shell itself. `cd` alone goes to your own folder |

- `ls > list.txt` puts what a program prints in a file, and `>>` adds to one. The program isn't told which file, and can only add to it.
- `ls | grep blood` gives what one program prints to the next, and they run at the same time. `sort < names.txt` reads from a file.
  `cat`, `head`, `tail`, `grep`, `sort` and `wc` work on what comes in if you name no file, and `ls | tee list.txt` saves it on the way.
- `a && b` does `b` only if `a` worked, and `a ; b` always.
- `*` and `?` stand for any letters, and for one letter. Quotes keep words together: `cat "my notes.txt"`.
- The up and down arrows bring back what you typed.
- Programs can't change `/bin`, so putting one there takes the kernel's `cp`.
- It can't do `&`, `||`, variables or scripts yet.
- This `vi` is a program, so it can only save the file you named. If you close its window before saving, your changes are in
  `notes.txt.save`. To let it save under other names too, type `rights give /bin/vi folder` at the kernel's prompt.

### Write your own

With Blood's compiler on the disk, one file is enough. Type `vi hi.blood`, and write:

    namespace programs

    @export("program_hi")
    pub fn hi(terminal: u64) needs { System } {
        print(terminal, "Hi!\n")
    }

Then `blood hi.blood` makes `hi`, and `./hi` runs it. Add `-o NAME` to pick another name.

A program can have several files: `blood game.blood board.blood`. Each starts with `namespace programs`, and can use what's in the
others. Their order doesn't matter. The program is named after the one with the `@export` line. What `programs/system.blood` has is there
without asking for it. The first time in a folder takes about five seconds, and after that about one. The compiler keeps what it
knows in a folder called `.blood`, which you can delete. `docs/userland.md` says how to put the compiler on a disk.

Copy `programs/wc.blood` for a program that reads files. One that uses tasks needs a little more: see `programs/primes.blood`.
To make a program come with Ironworks, put it in `programs/`, add its name to the lists in `programs/main.blood` and
`boot/programs.S`, start the new Ironworks, and type `install`. Blood's own functions for files and the network don't work in
programs, which use handles instead. `docs/userland.md` has the plan for what comes next.

## Limits

- The browser plays YouTube, Vimeo and plain MP4 files, but not protected films.
- The browser can open sites that know nothing newer than TLS 1.2. `get`, `git` and `browse` can't yet.
- Wait for every thread you start, once. Until then its memory can't be used again.
- The functions marked `signal_safe` have no crash recovery: a failed check in one stops the machine with a CPU fault.
- A thread that crashes loses about 2 MB of memory until Ironworks restarts, because Blood's runtime doesn't give it back.
- Name lookups and the time server's answers aren't protected, so someone on the same network could forge them. A secure connection would notice.
- The network is checked every 4 ms, or every 10 ms if all cores are busy, so answers can take that much longer than they should.
- A window that a program draws in, such as the browser's, keeps 32 MB for the next program in that terminal.
- Only one program can draw in 3D at a time.
- Every thread gets an equal turn, so a program that starts hundreds of busy ones makes other windows very slow until you
  stop it with Ctrl-C.
- Files can be up to 4 GB, which is FAT32's limit. `cp` and `mv` work for any of them, but other commands and programs
  need enough free memory for the whole file.
- No way to stop most commands early. Closing a window hides it at once, but its command carries on until it's done.
- There's no copy and paste.
- If the whole machine stops because of a CPU fault, only the serial port says why.
- Only tested in QEMU's `virt` machine and in Parallels Desktop 27 on Apple Silicon, not on a real board.
- USB works only when started through UEFI, so not with plain `./run.sh`, and not for devices behind a hub. Keyboards are treated as US ones.
- It uses at most 63 GB of memory, one network card and one screen of up to 3840 by 2160, and there can be 14 windows.
- It doesn't look for devices behind PCI bridges, which real computers have.
- Blood doesn't support bare metal, so a new Blood version may need new stand-ins in `kernel/runtime/system.blood` and `programs/program.ld`.

## Licence

BSD 3-Clause: see `LICENSE`. The letters in `kernel/hardware/font.bin` come from JetBrains Mono and Source Sans, which have
their own terms: see `kernel/hardware/font_licences.txt`. Our changes to Blood's compiler are in a fork of Blood, under its
MIT licence.
