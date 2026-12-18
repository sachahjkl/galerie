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

## The README's pictures

`galerietool shots` runs `src/shots_test.fm` in the program's headless session: the program's own frames, on the
software renderer, on pictures the test paints (`src/fixture`): never a picture of the person's.
