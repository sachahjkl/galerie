# Formats

## Read now

- PNG, BMP: the toolkit's `image.decode`. JPEG (baseline and progressive): the same, with the toolkit's native
  decoder (the `Jpeg` feature: zune-jpeg in the native library, several times faster than the pure-Formula decoder on a
  camera's 24 MP).
- WebP: libwebp inside the program (the toolkit's `Webp` feature).
- GIF: every frame, by the toolkit's `gif.decode_frames`, composed as a browser shows them: a frame drawn over what the
  one before left, its disposal applied, its delay (a delay under 20 ms is shown as 100 ms, as browsers do). Frames past
  ANIMATION_BYTES are left: a long animation keeps its first seconds. A thumbnail decodes the first frame alone
  (`Options.still`). The reader was galerie's; it moved to `trame:gif` with its bounds and its fuzz test.
- SVG: the toolkit's `trame:svg`, drawn on the loader's thread at 2048 pixels on its longer side, its texts in the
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
