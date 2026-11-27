# Menus

Every act of galerie is one line of the actions' table (`src/actions.odin`): its words, its group, its keys, its icon.
The menu bar, the context menus, the palette (Ctrl+K), the keys' sheet (F1) and the keys themselves read the same
line: an act is added once and shows everywhere.

## The menu bar

In the title bar, after the icon: File, Edit, View, Image. The toolkit's `ui.menu_bar_button`: a click opens a menu,
moving over another entry while one is open switches to it, a letter typed filters the open menu, Alt+letter or F10 /
Alt alone drives the bar from the keyboard. The bar lives in
the title bar, not on a row of its own: a viewer gives its height to the picture (dense, as Lightroom's loupe and
Preview do), and the bar's empty part still moves the window.

- **File**: open a picture, open a folder, recent pictures, save as, export, print, properties (the details' panel),
  show in folder, open with, set as wallpaper, move to the trash, quit.
- **Edit**: undo, redo, copy the picture, copy the path, paste as a new picture, rename.
- **View**: zoom in, out, fit, fill, one to one; full screen, slideshow; the strip, the grid, the details, the edit
  panel; the backdrop; the order; hidden files.
- **Image**: turn left and right, flip across and down; crop, resize, canvas size; adjust (the edit panel); the
  filters (auto levels, grayscale, invert, sharpen, blur, denoise) as a submenu; revert.

A menu's lines are the table's: their keys are shown at their right, a line that cannot act now is greyed (not
hidden: the person learns where an act lives). A switch shows its check.

## The context menus

A right click on the picture, a cell of the strip or a card of the grid shows that picture and opens its menu: copy,
copy the path, turn left and right, flip across and down (the Image menu's order), crop, adjust, save as, export; show in folder, open with (the applications the system knows,
with their icons), properties, set as wallpaper; move to the trash; then the system's own acts for the file (`ui.Shell_Menu`).

Set as wallpaper uses the toolkit's `ui.wallpaper_set` (the desktop portal on Linux, `SystemParametersInfo` on
Windows), on the chores; the result comes back to the interface's thread. Headless, the act is recorded in `App.opened`
and never touches the desktop.

## Refused

- A menu bar on its own row: 30 pixels taken from every picture, for words that a key, the palette and the context
  menu already give.
