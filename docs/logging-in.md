# Users and logging in: the plan

**The seven decisions below are made: each is the one marked as chosen.** "Order" says what's built. This is step 5 of `users-and-rights.md`, which has the reasons
behind it.

## What you'd notice

1. Ironworks starts with a login screen: your name, then your password.
2. Every window you open then has the shell, in your own folder. `exit` closes the window.
3. As `atom` you can change what's in your folder, read the programs, and use the network. The rest of the disk says no.
4. To look after the machine, type `kernel`. It asks for the supervisor's password, and opens today's prompt in that window.

## Decisions

The first three are hard to change later.

### 1. Who owns a file

FAT32 can't store it.

- **By folder (chosen).** All that's in `/home/atom` is atom's. It's the same rule as in the tree, where rights flow down, so it still
  holds when each file can have an owner. What it can't do is give one file in a folder to somebody else.
- **A list beside the disk, with an owner for each file.** The Mac can move files without changing the list, and then it's wrong. A wrong
  list about rights is worse than none.
- **Our own file system first.** That's the real answer, but months of work, and you'd have no users until then.

### 2. Where users and their rights are kept

- **Two text files, like today's (chosen).** `/users.txt` has names and scrambled passwords, and only logging in may read it. People's
  rights go in `/rights.txt`, where programs already have theirs:

      /people/supervisor   everything
      /people/atom         /home/atom=folder /shared=folder network window

  The kernel asks for them through a few functions of its own. So the database can replace the files later, without changing anything else.
- **The database now.** It should wait until we know which questions it has to answer.

### 3. How the kernel knows who somebody is

- **A `login` program checks the password, and tells the kernel (chosen).** It needs a grant of its own, `login`, which nothing else
  gets. The code for passwords stays out of the kernel. A mistake in `login` could let someone in, so it has to stay small.
- **The kernel checks it.** Then fewer things are trusted, but the kernel would need more cryptography, and it has only SHA-256.

After that, a window belongs to a person, and so does everything started in it. A program gets what both the person and the program
may have. The kernel works that out where it already limits what a program is handed, so there's one place to get right.

### 4. Passwords

- **Scrambled with scrypt (chosen)**, from AWS-LC, which the browser and `git` use already. It's made to be slow and to need much memory,
  so guessing is expensive. Blood has such functions too, but says itself that nobody has checked them.
- Each wrong try makes you wait a little longer.
- The first start asks you to choose both. An empty one is allowed for `atom`, and means no question. It isn't for `supervisor`.

### 5. If you forget the supervisor's password

- **The serial port lets you set a new one (chosen)**, while it has the kernel's prompt. That's fair: whoever reaches that port in
  Parallels also has the disk, and could do anything with it on the Mac.
- It also works if `login`, `/users.txt` or the whole disk is broken. The login screen then says so, and never lets anybody in by itself.

### 6. The serial port

- **It keeps the kernel's prompt and asks nothing, for now (chosen).** It's very handy for debugging. While it's on, the login screen
  says so. `serial off` closes it, as it does today.
- Before Ironworks runs on a machine that others can reach, it has to start switched off.

### 7. One login for the screen, or one for each window

- **One for the screen (chosen)**, like a Mac. `kernel` is the exception, for one window.
- One for each window is closer to Unix terminals, but it's easy to lose track of who you are in which.

## What changes for what you have

- **Files in the main folder stay where they are,** and belong to the supervisor. Nothing is moved without asking. Your copy of the source would
  have to move to `/home/atom` before `atom` can work on it: `mv` in the kernel's prompt does that.
- **The token for `git push`** is one for everybody now. It moves to `/home/atom`, where still only `git` may read it. `./parallels.sh token`
  has to put it there.
- **Kernel commands that everyone needs become programs**: `off`, `memory`, `network`, `ping` and `cube`. `off` needs a right, and `atom` gets it.
  `format`, `write`, `install`, `rights` and `trace` stay with the kernel's prompt.
- **Colours and resolution** stay one setting for the machine. Each person having their own can come later.

## What it protects, and what not

It keeps people and programs at the machine out of each other's files. It does nothing against someone who has the disk: FAT32 isn't
scrambled, and the Mac can read and change all of it, `/users.txt` too. That takes a file system of our own, with encryption.

## Order

Each step works by itself, and can be tried before the next.

1. **Windows that belong to somebody.** The kernel limits programs by person too. Every window starts as the supervisor's, so nothing
   changes yet. *Done.*
2. **People in `/rights.txt`**, and `rights atom` to see them. `as atom` at the kernel's prompt makes a window atom's, to try it. *Done.*
3. **The everyday kernel commands as programs**, so `atom` can do without the prompt.
4. **`login`, passwords and the first start**, with the serial port as the way back in.
5. **The screen starts with it**, and windows open the shell.

Steps 1 and 2 matter most. If they have a hole, a login screen only hides it.

## Left for later

More users than two, groups and roles, the window that shows the tree, several machines, and logging in over the network.
