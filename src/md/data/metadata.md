# Metadata

What a camera writes in a picture (EXIF) is read by galerie's `src/exif`: a small reader of the TIFF structure, bounded
at each read, in a JPEG's APP1 segment, a PNG's `eXIf` chunk and a WebP's `EXIF` chunk.

## Why galerie's own

The toolkit reads no metadata: `image.decode` returns the pixels as stored, its orientation not applied. A library
of the system (libexif, exiv2) would add a library to ship on Windows, for a few hundred lines. The reader moves to
gui_toolkit (`gt:exif`) when a second program needs it: classeur's inspector and its thumbnails are the next.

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
- The pixels are never decoded again: the turn is lossless, the file's quality stays.
- The file is written beside, then renamed over the original: a failure leaves it whole. A link is followed (the
  file it names is written, the link stays) and the file keeps its permissions. Its date becomes now: the thumbnails
  know a changed file by its size and date, and the turn is a change.

## Turns

An orientation is a mirror (left to right) then quarters clockwise (`exif.Turn`). A person's turn adds quarters; the
mirror stays. Orientations 5 and 7 are the mirror with three quarters and with one.
