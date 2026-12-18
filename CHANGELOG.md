# Changelog

All notable changes to galerie are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the versions follow [semantic versioning](https://semver.org/).

## [0.6.0] - 2026-12-18 14:41

### Changed
- **A light table for photos.** Zoom and edit from a toolbar above the image. A thin accent border marks the selected photo in the filmstrip. Read capture details beside the photo. Settings open on Viewer, with a live backdrop preview and separate slideshow controls.

### Fixed
- **Photo navigation on X11.** Selecting another photo updates the native title without closing Galerie.

## [0.5.5] - 2026-12-17 21:37

### Fixed
- **Windows builds.** The project tool now links the thread wait and wake functions that Formula 0.23.0 uses.

## [0.5.4] - 2026-12-17 21:31

### Changed
- **Browsing no longer waits for file operations in the gallery view.** The window queues edits and clipboard requests while it displays the current picture.

## [0.5.3] - 2026-12-16 23:13

### Changed
- **Formula diagnostics.** Builds now report all Formula diagnostics as errors in the project’s sources and tools.

### Fixed
- **Window size on Wayland.** Galerie keeps the correct size when you switch between tiled and floating windows.
- **Build with current Formula syntax.** The application and its build tool now use Trame 0.427.2.

## [0.5.2] - 2026-12-13 19:21

### Fixed
- **Installer icon.** The installation dialog now shows the program icon instead of an initial.

## [0.5.1] - 2026-12-13 11:24

### Changed
- **Save the adjustment uses one button.** A divider separates the main action from the menu. Both parts share one rounded outline.

## [0.5.0] - 2026-12-12 23:13

### Added
- **Export from Adjust.** Open the arrow beside Save a copy to choose the format, size and destination.

### Changed
- **Folder export**: One message shows progress and the final result even if you close the export dialog.
- **Inspect picture edges.** Drag an edge to the centre of the window, even when the picture fits. Press 0 to centre the picture again.
- **Read-only Trame builds.** Nix reads Trame directly from the store. Windows archives include the Agility SDK licence.
- **Natural accent-aware sorting and Trame v0.385.0.** Folder sorting by name now ignores Latin accents ("été" before "Étude"). Galerie updates to Trame v0.385.0.

## [0.4.0] - 2026-12-07 06:15

### Changed
- **Shared About modal.** About Galerie now opens the toolkit's About modal with version, licence, links, diagnostics, and a What's new button opening the built-in changelog.
- **Formula v0.8.0 and Trame v0.383.0**: Galerie now builds with Formula v0.8.0 and Trame v0.383.0.
- **Formula and Trame runtime**: Galerie is now built in Formula on Trame (`ext/gui_toolkit`), keeping all viewing, editing, export, thumbnail, desktop integration, and headless test features.

## [0.3.5] - 2026-12-02 23:45

### Changed
- **Hover tooltips in settings, native Vulkan/Direct3D 12 rendering, and smaller Linux binaries**: upgraded to gui_toolkit 0.375.0. Setting rows stay on one line and show their descriptions in delayed hover tooltips instead of inline paragraphs. Linux draws directly with Vulkan and strips unused native code with `-Wl,--gc-sections`. Windows draws with Direct3D 12 and falls back to Vulkan at runtime. Builds reuse prebuilt `gt_native` archives without Cargo.

## [0.3.4] - 2026-12-01 12:57

### Changed
- **The logo in the title bar**: the title bar shows the galerie logo instead of a picture icon. The zoom goes from x0.25 to x8, and the text cursor slides to its new place.

## [0.3.3] - 2026-11-30 20:50

### Added
- **Binary cache for `nix run`**: `nix run github:sachahjkl/galerie` downloads the built program from https://cache.froment.software instead of building it.

### Changed
- **Paper Mono and a font picker**: the fixed-width text uses Paper Mono, and Settings › Appearance › Text chooses its font and its OpenType features. The drawing takes less work from the graphics card.

## [0.3.2] - 2026-11-28 16:04

### Changed
- **Short description.** Updated Galerie's desktop entry and site metadata to the concise "Image viewer" label.

## [0.3.1] - 2026-11-28 14:32

### Fixed
- **Crop handles on HiDPI screens.** Dragging the right and bottom crop handles now works at every display scale (125%, 187.5%, 200%), handle movement tracks the pointer 1:1 instead of jumping by the scale factor, and fixed-ratio crops keep their aspect ratio when dragged against the image border.

## [0.3.0] - 2026-11-28 00:25

### Added
- **Menu bar keyboard navigation.** Press Alt with a menu's access letter, F10, or Alt alone to open and move through menus from the keyboard.
- **Set as wallpaper.** Set the shown picture as the desktop background from the File menu, the context menu, or the command palette.

### Changed
- **Faster startup and debug window in release builds.** Upgraded to gui_toolkit 0.369 for CPU-drawn first frames, early graphics device startup, and the Ctrl+Alt+Shift+D debug window in release builds.
- **Colour previews on the graphics card.** Tone adjustments (exposure, brightness, contrast, gamma, levels) and colour edits (saturation, hue, grayscale, invert) now preview on the GPU with the same table written to files.
- **Compact rows shortcut.** Compact rows now uses Ctrl+Shift+Alt+R instead of Ctrl+Alt+Shift+D, leaving Ctrl+Alt+Shift+D for the debug window.

### Fixed
- **Empty clipboard paste feedback.** Pressing Ctrl+V when the clipboard holds no picture now shows a status message instead of doing nothing.

## [0.2.0] - 2026-11-27 18:29

### Added
- **Redo, rename, paste and hidden pictures**: Ctrl+Y does again what Ctrl+Z undid, F2 renames, Ctrl+V saves the clipboard picture in the folder, Ctrl+H lists the pictures whose names start with a dot; File > Recent pictures.
- **A menu bar**: File, Edit, View and Image in the title bar, every line with its key; the menu of a picture (a right click) has the edits, Save a copy, Export and Properties too.
- **Save a copy, export and print**: PNG, JPEG, WebP (lossless too) or BMP, one picture or the whole folder, resized, with the camera details kept or left out, a count and Stop; Ctrl+P prints. A copy never replaces a file, and the camera details kept describe the copy: its size, upright, without the camera's thumbnail of the uncropped picture.
- **Edits that leave the file alone**: flip, crop with a ratio and the thirds, resize, canvas size, exposure, brightness, contrast, gamma, levels, saturation, hue, auto levels, grayscale, invert, sharpen, blur and noise; each shows at once and Ctrl+Z undoes it.
- **Drag a picture out**: drag a thumbnail of the strip, or the picture with Ctrl held, to another program to give it the file.

### Changed
- **Shift and the wheel move the picture across**: the arrows and the strip go through the folder.
- **The strip scrolls with any wheel**: the wheel over the thumbnails moves the row, a vertical wheel too, and never zooms the picture.
- **JPEG pictures open faster**: a camera photograph decodes several times faster.

### Fixed
- **The strip's rule meets the side panels**: the line above the thumbnails and their ground reach the dividers of the details and the edit panel, with no gap.
- **The details show the colour under the pointer only over the picture**: the grid and the settings no longer keep the colour of the last picture pointed at.
- **The title bar spans the window**: with the details panel open, the window buttons stay at the window corner and the panel starts under the title bar.
- **The frame of the picture shown in the strip is visible**: it is drawn over the thumbnail on all four sides, in the dark and the light themes.

## [0.1.0] - 2026-11-27 10:01

### Added
- **Galerie, a picture viewer.** Open a picture or a folder (from the command line, the file manager, a drop, Ctrl+O):
the picture fills the window, the wheel zooms where the pointer is, a drag moves it, 0 fits it, 1 shows its pixels one
to one, 2 fills the window. The arrows go through the folder at once: the next pictures are read ahead. A strip of
thumbnails under the picture, a grid of the whole folder (G), the details beside it (I): the file, its pixels, what the
camera wrote, its place, its histogram, the colour under the pointer. PNG, JPEG, WebP, GIF (animated), BMP and SVG; a
camera's picture shows upright. Turn a picture (R), lossless for a JPEG; move it to the trash (Delete) and back
(Ctrl+Z); copy it; open it with another application; draw on a copy; full screen (F11) and slideshow (F5); order by
name, date or size.

[0.6.0]: https://github.com/sachahjkl/galerie/releases/tag/v0.6.0
[0.5.5]: https://github.com/sachahjkl/galerie/releases/tag/v0.5.5
[0.5.4]: https://github.com/sachahjkl/galerie/releases/tag/v0.5.4
[0.5.3]: https://github.com/sachahjkl/galerie/releases/tag/v0.5.3
[0.5.2]: https://github.com/sachahjkl/galerie/releases/tag/v0.5.2
[0.5.1]: https://github.com/sachahjkl/galerie/releases/tag/v0.5.1
[0.5.0]: https://github.com/sachahjkl/galerie/releases/tag/v0.5.0
[0.4.0]: https://github.com/sachahjkl/galerie/releases/tag/v0.4.0
[0.3.5]: https://github.com/sachahjkl/galerie/releases/tag/v0.3.5
[0.3.4]: https://github.com/sachahjkl/galerie/releases/tag/v0.3.4
[0.3.3]: https://github.com/sachahjkl/galerie/releases/tag/v0.3.3
[0.3.2]: https://github.com/sachahjkl/galerie/releases/tag/v0.3.2
[0.3.1]: https://github.com/sachahjkl/galerie/releases/tag/v0.3.1
[0.3.0]: https://github.com/sachahjkl/galerie/releases/tag/v0.3.0
[0.2.0]: https://github.com/sachahjkl/galerie/releases/tag/v0.2.0
[0.1.0]: https://github.com/sachahjkl/galerie/releases/tag/v0.1.0
