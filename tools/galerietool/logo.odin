package galerietool

// logo: galerie's mark, drawn by the toolkit's paint package (the same bytes on every system). A picture in a gilded
// frame: a rounded square of warm gold, lit from its top left; inside, a landscape at dusk: a sky from deep blue to a
// pale rose, a low sun, two ranges of hills, the far one blue, the near one dark. Nothing is outlined: the mark reads
// the same on a light and on a dark background. Small sizes drop the frame's bevel and the far range (detail_for).
// toolbox.write_logo writes assets/logo*.png, galerie.ico and .project/image.png from logo_draw.

import paint "gt:paint"
import toolbox "gt:toolbox"

LOGO_DIR       :: "assets"
LOGO_MASTER    :: 1024
LOGO_SIZES     :: [?]int{16, 32, 64, 128, 256}
LOGO_ICO       :: "assets/galerie.ico"
// The drawing's own units: a square of LOGO_UNITS, scaled to the canvas.
LOGO_UNITS     :: 512.0
// The least width a size is drawn at before the toolbox shrinks it.
LOGO_DRAW_SIZE :: 512

// The frame: its margin from the square's edge, its width, its corners.
FRAME_MARGIN :: 22.0
FRAME_WIDTH  :: 54.0
FRAME_RADIUS :: 64.0
PICTURE_RADIUS :: 18.0

// The colours: the frame's gold from its lit corner to its shaded one, the bevel's light, the sky, the sun, the hills.
GOLD_LIGHT :: 0xF6D27A
GOLD_MID   :: 0xD9A441
GOLD_DARK  :: 0x8A5A1C
BEVEL      :: 0xFFF1C4
SKY_TOP    :: 0x23366E
SKY_LOW    :: 0xF2A38B
SUN        :: 0xFFE3A1
HILL_FAR   :: 0x5D79B8
HILL_NEAR  :: 0x1B2340

// 2: everything (64 px and up); 1: no bevel (32 to 48); 0: no bevel and one range of hills (16 to 24).
detail_for :: proc(size: int) -> int { return size <= 24 ? 0 : size <= 48 ? 1 : 2 }

// The picture `pixels` wide, with the detail it keeps once shrunk to `size`.
logo_draw :: proc(pixels, size: int) -> paint.Canvas {
	detail := detail_for(size)
	c := paint.canvas_make(pixels, pixels)
	k := f32(pixels) / LOGO_UNITS
	c.transform = paint.scale(paint.IDENTITY, k, k)

	// the frame: gold, lit from the top left
	outer: paint.Path
	defer paint.path_destroy(&outer)
	side: f32 = LOGO_UNITS - 2 * FRAME_MARGIN
	paint.round_rect(&outer, FRAME_MARGIN, FRAME_MARGIN, side, side, FRAME_RADIUS)
	gold := paint.linear({FRAME_MARGIN, FRAME_MARGIN}, {LOGO_UNITS - FRAME_MARGIN, LOGO_UNITS - FRAME_MARGIN}, {}, {})
	paint.set_stops(&gold, {{0, paint.hex(GOLD_LIGHT)}, {0.55, paint.hex(GOLD_MID)}, {1, paint.hex(GOLD_DARK)}})
	paint.fill(&c, outer, gold)

	// the bevel: a thin light line inside the frame's outer edge, at its top and left
	if detail >= 2 {
		bevel: paint.Path
		defer paint.path_destroy(&bevel)
		paint.round_rect(&bevel, FRAME_MARGIN + 9, FRAME_MARGIN + 9, side - 18, side - 18, FRAME_RADIUS - 9)
		light := paint.linear({FRAME_MARGIN, FRAME_MARGIN}, {LOGO_UNITS / 2, LOGO_UNITS / 2}, paint.hex(BEVEL, 200), paint.hex(BEVEL, 0))
		paint.stroke(&c, bevel, {width = 5}, light)
	}

	// the picture: the sky, the sun, the hills, clipped to the opening
	at: f32 = FRAME_MARGIN + FRAME_WIDTH
	w: f32 = LOGO_UNITS - 2 * at
	opening: paint.Path
	defer paint.path_destroy(&opening)
	paint.round_rect(&opening, at, at, w, w, PICTURE_RADIUS)
	paint.fill(&c, opening, paint.linear({0, at}, {0, at + w}, paint.hex(SKY_TOP), paint.hex(SKY_LOW)))
	paint.set_clip(&c, opening)
	sun: paint.Path
	defer paint.path_destroy(&sun)
	r: f32 = detail == 0 ? 62 : 52
	paint.ellipse(&sun, at + w * 0.66 - r, at + w * 0.50 - r, 2 * r, 2 * r)
	paint.fill(&c, sun, paint.radial({at + w * 0.66, at + w * 0.50}, r, paint.hex(0xFFFFFF), paint.hex(SUN)))
	if detail >= 1 {
		far: paint.Path
		defer paint.path_destroy(&far)
		paint.move_to(&far, at, at + w * 0.70)
		paint.quad_to(&far, at + w * 0.22, at + w * 0.48, at + w * 0.46, at + w * 0.64)
		paint.quad_to(&far, at + w * 0.70, at + w * 0.80, at + w, at + w * 0.58)
		paint.line_to(&far, at + w, at + w)
		paint.line_to(&far, at, at + w)
		paint.close(&far)
		paint.fill(&c, far, paint.solid(paint.hex(HILL_FAR)))
	}
	near: paint.Path
	defer paint.path_destroy(&near)
	paint.move_to(&near, at, at + w * 0.86)
	paint.quad_to(&near, at + w * 0.30, at + w * 0.66, at + w * 0.62, at + w * 0.84)
	paint.quad_to(&near, at + w * 0.84, at + w * 0.95, at + w, at + w * 0.80)
	paint.line_to(&near, at + w, at + w)
	paint.line_to(&near, at, at + w)
	paint.close(&near)
	paint.fill(&c, near, paint.solid(paint.hex(HILL_NEAR)))
	paint.reset_clip(&c)
	return c
}

// The files of the logo (the `logo` command): assets/logo*.png, galerie.ico and .project/image.png.
logo :: proc() -> toolbox.Logo {
	@(static) sizes := LOGO_SIZES
	return {
		draw = proc(pixels, size: int, _: rawptr) -> paint.Canvas { return logo_draw(pixels, size) },
		draw_size = LOGO_DRAW_SIZE,
		dir = LOGO_DIR, master = LOGO_MASTER, sizes = sizes[:], ico = LOGO_ICO, project_image = true,
	}
}
