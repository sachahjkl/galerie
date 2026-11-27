# Roadmap

## Now

- **Compare side by side.** Two or four pictures in one window, their zoom and their place tied, to choose the best of
  a burst.

## Next

- **Ratings and tags.** Stars and words on a picture, kept in its metadata (XMP), a folder filtered by them.
- **Colour management.** A picture's colour profile (ICC) honoured, so that a wide-gamut photograph shows its own
  colours on the screen's.
- **AVIF, HEIC and JPEG XL.** The formats of today's phones and cameras: a decoder of the toolkit's native library
  (dav1d for AVIF, libheif for HEIC, jxl-oxide for JPEG XL), behind a feature as WebP is (src/md/features/formats.md).
- **The folder followed on the disk.** A picture added, removed or changed by another program shows at once
  (gt:fsx's Watch, as feuille follows its document).
- **Recent folders.** The last folders a key away, and the last one opened again at the start, at its picture.
- **Animated WebP.** Every frame of a WebP animation, as a GIF's (libwebp's demuxer in the toolkit's native WebP).

## Later

- **RAW photographs.** A camera's own files (CR3, NEF, ARW, DNG) shown from their embedded preview at once, then
  developed (rawler or LibRaw in the native library).
- **The place on a map.** The GPS position of a picture on a map, and a folder's pictures on one map.
- **Duplicates.** The pictures of a folder that are the same or nearly (a perceptual hash), to keep one.
- **Batch rename.** A folder's pictures renamed from their date taken and a pattern, previewed before.
- **Pictures past the graphics card's largest texture.** A panorama of 30 000 pixels shown at its full sharpness, in
  tiles, instead of reduced to the card's limit.
- **A drawing sharp at every zoom.** An SVG drawn again at the zoom shown instead of once at 2048 pixels.

- **Set as wallpaper.** The picture shown as the desktop's background, from its menu: waits for a call of the
  toolkit (the desktop portal on Linux, the system's setting on Windows).
- **Edits previewed on the graphics card.** The tones drawn by a table (LUT) effect of the toolkit's draw, so that a
  slider moves a 50 MP picture as fast as a small one (src/md/features/develop.md).

## Maybe

- **Video.** Short clips beside the photographs: the toolkit's gt:h264 decodes one kind; the others wait for a system
  decoder (Media Foundation, VA-API) in the toolkit.
- **Edits that stay editable.** Exposure, contrast, colour kept as a recipe beside the picture: waits for colour
  management and a decision on where the recipe lives (XMP, a file beside it).
