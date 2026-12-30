# Using galerie

## Open pictures

- On Windows and Linux, run `galerie picture.jpg` or `galerie folder` from a terminal. If Galerie runs, it opens the path
  in that window.
- In the file manager, select **Open With > Galerie** after you [install Galerie](desktop.md).
- In the window: **Open a picture** (Ctrl+O), **Open a folder** (Ctrl+Shift+O), or drop a picture or a folder on the
  window.

A picture opens with its whole folder: the arrows go through it in the order of the settings (by name, the numbers as
numbers: `2` before `10`; by date; by size; reversed).

## Look

| Key or action | What it does |
|---|---|
| Right, Page Down, Space; Left, Page Up, Backspace | the next picture; the previous one |
| Shift and the wheel | moves the picture across |
| Home, End | the first, the last picture |
| The wheel | zooms in or out where the pointer is; over the strip, moves the strip |
| A drag | moves a picture larger than the window; with Ctrl, or from a thumbnail, gives the file to another program |
| A double click | from fitted to one to one, and back |
| 0, 1, 2, +, - | fit the window; one pixel of the picture per pixel of the screen; fill the window; zoom in, out |
| G | the folder as a grid of cards (+ and - change their size; Enter shows the card's picture) |
| Ctrl+B | the strip of thumbnails under the picture |
| I | the details: the file, its pixels, what the camera wrote, its place, the histogram, the colour under the pointer |
| P | animations play or pause |
| F11, F5, Esc | full screen; slideshow; leave either |
| Ctrl+G | a picture by its name (`@` in the palette) |
| Ctrl+K, F1 | every command and setting; every key |
| Ctrl+H | the hidden pictures (names that start with a dot) |

On macOS, use the system menu bar. On Windows and Linux, use the menu bar in the window title bar.
On Windows and Linux, press Alt with a menu's letter, F10 or Alt alone to use the keyboard to open the menus.

The details are a panel at the window's right. Its strip's menu floats it, docks it elsewhere or opens it in a window
of its own; galerie remembers where.

A picture larger than the graphics card's largest texture (16 384 pixels on most cards) is shown reduced to it; the
details say the size shown.

## Change

| Key | What it does |
|---|---|
| R, Shift+R | turn right, left. A JPEG's file keeps the turn in its metadata: its pixels are not decoded again, nothing is lost. Another kind of picture is turned in the view while galerie runs |
| Delete | moves the picture to the system's trash |
| Ctrl+Z, Ctrl+Y | puts back what was moved to the trash, turns back, undoes an edit or a rename; does it again |
| F2 | renames the picture |
| Ctrl+V | the picture on the clipboard saved as a new PNG in the folder, then shown |
| Ctrl+C, Ctrl+Shift+C | copies the picture, its path |
| Ctrl+E | draws on a copy: arrows, boxes, text, a highlighter, a blur; Done saves "<name> (drawn).png" beside it |

A right click on the picture, a card or a thumbnail opens its menu: the same acts, the edits, Save a copy, Export,
Show in folder, Open with, Properties, Set as wallpaper, and the system's own acts for the file.

## Edit

In Adjust, select **Save a copy…** to choose a file name. For format and size options, open the arrow and select **Export…**.

When you export several pictures, one message shows the percentage written in steps of 10%.
You can close the dialog and follow the export in the main window. The result replaces the percentage.
If you turn messages off, galerie still reports errors.
With the button focused, press Alt+Down to open the menu.

The edits leave the file alone: galerie keeps them while it runs and writes them only in a copy. Tone and colour
adjustments preview directly on the graphics card; geometry and spatial filters run off the interface thread (a reduced
picture first, then the whole) and Ctrl+Z undoes each change. The status bar says "edited, the file unchanged".

| Key | What it does |
|---|---|
| H, V | flips left to right; top to bottom |
| C | crops: drag the frame's inside, edges or corners; a ratio (free, the picture's own, 1:1, 4:3, 3:2, 16:9, 5:4; Swap for portrait); the thirds' lines guide. Enter crops, Esc leaves |
| Shift+S, Shift+C | resizes (a size, the ratio kept, the resampling); the canvas size (the picture placed by thirds, the space added transparent, black or white) |
| A | the edit panel: exposure, brightness, contrast, gamma, black and white levels, saturation, hue, sharpen, blur, noise; a double click on a slider puts it back |
| Shift+L, Shift+G, Shift+I | auto levels, grayscale, invert |
| Shift+H, Shift+B, Shift+N | sharpen, blur, reduce the noise (the panel sets how much) |
| Ctrl+Shift+S | saves a copy with the edits; the format is the name's (PNG, JPEG, WebP, BMP); the camera's details stay |
| Ctrl+Shift+E | exports the picture or the whole folder: the format, the quality, lossless WebP, a longest side, the camera's details kept or not, the folder. A bar counts, Stop stops between two pictures. A name taken gets a number: nothing is written over |
| Command+P on macOS, Ctrl+P elsewhere | Prints the picture with its edits through the system dialog. |

## Formats

PNG, JPEG (baseline and progressive), WebP, GIF (every frame of an animation), BMP and SVG. A camera's picture is
turned as its metadata says. What comes next (AVIF, HEIC, JPEG XL, RAW) is in [ROADMAP.md](../ROADMAP.md).
