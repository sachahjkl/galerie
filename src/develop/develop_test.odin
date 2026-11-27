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
	_, none := tone_lut({})
	testing.expect(t, none, "no adjustment changes nothing")
	_, none = tone_lut({gamma = 1, white = 1})
	testing.expect(t, none, "gamma 1 and white 1 change nothing")
	lit, _ := tone_lut({exposure = 1})
	// (a stop doubles the light, in linear values: 60 encoded is 0.045 linear, twice that is 85 encoded)
	testing.expectf(t, abs(int(lit[60][0]) - 85) <= 1, "a stop up: 60 becomes %d", lit[60][0])
	testing.expect_value(t, lit[60][3], u8(60))
	mid, _ := tone_lut({gamma = 2})
	testing.expect(t, mid[64][0] > 64, "a gamma above 1 lightens the middle tones")
	lv, _ := tone_lut({black = 0.2, white = 0.8})
	testing.expect_value(t, lv[51][0], u8(0))
	testing.expect_value(t, lv[204][0], u8(255))
}

// Pointwise colour splits onto the GPU unless a post-colour spatial filter (denoise, blur, sharpen) is active.
@(test)
split_gpu_keeps_order :: proc(t: ^testing.T) {
	cpu, gpu := split_gpu({adjust = {exposure = 0.5}, toggles = {.Grayscale}})
	testing.expect(t, is_none(cpu), "pure colour needs no CPU pass")
	testing.expect_value(t, gpu.adjust.exposure, f32(0.5))
	testing.expect(t, .Grayscale in gpu.toggles)

	cpu, gpu = split_gpu({flip = {true, false}, adjust = {contrast = 0.2}, toggles = {.Auto_Levels, .Invert}})
	testing.expect(t, cpu.flip.x && .Auto_Levels in cpu.toggles && .Invert not_in cpu.toggles && cpu.adjust == {})
	testing.expect(t, .Invert in gpu.toggles && .Auto_Levels not_in gpu.toggles && gpu.adjust.contrast == 0.2)

	cpu, gpu = split_gpu({adjust = {exposure = 0.5}, blur = 2})
	testing.expect(t, is_none(gpu), "blur keeps the whole recipe on the CPU")
	testing.expect_value(t, cpu.adjust.exposure, f32(0.5))
	testing.expect_value(t, cpu.blur, f32(2))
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

// A turn under a recipe turns its result: the crop takes the same part, a flip stays the same flip. Four turns are none.
@(test)
a_turn_under_a_recipe_turns_its_result :: proc(t: ^testing.T) {
	src := image.create(8, 4, {0, 0, 0, 255}, context.temp_allocator)
	// (every pixel its own colour: a part taken elsewhere shows)
	for y in 0 ..< 4 { for x in 0 ..< 8 { image.fill_rect(src, {x, y, 1, 1}, {u8(x * 30), u8(y * 60), 7, 255}) } }
	recipes := [?]Recipe{
		{crop = {0.25, 0, 0.5, 0.75}},
		{flip = {true, false}, crop = {0, 0.25, 0.5, 0.5}},
		{flip = {true, true}, crop = {0.5, 0.5, 0.5, 0.5}},
		{canvas = {10, 6}, anchor = {-1, 1}, fill = {255, 255, 255, 255}},
	}
	for r in recipes {
		for q in 1 ..= 3 {
			before := apply(src, r, 1, context.temp_allocator)
			want := image.rotate(before, q, context.temp_allocator)
			under := r
			under.quarters = q
			got := apply(src, turned(under, q), 1, context.temp_allocator)
			testing.expectf(t, got.width == want.width && got.height == want.height && string(got.pixels) == string(want.pixels), "%v turned %d: the same picture turned", r, q)
		}
		testing.expect_value(t, turned(r, 4), r)
		testing.expect_value(t, turned(turned(r, 1), -1), r)
	}
	// (a size turns with the picture: the resampling's passes would differ by a level, so its size alone is compared)
	testing.expect_value(t, size_of(turned(Recipe{size = {6, 2}, quarters = 1}, 1), 8, 4), [2]int{2, 6})
}

// The metadata kept says the pixels written: upright, their size; the camera's thumbnail (the picture before its
// edits) is gone, its bytes too. Left out, nothing of it is written: no place, no camera.
@(test)
the_metadata_kept_is_the_written_pictures :: proc(t: ^testing.T) {
	tiff := tiff_with_thumbnail()
	out := upright(tiff, {300, 200}, context.temp_allocator)
	info := exif.read(jpeg_of(out), context.temp_allocator)
	testing.expect_value(t, info.orientation, 1)
	testing.expect_value(t, info.pixels, [2]int{300, 200})
	testing.expect(t, info.gps, "kept: the place stays")
	for i in 0 ..< len(out) - 3 { testing.expect(t, string(out[i:][:4]) != "THMB", "the thumbnail's bytes are gone"); if string(out[i:][:4]) == "THMB" { break } }
	src := apply(sample(), {}, 1, context.temp_allocator)
	for f in Format {
		data := encode(src, {format = f, quality = 90}, context.temp_allocator)
		if data == nil { continue }
		bare := exif.read(data, context.temp_allocator)
		testing.expectf(t, !bare.gps && bare.model == "", "%v without the metadata: no place, no camera", f)
	}
}

// A JPEG of nothing but its APP1 Exif segment: what exif.read takes.
@(private = "file")
jpeg_of :: proc(tiff: []u8) -> []u8 {
	b := make([dynamic]u8, context.temp_allocator)
	body := 2 + 6 + len(tiff)
	append(&b, 0xFF, 0xD8, 0xFF, 0xE1, u8(body >> 8), u8(body))
	append(&b, ..transmute([]u8)string("Exif\x00\x00"))
	append(&b, ..tiff)
	append(&b, 0xFF, 0xD9)
	return b[:]
}

// A little-endian TIFF block with an orientation, an EXIF directory with the camera's size, a GPS directory, and a
// second directory pointing to a thumbnail whose bytes say "THMB".
@(private = "file")
tiff_with_thumbnail :: proc() -> []u8 {
	b := make([dynamic]u8, context.temp_allocator)
	u16le :: proc(b: ^[dynamic]u8, v: int) { append(b, u8(v), u8(v >> 8)) }
	u32le :: proc(b: ^[dynamic]u8, v: int) { append(b, u8(v), u8(v >> 8), u8(v >> 16), u8(v >> 24)) }
	// IFD0 at 8: 3 entries (8 + 2 + 36 + 4 = 50)
	exif_at, gps_at, ifd1_at := 50, 50 + 2 + 2 * 12 + 4, 0
	ifd1_at = gps_at + 2 + 3 * 12 + 4 + 3 * 8
	thumb_at := ifd1_at + 2 + 2 * 12 + 4
	append(&b, 'I', 'I')
	u16le(&b, 42)
	u32le(&b, 8)
	u16le(&b, 3)
	u16le(&b, 0x0112); u16le(&b, 3); u32le(&b, 1); u16le(&b, 6); u16le(&b, 0)
	u16le(&b, 0x8769); u16le(&b, 4); u32le(&b, 1); u32le(&b, exif_at)
	u16le(&b, 0x8825); u16le(&b, 4); u32le(&b, 1); u32le(&b, gps_at)
	u32le(&b, ifd1_at)
	// the EXIF directory: the camera's size, 4000 by 3000
	u16le(&b, 2)
	u16le(&b, 0xA002); u16le(&b, 4); u32le(&b, 1); u32le(&b, 4000)
	u16le(&b, 0xA003); u16le(&b, 3); u32le(&b, 1); u16le(&b, 3000); u16le(&b, 0)
	u32le(&b, 0)
	// the GPS directory: north, its latitude and its longitude (the same three rationals after it)
	u16le(&b, 3)
	u16le(&b, 0x0001); u16le(&b, 2); u32le(&b, 2); append(&b, 'N', 0, 0, 0)
	u16le(&b, 0x0002); u16le(&b, 5); u32le(&b, 3); u32le(&b, gps_at + 2 + 3 * 12 + 4)
	u16le(&b, 0x0004); u16le(&b, 5); u32le(&b, 3); u32le(&b, gps_at + 2 + 3 * 12 + 4)
	u32le(&b, 0)
	u32le(&b, 43); u32le(&b, 1); u32le(&b, 17); u32le(&b, 1); u32le(&b, 0); u32le(&b, 1)
	// IFD1: the thumbnail's place and length
	u16le(&b, 2)
	u16le(&b, 0x0201); u16le(&b, 4); u32le(&b, 1); u32le(&b, thumb_at)
	u16le(&b, 0x0202); u16le(&b, 4); u32le(&b, 1); u32le(&b, 4)
	u32le(&b, 0)
	append(&b, 'T', 'H', 'M', 'B')
	return b[:]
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
