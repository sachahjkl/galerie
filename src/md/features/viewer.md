# The viewer

## The gestures

The toolkit's `ui.preview` gives them: the wheel zooms by a step around the pointer, a drag moves a picture larger than
the window (never past its edges), a double click goes from fitted to one to one and back, its bar shows the zoom with
−, +, 1:1 and Fit. galerie adds its keys (`no_keys`: the arrows go through the folder, not across the picture):

- 0 fits; 1 shows one pixel of the picture per pixel of the screen; 2 fills the window (cut at its sides); + and −.
  The toolkit's boxes are in the screen's pixels: one to one is `1 / fit`, as its own 1:1 button, at any scale of the
  interface (`one_to_one_is_the_screens_pixels` checks it at 200 %).
- Shift and the wheel go through the folder (`shift_wheel_free`).

A small picture is never blown up to fit: it shows at its pixels, centred.

## Drawing

- The preview gives the rectangle where the whole picture lies, as the view shows it. The view's turn is a transform
  about its centre: the texture is drawn upright into the rectangle the turn brings onto it. A turn costs nothing and
  never touches the pixels.
- From three screen pixels per pixel of the picture, its pixels are squares (`Pixelated`): a person zoomed that far
  looks at pixels. Below, smooth, with mipmaps when reduced.
- A picture with transparency lies on grey squares (a 2 × 2 texture tiled, drawn sharp), on the backdrop the settings
  choose: the theme's, or a neutral black, grey or white that does not tint what is seen.

## The pixel under the pointer

Where the picture lay is worked out in the build from the preview's own steps (`preview_fit`, `preview_pan_clamp`),
then the pointer's place is taken back through the view's turn to the texture, and said in the picture's own pixels (a
reduced picture still says its real coordinates). One pixel read per frame.

## Animations

An animated GIF's frames are all decoded (galerie's reader, formats.md); the texture is updated when a frame's time
comes, and the frame asks the window to wake at the next one. A frame late after a pause goes on from now: no burst.
P pauses every animation.

## Full screen and slideshow

Full screen keeps the picture alone: no bar, no strip. The slideshow makes the window full screen and gives it back as
it was; it waits for a picture not decoded yet, and ends after the last when the folder does not go round.
