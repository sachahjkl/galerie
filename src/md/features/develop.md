# Edits that leave the file alone

The person turns, flips, crops, resizes, adjusts the colours and applies filters; the file does not change. The edits
are a recipe (`develop.Recipe`) kept by picture while galerie runs; the file changes only when the person saves a copy
(Save as, Export).

## One procedure

`develop.apply(pixels, recipe, k)` makes the edited pixels: the reduced preview, the full-size preview and the file
written all go through it, so what is shown is what is written. `k` is the share of the file's pixels the input has:
a preview at a quarter blurs by a quarter of the radius, resizes to a quarter of the size asked.

The edit panel (A) is docked at the window's left, the details at its right: each alone in its zone, so neither has a
row of tabs (two tabs in one zone of 19 ems scrolled and one was cut to its outline). The exposure is applied to linear
light (sRGB decoded, multiplied, encoded again), as a camera's stop: a multiply of the encoded values burnt the light
tones at a third of a stop.

The order is fixed: the turn, the flips, the crop, the resize, the canvas; then the colours (auto levels, the tones,
the saturation and the hue, grayscale, invert), the denoise, the blur, the sharpen. The tones are one table of 256
values (levels, gamma, exposure, brightness, contrast): a pass over the pixels whatever is set.

## The preview, never on the interface's thread

- A change of the recipe asks the develop pool (one thread, the newest first) for the edited picture. Its first job
  for a picture decodes the file and keeps two sources, shared by count with the jobs after it: the slot's size and
  a reduced one (DEVELOP_PREVIEW_SIDE on its longer side). Each job makes the reduced result first and posts it, then the
  full one unless a newer ask came meanwhile.
- The interface takes an answer only when it is the newest asked (its ticket); it makes the texture of it. The picture
  shows unedited until the first answer: a slider moved shows its effect within a reduced pass, tens of milliseconds.
- The picture drawn is the edited texture, turned already: its size at one to one is the recipe's (`size_of`), so
  1:1 still shows the file's pixels.
- Refused: the GPU's effects (`draw.push_effects`: brightness, contrast, saturate, hue, invert, blur). They do not
  have levels, gamma, a curve or a denoise, and a second path would show what the file would not get. The toolkit's gap:
  a table (LUT) filter in its draw effects; with it the tones could be previewed on the GPU and written by the same
  table.

## Undo

A change of the recipe is one undo (Ctrl+Z) and redo (Ctrl+Y, Ctrl+Shift+Z) on the one list of galerie's undos, with
the trash and the turn. A slider dragged is one change: the changes of one control within UNDO_JOIN_MS join the last.

## Crop

C starts it: the picture shows its other edits without the crop, a frame over it with its handles and the thirds' lines,
the dark outside. The frame moves by its inside, resizes by its edges and corners, keeps the ratio chosen (free, the
picture's own, 1:1, 4:3, 3:2, 16:9, 5:4, and their portraits by Swap). Enter applies it to the recipe, Escape leaves it.
The crop is in shares of the picture (`[4]f32`), not pixels: the reduced preview and the file read the same.

## State machines

- The recipe of a picture: none → edited (a change) → none (Revert, or every change undone). Kept by path while
  galerie runs; a picture with edits shows a dot in the status bar.
- The preview: none → asked (ticket n) → reduced shown → full shown; a change goes back to asked (ticket n + 1); an
  answer of an older ticket is let go.
- Crop: off → on (C) → applied (Enter) or left (Escape) → off.
