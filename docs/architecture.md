# Architecture

The intent, why each part has its shape, is in [src/md](../src/md/README.md). This page says where things are.

## Files

| File | What it holds |
|---|---|
| `src/main.odin` | the command line, the install's commands, the single instance, the loop |
| `src/app.odin` | the App: its state, its start and end, what is shown (`open_path`, `go_to`, `step`), the theme |
| `src/folder.odin` | the folder's listing and its order, on a task |
| `src/loader.odin` | the pictures around the one shown, read and decoded on the loader's threads; their textures |
| `src/thumbs.odin` | the thumbnails of the strip and the grid (the toolkit's `ui.Thumb_Cache`), on their own pool |
| `src/view.odin` | the window's build: the title bar and its tools, the body, the status bar |
| `src/viewer.odin` | the picture: zoom, pan, turn, backdrop, animation, the pixel under the pointer, the slideshow |
| `src/strip.odin`, `src/grid.odin` | the strip under the picture; the folder as cards |
| `src/info.odin` | the details' panel (a view of the toolkit) |
| `src/edits.odin` | the trash, the turn written in a JPEG, the clipboard, a drawing saved; Ctrl+Z |
| `src/actions.odin`, `src/menus.odin`, `src/palette_sources.odin` | every act, its keys, the menus, the palette's `@` |
| `src/picture/` | a file's bytes made ready to show: decoded (the toolkit's decoders, `gt:exif`'s orientation), turned, reduced, its histogram |
| `src/develop/` | a picture's edits as a recipe, applied to pixels; the formats written with their metadata |
| `src/fixture/` | the pictures of the tests and the screenshots, painted |
| `tools/galerietool/` | build, test, check, release, site, logo, shots |

## Threads

- The interface's thread builds the frames, owns the App, and makes the textures.
- The loader's three threads read and decode the pictures around the one shown, the newest asked first.
- The thumbnails' two threads make the strip's and the grid's thumbnails.
- The edits' thread changes the files, one change at a time.
- The toolkit's chores list the folder and run the dialogs; the launches' pool starts other programs.

Every answer comes back with `ui.post`. The tests count the decodes that ran on the interface's thread: none.

## Tests

`galerietool test` runs `src` (the whole program, headless, in the toolkit's test session), `src/picture` and
`src/develop`. The program's tests paint a folder of pictures in every format (`src/fixture`) and drive the window by
its events: open, next and previous, the read-ahead, the zoom at the pointer, the grid, the trash and back, a JPEG
turned without touching its pixels, a drop, the order, the debug panel.
