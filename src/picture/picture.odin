// A picture file made ready to show: its pixels (each frame of an animation), turned as its metadata says, no larger
// than the graphics card takes, its metadata and its histogram. Pure Odin over the toolkit's decoders (gt:image for
// PNG, JPEG, WebP, BMP; gt:gif for every frame of an animation; gt:svg for a drawing). Every procedure here reads or
// computes over the whole picture: a worker calls it, never the interface's thread (src/md/features/loading.md).
package galerie_picture

import "base:runtime"
import "core:path/filepath"
import "core:strings"
import base "gt:base"
import "gt:font"
import image "gt:image"
import paint "gt:paint"
import svg "gt:svg"
import exif "gt:exif"
import gif "gt:gif"

Format :: enum u8 { Unknown, Png, Jpeg, Webp, Bmp, Gif, Svg }

FORMAT_NAMES := [Format]string{.Unknown = "", .Png = "PNG", .Jpeg = "JPEG", .Webp = "WebP", .Bmp = "BMP", .Gif = "GIF", .Svg = "SVG"}

// One picture of an animation (straight RGBA8, row after row), and how long it shows. A still picture has one.
Frame :: gif.Frame

// The counts of each level of red, green, blue and luma, over the first frame.
Histogram :: struct {
	counts: [4][256]u32,
	most:   u32,   // the largest count of the three colours: what the drawing scales to
}

Picture :: struct {
	format:    Format,
	size:      [2]int,   // the pixels', turned, maybe reduced
	source:    [2]int,   // the picture's own, turned: what one to one shows
	frames:    []Frame,
	meta:      exif.Info,
	histogram: Histogram,
	turned:    exif.Turn,   // what was applied to the pixels (the file's orientation)
	opaque:    bool,        // every pixel of every frame has a full alpha: nothing shows through
}

Error :: enum u8 {
	None,
	Unknown_Format,   // no format galerie reads
	Damaged,          // its format, but its decoder refused it
}

Options :: struct {
	max_side:  int,           // the longest side kept (the graphics card's largest texture); 0: no limit
	fonts:     ^font.State,   // a drawing's texts, in `face` (nil: they are left out)
	face:      font.Font_Id,
	svg_side:  int,           // the longest side a drawing is drawn at (0: SVG_SIDE)
	still:     bool,          // an animation's first frame only (a thumbnail)
}

// A drawing's longest side, in pixels, when nothing else is asked.
SVG_SIDE :: 2048
// The pixels of every frame of an animation together: past them, the frames decoded so far are kept and the rest left.
ANIMATION_BYTES :: 768 << 20

// The extensions galerie lists in a folder (a file is still read by its first bytes, not its name).
@(rodata) EXTENSIONS := [?]string{".png", ".jpg", ".jpeg", ".jpe", ".jfif", ".webp", ".gif", ".bmp", ".dib", ".svg"}

// Whether a file of this name is a picture galerie shows.
name_shows :: proc(name: string) -> bool {
	ext := strings.to_lower(filepath.ext(name), context.temp_allocator)
	for e in EXTENSIONS { if ext == e { return true } }
	return false
}

// The format of a file, from its first bytes.
format_of :: proc(data: []u8) -> Format {
	switch image.file_format(data) {
	case .Png:  return .Png
	case .Jpeg: return .Jpeg
	case .Webp: return .Webp
	case .Bmp:  return .Bmp
	case .Gif:  return .Gif
	case .Unknown:
	}
	if is_svg(data) { return .Svg }
	return .Unknown
}

// An SVG file: XML whose first element is <svg (after a declaration, comments, a doctype, a byte order mark).
@(private = "file")
is_svg :: proc(data: []u8) -> bool {
	head := string(data[:min(len(data), 4096)])
	head = strings.trim_prefix(head, "\xEF\xBB\xBF")
	head = strings.trim_left_space(head)
	if !strings.has_prefix(head, "<") { return false }
	return strings.contains(head, "<svg")
}

// The picture of a file's bytes, made ready to show: decoded, turned, reduced, measured. Its memory is `allocator`'s
// (destroy). A worker's call: it reads every pixel.
decode :: proc(data: []u8, o: Options, allocator := context.allocator, loc := #caller_location) -> (p: Picture, err: Error) {
	base.blocking("picture.decode", loc)
	p.format = format_of(data)
	switch p.format {
	case .Unknown: return {}, .Unknown_Format
	case .Svg:
		rgba, w, h, ok := svg_pixels(data, o.svg_side > 0 ? o.svg_side : SVG_SIDE, o.fonts, o.face, allocator)
		if !ok { return {}, .Damaged }
		p.frames = make([]Frame, 1, allocator)
		p.frames[0] = {pixels = rgba}
		p.size = {w, h}
	case .Gif:
		frames, w, h, ok := gif.decode_frames(data, {max_bytes = ANIMATION_BYTES, first = o.still}, allocator)
		if !ok { return {}, .Damaged }
		p.frames = frames
		p.size = {w, h}
	case .Png, .Jpeg, .Webp, .Bmp:
		img, _, ok := image.decode(data, allocator)
		if !ok { return {}, .Damaged }
		p.frames = make([]Frame, 1, allocator)
		p.frames[0] = {pixels = img.pixels}
		p.size = {img.width, img.height}
	}
	p.meta = exif.read(data, allocator)
	p.turned = exif.orientation_turn(p.meta.orientation)
	turn(&p, p.turned, allocator)
	p.source = p.size
	if o.max_side > 0 { reduce(&p, o.max_side, allocator) }
	p.histogram = histogram(p.frames[0].pixels)
	p.opaque = true
	for f in p.frames {
		for i := 3; i < len(f.pixels); i += 4 { if f.pixels[i] != 255 { p.opaque = false; break } }
		if !p.opaque { break }
	}
	return
}

destroy :: proc(p: ^Picture, allocator := context.allocator) {
	for f in p.frames { delete(f.pixels, allocator) }
	delete(p.frames, allocator)
	exif.destroy(&p.meta, allocator)
	p^ = {}
}

// A small picture of a file, its longer side `side` at most, turned as its metadata says, straight RGBA8 in
// `allocator`. A worker's call.
thumbnail :: proc(data: []u8, side: int, fonts: ^font.State = nil, face: font.Font_Id = 0, allocator := context.allocator, loc := #caller_location) -> (rgba: []u8, width, height: int, ok: bool) {
	base.blocking("picture.thumbnail", loc)
	arena := runtime.heap_allocator()
	// (the first frame alone: a long animation's every frame, up to ANIMATION_BYTES, for one small picture was a waste)
	p, err := decode(data, {max_side = side, fonts = fonts, face = face, svg_side = side, still = true}, arena, loc)
	if err != .None { return }
	defer destroy(&p, arena)
	px := make([]u8, len(p.frames[0].pixels), allocator)
	copy(px, p.frames[0].pixels)
	return px, p.size.x, p.size.y, true
}

// The pixels turned by `t` (the mirror first, then the quarters clockwise), every frame.
turn :: proc(p: ^Picture, t: exif.Turn, allocator := context.allocator) {
	if t == {} { return }
	for &f in p.frames {
		img := image.Image{pixels = f.pixels, width = p.size.x, height = p.size.y}
		if t.mirror {
			m := image.flip(img, true, allocator)
			delete(img.pixels, allocator)
			img = m
		}
		if t.quarters % 4 != 0 {
			r := image.rotate(img, t.quarters, allocator)
			delete(img.pixels, allocator)
			img = r
		}
		f.pixels = img.pixels
	}
	if t.quarters % 2 != 0 { p.size = {p.size.y, p.size.x} }
}

// Every frame no larger than `side` on its longer side.
@(private = "file")
reduce :: proc(p: ^Picture, side: int, allocator := context.allocator) {
	longest := max(p.size.x, p.size.y)
	if longest <= side { return }
	k := f64(side) / f64(longest)
	w, h := max(1, int(f64(p.size.x) * k + 0.5)), max(1, int(f64(p.size.y) * k + 0.5))
	for &f in p.frames {
		img := image.Image{pixels = f.pixels, width = p.size.x, height = p.size.y}
		small := image.resize(img, w, h, .Box, allocator)
		delete(f.pixels, allocator)
		f.pixels = small.pixels
	}
	p.size = {w, h}
}

// The counts of each level. Luma as image.grayscale weighs it.
histogram :: proc(rgba: []u8) -> (h: Histogram) {
	for i := 0; i + 3 < len(rgba); i += 4 {
		r, g, b := rgba[i], rgba[i + 1], rgba[i + 2]
		h.counts[0][r] += 1
		h.counts[1][g] += 1
		h.counts[2][b] += 1
		h.counts[3][(77 * u32(r) + 150 * u32(g) + 29 * u32(b) + 128) >> 8] += 1
	}
	for c in 0 ..< 3 { for n in h.counts[c] { h.most = max(h.most, n) } }
	return
}

// A drawing as pixels, its longer side `side`.
@(private = "file")
svg_pixels :: proc(data: []u8, side: int, fonts: ^font.State, face: font.Font_Id, allocator := context.allocator) -> (rgba: []u8, w, h: int, ok: bool) {
	doc, parsed := svg.parse(string(data))
	if !parsed { return }
	defer svg.destroy(&doc)
	longest := max(doc.view[2], doc.view[3])
	if longest <= 0 { return }
	c := svg.raster(&doc, f32(side) / longest, fonts, {regular = face, bold = face}, allocator = runtime.heap_allocator())
	defer paint.canvas_destroy(&c)
	return paint.to_rgba8(c, allocator), c.width, c.height, true
}
