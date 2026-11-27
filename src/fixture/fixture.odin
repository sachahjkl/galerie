// The pictures of the tests and of the README's screenshots, painted here (gt:paint) and written in every format galerie
// reads: no picture file in the repository, and never a picture of the person's. A JPEG carries a camera's metadata
// (a TIFF block written here) and is stored lying, its orientation saying to turn it.
package galerie_fixture

import "core:fmt"
import "core:math"
import "core:os"
import gif "gt:gif"
import image "gt:image"
import paint "gt:paint"
import png "gt:png"

// What a folder of samples holds, in the order of their names.
Sample :: enum u8 { Dusk, Harbour, Aurora, Bubbles, Drawing, Glass, Field }

@(rodata) SAMPLE_NAMES := [Sample]string{
	.Dusk = "01 Dusk.png", .Harbour = "02 Harbour.jpg", .Aurora = "03 Aurora.webp", .Bubbles = "04 Bubbles.gif",
	.Drawing = "05 Plan.svg", .Glass = "06 Glass.png", .Field = "10 Field.bmp",
}

// The samples written into `dir`, `scale` times their small size (1: 480 pixels wide; the screenshots ask more).
// A WebP needs the program built with WebP: without it, its file is not written. True when every file is written.
write_samples :: proc(dir: string, scale := 1) -> bool {
	// (the paths and the canvases are the moment's: freed with the test's temporary memory)
	context.allocator = context.temp_allocator
	ok := true
	w, h := 480 * scale, 300 * scale
	for s in Sample {
		path := fmt.tprintf("%s/%s", dir, SAMPLE_NAMES[s])
		data: []u8
		switch s {
		case .Dusk:    data = png.encode(landscape(w, h, DUSK), w, h, allocator = context.temp_allocator)
		case .Harbour: data = camera_jpeg(landscape(w, h, HARBOUR), w, h)
		case .Aurora:
			data = image.webp_encode({pixels = landscape(w, h, AURORA), width = w, height = h}, 85, allocator = context.temp_allocator)
			if data == nil { continue }
		case .Bubbles: data = bubbles(w / 2, h / 2)
		case .Drawing: data = transmute([]u8)string(PLAN_SVG)
		case .Glass:   data = png.encode(glass(h, h), h, h, allocator = context.temp_allocator)
		case .Field:   data = bmp(landscape(w, h, FIELD), w, h)
		}
		if os.write_entire_file(path, data) != nil { ok = false }
	}
	return ok
}

// A landscape's colours: the sky from its top to the horizon, the sun, the far and the near hills, the water.
Scene :: struct {
	sky_top, sky_low, sun, far, near, water: u32,
	sun_at:  [2]f32,   // shares of the width and the height
	sun_r:   f32,      // a share of the height
}

DUSK    :: Scene{0x1f2a5c, 0xf4a07a, 0xffe3a1, 0x51679f, 0x1a2038, 0x2c3d6e, {0.68, 0.46}, 0.11}
HARBOUR :: Scene{0x4b8fd6, 0xcfe6f7, 0xfffbe8, 0x6f8f9e, 0x3d4f5a, 0x2f6f99, {0.22, 0.22}, 0.07}
AURORA  :: Scene{0x050a1f, 0x0f5c58, 0xdff7e8, 0x14304a, 0x060b18, 0x0b2036, {0.80, 0.18}, 0.04}
FIELD   :: Scene{0x7fb6e8, 0xe8f2d0, 0xffffff, 0x6f9b4a, 0x3f6e2a, 0x7aa34a, {0.30, 0.20}, 0.06}

// A landscape of `sc`'s colours, straight RGBA8 in the temporary allocator.
landscape :: proc(w, h: int, sc: Scene) -> []u8 {
	c := paint.canvas_make(w, h, context.temp_allocator)
	fw, fh := f32(w), f32(h)
	all: paint.Path
	paint.rect(&all, 0, 0, fw, fh)
	paint.fill(&c, all, paint.linear({0, 0}, {0, fh * 0.62}, paint.hex(sc.sky_top), paint.hex(sc.sky_low)))
	sun: paint.Path
	r := sc.sun_r * fh
	paint.ellipse(&sun, sc.sun_at.x * fw - r, sc.sun_at.y * fh - r, 2 * r, 2 * r)
	paint.fill(&c, sun, paint.radial({sc.sun_at.x * fw, sc.sun_at.y * fh}, r, paint.hex(0xFFFFFF), paint.hex(sc.sun)))
	hills :: proc(c: ^paint.Canvas, fw, fh, base, amp, phase: f32, color: u32) {
		p: paint.Path
		paint.move_to(&p, 0, fh)
		for i in 0 ..= 48 {
			x := f32(i) / 48 * fw
			y := base * fh - amp * fh * (0.6 * math.sin(x / fw * 7 + phase) + 0.4 * math.sin(x / fw * 17 + 2 * phase))
			paint.line_to(&p, x, y)
		}
		paint.line_to(&p, fw, fh)
		paint.close(&p)
		paint.fill(c, p, paint.solid(paint.hex(color)))
	}
	hills(&c, fw, fh, 0.62, 0.06, 0.3, sc.far)
	hills(&c, fw, fh, 0.74, 0.05, 1.7, sc.near)
	water: paint.Path
	paint.rect(&water, 0, fh * 0.82, fw, fh * 0.18)
	paint.fill(&c, water, paint.linear({0, fh * 0.82}, {0, fh}, paint.hex(sc.water, 230), paint.hex(sc.near)))
	// (the sun's light on the water: a few strokes)
	for k in 0 ..< 6 {
		line: paint.Path
		y := fh * (0.84 + 0.025 * f32(k))
		half := r * (1.2 - 0.15 * f32(k))
		paint.rect(&line, sc.sun_at.x * fw - half, y, 2 * half, max(1, fh * 0.006))
		paint.fill(&c, line, paint.solid(paint.hex(sc.sun, 120)))
	}
	return paint.to_rgba8(c, context.temp_allocator)
}

// A square of coloured glass: a disc fading to nothing, on nothing.
glass :: proc(w, h: int) -> []u8 {
	c := paint.canvas_make(w, h, context.temp_allocator)
	fw, fh := f32(w), f32(h)
	for k in 0 ..< 3 {
		d: paint.Path
		colors := [3]u32{0xe5534b, 0x56a55e, 0x4b7be5}
		at := [3][2]f32{{0.38, 0.4}, {0.62, 0.4}, {0.5, 0.62}}
		paint.ellipse(&d, at[k].x * fw - 0.27 * fw, at[k].y * fh - 0.27 * fh, 0.54 * fw, 0.54 * fh)
		paint.fill(&c, d, paint.radial({at[k].x * fw, at[k].y * fh}, 0.27 * fw, paint.hex(colors[k], 220), paint.hex(colors[k], 40)))
	}
	return paint.to_rgba8(c, context.temp_allocator)
}

// An animation of eight frames: bubbles rising.
bubbles :: proc(w, h: int) -> []u8 {
	e: gif.Encoder
	if !gif.begin(&e, w, h, 0, {}, allocator = context.temp_allocator) { return nil }
	for f in 0 ..< 8 {
		c := paint.canvas_make(w, h, context.temp_allocator)
		all: paint.Path
		paint.rect(&all, 0, 0, f32(w), f32(h))
		paint.fill(&c, all, paint.linear({0, 0}, {0, f32(h)}, paint.hex(0x0b3d5c), paint.hex(0x1d7fa6)))
		for b in 0 ..< 7 {
			x := f32(w) * (0.1 + 0.13 * f32(b))
			y := f32(h) * (1.1 - math.mod(0.17 * f32(b) + 0.125 * f32(f), 1.2))
			r := f32(h) * (0.04 + 0.015 * f32(b % 3))
			d: paint.Path
			paint.ellipse(&d, x - r, y - r, 2 * r, 2 * r)
			paint.fill(&c, d, paint.solid(paint.hex(0xd8f3ff, 200)))
		}
		rgba := paint.to_rgba8(c, context.temp_allocator)
		// (the encoder takes BGRA)
		for i := 0; i < len(rgba); i += 4 { rgba[i], rgba[i + 2] = rgba[i + 2], rgba[i] }
		if !gif.add_frame(&e, rgba, delay_cs = 12) { return nil }
	}
	data, ok := gif.end(&e)
	return ok ? data : nil
}

// A JPEG stored lying (turned a quarter left), its metadata saying to turn it a quarter right: it shows upright. Its
// camera, exposure, date and place are written too.
camera_jpeg :: proc(rgba: []u8, w, h: int) -> []u8 {
	upright := image.Image{pixels = rgba, width = w, height = h}
	lying := image.rotate(upright, -1, context.temp_allocator)
	jpeg := image.jpeg_encode(lying, 92, context.temp_allocator)
	tiff := camera_tiff()
	out := make([dynamic]u8, context.temp_allocator)
	append(&out, ..jpeg[:2])
	n := 2 + 6 + len(tiff)
	append(&out, 0xFF, 0xE1, u8(n >> 8), u8(n))
	append(&out, 'E', 'x', 'i', 'f', 0, 0)
	append(&out, ..tiff)
	append(&out, ..jpeg[2:])
	return out[:]
}

// The camera's metadata: Make, Model, Orientation 6; the exposure (1/320 s, f/5.6, ISO 200, 35 mm, taken 2026-06-14
// 19:42); the place (Marseille's Old Port).
CAMERA_MAKE  :: "Froment"
CAMERA_MODEL :: "Froment F1"
CAMERA_LATITUDE  :: 43.295
CAMERA_LONGITUDE :: 5.374

camera_tiff :: proc() -> []u8 {
	b := make([dynamic]u8, context.temp_allocator)
	u16be :: proc(b: ^[dynamic]u8, v: int) { append(b, u8(v >> 8), u8(v)) }
	u32be :: proc(b: ^[dynamic]u8, v: int) { append(b, u8(v >> 24), u8(v >> 16), u8(v >> 8), u8(v)) }
	entry :: proc(b: ^[dynamic]u8, tag, type, count, value: int) { u16be(b, tag); u16be(b, type); u32be(b, count); u32be(b, value) }
	// the values that do not fit in an entry go after the directories: their offsets are counted here
	ifd0 := 8
	ifd0_n := 5
	exif_at := ifd0 + 2 + 12 * ifd0_n + 4
	exif_n := 6
	gps_at := exif_at + 2 + 12 * exif_n + 4
	gps_n := 4
	data_at := gps_at + 2 + 12 * gps_n + 4
	make_at := data_at
	model_at := make_at + len(CAMERA_MAKE) + 1
	exposure_at := model_at + len(CAMERA_MODEL) + 1
	fnumber_at := exposure_at + 8
	date_at := fnumber_at + 8
	focal_at := date_at + 20
	lat_at := focal_at + 8
	lon_at := lat_at + 24
	append(&b, 'M', 'M', 0, 42)
	u32be(&b, ifd0)
	u16be(&b, ifd0_n)
	entry(&b, 0x010F, 2, len(CAMERA_MAKE) + 1, make_at)
	entry(&b, 0x0110, 2, len(CAMERA_MODEL) + 1, model_at)
	entry(&b, 0x0112, 3, 1, 6 << 16)
	entry(&b, 0x8769, 4, 1, exif_at)
	entry(&b, 0x8825, 4, 1, gps_at)
	u32be(&b, 0)
	u16be(&b, exif_n)
	entry(&b, 0x829A, 5, 1, exposure_at)
	entry(&b, 0x829D, 5, 1, fnumber_at)
	entry(&b, 0x8827, 3, 1, 200 << 16)
	entry(&b, 0x9003, 2, 20, date_at)
	entry(&b, 0x920A, 5, 1, focal_at)
	entry(&b, 0x9209, 3, 1, 0)
	u32be(&b, 0)
	u16be(&b, gps_n)
	entry(&b, 1, 2, 2, 'N' << 24)
	entry(&b, 2, 5, 3, lat_at)
	entry(&b, 3, 2, 2, 'E' << 24)
	entry(&b, 4, 5, 3, lon_at)
	u32be(&b, 0)
	for c in CAMERA_MAKE { append(&b, u8(c)) }
	append(&b, 0)
	for c in CAMERA_MODEL { append(&b, u8(c)) }
	append(&b, 0)
	u32be(&b, 1); u32be(&b, 320)
	u32be(&b, 56); u32be(&b, 10)
	for c in "2026:06:14 19:42:00" { append(&b, u8(c)) }
	append(&b, 0)
	u32be(&b, 35); u32be(&b, 1)
	degrees :: proc(b: ^[dynamic]u8, v: f64) {
		d := int(v)
		m := int((v - f64(d)) * 60)
		s := int(((v - f64(d)) * 60 - f64(m)) * 60 * 100 + 0.5)
		for x in ([6]int{d, 1, m, 1, s, 100}) { append(b, u8(x >> 24), u8(x >> 16), u8(x >> 8), u8(x)) }
	}
	degrees(&b, CAMERA_LATITUDE)
	degrees(&b, CAMERA_LONGITUDE)
	return b[:]
}

// A BMP of 24 bits, bottom-up, its rows padded to four bytes.
bmp :: proc(rgba: []u8, w, h: int) -> []u8 {
	row := (w * 3 + 3) &~ 3
	size := 54 + row * h
	b := make([]u8, size, context.temp_allocator)
	le32 :: proc(b: []u8, at, v: int) { b[at], b[at + 1], b[at + 2], b[at + 3] = u8(v), u8(v >> 8), u8(v >> 16), u8(v >> 24) }
	b[0], b[1] = 'B', 'M'
	le32(b, 2, size)
	le32(b, 10, 54)
	le32(b, 14, 40)
	le32(b, 18, w)
	le32(b, 22, h)
	b[26], b[28] = 1, 24
	le32(b, 34, row * h)
	for y in 0 ..< h {
		dst := 54 + (h - 1 - y) * row
		for x in 0 ..< w {
			o := (y * w + x) * 4
			b[dst + 3 * x], b[dst + 3 * x + 1], b[dst + 3 * x + 2] = rgba[o + 2], rgba[o + 1], rgba[o]
		}
	}
	return b
}

// A floor plan: rooms, a door's arc, the rooms' names.
PLAN_SVG :: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 260">
<rect x="0" y="0" width="400" height="260" fill="#f7f4ec"/>
<rect x="20" y="20" width="220" height="140" fill="#e9dfc8" stroke="#3b3a36" stroke-width="4"/>
<rect x="240" y="20" width="140" height="140" fill="#dfe8d6" stroke="#3b3a36" stroke-width="4"/>
<rect x="20" y="160" width="360" height="80" fill="#d8e3ee" stroke="#3b3a36" stroke-width="4"/>
<path d="M 240 120 A 40 40 0 0 1 280 160" fill="none" stroke="#c0563a" stroke-width="2"/>
<circle cx="130" cy="90" r="22" fill="#c0563a" opacity="0.8"/>
<text x="110" y="150" font-size="16" fill="#3b3a36">Living</text>
<text x="280" y="90" font-size="16" fill="#3b3a36">Kitchen</text>
<text x="170" y="205" font-size="16" fill="#3b3a36">Garden</text>
</svg>
`
