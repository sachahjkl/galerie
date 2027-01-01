# galerie: intent

galerie shows pictures: a picture or a folder opened, each picture as large as the window lets it, the folder gone
through at once, as a strip and as a grid, the details beside it. This folder follows <https://srcmd.org>: it records
why the code has its shape. The plan is [ROADMAP.md](../../ROADMAP.md); the developer's how-to is
[docs/development.md](../../docs/development.md).

## Overview

- Formula on Trame for Windows, Linux and Apple Silicon Macs. The flake reads the same revision as `ext/trame` directly from the Nix store.
  All generated files belong in the application's `build/` directory so several builds can share a read-only toolkit.
- What is slow never runs on the interface's thread: the folder is listed on a task, the pictures are read and
  decoded on the loader's threads, the thumbnails on their own, the files changed on the edits' thread. The interface
  names what it wants and takes what comes back (`ui.post`). The one thing it does with pixels is make a texture.
- The loader keeps a window around the picture shown: the shown one, two ahead in the way the person goes, one behind.
  A step to the next picture finds it decoded and its texture made: it shows at the frame of the key.
- A frame draws one texture through the toolkit's `ui.image_view` (zoom, pan, quarter turns), and only the cells of
  the strip and the grid in view. Nothing in a frame grows with the folder or the picture.
- The decoders are the toolkit's: `trame:image` (PNG, JPEG with the native decoder, WebP, BMP), `trame:gif` (every frame),
  `trame:svg`, and `trame:exif` for the metadata and a JPEG's orientation written (features/formats.md).

## State machines

- The picture shown: none → opening (its decode asked, before its folder's listing came) → shown (in the folder, at its
  index). Another open goes back to opening; a listing places it.
- A slot of the loader: asked → ready or failed. Leaving the window: an asked slot is cancelled at once (its decode
  never starts, or its answer is dropped); a ready one stays while the pixels kept are under the budget.
- The folder: none → listing → listed, or failed. A listing replaces the folder only when it is the newest asked
  (its ticket); the picture shown keeps its place by its path.
- The body: the picture or the grid (G), or the settings, or the empty view (nothing opened).
- The window: windowed or full screen; the slideshow makes it full screen and gives it back as it was.
- An animation: playing (its next frame due at a time) or paused (P).
- An edit: asked → done or refused, in the order asked; done pushes its undo (Ctrl+Z), and an undo its redo.
- A recipe of edits, its preview, the crop: features/develop.md. An export: idle → running (n of m) → done, cancelled
  or failed.
- A turn: in the file (a JPEG: its orientation written) or in the view only (another kind, or a JPEG whose metadata
  cannot take it), kept by path while galerie runs.

## Subtleties

- A picture's size at one to one is its own, after its orientation: a picture reduced to the graphics card's largest
  texture still shows its real pixels' count, and the pixel under the pointer is said in its own pixels.
- The view's turn is drawn, never applied to the pixels: a turn costs nothing and undoes at once.
- The tests paint their pictures (`src/fixture`): no picture file in the repository, and never one of the person's.

On a tag push, publication requires the master CI run for the same commit.
The Linux package also runs tests in Debian, where the shipped binary links against the target glibc.

The site takes its download version from the changelog. Packaging can still be in progress when master changes.
Keep the current site until Trame verifies all three downloads. Each platform has a signed update manifest.

Keep the release commit and tag local until the maintainer pushes the commit to master.
A signed tag must identify the exact commit that passed master CI and the Apple Silicon installation tests.
Publish all three platforms together so clients never see a stable version with a missing update manifest.
Keep screenshots separate from the disk image. The signer needs only the tested image and its checksum.
Refuse a changed tag or an existing draft to avoid replacing files that clients already trust.

On macOS, the release DMG and its SHA-256 file must agree with the release metadata.
The app has a local signature. Explain the first launch warning before users install it.
Keep the download links in the HTML. A desktop hint can add a shortcut, but every file must remain reachable
without JavaScript. Let mobile and unknown browsers choose instead of guessing their operating system.
Keep Apple's explanation next to the first-launch warning. The signature does not establish notarization.
After a release, rebuild from the current master so a delayed notification cannot restore an older page.

## Mac installation

Keep the lakeside sunset in the Galerie repository. The image contains the product name and installation text.
Trame supplies the Finder layout. Keep the artwork outside the signed application.

## File Index

- [data/folder.md](data/folder.md): the folder's listing, its order, the natural order of names, the picture shown
- [data/metadata.md](data/metadata.md): what galerie reads of EXIF, the orientation written, why its own reader
- [features/loading.md](features/loading.md): the loader's window around the picture shown, its threads, the budget,
  the day-one test
- [features/viewer.md](features/viewer.md): the picture in the window: zoom, pan, fit, fill, one to one, the turn, the
  backdrop, animations, the pixel under the pointer, the slideshow
- [features/strip.md](features/strip.md): the strip and the grid, their virtual cells, the thumbnails
- [features/details.md](features/details.md): the details' panel, a view of the toolkit, the histogram
- [features/menus.md](features/menus.md): native and integrated menus, context menus, one table for every act
- [features/develop.md](features/develop.md): the edits as a recipe, previewed on a worker, undone, the crop
- [features/export.md](features/export.md): save as, export one picture or the folder, print
- [features/print-darwin.md](features/print-darwin.md): print owner generations, reply ownership and shutdown on macOS
- [features/drag-out.md](features/drag-out.md): a picture's file dragged out to another program, from the strip or with
  Ctrl from the picture
- [features/edits.md](features/edits.md): the trash, the turn written, the clipboard, a drawing saved, undo
- [features/formats.md](features/formats.md): the formats read, GIF's frames, SVG, what comes next and how
- [features/window.md](features/window.md): the toolkit's settings, palette, licence, updates and install around the
  pictures; the README's pictures
