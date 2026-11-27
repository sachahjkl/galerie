# Using galerie

## Open pictures

- `galerie picture.jpg` or `galerie folder` from a terminal. A galerie that runs already opens it in its window: one
  window per person.
- From the file manager: Open with > Galerie, once galerie is installed (`galerie --install`, or Nix).
- In the window: **Open a picture** (Ctrl+O), **Open a folder** (Ctrl+Shift+O), or drop a picture or a folder on the
  window.

A picture opens with its whole folder: the arrows go through it in the order of the settings (by name, the numbers as
numbers: `2` before `10`; by date; by size; reversed).

## Look

| Key or action | What it does |
|---|---|
| Right, Page Down, Space; Left, Page Up, Backspace | the next picture; the previous one |
| Shift and the wheel | the next or previous picture |
| Home, End | the first, the last picture |
| The wheel | zooms in or out where the pointer is |
| A drag | moves a picture larger than the window |
| A double click | from fitted to one to one, and back |
| 0, 1, 2, +, - | fit the window; one pixel of the picture per pixel of the screen; fill the window; zoom in, out |
| G | the folder as a grid of cards (+ and - change their size; Enter shows the card's picture) |
| Ctrl+B | the strip of thumbnails under the picture |
| I | the details: the file, its pixels, what the camera wrote, its place, the histogram, the colour under the pointer |
| P | animations play or pause |
| F11, F5, Esc | full screen; slideshow; leave either |
| Ctrl+G | a picture by its name (`@` in the palette) |
| Ctrl+K, F1 | every command and setting; every key |

The details are a panel at the window's right. Its strip's menu floats it, docks it elsewhere or opens it in a window
of its own; galerie remembers where.

A picture larger than the graphics card's largest texture (16 384 pixels on most cards) is shown reduced to it; the
details say the size shown.

## Change

| Key | What it does |
|---|---|
| R, Shift+R | turn right, left. A JPEG's file keeps the turn in its metadata: its pixels are not decoded again, nothing is lost. Another kind of picture is turned in the view while galerie runs |
| Delete | moves the picture to the system's trash |
| Ctrl+Z | puts back what was moved to the trash, or turns back |
| Ctrl+C, Ctrl+Shift+C | copies the picture, its path |
| Ctrl+E | draws on a copy: arrows, boxes, text, a highlighter, a blur; Done saves "<name> (drawn).png" beside it |

A right click on the picture, a card or a thumbnail opens its menu: the same acts, Show in folder, Open with, and the
system's own acts for the file.

## Formats

PNG, JPEG (baseline and progressive), WebP, GIF (every frame of an animation), BMP and SVG. A camera's picture is
turned as its metadata says. What comes next (AVIF, HEIC, JPEG XL, RAW) is in [ROADMAP.md](../ROADMAP.md).
