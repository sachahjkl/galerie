package galerie_picture

import "core:hash"
import "core:testing"
import gif "gt:gif"
import image "gt:image"
import png "gt:png"
import exif "gt:exif"

// A picture 6 by 4: its left half red, its right half blue, its top left pixel green (to tell a turn from a mirror).
@(private = "file")
sample :: proc() -> image.Image {
	img := image.create(6, 4, {255, 0, 0, 255}, context.temp_allocator)
	image.fill_rect(img, {3, 0, 3, 4}, {0, 0, 255, 255})
	image.fill_rect(img, {0, 0, 1, 1}, {0, 255, 0, 255})
	return img
}

@(private = "file")
at :: proc(p: Picture, x, y: int, frame := 0) -> [4]u8 {
	o := (y * p.size.x + x) * 4
	px := p.frames[frame].pixels
	return {px[o], px[o + 1], px[o + 2], px[o + 3]}
}

@(test)
a_png_decodes_as_it_is :: proc(t: ^testing.T) {
	img := sample()
	data := png.encode(img.pixels, img.width, img.height, allocator = context.temp_allocator)
	p, err := decode(data, {}, context.temp_allocator)
	testing.expect_value(t, err, Error.None)
	testing.expect_value(t, p.format, Format.Png)
	testing.expect_value(t, p.size, [2]int{6, 4})
	testing.expect_value(t, p.source, [2]int{6, 4})
	testing.expect_value(t, at(p, 0, 0), [4]u8{0, 255, 0, 255})
	testing.expect_value(t, at(p, 5, 3), [4]u8{0, 0, 255, 255})
	testing.expect_value(t, p.histogram.counts[0][255], 11)   // (the red half, less its green pixel)
	testing.expect_value(t, p.histogram.counts[2][255], 12)
	testing.expect_value(t, p.histogram.most, 23)             // (green's zeros: every pixel but one)
}

// A camera's picture taken upright: the file stores it lying, its metadata says to turn it a quarter.
@(test)
a_jpeg_turns_as_its_metadata_says :: proc(t: ^testing.T) {
	data := image.jpeg_encode(sample(), 95, context.temp_allocator)
	turned, result := exif.set_orientation(data, 6, context.temp_allocator)
	testing.expect_value(t, result, exif.Write_Result.Inserted)
	p, err := decode(turned, {}, context.temp_allocator)
	testing.expect_value(t, err, Error.None)
	testing.expect_value(t, p.format, Format.Jpeg)
	testing.expect_value(t, p.size, [2]int{4, 6})
	testing.expect_value(t, p.meta.orientation, 6)
	// (a quarter clockwise: the top left comes to the top right; the blue right half to the bottom)
	c := at(p, 3, 0)
	testing.expect(t, c.g > 150 && c.r < 100, "the green corner is at the top right")
	b := at(p, 1, 5)
	testing.expect(t, b.b > 150 && b.r < 100, "the blue half is at the bottom")
}

@(test)
a_large_picture_is_reduced_to_the_side_asked :: proc(t: ^testing.T) {
	img := image.create(300, 100, {10, 20, 30, 255}, context.temp_allocator)
	data := png.encode(img.pixels, img.width, img.height, allocator = context.temp_allocator)
	p, err := decode(data, {max_side = 90}, context.temp_allocator)
	testing.expect_value(t, err, Error.None)
	testing.expect_value(t, p.size, [2]int{90, 30})
	testing.expect_value(t, p.source, [2]int{300, 100})
	testing.expect_value(t, at(p, 45, 15), [4]u8{10, 20, 30, 255})
}

// Three frames of a moving square, the second with a longer delay.
@(test)
every_frame_of_a_gif_is_read :: proc(t: ^testing.T) {
	e: gif.Encoder
	testing.expect(t, gif.begin(&e, 8, 8, 0, {}, allocator = context.temp_allocator))
	frame := make([]u8, 8 * 8 * 4, context.temp_allocator)
	for k in 0 ..< 3 {
		for &b, i in frame { b = (i % 4 == 3) ? 255 : 255 }   // (white, opaque)
		for y in 0 ..< 2 { for x in 0 ..< 2 {
			o := ((y + 2 * k) * 8 + x + 2 * k) * 4
			frame[o], frame[o + 1], frame[o + 2] = 0, 0, 0   // (BGRA: black)
		} }
		testing.expect(t, gif.add_frame(&e, frame, delay_cs = k == 1 ? 50 : 10))
	}
	data, ok := gif.end(&e)
	testing.expect(t, ok)
	p, err := decode(data, {}, context.temp_allocator)
	testing.expect_value(t, err, Error.None)
	testing.expect_value(t, p.format, Format.Gif)
	testing.expect_value(t, len(p.frames), 3)
	testing.expect_value(t, p.frames[1].delay_ms, 500)
	testing.expect_value(t, p.frames[0].delay_ms, 100)
	for k in 0 ..< 3 {
		testing.expect_value(t, at(p, 2 * k, 2 * k, k), [4]u8{0, 0, 0, 255})
		testing.expect_value(t, at(p, 7, 7, k), [4]u8{255, 255, 255, 255})
	}
	// (the square moved: frame 2 no longer has it at frame 0's place)
	testing.expect_value(t, at(p, 0, 0, 2), [4]u8{255, 255, 255, 255})
}

@(test)
a_bmp_and_a_drawing_decode :: proc(t: ^testing.T) {
	// a BMP of 2 by 2, 24 bits, bottom-up: blue, white / red, green
	bmp := [?]u8{
		'B', 'M', 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0,
		40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 16, 0, 0, 0, 0x13, 0x0B, 0, 0, 0x13, 0x0B, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		0, 0, 255, 0, 255, 0, 0, 0,          // (the bottom row: red, green, in BGR, padded to 4)
		255, 0, 0, 255, 255, 255, 0, 0,      // (the top row: blue, white)
	}
	p, err := decode(bmp[:], {}, context.temp_allocator)
	testing.expect_value(t, err, Error.None)
	testing.expect_value(t, p.format, Format.Bmp)
	testing.expect_value(t, at(p, 0, 0), [4]u8{0, 0, 255, 255})
	testing.expect_value(t, at(p, 0, 1), [4]u8{255, 0, 0, 255})

	drawing := `<?xml version="1.0"?><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 10"><rect x="0" y="0" width="10" height="10" fill="#ff0000"/></svg>`
	q, err2 := decode(transmute([]u8)drawing, {svg_side = 200}, context.temp_allocator)
	testing.expect_value(t, err2, Error.None)
	testing.expect_value(t, q.format, Format.Svg)
	testing.expect_value(t, q.size, [2]int{200, 100})
	testing.expect_value(t, at(q, 50, 50), [4]u8{255, 0, 0, 255})
	testing.expect_value(t, at(q, 150, 50).a, 0)
}

@(test)
what_is_not_a_picture_is_said :: proc(t: ^testing.T) {
	_, err := decode(transmute([]u8)string("hello"), {}, context.temp_allocator)
	testing.expect_value(t, err, Error.Unknown_Format)
	data := png.encode(sample().pixels, 6, 4, allocator = context.temp_allocator)
	_, err2 := decode(data[:40], {}, context.temp_allocator)
	testing.expect_value(t, err2, Error.Damaged)
	testing.expect(t, name_shows("Holiday.JPG"))
	testing.expect(t, !name_shows("notes.txt"))
}

@(test)
a_thumbnail_keeps_the_ratio :: proc(t: ^testing.T) {
	img := image.create(400, 200, {1, 2, 3, 255}, context.temp_allocator)
	data := png.encode(img.pixels, img.width, img.height, allocator = context.temp_allocator)
	_, w, h, ok := thumbnail(data, 64, allocator = context.temp_allocator)
	testing.expect(t, ok)
	testing.expect_value(t, [2]int{w, h}, [2]int{64, 32})
}

// A picture whose every pixel says where it is: red its column, green its row.
@(private = "file")
coded :: proc(w, h: int) -> image.Image {
	img := image.create(w, h, {0, 0, 0, 255}, context.temp_allocator)
	for y in 0 ..< h { for x in 0 ..< w {
		o := (y * w + x) * 4
		img.pixels[o], img.pixels[o + 1], img.pixels[o + 2] = u8(x * 40), u8(y * 60), 7
	} }
	return img
}

// A PNG of `img` with an eXIf chunk that says orientation `o` (before its pixels, as the format asks).
@(private = "file")
png_oriented :: proc(img: image.Image, o: int) -> []u8 {
	data := png.encode(img.pixels, img.width, img.height, allocator = context.temp_allocator)
	tiff := [?]u8{'M', 'M', 0, 42, 0, 0, 0, 8, 0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, u8(o), 0, 0, 0, 0, 0, 0}
	chunk := make([dynamic]u8, context.temp_allocator)
	n := len(tiff)
	append(&chunk, u8(n >> 24), u8(n >> 16), u8(n >> 8), u8(n), 'e', 'X', 'I', 'f')
	append(&chunk, ..tiff[:])
	crc := hash.crc32(chunk[4:])
	append(&chunk, u8(crc >> 24), u8(crc >> 16), u8(crc >> 8), u8(crc))
	out := make([dynamic]u8, context.temp_allocator)
	append(&out, ..data[:33])   // (the signature and IHDR)
	append(&out, ..chunk[:])
	append(&out, ..data[33:])
	return out[:]
}

// Each of the eight orientations shows the picture as EXIF says: every pixel where the tag puts it.
@(test)
every_orientation_shows_upright :: proc(t: ^testing.T) {
	w, h := 6, 4
	img := coded(w, h)
	for o in 1 ..= 8 {
		p, err := decode(png_oriented(img, o), {}, context.temp_allocator)
		testing.expect_value(t, err, Error.None)
		testing.expect_value(t, p.meta.orientation, o)
		lying := o >= 5
		testing.expect_value(t, p.size, lying ? [2]int{h, w} : [2]int{w, h})
		wrong := 0
		for y in 0 ..< p.size.y { for x in 0 ..< p.size.x {
			// (where the shown pixel x, y is in the stored picture)
			sx, sy: int
			switch o {
			case 1: sx, sy = x, y
			case 2: sx, sy = w - 1 - x, y
			case 3: sx, sy = w - 1 - x, h - 1 - y
			case 4: sx, sy = x, h - 1 - y
			case 5: sx, sy = y, x
			case 6: sx, sy = y, h - 1 - x
			case 7: sx, sy = w - 1 - y, h - 1 - x
			case 8: sx, sy = w - 1 - y, x
			}
			c := at(p, x, y)
			if c.r != u8(sx * 40) || c.g != u8(sy * 60) { wrong += 1 }
		} }
		testing.expectf(t, wrong == 0, "orientation %d: %d pixels misplaced", o, wrong)
	}
}
