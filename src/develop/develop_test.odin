package galerie_develop

import "core:testing"
import exif "gt:exif"
import image "gt:image"
import png "gt:png"

// A picture 8 by 4: its left half dark red, its right half light blue.
@(private = "file")
sample :: proc() -> image.Image {
	img := image.create(8, 4, {120, 20, 20, 255}, context.temp_allocator)
	image.fill_rect(img, {4, 0, 4, 4}, {120, 180, 230, 255})
	return img
}

@(private = "file")
at :: proc(img: image.Image, x, y: int) -> image.Color {
	o := (y * img.width + x) * 4
	return {img.pixels[o], img.pixels[o + 1], img.pixels[o + 2], img.pixels[o + 3]}
}

// No adjustment is the identity; each one moves the tones the way it says.
@(test)
the_tones_move_as_they_say :: proc(t: ^testing.T) {
	_, none := tone_table({})
	testing.expect(t, none, "no adjustment changes nothing")
	_, none = tone_table({gamma = 1, white = 1})
	testing.expect(t, none, "gamma 1 and white 1 change nothing")
	lit, _ := tone_table({exposure = 1})
	// (a stop doubles the light, in linear values: 60 encoded is 0.045 linear, twice that is 85 encoded)
	testing.expectf(t, abs(int(lit[60]) - 85) <= 1, "a stop up: 60 becomes %d", lit[60])
	mid, _ := tone_table({gamma = 2})
	testing.expect(t, mid[64] > 64, "a gamma above 1 lightens the middle tones")
	lv, _ := tone_table({black = 0.2, white = 0.8})
	testing.expect_value(t, lv[51], 0)
	testing.expect_value(t, lv[204], 255)
}

// The shape first (turn, flip, crop, size, canvas), then the colours; the size said before is the size made.
@(test)
a_recipe_makes_the_size_it_says :: proc(t: ^testing.T) {
	src := sample()
	r := Recipe{quarters = 1, flip = {true, false}, crop = {0, 0.5, 1, 0.5}}
	out := apply(src, r, 1, context.temp_allocator)
	want := size_of(r, src.width, src.height)
	testing.expect_value(t, [2]int{out.width, out.height}, want)
	testing.expect_value(t, want, [2]int{4, 4})
	r.size = {2, 2}
	r.canvas = {6, 4}
	r.fill = {0, 0, 0, 255}
	out = apply(src, r, 1, context.temp_allocator)
	testing.expect_value(t, [2]int{out.width, out.height}, [2]int{6, 4})
	testing.expect_value(t, at(out, 0, 0), image.Color{0, 0, 0, 255})   // (the canvas's fill at its left)
	// (a reduced preview at half: everything in proportion)
	half := apply(image.resize(src, 4, 2, .Box, context.temp_allocator), r, 0.5, context.temp_allocator)
	testing.expect_value(t, [2]int{half.width, half.height}, [2]int{3, 2})
}

@(test)
grey_and_invert :: proc(t: ^testing.T) {
	out := apply(sample(), {toggles = {.Grayscale, .Invert}}, 1, context.temp_allocator)
	c := at(out, 0, 0)
	testing.expect(t, c.r == c.g && c.g == c.b, "grey")
	testing.expect(t, c.r > 128, "the dark red inverted is light")
	testing.expect(t, is_none({}), "an empty recipe is none")
	testing.expect(t, !is_none({toggles = {.Invert}}), "a filter is an edit")
}

// Each format writes a file its decoder reads back, at the size of the picture; the camera's metadata goes with it,
// its orientation upright.
@(test)
every_format_is_written_with_its_metadata :: proc(t: ^testing.T) {
	src := apply(sample(), {}, 1, context.temp_allocator)
	tiff := tiff_with_orientation(6)
	for f in Format {
		data := encode(src, {format = f, quality = 90, metadata = tiff}, context.temp_allocator)
		if f == .Webp && !image.webp_available() { testing.expect(t, data == nil); continue }
		testing.expectf(t, data != nil, "%v is written", f)
		img, _, ok := image.decode(data, context.temp_allocator)
		testing.expectf(t, ok && img.width == 8 && img.height == 4, "%v reads back at its size: %v", f, ok)
		if f == .Bmp { continue }
		info := exif.read(data, context.temp_allocator)
		testing.expectf(t, info.orientation == 1, "%v: its metadata is kept, upright (%d)", f, info.orientation)
		testing.expectf(t, info.model == "Galerie Test", "%v: the camera's model kept (%q)", f, info.model)
	}
	plain := encode(src, {format = .Png}, context.temp_allocator)
	testing.expect_value(t, exif.read(plain, context.temp_allocator).model, "")
	_ = png.encode
}

// A little-endian TIFF block: the orientation and a camera's model.
@(private = "file")
tiff_with_orientation :: proc(o: int) -> []u8 {
	model := "Galerie Test\x00"
	b := make([dynamic]u8, context.temp_allocator)
	u16le :: proc(b: ^[dynamic]u8, v: int) { append(b, u8(v), u8(v >> 8)) }
	u32le :: proc(b: ^[dynamic]u8, v: int) { append(b, u8(v), u8(v >> 8), u8(v >> 16), u8(v >> 24)) }
	append(&b, 'I', 'I')
	u16le(&b, 42)
	u32le(&b, 8)
	u16le(&b, 2)
	// (Model, ASCII, its text after the directory)
	u16le(&b, 0x0110); u16le(&b, 2); u32le(&b, len(model)); u32le(&b, 8 + 2 + 2 * 12 + 4)
	u16le(&b, 0x0112); u16le(&b, 3); u32le(&b, 1); u16le(&b, o); u16le(&b, 0)
	u32le(&b, 0)
	append(&b, ..transmute([]u8)model)
	return b[:]
}
