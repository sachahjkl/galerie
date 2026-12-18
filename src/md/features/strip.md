# The strip and the grid

## The strip

- The folder and position sit above a row of square cells. A thin accent border marks the shown cell.
  The wheel scrolls the row. A click shows a picture; a right click opens its menu; a drag takes its file out
  to another program (drag-out.md).
- The row is the toolkit's `ui.cell_row` (it was galerie's own strip, moved to the toolkit): only the cells in view
  are built, each at its own x; a folder of ten thousand pictures builds the same few cells as one of ten. Its state
  machine: following the picture shown, eased; a wheel makes it free, where the person put it, until another picture
  shows.
- The wheel over the strip is the strip's, never the picture's zoom: the toolkit gives the wheel to the innermost box
  under the pointer that scrolls, and the row is one. A vertical wheel moves the row across: a mouse has no other.
  The test `the_wheel_over_the_strip_scrolls_it` holds both.
- The toolkit draws the rounded border after the thumbnail. Every thumbnail keeps the same inset so that the
  border has a clear gap and changing the selection does not resize the thumbnails. The cell exposes its selection
  to assistive technology.
- The folder grid is the browser. The filmstrip keeps the photo in view while the person browses nearby pictures.
- The cell's children are built in `if ui.parent(cell) { ... }`. `if !ui.parent(cell) { return }` ends the parent at
  the end of the `if` (Formula's `deferred_none`): the children went to the row and lay at its left, one over another.

## The grid

- Rows of cards in the toolkit's virtual list (`ui.vlist`): only the rows in view are built. A row's identity is its
  first card's and the row's length, made again when the folder or the cards per row change.
- The cards per row come from the width the grid had at the last build.
- Its keys: the arrows move the picture shown card by card, Enter shows it large, + and − change the cards' size.

## Thumbnails

- The toolkit's `ui.Thumb_Cache` keeps them: only the built cards ask, the newest first; an ask whose card left is
  dropped before it is read; the least used go over the budget; a texture is made at its first draw.
- galerie makes them with its own decoder (`picture.thumbnail`), not the toolkit's `ui.file_thumbnail_make`: the
  toolkit's does not turn a camera's picture as its metadata says, nor draw an SVG. When it does, galerie uses it.
- It never asks the system's thumbnail cache: a picture galerie reads is read by galerie.
