package galerie_develop

// A picture written in the format the person chose, with its camera's metadata kept or left out
// (src/md/features/export.md). The metadata is the source's TIFF block (EXIF), its orientation set to "upright": the
// pixels written are already turned. JPEG takes it as an APP1 segment, PNG as an eXIf chunk, WebP as an EXIF chunk of
// its extended form (VP8X); BMP has no place for it.

import "core:hash"
import "core:slice"
import base "gt:base"
import image "gt:image"
import png "gt:png"

Format :: enum u8 { Png, Jpeg, Webp, Bmp }

@(rodata) FORMAT_EXTENSIONS := [Format]string{.Png = ".png", .Jpeg = ".jpg", .Webp = ".webp", .Bmp = ".bmp"}

Encode_Options :: struct {
	format:   Format,
	quality:  int,    // JPEG and lossy WebP: 1 .. 100 (0: 90)
	lossless: bool,   // WebP: every pixel as it is
	metadata: []u8,   // a TIFF block to keep (nil: none)
}

// The file's bytes in `allocator`; nil when the format cannot be written here (WebP without the native library).
encode :: proc(img: image.Image, o: Encode_Options, allocator := context.allocator, loc := #caller_location) -> []u8 {
	base.blocking("develop.encode", loc)
	q := o.quality > 0 ? clamp(o.quality, 1, 100) : 90
	tiff := upright(o.metadata, {img.width, img.height}, context.temp_allocator)
	switch o.format {
	case .Png:
		data := png.encode(img.pixels, img.width, img.height, allocator = allocator)
		if tiff == nil || data == nil { return data }
		return png_with_exif(data, tiff, allocator)
	case .Jpeg:
		// (JPEG has no alpha: a transparent pixel is laid over white, as paper shows it)
		flat := over_white(img, context.temp_allocator)
		data := image.jpeg_encode(flat, q, allocator)
		if tiff == nil || data == nil { return data }
		return jpeg_with_exif(data, tiff, allocator)
	case .Webp:
		data := image.webp_encode(img, q, o.lossless, allocator)
		if tiff == nil || data == nil { return data }
		return webp_with_exif(data, tiff, img, allocator)
	case .Bmp:
		return bmp(img, allocator)
	}
	return nil
}

// A copy of a TIFF block for the pixels written (`size`): its orientation "upright" (1), as they are turned already;
// its camera's size (PixelXDimension, PixelYDimension) theirs; its second directory (IFD1, the camera's thumbnail) cut
// off: the thumbnail is the picture before its edits, and a crop kept in it what the person cut out. nil: none, or
// damaged.
upright :: proc(tiff: []u8, size: [2]int, allocator := context.allocator) -> []u8 {
	if len(tiff) < 8 { return nil }
	big := string(tiff[:2]) == "MM"
	if !big && string(tiff[:2]) != "II" { return nil }
	out := slice.clone(tiff, allocator)
	u16_at :: proc(b: []u8, at: int, big: bool) -> int {
		if at < 0 || at + 2 > len(b) { return -1 }
		return big ? int(b[at]) << 8 | int(b[at + 1]) : int(b[at + 1]) << 8 | int(b[at])
	}
	u32_at :: proc(b: []u8, at: int, big: bool) -> int {
		if at < 0 || at + 4 > len(b) { return -1 }
		return big ? int(b[at]) << 24 | int(b[at + 1]) << 16 | int(b[at + 2]) << 8 | int(b[at + 3]) : int(b[at + 3]) << 24 | int(b[at + 2]) << 16 | int(b[at + 1]) << 8 | int(b[at])
	}
	u16_put :: proc(b: []u8, at, v: int, big: bool) {
		if big { b[at], b[at + 1] = u8(v >> 8), u8(v) } else { b[at], b[at + 1] = u8(v), u8(v >> 8) }
	}
	u32_put :: proc(b: []u8, at, v: int, big: bool) {
		if big { b[at], b[at + 1], b[at + 2], b[at + 3] = u8(v >> 24), u8(v >> 16), u8(v >> 8), u8(v) } else { b[at], b[at + 1], b[at + 2], b[at + 3] = u8(v), u8(v >> 8), u8(v >> 16), u8(v >> 24) }
	}
	// A directory's entries, each (its offset, its tag); its count (-1: damaged).
	entries :: proc(b: []u8, ifd: int, big: bool) -> int {
		n := u16_at(b, ifd, big)
		if n <= 0 || n > 1000 || ifd + 2 + n * 12 + 4 > len(b) { return -1 }
		return n
	}
	ifd := u32_at(out, 4, big)
	n := entries(out, ifd, big)
	if n < 0 { return out }
	exif_ifd := -1
	for i in 0 ..< n {
		e := ifd + 2 + i * 12
		switch u16_at(out, e, big) {
		case 0x0112: u16_put(out, e + 8, 1, big)   // (a SHORT held in the entry itself)
		case 0x8769: exif_ifd = u32_at(out, e + 8, big)
		}
	}
	// (no next directory; the thumbnail's bytes zeroed: unreferenced, they would still be in the file for anyone who
	// looks)
	if ifd1 := u32_at(out, ifd + 2 + n * 12, big); ifd1 > 0 {
		if m := entries(out, ifd1, big); m > 0 {
			at, length := -1, 0
			for i in 0 ..< m {
				e := ifd1 + 2 + i * 12
				switch u16_at(out, e, big) {
				case 0x0201: at = u32_at(out, e + 8, big)
				case 0x0202: length = u32_at(out, e + 8, big)
				}
			}
			if at > 0 && length > 0 && at + length <= len(out) { slice.zero(out[at:][:length]) }
			slice.zero(out[ifd1:][:2 + m * 12 + 4])
		}
	}
	u32_put(out, ifd + 2 + n * 12, 0, big)
	if m := entries(out, exif_ifd, big); m > 0 && size.x > 0 && size.y > 0 {
		for i in 0 ..< m {
			e := exif_ifd + 2 + i * 12
			tag := u16_at(out, e, big)
			if tag != 0xA002 && tag != 0xA003 { continue }
			v := tag == 0xA002 ? size.x : size.y
			// (a SHORT or a LONG, held in the entry)
			switch u16_at(out, e + 2, big) {
			case 3: u16_put(out, e + 8, min(v, 0xFFFF), big)
			case 4: u32_put(out, e + 8, v, big)
			}
		}
	}
	return out
}

@(private = "file")
be32_put :: proc(b: []u8, v: u32) { b[0], b[1], b[2], b[3] = u8(v >> 24), u8(v >> 16), u8(v >> 8), u8(v) }

@(private = "file")
le32_put :: proc(b: []u8, v: u32) { b[0], b[1], b[2], b[3] = u8(v), u8(v >> 8), u8(v >> 16), u8(v >> 24) }

// The PNG with an eXIf chunk after its header (IHDR: 8 + 25 bytes).
@(private = "file")
png_with_exif :: proc(data, tiff: []u8, allocator := context.allocator) -> []u8 {
	at := 8 + 25
	if len(data) < at { return data }
	out := make([]u8, len(data) + 12 + len(tiff), allocator)
	copy(out, data[:at])
	c := out[at:]
	be32_put(c, u32(len(tiff)))
	copy(c[4:], "eXIf")
	copy(c[8:], tiff)
	be32_put(c[8 + len(tiff):], hash.crc32(c[4:][:4 + len(tiff)]))
	copy(out[at + 12 + len(tiff):], data[at:])
	delete(data, allocator)
	return out
}

// The JPEG with an APP1 "Exif" segment after its start (SOI).
@(private = "file")
jpeg_with_exif :: proc(data, tiff: []u8, allocator := context.allocator) -> []u8 {
	body := 2 + 6 + len(tiff)
	if len(data) < 2 || body > 0xFFFF { return data }
	out := make([]u8, len(data) + 2 + body, allocator)
	copy(out, data[:2])
	s := out[2:]
	s[0], s[1], s[2], s[3] = 0xFF, 0xE1, u8(body >> 8), u8(body)
	copy(s[4:], "Exif\x00\x00")
	copy(s[10:], tiff)
	copy(out[4 + body:], data[2:])
	delete(data, allocator)
	return out
}

// The WebP in its extended form (VP8X) with an EXIF chunk last.
@(private = "file")
webp_with_exif :: proc(data, tiff: []u8, img: image.Image, allocator := context.allocator) -> []u8 {
	if len(data) < 20 || string(data[:4]) != "RIFF" || string(data[8:12]) != "WEBP" { return data }
	pad := len(tiff) & 1
	exif_chunk := 8 + len(tiff) + pad
	extended := string(data[12:16]) == "VP8X"
	head := extended ? 0 : 18
	out := make([]u8, len(data) + head + exif_chunk, allocator)
	copy(out, data[:12])
	at := 12
	if !extended {
		copy(out[at:], "VP8X")
		le32_put(out[at + 4:], 10)
		flags: u8 = 0x08
		for i := 3; i < len(img.pixels); i += 4 { if img.pixels[i] != 255 { flags |= 0x10; break } }
		out[at + 8] = flags
		w, h := img.width - 1, img.height - 1
		out[at + 12], out[at + 13], out[at + 14] = u8(w), u8(w >> 8), u8(w >> 16)
		out[at + 15], out[at + 16], out[at + 17] = u8(h), u8(h >> 8), u8(h >> 16)
		at += 18
	}
	copy(out[at:], data[12:])
	if extended { out[at + 8] |= 0x08 }
	at += len(data) - 12
	copy(out[at:], "EXIF")
	le32_put(out[at + 4:], u32(len(tiff)))
	copy(out[at + 8:], tiff)
	le32_put(out[4:], u32(len(out) - 8))
	delete(data, allocator)
	return out
}

// A copy laid over white (JPEG keeps no alpha).
@(private = "file")
over_white :: proc(img: image.Image, allocator := context.allocator) -> image.Image {
	// (an opaque picture is its own: no copy of a large photograph for nothing)
	opaque := true
	for i := 3; i < len(img.pixels); i += 4 { if img.pixels[i] != 255 { opaque = false; break } }
	if opaque { return img }
	out := image.clone(img, allocator)
	for i := 0; i + 3 < len(out.pixels); i += 4 {
		a := u32(out.pixels[i + 3])
		if a == 255 { continue }
		for c in 0 ..< 3 { out.pixels[i + c] = u8((u32(out.pixels[i + c]) * a + 255 * (255 - a) + 127) / 255) }
		out.pixels[i + 3] = 255
	}
	return out
}

// A 24-bit BMP, bottom row first, laid over white.
@(private = "file")
bmp :: proc(img: image.Image, allocator := context.allocator) -> []u8 {
	flat := over_white(img, context.temp_allocator)
	w, h := flat.width, flat.height
	row := (w * 3 + 3) &~ 3
	size := 54 + row * h
	b := make([]u8, size, allocator)
	b[0], b[1] = 'B', 'M'
	le32_put(b[2:], u32(size))
	le32_put(b[10:], 54)
	le32_put(b[14:], 40)
	le32_put(b[18:], u32(w))
	le32_put(b[22:], u32(h))
	b[26], b[28] = 1, 24
	le32_put(b[34:], u32(row * h))
	for y in 0 ..< h {
		dst := 54 + (h - 1 - y) * row
		for x in 0 ..< w {
			o := (y * w + x) * 4
			b[dst + 3 * x], b[dst + 3 * x + 1], b[dst + 3 * x + 2] = flat.pixels[o + 2], flat.pixels[o + 1], flat.pixels[o]
		}
	}
	return b
}
