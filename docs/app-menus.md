# Menus for apps

As in macOS, the bar along the top shows the menus of the window in front. `kernel/windows/menus.blood` keeps and draws them.

| Window | Menus |
|---|---|
| Any | The drop: About Ironworks, System Settings, New Terminal, Restart, Shut Down, Lock Screen, Log Out. It's there once you've logged in, except while the screen is locked |
| The desktop | On a right click beside the windows: New Terminal, Display Properties, Lock Screen |
| A terminal | Terminal: New Terminal, Stop Program, Close. View: Bigger Text, Smaller Text, Usual Size, Fill Screen |
| The browser | Browser: New Tab, Close Tab, Close. Go: Back, Forward, Reload, Open Address, Next Tab, Previous Tab. View: Bigger, Smaller, Usual Size, Fill Screen |
| System Settings | System Settings: Close. View: Fill Screen |

Other programs that draw in their window, such as `cube`, have none until they ask for some. Then only the drop shows.

## Rules for every app

- The first menu has the app's name, and ends with Close.
- View is for how things look. It's the last one, and ends with Fill Screen.
- What can also be done with keys shows which.
- No empty menus, and nothing that doesn't work yet. What can't be picked right now is faint.

## How a program does it

It gives the kernel its menus as lines of text, with `set_window_menus` in `programs/system.blood`, and again when something changes:

    =Go
    -Back|Ctrl [
    +Reload|Ctrl R
    =View
    f

`=` starts a menu. `+` is something to pick, and `-` is the same but not now. After `|` come the keys. Those are only shown: the program
still has to listen for them. `c` is Close and `f` is Fill Screen, which the desktop does itself, so they're the same everywhere.

- There can be 5 menus with 12 rows each, in 768 bytes, and only English letters. If anything else is in there, the kernel refuses all of it.
- When you pick something, the program gets the event `EVENT_MENU` with the menu's number and the row's. So it should keep the order.
- A program can't change the drop's menu, the modes, Displays or the date, and its menus only show while its window is in front.
- Menus that don't fit next to the modes are left out, so start with the important ones.

## For a right click

`show_popup_menu` shows one menu where the mouse is, from the same lines of text. What's picked comes as menu 100. Ironworks draws it,
so it can reach out of the window and looks the same everywhere. It only works once for each click in the window. So a program can't keep
showing menus and get in the way of the desktop.

In the browser it has Open in New Tab for a link, and Back, Forward and Reload.

## Ctrl-W

Usually it closes the window. A program that has something smaller to close says so with a row that has the keys `Ctrl W`, such as Close Tab.
Then it gets that row instead. The button that closes the window always works.

## Next

- A menu for a right click in terminals, once there's something to copy.
- Edit, with Copy and Paste. Ironworks can't do that yet, and terminals already use Ctrl-C for something else.
