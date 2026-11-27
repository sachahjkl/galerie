// A picture's edits as a recipe, never applied to its file until the person saves or exports (src/md/features/develop.md):
// the turn and the flips, the crop, the size, the canvas, the colour adjustments and the filters. One procedure applies
// a recipe to pixels: the reduced preview, the full-size preview and the file written all go through it, so what is
// shown is what is written. Pure Odin over gt:image; every procedure here passes over every pixel: a worker's call.
package galerie_develop

import "base:runtime"
import "core:math"
import base "gt:base"
import image "gt:image"

// The colour adjustments. Zero is none for every field but gamma (none: 0 or 1) and white (none: 0 or 1).
Adjust :: struct {
	exposure:   f32,   // stops: each doubles the light (-3 .. 3)
	brightness: f32,   // -1 .. 1, added
	contrast:   f32,   // -1 .. 1, from the middle grey
	saturation: f32,   // -1 (grey) .. 1 (twice as vivid)
	hue:        f32,   // turns around the colour wheel, -0.5 .. 0.5
	gamma:      f32,   // the middle tones: above 1 lighter, below darker (0: 1)
	black:      f32,   // levels: the input level that becomes black (0 .. 1)
	white:      f32,   // levels: the input level that becomes white (0 .. 1; 0: 1)
}

// The filters that are on or off.
Toggle :: enum u8 {
	Auto_Levels,   // each channel stretched from its darkest 0.5 % to its lightest 0.5 %
	Grayscale,
	Invert,
}

// Where the old picture sits in a larger canvas, by thirds: -1 the left (top), 0 the middle, 1 the right (bottom).
Anchor :: [2]int

Recipe :: struct {
	quarters: int,                // turned clockwise, on top of the file's own orientation
	flip:     [2]bool,            // across (left and right swapped), down (top and bottom)
	crop:     [4]f32,             // a part of the turned picture, shares of its width and height: x, y, w, h (w 0: none)
	size:     [2]int,             // resized to these pixels after the crop (0: its own)
	resample: image.Filter,
	canvas:   [2]int,             // the canvas, pixels, around the picture after its resize (0: its own)
	anchor:   Anchor,
	fill:     image.Color,        // what the canvas adds is painted
	adjust:   Adjust,
	toggles:  bit_set[Toggle],
	sharpen:  f32,                // 0 .. 2: the unsharp mask's amount
	blur:     f32,                // the blur's radius, the full picture's pixels (0 .. 50)
	denoise:  f32,                // 0 .. 1: how far a pixel goes toward its neighbours where they are alike
}

// No edit: the picture as its file holds it.
is_none :: proc(r: Recipe) -> bool { return r == {} || r == Recipe{resample = r.resample} }

// Whether the recipe changes the colours (not only the shape).
has_colour :: proc(r: Recipe) -> bool {
	a := r.adjust
	return a != {} && a != Adjust{gamma = 1, white = 1} || r.toggles != {} || r.sharpen > 0 || r.blur > 0 || r.denoise > 0
}

// Splits `r` into what must run on the CPU worker (`cpu`) and what can run on the graphics card after it (`gpu`).
// When a spatial filter after colour (denoise, blur, sharpen) is set, the whole recipe runs on the CPU so those
// filters see the exact colour-adjusted pixels.
split_gpu :: proc(r: Recipe) -> (cpu, gpu: Recipe) {
	if r.denoise > 0 || r.blur > 0 || r.sharpen > 0 { return r, {} }
	cpu = r
	cpu.adjust = {}
	cpu.toggles -= {.Grayscale, .Invert}
	gpu.adjust = r.adjust
	gpu.toggles = r.toggles & {.Grayscale, .Invert}
	return
}

// The size the recipe makes of a picture of `w` by `h` (its own pixels): what the export says before it runs.
size_of :: proc(r: Recipe, w, h: int) -> [2]int {
	s := [2]int{w, h}
	if ((r.quarters % 4) + 4) % 2 == 1 { s = {h, w} }
	if r.crop.z > 0 && r.crop.w > 0 { s = {max(1, int(math.round(f32(s.x) * r.crop.z))), max(1, int(math.round(f32(s.y) * r.crop.w)))} }
	if r.size.x > 0 && r.size.y > 0 { s = r.size }
	if r.canvas.x > 0 && r.canvas.y > 0 { s = r.canvas }
	return s
}

// The recipe of a picture turned under it by `quarters`, clockwise (the view's turn, or the orientation written in its
// file): the same edited picture, turned. The turn comes first in apply, so the crop, the flips, the size, the canvas
// and its anchor turn with it; kept as they were, a crop after a turn took another part of the picture, and a flip
// then a turn turned the other way.
turned :: proc(r: Recipe, quarters: int) -> Recipe {
	out := r
	for _ in 0 ..< ((quarters % 4) + 4) % 4 {
		out.flip = {out.flip.y, out.flip.x}
		out.crop = turned_crop(out.crop, 1)
		out.size = {out.size.y, out.size.x}
		out.canvas = {out.canvas.y, out.canvas.x}
		out.anchor = {-out.anchor.y, out.anchor.x}
	}
	return out
}

// A crop (shares: x, y, w, h) of a picture turned by `quarters`, clockwise: the same part of it. A point (u, v) goes to
// (1 - v, u). No crop (w 0) stays none.
turned_crop :: proc(c: [4]f32, quarters: int) -> [4]f32 {
	if c.z <= 0 || c.w <= 0 { return c }
	out := c
	for _ in 0 ..< ((quarters % 4) + 4) % 4 { out = {1 - out.y - out.w, out.x, out.w, out.z} }
	return out
}

// `src` with the recipe applied, a new picture in `allocator`. `k`: the share of the full picture's pixels `src` has (a
// reduced preview: its blur, its resize and its canvas scaled to it; 1: the file's own pixels).
apply :: proc(src: image.Image, r: Recipe, k: f32 = 1, allocator := context.allocator, loc := #caller_location) -> image.Image {
	return apply_owned(image.clone(src, allocator), r, k, allocator, loc)
}

// As apply, on `img` itself: it is taken (in `allocator`, freed or returned). The export's picture, decoded for this
// alone, is not copied first: a picture of 100 megapixels is 400 MB less at its peak.
apply_owned :: proc(img: image.Image, r: Recipe, k: f32 = 1, allocator := context.allocator, loc := #caller_location) -> image.Image {
	base.blocking("develop.apply", loc)
	img := img
	replace :: proc(img: ^image.Image, next: image.Image, allocator: runtime.Allocator) {
		image.destroy(img, allocator)
		img^ = next
	}
	if q := ((r.quarters % 4) + 4) % 4; q != 0 { replace(&img, image.rotate(img, q, allocator), allocator) }
	if r.flip.x { replace(&img, image.flip(img, true, allocator), allocator) }
	if r.flip.y { replace(&img, image.flip(img, false, allocator), allocator) }
	if r.crop.z > 0 && r.crop.w > 0 {
		x := clamp(int(math.round(r.crop.x * f32(img.width))), 0, img.width - 1)
		y := clamp(int(math.round(r.crop.y * f32(img.height))), 0, img.height - 1)
		w := clamp(int(math.round(r.crop.z * f32(img.width))), 1, img.width - x)
		h := clamp(int(math.round(r.crop.w * f32(img.height))), 1, img.height - y)
		replace(&img, image.crop(img, x, y, w, h, allocator), allocator)
	}
	if r.size.x > 0 && r.size.y > 0 {
		w, h := max(1, int(math.round(f32(r.size.x) * k))), max(1, int(math.round(f32(r.size.y) * k)))
		if w != img.width || h != img.height { replace(&img, image.resize(img, w, h, r.resample, allocator), allocator) }
	}
	if r.canvas.x > 0 && r.canvas.y > 0 {
		w, h := max(1, int(math.round(f32(r.canvas.x) * k))), max(1, int(math.round(f32(r.canvas.y) * k)))
		replace(&img, canvas(img, w, h, r.anchor, r.fill, allocator), allocator)
	}
	colour(img, r, k)
	return img
}

// The colours of `img` changed in place, as the recipe says (`k`: as apply's).
colour :: proc(img: image.Image, r: Recipe, k: f32 = 1) {
	if .Auto_Levels in r.toggles { auto_levels(img) }
	lut, identity := tone_lut(r.adjust)
	if !identity { image.lut_apply(img, &lut) }
	if r.adjust.saturation != 0 { image.saturation(img, 1 + clamp(r.adjust.saturation, -1, 1)) }
	if r.adjust.hue != 0 { image.hue_rotate(img, r.adjust.hue) }
	if .Grayscale in r.toggles { image.grayscale(img) }
	if .Invert in r.toggles { image.invert(img) }
	if r.denoise > 0 { denoise(img, clamp(r.denoise, 0, 1)) }
	if r.blur > 0 {
		soft := image.blur(img, r.blur * k, context.temp_allocator)
		copy(img.pixels, soft.pixels)
	}
	if r.sharpen > 0 { image.sharpen(img, r.sharpen) }
}

// The tones as one 256-entry table (levels, gamma, exposure, brightness, contrast), for both image.lut_apply (CPU)
// and draw.filter_lut (GPU). `identity`: the table changes nothing.
tone_lut :: proc(a: Adjust) -> (l: image.Lut, identity: bool) {
	black := clamp(a.black, 0, 0.99)
	white := a.white > 0 ? clamp(a.white, black + 0.01, 1) : 1
	gamma := a.gamma > 0 ? clamp(a.gamma, 0.1, 10) : 1
	gain := math.pow(2, clamp(a.exposure, -5, 5))
	c := clamp(a.contrast, -1, 0.99)
	slope := math.tan((c + 1) * math.PI / 4)
	identity = true
	for &e, i in l {
		x := (f32(i) / 255 - black) / (white - black)
		x = clamp(x, 0, 1)
		if gamma != 1 { x = math.pow(x, 1 / gamma) }
		// (exposure is light: multiplied in linear values, as a camera's stop, then encoded again)
		if gain != 1 { x = to_srgb(to_linear(x) * gain) }
		x = (x - 0.5) * slope + 0.5 + clamp(a.brightness, -1, 1)
		v := u8(clamp(x * 255, 0, 255) + 0.5)
		e = {v, v, v, u8(i)}
		if int(v) != i { identity = false }
	}
	return
}

// sRGB's transfer: an encoded value (0 .. 1) to linear light, and back.
to_linear :: proc(x: f32) -> f32 { return x <= 0.04045 ? x / 12.92 : math.pow((x + 0.055) / 1.055, 2.4) }
to_srgb :: proc(x: f32) -> f32 { return x <= 0.0031308 ? x * 12.92 : 1.055 * math.pow(max(x, 0), 1 / 2.4) - 0.055 }

// Each channel stretched so that its darkest 0.5 % is black and its lightest 0.5 % white (the transparent pixels
// count for nothing).
auto_levels :: proc(img: image.Image) #no_bounds_check {
	counts: [3][256]int
	n := img.width * img.height * 4
	total := 0
	for i := 0; i < n; i += 4 {
		if img.pixels[i + 3] == 0 { continue }
		for c in 0 ..< 3 { counts[c][img.pixels[i + c]] += 1 }
		total += 1
	}
	if total == 0 { return }
	cut := max(total / 200, 0)
	tables: [3][256]u8
	for c in 0 ..< 3 {
		lo, hi := 0, 255
		for sum := 0; lo < 255; lo += 1 { sum += counts[c][lo]; if sum > cut { break } }
		for sum := 0; hi > 0; hi -= 1 { sum += counts[c][hi]; if sum > cut { break } }
		for &v, i in tables[c] {
			if hi <= lo { v = u8(i); continue }
			v = u8(clamp((i - lo) * 255 / (hi - lo), 0, 255))
		}
	}
	for i := 0; i < n; i += 4 {
		p := img.pixels[i:][:4]
		p[0], p[1], p[2] = tables[0][p[0]], tables[1][p[1]], tables[2][p[2]]
	}
}

// A light denoise: each colour goes toward its neighbourhood's mean (a blur of radius 2) by `amount`, less where they
// differ (an edge stays): the weight falls to none past DENOISE_EDGE levels apart.
DENOISE_EDGE :: 40

denoise :: proc(img: image.Image, amount: f32) #no_bounds_check {
	soft := image.blur(img, 2, context.temp_allocator)
	n := img.width * img.height * 4
	for i := 0; i < n; i += 1 {
		if i & 3 == 3 { continue }
		v, m := f32(img.pixels[i]), f32(soft.pixels[i])
		w := amount * max(0, 1 - abs(m - v) / DENOISE_EDGE)
		img.pixels[i] = u8(clamp(v + (m - v) * w, 0, 255) + 0.5)
	}
}

// `img` in a canvas of `w` by `h`, placed by `anchor`, the rest painted `fill`; a smaller canvas cuts it.
canvas :: proc(img: image.Image, w, h: int, anchor: Anchor, fill: image.Color, allocator := context.allocator) -> image.Image {
	out := image.create(w, h, fill, allocator)
	place := [2]int{}
	for a in 0 ..< 2 {
		room := (a == 0 ? w - img.width : h - img.height)
		switch clamp(anchor[a], -1, 1) {
		case -1: place[a] = 0
		case 0:  place[a] = room / 2
		case 1:  place[a] = room
		}
	}
	image.place(out, img, place.x, place.y)
	return out
}
