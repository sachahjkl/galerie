# Changelog

All notable changes to galerie are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the versions follow [semantic versioning](https://semver.org/).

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

[0.2.0]: https://github.com/sachahjkl/galerie/releases/tag/v0.2.0
[0.1.0]: https://github.com/sachahjkl/galerie/releases/tag/v0.1.0
