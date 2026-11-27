# Save as and export

A picture with its edits written as a new file; the original stays unless the person writes over it in the dialog.

- **Save as** (Ctrl+Shift+S): the system's or the toolkit's save dialog; the format comes from the name's extension
  (PNG, JPEG, WebP, BMP). The picture's metadata is kept.
- **Export** (Ctrl+Shift+E): a dialog for one picture or every picture of the folder: the format (PNG, JPEG and its
  quality, WebP and its quality or lossless, BMP), the size (its own, or a longest side), the camera's metadata kept or
  left out, the folder written to. Each picture takes its own edits.
- The export runs on its own pool, one picture after another: the dialog shows the count done and a bar, Cancel stops
  it between two pictures. The interface's thread reads no file and encodes nothing.
- A name already taken is never written over by an export: "<name> (2).<ext>". Save as writes over only what the
  dialog asked to.
- The metadata kept is the source's TIFF block with its orientation set to upright (the pixels are turned already):
  a JPEG's APP1 segment, a PNG's eXIf chunk, a WebP's EXIF chunk in its extended form (VP8X). BMP has no place for it.
- The file is written by `fsx.write_atomic` with `fsx.DOCUMENT`: on the disk when the export says it is done.

## Print

File > Print (Ctrl+P): the edited picture, full size, through `platform.print_image` on a worker (it waits for the
person in the system's dialog). Headless, it is noted, not printed.
