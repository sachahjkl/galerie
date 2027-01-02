# The viewer

## The gestures

The toolkit's `ui.image_view` zooms around the pointer. A drag can bring an edge to the centre, even when the picture
fits. A double click switches between fit and one to one. The photo toolbar groups zoom and edit commands outside
the image so they never cover the pixels. When the window narrows, the menus and shortcuts keep the commands that
leave the toolbar. Galerie adds its keys (`no_keys`: the arrows go through the folder, not across the picture):

- 0 fits; 1 shows one pixel of the picture per pixel of the screen; 2 fills the window (cut at its sides); + and −.
  The toolkit's boxes are in the screen's pixels: one to one is `1 / fit`, as its own 1:1 button, at any scale of the
  interface (`one_to_one_is_the_screens_pixels` checks it at 200 %).
- Shift and the wheel pan horizontally (`shift_wheel_free`).

A small picture is never blown up to fit: it shows at its pixels, centred.

## Drawing

The Mac test opens two PNGs in the same window. Give them different widths and solid red and blue pixels.
The loader can report a new path and size while the canvas still shows the previous texture.
Trame now draws the image directly with Metal. Read the submitted texture so the test covers the draw.
Read the centre of the frame back from Metal after each open. The centre lies inside either image at both backing scales.
The solid colours also expose a red and blue channel swap without depending on resampling.

- Only the preview persists between frames. The slot owns the turn because a JPEG can move it into its metadata.
  Trame turns the layer around its centre. A developed texture already includes the turn, so it gets zero turns.
- From three screen pixels per pixel of the picture, its pixels are squares (`Pixelated`): a person zoomed that far
  looks at pixels. Below, smooth, with mipmaps when reduced.
- A picture with transparency lies on grey squares (a 2 × 2 texture tiled, drawn sharp), on the backdrop the settings
  choose: the theme's, or a neutral black, grey or white that does not tint what is seen.
- The default look is a dark light table. The image uses the recessed palette surface; the toolbar and browser use
  the page surface. A thin theme border frames the image viewport in the window. Where a side dock meets the viewport,
  its resize line forms that edge. Clip the line to the viewport so it does not divide the toolbar or filmstrip.
  Keep the full dock resize target. The palette and the backdrop stay selectable.

## The pixel under the pointer

The crop and the pointer use the same margins as the image view (`preview_fit`, `preview_pan_clamp`),
then the pointer's place is taken back through the view's turn to the texture, and said in the picture's own pixels (a
reduced picture still says its real coordinates). One pixel read per frame.

## Animations

An animated GIF's frames are all decoded (galerie's reader, formats.md); the texture is updated when a frame's time
comes, and the frame asks the window to wake at the next one. A frame late after a pause goes on from now: no burst.
P pauses every animation.

## Full screen and slideshow

Full screen keeps the picture alone: no bar, no strip. The slideshow makes the window full screen and gives it back as
it was; it waits for a picture not decoded yet, and ends after the last when the folder does not go round.
