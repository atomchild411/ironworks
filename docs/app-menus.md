# Menus for apps

As in macOS, the bar along the top shows the menus of the window in front. Terminals have theirs. This says what's there, and how
programs that draw their own window would get menus. That second part is a proposal: none of it is built.

## What's there

| Menu | What's in it |
|---|---|
| The drop | About Ironworks, System Settings, New Terminal, Restart, Shut Down, Log Out. It's always there once you've logged in |
| Terminal | New Terminal, Stop Program, Close |
| View | Bigger Text, Smaller Text, Usual Size, Fill Screen |

A program that draws in its window, such as the browser, has no menus yet. Then only the drop shows.

## Rules for every app

- The first menu has the app's name, and ends with Close.
- View is for how things look, and is the last one.
- A menu never has something that can't be done another way: it also shows the key for it.
- No empty menus, and nothing that doesn't work yet.

## How a program would do it

- It gives the kernel its menus as text, with one new system call, and again when they change. Each row has a name, the key that
  does the same, and whether it can be picked now.
- The kernel draws them, in the same look as the others. It checks the sizes first, and shows only plain letters.
- When you pick something, the program gets an event with the row's number, next to those for the mouse and keys.
- A program can't change the drop's menu, the modes, Displays or the date, or show menus while its window isn't in front.

## What the two apps would get

| App | Menus |
|---|---|
| Browser | Browser: Close. Go: Back, Forward, Reload, Open Address. View: Fill Screen |
| System Settings | System Settings: Close. View: Fill Screen |

Tabs in the browser, and the menu for a right click, would use the same list of rows.

## To decide

- Ctrl or another key for shortcuts? Terminals already use Ctrl-C for something else than copying.
- Is Edit, with Copy and Paste, the next menu? Ironworks can't copy and paste yet.
