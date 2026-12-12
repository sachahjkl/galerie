# Save as and export

A picture with its edits written as a new file; the original stays unless the person writes over it in the dialog.

The Adjust panel keeps Save a copy as its primary action. The arrow opens Export for format, size and folder options.
Choosing Export must never change the next primary action. Both paths use the same commands as the Picture menu.

- **Save as** (Ctrl+Shift+S): the system's or the toolkit's save dialog; the format comes from the name's extension
  (PNG, JPEG, WebP, BMP). The picture's metadata is kept.
- **Export** (Ctrl+Shift+E): a dialog for one picture or every picture of the folder: the format (PNG, JPEG and its
  quality, WebP and its quality or lossless, BMP), the size (its own, or a longest side), the camera's metadata kept or
  left out, the folder written to. Each picture takes its own edits.
- The export runs on its own pool, one picture after another: the dialog shows the count written, the count failed
  apart, and a bar. Stop is read between the steps of a picture (read, edit, encode, write): the picture being made is
  dropped, not written, and the dialog says "Stopping" at once. The interface's thread reads no file and encodes
  nothing.
- A batch owns one announcement in the main window. Closing the dialog cannot end it. Only confirmed writes
  advance the percentage. The last picture triggers the result alone. Stop cannot hide a failure or cancel
  a finished batch. A retry gets a new identity because the allocator can reuse the previous run's address.
  Single pictures keep the notification destination from preferences.
- Memory: one picture at a time; its decoded pixels are the edit's own (`develop.apply_owned`, no copy of the whole),
  an opaque picture is not copied to lay it over white. A folder of a thousand pictures holds one of them, and its list
  of paths.
- A name already taken is never written over by an export, a paste, a drawn copy or a rename: "<name> (2).<ext>". The
  name is claimed by an exclusive create (`claim_name`), then written over by `fsx.write_atomic`; a look
  (`os.exists`) then a write left a moment where another program's file was replaced. A write that fails (a full disk)
  removes the name claimed. Save as writes over only what the dialog asked to.
- The metadata kept is the source's TIFF block for the pixels written: its orientation upright (the pixels are turned
  already), its camera's size theirs, its second directory (the camera's thumbnail: the picture before its edits, with
  what a crop cut out) cut off and its bytes zeroed. A JPEG's APP1 segment, a PNG's eXIf chunk, a WebP's EXIF chunk in
  its extended form (VP8X). BMP has no place for it. Left out, nothing of it is written: no camera, no place.
- The file is written by `fsx.write_atomic` with `fsx.DOCUMENT`: on the disk when the export says it is done.

## Print

File > Print (Ctrl+P): the edited picture, full size, through `platform.print_image` on a worker (it waits for the
person in the system's dialog); the status bar says "Printing…" meanwhile. Headless, it is noted, not printed.

## Paste

Ctrl+V asks the clipboard through the toolkit's paste (`ui.paste_request`, an image): its owner may be slow or hung,
and the window's loop reads its answer. `paste_follow` takes it in a later build and gives the bytes to the edits'
thread, which writes a PNG as it came, or decodes another type (`platform.clipboard_image_decode`) and encodes it. A
read from the worker (`clipboard_get_image`) shared the display's connection with the window's thread.
