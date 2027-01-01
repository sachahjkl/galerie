# The window

Around the pictures, galerie is a program of the suite: the toolkit gives the same pieces as feuille's and classeur's.

## The frame of the window

On Windows and Linux, the title bar holds the icon, menus, picture name, tools and window buttons. It spans the
window above the views' frame (`ui.views_frame`). The frame holds the picture and strip in its centre with panels
around them. The status bar spans the window below the frame. The side zones span the full frame height
(`.Content` corners). The title bar stays outside the frame so the window buttons stay in the window corner. The test
`the_title_bar_spans_the_window_above_the_details` holds the buttons at the window's right edge with the panel open.
The offscreen window uses the integrated title bar on every system.

On macOS, Trame reserves space on the left and aligns the native buttons with the title row. The separate title
bar setting still uses the system title bar. An offscreen window keeps the Trame buttons and draws on Metal.

Picture navigation asks `host.host_set_title` to apply the latest native title after the build. The build remains
nonblocking: it does not enter the native title setter.

- **Settings** (Ctrl+,): open on Viewer, with the photo display, folder order and slideshow controls grouped by task.
  The page uses the window width while the photo docks keep their layout. The backdrop preview uses the existing
  texture if a photo is ready, and a neutral tone target otherwise. It reads no file. The registry still drives
  search, shortcuts and linked settings from the command palette.
  Leaving Settings cancels the rows of an import that have not applied and commits the active field.
  The shortcut, title bar arrow and open commands use the same exit. Escape keeps Trame's editor-first behavior.
  Final close leaves Settings after shutdown admission, while the registry can still receive the field's edit.
- **The palette** (Ctrl+K): every command and setting; `@` the folder's pictures by name (Ctrl+G).
- **The keys' sheet** (F1), the context menus, Open with (`ui.Open_With`), the system's shell acts (`ui.Shell_Menu`).
- **Windows and Linux instance handoff** (`trame:instance`): a second start hands its path to the first.
- **Windows and Linux install** (`trame:setup`): the program, its launcher, the PATH, the picture types it opens.
- **Updates** (`trame:update`): signed by Galerie's key (`src/update`). Trame replaces the installed program on
  Windows and Linux and the installed bundle on Apple Silicon.
- **The licence** (`trame:licence`, its card on the settings' Licence page): a licence supports galerie; everything is in
  the one version without it. The shop on the site comes with galerie's Paddle product.
- The Licence page shows a seven-day trial for the installed profile. Expiry leaves saving, closing and activation available.
  Tests, captures and temporary profiles keep the licence in memory and never start the trial clock.
- **The debug panel** (Ctrl+Alt+Shift+D): the folder, the loader's window, the caches, the view; acts to list again and
  drop the pictures.
- **DevTools** (`trame:devtools`, from the environment): the live test drives the real program.

The startup worker starts the chores before preparing DevTools.
If the chores are unavailable, startup opens no host. It releases any instance ownership and ends the program session.
This keeps host initialization from retrying pool creation on the interface thread, including on a Finder launch.
A nil DevTools server does not prevent startup when the chores are ready.
Galerie owns the prepared server even when transport startup is pending, disabled or refused.
After a host opens, the interface submits startup once. The service hook leaves a pending server alone.
If the host fails to open, the startup path releases the unsubmitted server before stopping the chores.

The same worker resolves the profile paths, loads preferences and view memory, and opens the preference writer
in the final App. The registry and writer keep their addresses through shutdown. The main thread selects the
language after the worker returns and attaches the prepared state to the window. Offscreen sessions use memory-only
paths. A refused host uses the same worker cleanup as final close, including closing the prepared writer.

The interface binds the writer to the main window after it opens. The loop waits on this window even when a detached
view is active. The writer retains only the wake target.
Offer changes after the frame pumps events so the frame cannot consume the wake for its own refused batch.
On each wake, retry pending preferences and report write failures even if no frame can draw.
Once quit is decided, the final worker owns the remaining writes. A saver wake cannot start a frame during shutdown.

On Windows and Linux, the first build opens an explicit `--setup` request inside the views frame.
The install check still runs on the chores.

## Detached view close

Detach picker persistence before handing the window to Trame's retirement queue. The main picture keeps drawing
while a retired view still has font work. Submit the detached writes between frames. If the chores refuse them,
keep the same batch and set a platform wait deadline. The deadline returns control to the app loop even when
the main window cannot draw. Clear it on submission or final shutdown. An empty batch sets no deadline.

## Final close

After shutdown admission, keep the main window's placement. Trame stops frames and closes all post queues
before it withdraws any window or dismisses its AppKit panels. This also withdraws windows with a pending close.
Native dismissal can release a producer for another window. After withdrawal, record the open views.
Prepare their hosts for retirement on the interface thread before the first worker starts.
Finish any refused detached-view writes before stopping the chores. Keep the hosts and shared renderer
alive until the producers, queued reply drop callbacks and font jobs finish. Then release native resources on the
interface thread. Finish the remaining storage writes on a worker after the last host closes.

Run both workers through Trame's native pump on the main thread. The pump needs no window and builds no frame.
Arm Trame's watchdog before changing any host or closing its queues. Keep it armed across native destruction,
both worker phases and their admission retries. Each phase gets at most one retry. A refusal in the first phase
does not spend the second phase's retry. The workers inherit one absolute deadline. A refused watchdog leaves
the app unchanged. A refused worker leaves its inputs at the same phase. If a caller returns and retries, reuse
the original deadline. Never join work or wait for the instance server on the interface thread.

Detach DevTools on the interface thread with the main state, after the last build. This releases its capture and
input state while both the window and renderer are live. The first shutdown worker consumes the detached server.

Windows and Linux detach Setup from its preferences watch, dialog and renderer before the first worker starts.
The worker finishes Setup on the same controller. macOS does not register Setup.

Restart carries an owned executable path across shutdown. The last worker finishes the detached picker writes
and closes the preference writer. Only its final result can permit a restart or Setup launch: the frame can
already have consumed the write failure notification. If the final save fails, release both launch requests.
In either case, release the instance handoff where present and close the old crash session and log.
On macOS, Trame opens a new instance at the installed bundle's path through Launch Services.
Pass the selected picture after the literal argument separator. Own the picture path because it can belong
to a listing or a pending decode. The restart worker does not wait for the replacement to exit.
Exercise the restart action through final close. Intercept the executable and its arguments at launch, after the
last preference write. On Windows and Linux, try to acquire the old instance name from that launch callback.
On macOS, defer restart while there are picture edits, an open drawing or crop, or pending edit, export or print work.
A signed update can install while Galerie is open. It cannot discard picture edits by restarting Galerie.

## Finder and distribution on macOS

The DMG installs the bundle on macOS 13 or later. The standard updater follows Galerie's signed DMG release.
Trame checks bundle eligibility and replaces the entire bundle on a worker. It offers restart after installation.
Setup is only available in the Windows and Linux distributions.
The Trame pin must provide the `macos-arm64` feed, bundle installation and Launch Services relaunch.
Check the full update on Apple Silicon with a writable installation, a selected picture and open picture edits.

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
Preserve the validated second frame as the Finder artifact. Build the release only after the debug Finder test.

Launch the installed release with one absolute picture path. Mark the window ready only after the picture has a
texture and has passed through a build. This prevents a blank startup frame from satisfying the installed window
test. Trame captures the visible window and requires normal process exit.

Offscreen tests cover menu choices, Finder and drop batches, print results and shutdown. A detached host shares
the main renderer. Close it and render the main picture again to check that the renderer outlives the detached host.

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
