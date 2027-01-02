# Users and rights: a design for later

This is partly a design. Programs only get what they're granted, and never more than their person may do: that works, and `README.md` says
how to use it. There's no logging in yet, and only the start of a tree. "What exists now" has the details.

The goal is one model from the start, for who you are, what you may do, which machines you can use and
which files you can see. Unix got there in pieces: passwd, NIS, LDAP, PAM, Kerberos, sudo, setuid, ACLs.
Each fixed a real problem, but nobody could start over. We can.

## What we borrow

| From | What | Why |
|---|---|---|
| NetWare NDS | One tree of objects. Rights flow down it, and a filter can stop them | Easy to picture and to manage |
| Kerberos, OAuth | A trusted issuer hands out signed tokens that expire soon | Proven, and works between machines |
| Capabilities | A program can only use what it was handed | Nothing has power just because of who started it |

Every request has two questions in it: **who is asking, and what is this program for?** Unix mostly asks the first, so a
program can do all that the person who runs it can. Your browser could read your source code. Here both have to say yes.

They do different jobs. **The tree decides who may do what. A token carries that decision to another
machine. A capability is what a running program actually holds.**

## The tree

Everything is an object in one tree: machines, users, groups, roles, folders and files.

```
home
├── people
│   ├── ann           user
│   └── family        group: ann, bob
├── machines
│   ├── kitchen       machine
│   └── office        machine
└── files
    ├── shared        family: read, write
    │   └── taxes     filter: nothing flows in. ann: read, write
    └── ann           ann: everything
```

- **Rights flow down.** A right on `shared` counts for everything under it.
- **A filter stops them.** `taxes` lets nothing in from above, then names who may use it.
- **A role is a bundle of rights** given at one place in the tree, so it covers what's below that place.
- **You can always ask why.** One command should show what someone may do with an object, and which place
  in the tree each right came from.

## What a program gets

**A program starts with nothing, and is granted things.** Forget a grant, and a program doesn't work until you add it. If
programs started with everything, a forgotten limit would be a leak that nobody notices.

What it holds is the overlap of two things: what the person may do, which is the most it can ever get, and what the program
is granted. The browser can't read your notes, though you can. And it can't do for Bob what Bob may not do.

**Programs are objects in the tree too,** and their grants are rights like any other:

| Program | Granted |
|---|---|
| `browser` | its window, the network, sound, and a folder of its own |
| `edit` | its terminal, and the files you name |
| `git` | its terminal, the folder you're in, the network, and the access token |
| `time` | its terminal, and what it hands to the program it runs |
| one you just compiled | its terminal, and the files you name |

**Naming a file grants it.** `edit notes.txt` hands the editor that one file. You said what you wanted, so nothing needs to
ask you again. The prompt has to know which words are files, and the program's object says so: "the words are files to
change", or "only to read". A file that isn't there yet can be granted too, so that you can make one.

**Everyone uses the same words for what can be granted:**

- **files and folders**: read, change, make, delete
- **the network**: connect, wait for others to connect. Later perhaps only to certain places
- **sound**: play, record. They're separate, because recording is listening to you. Playing works now, and its word is `sound`. Recording isn't there yet
- **the screen**: a window of its own. Seeing other windows is a separate right
- **keys and mouse**: only what's meant for its own window
- **other programs**: which ones it may start
- **the machine**: the clock, disks, switching off

**A program can hand on what it holds, and never more.** A browser can start a worker for each page, and give it one folder
and no network. The rights flow down to all that's in that folder, as everywhere in the tree. If a page takes over the
worker, that folder is all it gets.

## The command prompt

Today's prompt is part of the kernel. Nothing stands between it and the machine: it can format a disk, write to any sector and
read every file. That makes it a tool for whoever looks after the machine, like the console of a NetWare server, and not
something to open for every user.

- **Users get a shell that is a program.** It holds what that person may do, so it can't hand on more than that. Nothing in it
  has to be trusted: if it has a mistake, the kernel still says no.
- **The kernel's prompt stays, for repairs.** It needs a right of its own. It's also there when the disk or the tree is broken,
  because it needs neither.
- **The serial port has the kernel's prompt**, and asks nobody who they are. Once there are users, it should be off unless
  someone with that right turns it on.

Most of the prompt's commands, such as `ls` and `edit`, then become programs that the shell starts. *The shell is there, as `sh`, and so are
the everyday commands. So is the editor.*

## Seeing and changing it

NetWare had NWAdmin: one window with the whole tree, where you opened an object to see and change its rights. That made it
plain who could do what, and why. We want that for Ironworks:

```
kitchen               this machine
├── devices
│   ├── network       browser: connect. git: connect
│   ├── sound         browser: play
│   └── screen        everyone: a window
├── programs
│   ├── browser
│   └── git
├── people
│   └── ann
└── files
    └── browser       browser: read, change, make, delete
```

There's a command first, and then a window that uses the same calls. So whatever one can do, the other can, and scripts can
too. The command does this for programs by now, as `rights browser`, `rights give` and `rights take`. What the rest might look like:

    rights show /files/browser              # who may do what here, and where each right comes from
    rights why browser /files/ann           # may it, and which place in the tree says so
    rights give browser network connect
    rights take browser network

Changing rights is a right as well. A program doesn't have it unless it's granted, or it could give itself the rest.

## The first two users

- **`supervisor`** may do everything. That isn't magic in the kernel, as root is in Unix: it's an object with all rights at the top of
  the tree, like Admin in NDS. So the same rules and commands work for it.
- **`atom`** is an ordinary user, with a folder and little else. If the limits don't hold, we notice it there first.

**Nothing can take rights from the supervisor, except `seal`.** That's for a machine nobody should change any more, such as a kiosk. It's
built, in `kernel/programs/seal.blood`, and the README says what it does. It's one command with a loud warning, and not a
right you can take, because it should never happen by mistake. It can only be for good once we have a file system of our own that another computer can't change.

**If the tree is damaged,** nobody has rights any more, and nobody could repair it. So the kernel might have to know by itself that the
supervisor may do everything, for when the tree can't be read. Only that right would be built in, and never a password. *Not decided.* The
questions are how you prove that you're the supervisor when the tree with your password is what's broken, and whether it should only
work at the machine itself. However it works, it should be loud: it says so on the screen, and writes it down.

## Watching for changes

A program can ask to be told when something changes, instead of looking again and again. IRIX had FAM for that, Linux has inotify, and the
BSDs have kqueue. In one tree it's the same for everything:

- **You can watch any object**: a file, a folder, or all that's below one. Also rights, users and devices.
- **Watching is a right**, because knowing when a file changes tells you something, even if you can't read it.
- **You only hear about what you may see.** If a filter hides a folder from you, so are its changes.
- **If too much happens at once**, you're told that you missed something and should look for yourself. Nothing is dropped in silence.

It would be a handle, so a program can wait for it together with keys and connections.

## Files are in the tree too

NDS and the NetWare file system were two systems that worked closely together, and you could see the
join. Here there is one tree, top to bottom. A folder follows the same rules as a group or a machine, and
the same commands work on both.

FAT32 can't store owners or rights. Disks that use it can still move files to and from a Mac, with one
set of rights for the whole disk. Real use needs a file system of our own.

## Giving and sharing files

*An idea, and not built.* In Unix you copy a file to someone, and then there are two. Where rights are what counts, you can hand over the file itself. That's
two different things:

| | `share notes.txt ann` | `give notes.txt ann` |
|---|---|---|
| Whose it is afterwards | Still yours | Hers |
| What she can do | Read it. Change it too, if you say so | Everything |
| What you can do | Everything, and stop sharing | Nothing, unless she shares it with you |
| Does she have to accept? | No | Yes |

**Sharing needs no answer**, because it costs her nothing. The file shows up in a list of what's shared with her, and not among her own. She can take it
off that list. She can't share it further unless you allow that.

**Giving needs her yes.** Otherwise anyone could fill her space, or make her the owner of something she never wanted. Until she accepts,
it's still yours, and you can take the offer back. If she says no, nothing has changed.

What it has to get right:

- **The kernel does it in one step.** A file never has two owners or none, even if the power goes.
- **A program can't do it behind your back.** It takes a right of its own, which only the commands for it have.
- **Stopping counts for a file that's open, too.** Today, a program that's running keeps what it has.

What's in the way today: a file belongs to whoever's folder it's in, and FAT32 can't store anything else. So giving could work now, as a move
from your folder to hers. Sharing one file would have to go by its name, and would break when you rename it. Done well, both need our own file system.

*Not decided:* whether you can share with a group or everyone, whether folders work the same way, and whether sharing still works on a sealed machine.

## How much someone may use

*An idea, and not built.* So far, rights say what someone may use. They could also say how much:

| What | For example |
|---|---|
| Processor time | At most half the machine |
| Memory | At most 2 GB |
| Disk | At most 50 MB a second, and 10 GB in all |
| Network | At most 5 MB a second |

It's a share of the whole machine, and not "processors 2 and 3", so that it still makes sense on another machine. It would be in the tree
like any other right: a program gets no more than its person has, and the supervisor can raise it in System Settings.

What it has to get right:

- **All of someone's programs count together.** Otherwise, starting more of them would get around it.
- **Work that the kernel does for a program counts too,** such as drawing its window or writing its files.
- **The supervisor always gets enough to log in and stop something.**

What's there today: the kernel counts each program's memory and processor time, and what the disks and the network do for the whole machine. System Settings shows that under Running now. It doesn't count the disk or the network for each program yet, and nothing has a limit.

*Not decided:* whether unused time goes to whoever wants it, and whether someone is slowed down or refused at the limit. Memory can only be refused.

## Several machines

Machines can join together and share a tree. Each keeps a copy.

- A user exists on all of them, and can log in at any.
- Your files are yours from any of them.
- A new machine joins at a place in the tree, and rights above that place apply to it.

We need a name for a group of joined machines. "Domain" belongs to Active Directory and "tree" to NDS.
"Pact" is one idea.

## From logging in to opening a file

1. Ann logs in at `kitchen`, which checks who she is.
2. She gets a token that says she is Ann. It's signed, and expires soon.
3. She opens a file that is on `office`. `kitchen` shows the token there.
4. `office` checks the signature and the date, then looks in its copy of the tree.
5. The program gets a capability for that one file, to read it, and nothing else.

Two rules, because tokens get stolen and people leave:

- **A token is tied to a key.** Whoever shows it must prove they hold the key, so a copied token is useless.
- **Tokens are short-lived.** A signed token works until it expires, so that is how long it can take to
  shut someone out everywhere.

## What exists now

- **Handles**, in `kernel/programs/handles.blood`. A program has no other way to reach a file, the network or another program.
- **Handing on the same or less**, in `children.blood`. It's checked by the kernel.
- **Grants**, in `grants.blood`. A program starts with its terminal, `/bin` to read and the files you name. More comes from the list in that
  file, and from `/rights.txt`. The limits stick to the handles, and the kernel checks them each time one is used. So
  they also hold for what a program starts.
- **People**, in `people.blood`. Each window belongs to somebody, and so does each program, from the one you start to the last one that it starts. The
  kernel checks what the person may use next to what the program is granted, and both have to say yes. A program keeps a copy from when it started,
  so a right that's taken away counts from the next start.
- **The list is a tree**: a path on each line, rights that flow down, and filters. It has programs and people in it so far, and the names
  of the grants are coarse: `network` is all of it.
- **A few places are out of bounds**, whatever a program is granted: it can't change `/rights.txt` or anything in `/bin`, see the passwords in
  `/users.txt`, or move `/home` or a person's folder in it. And it can't read the token for `git push` unless it's granted that. In the tree these would be filters. For now they're in the code.
- **Every word after a program's name counts as a file to read and change.** With `names:read` it's only to read, as for `cat` and `wc`.
- **The shell is a program**, `programs/shell.blood`. It's granted `shell`: the whole disk, apart from the places above. It hands each
  program its folder with only the files you named, and the kernel works those out.
- **A grant goes by the file's place**, not by what's in it. Whoever can replace the file gets its grants. Programs can't in `/bin`, but can
  elsewhere, if they're granted that folder.
- **The window**, in `programs/admin/`. The kernel works out every right for it in `overview.blood`, with the functions that enforce
  them, so what it shows can't differ from what happens. It takes the right `rights`. Everyone may see the list, but only the supervisor sees other people's programs.
- **The `rights` program**, in `programs/rights.blood`. In the shell, anyone can type it to see their own rights. The command at the kernel's prompt has the same name, and is the one that can change them.
- **Changing rights from a program**, in `change_rights.blood`. A program only says what it wants. The kernel writes the question, and the program
  `login` asks it, in a box that no other program can draw in or type into. It takes a yes from the supervisor, and the supervisor's password from anyone else. So a program
  never sees the password and can't agree for you. `shell`, `login`, `rights`, `names:read` and what the supervisor may do can't be changed this way.
  A program could draw a box that looks like it, but only inside its own window, with a title bar.
- **Logging in**, in `login.blood` and the program `login`. Each window has the shell, for whoever logged in. The kernel's prompt takes the
  supervisor's password, except on the serial port.

## Order

Each step is useful by itself.

1. **Grants for programs, with one user.** *Done.*
2. **The `rights` command**, to see and change that list. *Done.*
3. **The browser with no folder but its own**, then a worker for each page. The folder is in the home of whoever runs it, and
   keeps history, open pages, logins and settings. Until then, closing the browser forgets them.
4. **A shell that is a program**, with `ls`, `edit` and the others as programs too. *Done.*
5. **Users, and logging in**, starting with `supervisor` and `atom`. They get that shell, and not the kernel's prompt. Each program belongs to whoever started it, and so do the programs it starts.
   `logging-in.md` has the details. *Done.*
6. **The tree**, with rights that flow down, and filters. For files it needs a file system that can store owners and rights.
7. **The window** that shows the tree. *`admin` shows what there is so far, and changes the simple rights. Adding people and folders still takes the command.*
8. **Several machines.**

Until step 6, anyone with the disk can change the list on it: FAT32 protects nothing. So until then, this protects you from your
programs, not from other people.

## How it's stored

What matters is the tree, not the file it's in. But these questions have to be quick, however many objects there are:

- What applies here? Go up from one object to the top, or to a filter.
- What's below here? Everything under one place.
- Where does Ann have rights? Every place that names her.

A list sorted by path answers the first two, because everything below a place is next to it. The third needs a second list,
sorted by who. So it's a small database: two sorted trees on the disk, B-trees probably, that change together or not at all, even if the
power goes. What someone may do is worked out from that, and never stored as a fact of its own, or it could be out of date.

`/rights.txt` is enough for now. It's read each time a program starts, and it's short.

## Not decided

- Whether the supervisor's rights are also built into the kernel, for when the tree is damaged.
- What happens when a program wants something it wasn't granted. For now it's refused, and you're told how to grant it. It could ask
  you instead, but asking too often teaches people to say yes.
- What a program that someone else made says it needs, and how you see that before you start it.
- Whether a grant counts for a program's name or for exactly that file. By name, whoever replaces the file gets its rights.
- How `git` says it needs the folder above, when you're further down in a repository.
- What to call a group of machines.
- What happens when two machines change the tree while they can't reach each other. For rights, taking
  away should probably win over giving.
- Whether you can log in while the other machines are off, and for how long.
- What happens to a capability that a program already holds when the right behind it is taken away.
- Who can change the filters, so that nobody can lock everyone out, including the owner.
- How people prove who they are: passwords, keys, or both.
- How the first machine and the first user come to be.

## What has to exist first

1. Programs that run outside the kernel, with system calls. *There.*
2. Capabilities for those programs, on one machine. *There, as handles. Deciding what to hand out isn't.*
3. Real randomness and cryptography, or tokens are worthless. *There for programs. The kernel only has random numbers and SHA-256.*
4. A file system that can store rights.
5. The tree on one machine, and then on several.
