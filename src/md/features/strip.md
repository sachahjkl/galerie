# The strip and the grid

## The strip

- A row of square cells under the picture, the shown one framed and kept in the middle; the wheel scrolls it, a click
  shows a picture, a right click opens its menu, a drag takes its file out to another program (drag-out.md).
- The row is the toolkit's `ui.cell_row` (it was galerie's own strip, moved to the toolkit): only the cells in view
  are built, each at its own x; a folder of ten thousand pictures builds the same few cells as one of ten. Its state
  machine: following the picture shown, eased; a wheel makes it free, where the person put it, until another picture
  shows.
- The wheel over the strip is the strip's, never the picture's zoom: the toolkit gives the wheel to the innermost box
  under the pointer that scrolls, and the row is one. A vertical wheel moves the row across: a mouse has no other.
  The test `the_wheel_over_the_strip_scrolls_it` holds both.
- The frame around the picture shown is a box built after the thumbnail, so it is drawn over it; the thumbnail is
  inset by the frame's width and a pixel. A frame drawn by the cell itself (its custom draw) came before its children:
  the thumbnail covered it. The pixel test `the_frame_of_the_picture_shown_is_on_every_side_*` reads its colour on the
  four sides, dark and light.
- The strip and its rule are a band (`strip_band_build`). The views' frame keeps a gutter of two pixels each side of a
  side panel's divider, where the rule and the strip's ground stopped short of the divider. The window's frame box draws
  them on in the gutters, under the views (`strip_band_draw`), up to `ui.view_dock_line`, the rule as `ui.hline` draws
  it (`ui.machined_groove`).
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
