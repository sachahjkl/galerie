package galerie_picture

// Every frame of a GIF file, composed as a browser shows them: each frame drawn over what the one before left (its
// disposal: kept, cleared to transparent, or the picture before it put back), with its delay. The toolkit's gif.decode
// gives the first frame only; this reader moves to gt:gif when a second program plays animations
// (src/md/features/formats.md).

import "base:runtime"

@(private = "file") BLOCK_EXTENSION :: 0x21
@(private = "file") BLOCK_IMAGE     :: 0x2C
@(private = "file") BLOCK_TRAILER   :: 0x3B
@(private = "file") LABEL_CONTROL   :: 0xF9
// The largest logical screen read (as gt:gif's MAX_DECODE_PIXELS).
GIF_MAX_SIDE :: 8192
// A delay this short or none is shown as browsers do: GIF_SLOW_DELAY_MS.
@(private = "file") GIF_FAST_DELAY_MS :: 20
GIF_SLOW_DELAY_MS :: 100
@(private = "file") LZW_CODES :: 4096

@(private = "file")
Gif_Reader :: struct {
	data:   []u8,
	at:     int,
	failed: bool,
}

@(private = "file")
byte_of :: proc(r: ^Gif_Reader) -> int {
	if r.at >= len(r.data) { r.failed = true; return 0 }
	r.at += 1
	return int(r.data[r.at - 1])
}

@(private = "file")
u16_of :: proc(r: ^Gif_Reader) -> int { lo := byte_of(r); return lo | byte_of(r) << 8 }

@(private = "file")
take_of :: proc(r: ^Gif_Reader, n: int) -> []u8 {
	if n < 0 || r.at + n > len(r.data) { r.failed = true; return nil }
	r.at += n
	return r.data[r.at - n:r.at]
}

// The data sub-blocks that follow, joined.
@(private = "file")
blocks_of :: proc(r: ^Gif_Reader, out: ^[dynamic]u8) {
	for !r.failed {
		n := byte_of(r)
		if n == 0 { return }
		append(out, ..take_of(r, n))
	}
}

// The frames, each the whole logical screen, straight RGBA8 in `allocator`. Past `most_bytes` of frames, the ones decoded
// so far. ok: at least one frame.
gif_frames :: proc(data: []u8, most_bytes: int, allocator := context.allocator) -> (frames: []Frame, width, height: int, ok: bool) {
	r := Gif_Reader{data = data}
	sig := take_of(&r, 6)
	if r.failed || (string(sig) != "GIF87a" && string(sig) != "GIF89a") { return }
	width, height = u16_of(&r), u16_of(&r)
	packed := byte_of(&r)
	_ = byte_of(&r)   // (the background colour: browsers clear to transparent)
	_ = byte_of(&r)   // (the aspect ratio: no one applies it)
	global: []u8
	if packed & 0x80 != 0 { global = take_of(&r, 3 << uint(packed & 7 + 1)) }
	if r.failed || width <= 0 || height <= 0 || width > GIF_MAX_SIDE || height > GIF_MAX_SIDE { return }

	heap := runtime.heap_allocator()
	list := make([dynamic]Frame, allocator)
	canvas := make([]u8, width * height * 4, heap)
	defer delete(canvas, heap)
	before: []u8   // (the screen before the frame whose disposal puts it back)
	defer delete(before, heap)
	codes := make([dynamic]u8, heap)
	defer delete(codes)
	indices := make([dynamic]u8, heap)
	defer delete(indices)

	transparent, disposal, delay := -1, 0, 0
	loop: for !r.failed {
		switch byte_of(&r) {
		case BLOCK_EXTENSION:
			if byte_of(&r) == LABEL_CONTROL {
				if c := take_of(&r, byte_of(&r)); len(c) >= 4 {
					disposal = int(c[0] >> 2) & 7
					transparent = c[0] & 1 != 0 ? int(c[3]) : -1
					delay = (int(c[1]) | int(c[2]) << 8) * 10
				}
			}
			clear(&codes)
			blocks_of(&r, &codes)
		case BLOCK_IMAGE:
			left, top, fw, fh := u16_of(&r), u16_of(&r), u16_of(&r), u16_of(&r)
			fp := byte_of(&r)
			table := global
			if fp & 0x80 != 0 { table = take_of(&r, 3 << uint(fp & 7 + 1)) }
			min_size := byte_of(&r)
			clear(&codes)
			blocks_of(&r, &codes)
			if r.failed && len(list) > 0 { break loop }
			if table == nil || min_size < 2 || min_size > 11 || fw <= 0 || fh <= 0 { break loop }
			// (a frame's own size is 16 bits a side, apart from the screen's: 65535 by 65535 would ask 4 GB of indices
			// for a file of a hundred bytes. A frame past the screen is clipped as browsers do, within the screen's
			// limit; its rows below the screen are not decoded, unless interlaced: those come out of order)
			if fw > GIF_MAX_SIDE || fh > GIF_MAX_SIDE { break loop }
			rows := fp & 0x40 != 0 ? fh : clamp(height - top, 0, fh)
			resize(&indices, fw * rows)
			n := lzw(codes[:], min_size, indices[:])
			if n == 0 && rows > 0 { break loop }
			if disposal == 3 {
				if before == nil { before = make([]u8, len(canvas), heap) }
				copy(before, canvas)
			}
			interlaced := fp & 0x40 != 0
			for i in 0 ..< n {
				row, col := i / fw, i % fw
				if interlaced { row = interlaced_row(row, fh) }
				x, y := left + col, top + row
				if x >= width || y >= height { continue }
				k := int(indices[i])
				if k == transparent || 3 * k + 2 >= len(table) { continue }
				o := (y * width + x) * 4
				canvas[o], canvas[o + 1], canvas[o + 2], canvas[o + 3] = table[3 * k], table[3 * k + 1], table[3 * k + 2], 255
			}
			if (len(list) + 1) * len(canvas) > most_bytes && len(list) > 0 { break loop }
			px := make([]u8, len(canvas), allocator)
			copy(px, canvas)
			append(&list, Frame{pixels = px, delay_ms = delay < GIF_FAST_DELAY_MS ? GIF_SLOW_DELAY_MS : delay})
			switch disposal {
			case 2:
				for y in top ..< min(top + fh, height) {
					for x in left ..< min(left + fw, width) {
						o := (y * width + x) * 4
						canvas[o], canvas[o + 1], canvas[o + 2], canvas[o + 3] = 0, 0, 0, 0
					}
				}
			case 3:
				copy(canvas, before)
			}
			transparent, disposal, delay = -1, 0, 0
		case BLOCK_TRAILER:
			break loop
		case:
			break loop
		}
	}
	if len(list) == 0 {
		delete(list)
		return nil, 0, 0, false
	}
	shrink(&list)
	return list[:], width, height, true
}

// The row of the picture that an interlaced stream's row `i` is: every 8th from 0, every 8th from 4, every 4th from 2,
// every 2nd from 1.
@(private = "file")
interlaced_row :: proc(i, height: int) -> int {
	starts := [4]int{0, 4, 2, 1}
	steps := [4]int{8, 8, 4, 2}
	n := i
	for p in 0 ..< 4 {
		count := (height - starts[p] + steps[p] - 1) / steps[p]
		if count < 0 { count = 0 }
		if n < count { return starts[p] + n * steps[p] }
		n -= count
	}
	return i
}

// The colour indices of a frame's code stream; how many it gave (at most len(out)).
@(private = "file")
lzw :: proc(data: []u8, min_size: int, out: []u8) -> int {
	prefix: [LZW_CODES]u16
	suffix: [LZW_CODES]u8
	stack: [LZW_CODES + 1]u8
	clear_code := 1 << uint(min_size)
	end_code := clear_code + 1
	for i in 0 ..< clear_code { suffix[i] = u8(i) }
	size := min_size + 1
	next := clear_code + 2
	old := -1
	first: u8
	written := 0
	bits, held := u32(0), 0
	at := 0
	for written < len(out) {
		for held < size {
			if at >= len(data) { return written }
			bits |= u32(data[at]) << uint(held)
			at += 1
			held += 8
		}
		code := int(bits & (1 << uint(size) - 1))
		bits >>= uint(size)
		held -= size
		if code == clear_code {
			size, next, old = min_size + 1, clear_code + 2, -1
			continue
		}
		if code == end_code { break }
		if old < 0 {
			if code >= clear_code { return written }
			out[written] = u8(code)
			written += 1
			first, old = u8(code), code
			continue
		}
		in_code := code
		depth := 0
		if code >= next {
			if code > next { return written }
			stack[depth] = first
			depth += 1
			code = old
		}
		for code >= clear_code {
			if depth >= len(stack) { return written }
			stack[depth] = suffix[code]
			depth += 1
			code = int(prefix[code])
		}
		first = suffix[code]
		stack[depth] = first
		depth += 1
		for depth > 0 && written < len(out) {
			depth -= 1
			out[written] = stack[depth]
			written += 1
		}
		if next < LZW_CODES {
			prefix[next] = u16(old)
			suffix[next] = first
			next += 1
			if next == 1 << uint(size) && size < 12 { size += 1 }
		}
		old = in_code
	}
	return written
}
