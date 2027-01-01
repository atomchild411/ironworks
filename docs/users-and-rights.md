# Users and rights: a design for later

This is a design, not something Ironworks does yet. Ironworks has no users, and its commands are part of
the kernel. This needs separate programs first.

The goal is one model from the start, for who you are, what you may do, which machines you can use and
which files you can see. Unix got there in pieces: passwd, NIS, LDAP, PAM, Kerberos, sudo, setuid, ACLs.
Each fixed a real problem, but nobody could start over. We can.

## What we borrow

| From | What | Why |
|---|---|---|
| NetWare NDS | One tree of objects. Rights flow down it, and a filter can stop them | Easy to picture and to manage |
| Kerberos, OAuth | A trusted issuer hands out signed tokens that expire soon | Proven, and works between machines |
| Capabilities | A program can only use what it was handed | Nothing has power just because of who started it |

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

## Files are in the tree too

NDS and the NetWare file system were two systems that worked closely together, and you could see the
join. Here there is one tree, top to bottom. A folder follows the same rules as a group or a machine, and
the same commands work on both.

FAT32 can't store owners or rights. Disks that use it can still move files to and from a Mac, with one
set of rights for the whole disk. Real use needs a file system of our own.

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

## Not decided

- What to call a group of machines.
- What happens when two machines change the tree while they can't reach each other. For rights, taking
  away should probably win over giving.
- Whether you can log in while the other machines are off, and for how long.
- What happens to a capability that a program already holds when the right behind it is taken away.
- Who can change the filters, so that nobody can lock everyone out, including the owner.
- How people prove who they are: passwords, keys, or both.
- How the first machine and the first user come to be.

## What has to exist first

1. Programs that run outside the kernel, with system calls.
2. Capabilities for those programs, on one machine.
3. Real randomness and cryptography. Ironworks has neither, and tokens are worthless without them.
4. A file system that can store rights.
5. The tree on one machine, and then on several.
