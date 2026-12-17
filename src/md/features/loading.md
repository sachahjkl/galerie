# Loading

The irreducible constraint: the interface's thread never waits, and the next picture shows at the frame of its key.

## The window around the picture shown

- `loader_follow` runs when the picture shown changes, never per frame. It wants the shown picture, the next two in the
  way the person goes, and one behind; the direction comes from the last step (a step back reads ahead backwards).
- What is wanted and missing is asked. The pool runs the newest ask first and the shown picture is asked last: it is
  decoded first, its neighbours after.
- The window submits work without taking a worker queue's mutex. A full queue ends the request with a failure.
- A slot still asked that leaves the window is cancelled at once: a person who holds the arrow key passes pictures
  whose decode never starts (a flag the job reads before it reads the file), and an answer that comes late is dropped.
- Ready slots stay while the pixels kept, all slots together, are under LOAD_BUDGET; the least recently wanted outside
  the window go first. A slot that leaves the window loses its texture at once and keeps its pixels: the graphics
  memory holds the window's four pictures alone (four 50 MP pictures with their mips are about a gigabyte), and a step
  back costs one upload, not a decode.
- A slot and its job share a ticket, counted: the slot's release cancels a decode not started, and whichever of the two
  lets go last frees it (a job that ends while the window closes must not free it under its slot).

## Threads

- Three loader threads: the shown picture and its neighbours decode side by side. Two thumbnail threads, apart, so that
  a grid of a thousand cards never delays the picture shown.
- A thread draws an SVG's texts with fonts of its own (`host.Worker_Fonts`, thread-local: a `font.State` is one
  thread's).

## Textures

- The shown picture's texture is made at the first frame that shows it. After that frame, one neighbour's texture is
  made after the frame builds (`loader_upload_ahead`): the next picture's is ready before its key.
- A picture larger than the renderer's largest texture is reduced on its thread to it (a box filter: every pixel counts).
  Its own size stays what one to one means.

## The day-one test

Every decode records its thread; the tests' cleanup asserts that none ran on the interface's thread, and the toolkit's
session counts every blocking call made in a frame (`base.blocking`: the loader's, the listing's, the edits' and the
thumbnails' work calls it). `the_next_pictures_are_read_ahead` waits for the read-ahead, presses the key, and checks
that the same frame shows the next picture.

## Refused

- The toolkit's `trame:pictures` cache: it takes the file's bytes on the interface's thread, decodes at most 2048
  pixels and knows nothing of orientation, animations or histograms. It fits a page's images; a viewer owns its
  pictures' life.
- One thread for every decode: a large JPEG holds it for a quarter of a second, and the next picture waits behind it.
