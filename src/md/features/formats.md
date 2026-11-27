# Formats

## Read now

- PNG, JPEG (baseline and progressive), BMP: the toolkit's `image.decode`.
- WebP: libwebp inside the program (the toolkit's `Webp` feature).
- GIF: every frame, by galerie's reader (`src/picture/gif.odin`), composed as a browser shows them: a frame drawn over
  what the one before left, its disposal applied (kept, cleared, the picture before put back), its delay (a delay under
  20 ms is shown as 100 ms, as browsers do). Frames past ANIMATION_BYTES are left: a long animation keeps its first
  seconds. A frame's own size is bounded by GIF_MAX_SIDE, apart from the screen's: a file of a hundred bytes cannot ask
  for gigabytes; a frame past the screen is clipped, as browsers do. A thumbnail decodes the first frame alone
  (`Options.still`). The toolkit's `gif.decode` reads the first frame only; this reader moves to `gt:gif` when a second program
  plays animations.
- SVG: the toolkit's `gt:svg`, drawn on the loader's thread at 2048 pixels on its longer side, its texts in the
  interface's face.

The format is read from the file's first bytes, never its name.

## Next, and how

- **AVIF**: dav1d (BSD) with a small AV1 still-image parser, or libavif, in the toolkit's native library behind a
  feature (`Avif`), as WebP is.
- **HEIC**: libheif with libde265 (LGPL: linked as a library the person can replace, or a system's on Linux; on
  Windows, the system's HEIF extension through WIC).
- **JPEG XL**: jxl-oxide (Rust, MIT or Apache) in the native library.
- **RAW**: the embedded JPEG preview first (every RAW has one: shown at once), then rawler (Rust, LGPL) or LibRaw to
  develop it.
- **Animated WebP**: libwebp's demuxer, in the toolkit's native WebP.
