# The strip and the grid

## The strip

- A row of square cells under the picture, the shown one ringed and kept in the middle; the wheel scrolls it, a click
  shows a picture. Its scroll eases (`ui.anim`).
- Only the cells in view are built, each placed by `fixed_x` in a clipped box: a folder of ten thousand pictures builds
  the same few cells as one of ten. The toolkit's `ui.strip` builds every choice it holds: right for tabs, not for a
  folder. The toolkit has no virtual horizontal strip of thumbnails yet: the coordinator's list has it.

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
