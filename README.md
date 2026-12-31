<p align="center"><img src="assets/logo_128.png" width="96" alt="galerie logo"></p>

<h1 align="center">galerie</h1>

<p align="center"><b>A whole folder of pictures at a glance, each one large and sharp, its details beside it.</b></p>

<p align="center">
<a href="https://github.com/sachahjkl/galerie/actions/workflows/ci.yml"><img src="https://github.com/sachahjkl/galerie/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
<a href="https://galerie.froment.software/"><img src="https://img.shields.io/badge/site-galerie.froment.software-e0b25a" alt="site"></a>
<a href="LICENSE"><img src="https://img.shields.io/badge/licence-MIT-555" alt="MIT"></a>
</p>

Open a picture and its whole folder comes with it. The arrows go from one picture to the next at once: the next ones
are ready before you ask. The wheel zooms where the pointer is, down to the pixel; the grid shows the folder at a
glance; the details say what the camera wrote, where, and the colour under the pointer.

<p align="center"><img src="docs/screenshots/main.png" alt="A landscape at dusk shown large, the folder's thumbnails under it, its details at the right"></p>

| The folder as a grid (G) | What the camera wrote (I) |
|---|---|
| ![The folder's pictures as cards](docs/screenshots/grid.png) | ![A harbour photographed upright, its camera, exposure, date and place](docs/screenshots/details.png) |
| **Down to the pixel (1, the wheel)** | **Every command at Ctrl+K** |
| ![A picture zoomed until its pixels are squares, the colour under the pointer](docs/screenshots/zoom.png) | ![The command palette](docs/screenshots/palette.png) |
| **The menu bar** | **A picture's menu (a right click)** |
| ![The Image menu open in the title bar: turn, flip, crop, resize, canvas, adjust, filters](docs/screenshots/menu_bar_dark.png) | ![The menu of a picture: copy, turn, flip, crop, adjust, save a copy, export, show in folder](docs/screenshots/context_menu_dark.png) |
| **Edit without touching the file (A)** | **Crop with a ratio and the thirds (C)** |
| ![The edit panel at the left: exposure, contrast, levels, colour, detail; the picture edited](docs/screenshots/adjust_dark.png) | ![A crop frame at 3:2 with its handles and the thirds' lines, the outside darkened](docs/screenshots/crop_dark.png) |
| **Export (Ctrl+Shift+E)** | |
| ![The export dialog: the picture or the folder, the format, the size, the camera's details](docs/screenshots/export_dark.png) | |
| **Light** | **The settings (Ctrl+,)** |
| ![The light theme](docs/screenshots/light.png) | ![The settings](docs/screenshots/settings.png) |

One small native program, written in [Formula](https://github.com/sachahjkl/formula) on
[Trame](https://github.com/sachahjkl/trame) for Windows, Linux and Apple Silicon Macs. Its site:
[galerie.froment.software](https://galerie.froment.software/).

## Features

- **At once**: the picture shown and the ones around it are read on threads of their own, ahead of you. A folder of
  ten thousand pictures goes as fast as one of ten, and the window never waits.
- **Zoom where you look**: the wheel zooms around the pointer, a drag moves, a double click goes to one to one and
  back; 0 fits, 1 shows the pixels one to one, 2 fills the window. Large pixels are drawn as squares.
- **The whole folder**: a strip of thumbnails under the picture (Ctrl+B), a grid of cards (G), a picture by its name
  (Ctrl+G). By name (2 before 10), date or size, reversed if you like.
- **The details** (I): the file, its pixels, what the camera wrote (camera, lens, exposure, date), its place, a
  histogram, the colour under the pointer. A panel you can dock, float or open in a window of its own.
- **Formats**: PNG, JPEG, WebP, GIF (animated), BMP, SVG. A camera's picture shows upright.
- **Turn** (R): a JPEG keeps the turn in its file, its pixels untouched. **Trash** (Delete) and back (Ctrl+Z).
  **Copy** (Ctrl+C), **Paste as a new picture** (Ctrl+V), **Rename** (F2), **Open with**, **Draw on a copy** (Ctrl+E).
- **Edit without touching the file**: flip, crop with a ratio and the thirds (C), resize, canvas size; exposure,
  brightness, contrast, gamma, levels, saturation, hue (A); auto levels, grayscale, invert, sharpen, blur, denoise.
  Every edit is previewed at once and undone with Ctrl+Z; the file changes only when you save a copy.
- **Save a copy and export** (Ctrl+Shift+S, Ctrl+Shift+E): PNG, JPEG, WebP (or lossless), BMP; one picture or the
  whole folder, resized, the camera's details kept or left out, with a count and a Stop. **Print** (Command+P on macOS, Ctrl+P elsewhere).
- **Menus** in the macOS menu bar or in the window title bar on Windows and Linux. Right-click a picture for its menu.
- **Drag a picture out** to another program: a thumbnail, or the picture with Ctrl held.
- **Full screen** (F11) and **slideshow** (F5), on the backdrop you choose.
- **Command palette** (Ctrl+K): every command and setting found by typing.
- **Open in the running window**: use Finder on macOS or `galerie picture.jpg` on Windows and Linux.

One version, everything in it; a licence only says you support it. What comes next is in [ROADMAP.md](ROADMAP.md).

## Keys

| Key | |
|---|---|
| Ctrl+O, Ctrl+Shift+O | open a picture; a folder |
| Right, Left, Space, Backspace, Home, End | the next, previous, first, last picture |
| The wheel, 0, 1, 2, +, - | zoom at the pointer; fit; one to one; fill; zoom in, out |
| R, Shift+R | turn right, left |
| G, I, Ctrl+B | the grid; the details; the thumbnails |
| Delete, Ctrl+Z, Ctrl+Y | to the trash; undo; redo |
| H, V, C, A | flip across, down; crop (Enter crops, Esc leaves); the edit panel |
| Shift+S, Shift+C | resize; canvas size |
| Shift+L, Shift+G, Shift+I, Shift+H, Shift+B, Shift+N | auto levels, grayscale, invert, sharpen, blur, denoise |
| Ctrl+Shift+S, Ctrl+Shift+E | save a copy as; export |
| Command+P on macOS, Ctrl+P elsewhere | print |
| Ctrl+V, F2, Ctrl+H | paste as a new picture; rename; hidden pictures |
| Shift+wheel | pan across |
| Ctrl+C, Ctrl+Shift+C, Ctrl+E | copy the picture, its path; draw on a copy |
| F11, F5, P | full screen; slideshow; animations |
| Ctrl+K, F1, Ctrl+, | the command palette; every key; settings |

## Install

- Windows 10 and 11, Linux: unpack the [stable release](https://github.com/sachahjkl/galerie/releases/latest).
  Start Galerie from the unpacked folder or run `galerie --install`.
- **Mac (Apple Silicon, macOS 13 or later):** Download the DMG and its `.sha256` file from the [latest release](https://github.com/sachahjkl/galerie/releases/latest).
  In Terminal, run `shasum -a 256` followed by the DMG path. Compare the result with the hash in the `.sha256` file.
  If the checksum matches, open the DMG and drag Galerie to Applications.
  Use **Settings > Updates** to check for a signed update. Restart Galerie when the update is ready.
  The app has an ad hoc signature. Apple has not notarized it. macOS can block the first launch.
  See [Finder integration](docs/desktop.md#macos).
- Nix: `nix run github:sachahjkl/galerie -- picture.jpg`, or `nix profile add github:sachahjkl/galerie`.

## Documentation

- [Usage](docs/usage.md): opening, looking, changing.
- [Configuration](docs/configuration.md): every preference.
- [The desktop](docs/desktop.md): the install, the menu, one window.
- [Architecture](docs/architecture.md): the files, the threads and the tests.
- [Intent](src/md/README.md): why the code has its shape, the decisions and the refused alternatives.
- [Development](docs/development.md): building, testing, `galerietool`.

## Build

```sh
git clone --recurse-submodules https://github.com/sachahjkl/galerie && cd galerie
nix develop
./build.sh release      # build/galerie
```

Every step of the project is a command of `tools/galerietool`: see [docs/development.md](docs/development.md).

## Licence

MIT, see [LICENSE](LICENSE). libwebp is under the BSD licence; the Lucide icons under the ISC licence.
THIRD-PARTY-NOTICES lists every work the program holds.
