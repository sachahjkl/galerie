# The window

Around the pictures, galerie is a program of the suite: the toolkit gives the same pieces as feuille's and classeur's.

## The frame of the window

Top to bottom: the title bar (the icon, the menus, the picture's name, the tools, the window's buttons) across the
whole window; the views' frame (`ui.views_frame`) with the pictures and the strip in its centre and the panels around;
the status bar across. The title bar is outside the frame on purpose: the frame's side zones go its full height
(`.Content` corners, since the toolkit's 0.365), so a title bar inside the content column ended where the details'
panel began, and the window's buttons sat beside the panel instead of at the window's corner. The test
`the_title_bar_spans_the_window_above_the_details` holds the buttons at the window's right edge with the panel open.
The headless window has the integrated title bar too, so the tests and the screenshots see what a person sees.

On macOS, Trame reserves space on the left and aligns the native buttons with the title row. The separate title
bar setting still uses the system title bar. An offscreen window keeps the Trame buttons and draws on Metal.

Picture navigation asks `host.host_set_title` to apply the latest native title after the build. The build remains
nonblocking: it does not enter the native title setter.

- **Settings** (Ctrl+,): open on Viewer, with the photo display, folder order and slideshow controls grouped by task.
  The page uses the window width while the photo docks keep their layout. The backdrop preview uses the existing
  texture if a photo is ready, and a neutral tone target otherwise. It reads no file. The registry still drives
  search, shortcuts and linked settings from the command palette.
- **The palette** (Ctrl+K): every command and setting; `@` the folder's pictures by name (Ctrl+G).
- **The keys' sheet** (F1), the context menus, Open with (`ui.Open_With`), the system's shell acts (`ui.Shell_Menu`).
- **One window per person** (`trame:instance`): a second start hands its path to the first.
- **The install** (`trame:setup`): the program, its launcher, the PATH, the picture types it opens.
- **Updates** (`trame:update`): signed by galerie's key (`src/update`), the installed copy updates itself.
- **The licence** (`trame:licence`, its card on the settings' Licence page): a licence supports galerie; everything is in
  the one version without it. The shop on the site comes with galerie's Paddle product.
- **The debug panel** (Ctrl+Alt+Shift+D): the folder, the loader's window, the caches, the view; acts to list again and
  drop the pictures.
- **DevTools** (`trame:devtools`, from the environment): the live test drives the real program.

## Finder and distribution on macOS

The DMG installs the bundle on macOS 13 or later. Galerie links to the releases page for a new DMG.
The installer and in-place updater belong to the Windows and Linux distributions.

The Apple Silicon build uses Trame's native archive and SDK link plan. Linux runs Trame's Darwin source check as well
as the Windows check. Only a native Mac can run the packaged app. CI uses Trame's packaging action so the same bundle
metadata drives both the DMG and its install test. The test uses an ad hoc signature and does not require notarization.

Launch Services delivers documents to the window through the host after it polls AppKit. The same callback handles
launch-time and later requests.
Trame removes one leading LaunchServices process serial number before Galerie reads any options.
Later arguments stay in the command line. After `--`, Galerie reads the argument as a path.
The bundle advertises supported image types and folders as an alternate viewer.

Galerie has one picture view. Trame lends one Finder batch per frame before it checks whether the window is
occluded. The callback raises a minimized window and gives only the first path to the same worker pipeline as
File > Open. A newer request can replace one still loading. If a crop is active, Galerie owns a copy of the pending
path until the user applies or cancels the crop.

On the Mac runner, open two painted PNGs through Launch Services in one instance.
Use different widths to distinguish the decoded pictures, even when the loader has read both ahead.
Check the selected path, the finished listing, the texture and the decode thread together.

## File drops

The main window registers as a drop target at startup, including offscreen sessions.
Galerie accepts file drags only when the source allows Copy, both on hover and on drop.
Hover checks the offer's file type without reading paths.
On Linux, the paths can arrive only at the drop.

A poll can deliver a terminal event and the next offer's enter together.
Ignore a drop event with no offer identifier: zero can select the current offer.
Take the completed offer by its identifier, pass its first path to the worker pipeline, and release the batch.
Finder open requests arrive separately and carry no drop offer.
The macOS test queues the cold request through Trame. The crop test invalidates the borrowed bytes as soon as the callback returns.

## The README's pictures

`galerietool shots` runs `src/shots_test.fm` in the program's headless session: the program's own frames, on the
software renderer, on pictures the test paints (`src/fixture`): never a picture of the person's.
