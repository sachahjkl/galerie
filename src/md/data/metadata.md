# Metadata

What a camera writes in a picture (EXIF) is read by the toolkit's `trame:exif`: a small reader of the TIFF structure, bounded
at each read, in a JPEG's APP1 segment, a PNG's `eXIf` chunk and a WebP's `EXIF` chunk. It was galerie's own until a
second program needed it; it moved to gui_toolkit with its tests, and galerie dropped its copy.

## What is read

The orientation, the camera (make, model, lens), the exposure (time, f-number, ISO, focal length and its 35 mm
equivalent, compensation, flash), the date taken (DateTimeOriginal, else DateTime), the software, the author, the
copyright, the description, the size the camera says, and the place (latitude, longitude, altitude). A directory of
more than 1000 entries, an offset past the block, a count past the bytes: the value is skipped, never read outside.

## The orientation written

- A turn of a JPEG writes its orientation: the two bytes of the tag in place when the file has it (the file's length
  does not change), or a block of one entry right after the start (after the JFIF segment, which must stay first) when
  the file has no metadata.
- The block is inserted only when the header was walked to the scan with no surprise (fill bytes allowed): a walk
  that stopped early may have missed a block, and a second one would disagree with it. Refused then.
- The tag is written only when it holds one SHORT inside its entry: with a count past 2 the entry holds an offset, and
  a write there would break it.
- A file with metadata but no orientation tag is refused: adding an entry to the first directory moves every offset
  after it, and a mistake there damages the camera's data. The turn stays in the view. A full TIFF rewrite is refused
  for now: it is the one kind of edit that can lose a person's data silently.
- The pixels are never encoded again: the turn is lossless, the file's quality stays. Once the file holds the turn,
  galerie decodes it again (its slot and an edit's pixels let go): the view's turn is then the view's own, and an edit
  or an export reads the same pixels as the screen. Kept before, the view's turn counted the written one too, and an
  edit made from the new file turned it twice.
- The file is written by the toolkit's `fsx.write_atomic` with `fsx.DOCUMENT`: beside, then renamed over the
  original, on the disk when it returns, so a failure leaves it whole. A link is followed (the file it names is
  written, the link stays) and the file keeps its mode and owner. Its date becomes now: the thumbnails know a changed
  file by its size and date, and the turn is a change.

## Turns

An orientation is a mirror (left to right) then quarters clockwise (`exif.Turn`). A person's turn adds quarters; the
mirror stays. Orientations 5 and 7 are the mirror with three quarters and with one.
