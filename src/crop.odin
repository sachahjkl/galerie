package galerie

// The crop drawn over the picture (src/md/features/develop.md, "Crop"): the picture shows its other edits whole, a frame
// over it with its handles and the thirds' lines, the outside darkened. The frame moves by its inside, resizes by its
// edges and corners, keeps the ratio chosen. Enter applies it to the recipe, Escape leaves it. The frame is in shares of
// the picture shown, as the recipe keeps it.

import "core:fmt"
import "core:math"
import "gt:draw"
import i18n "gt:i18n"
import "gt:platform"
import "gt:ui"
import develop "develop"

// The ratios offered: none, the picture's own, then the usual ones (width by height; Swap gives their portraits).
@(rodata) CROP_RATIOS := [?][2]f32{{0, 0}, {-1, -1}, {1, 1}, {4, 3}, {3, 2}, {16, 9}, {5, 4}}
CROP_RATIO_WORDS := [?]string{i18n.later("Free"), i18n.later("Original"), "1:1", "4:3", "3:2", "16:9", "5:4"}
// How near a handle the pointer takes it, in logical pixels; the smallest frame, a share of the picture.
CROP_GRAB_PX :: 10.0
CROP_LEAST   :: 0.02
// The outside's black, its opacity. The blend is in linear light: 0.8 left the outside at half its brightness as the
// screen shows it, the frame hard to tell from the rest on a dark picture; 0.9 leaves a third.
CROP_DIM :: 0.9

Crop_Grab :: enum u8 { None, Move, Left, Right, Top, Bottom, Top_Left, Top_Right, Bottom_Left, Bottom_Right }

Crop_View :: struct {
	on:       bool,
	rect:     [4]f32,    // x, y, w, h: shares of the picture shown
	ratio:    int,       // CROP_RATIOS's
	portrait: bool,
	grab:     Crop_Grab,
	from:     [4]f32,    // the frame when the press began
}

crop_begin :: proc(app: ^App) {
	c := &app.edit.crop
	r := recipe_of(app, current_path(app))
	c^ = {on = true, rect = r.crop.z > 0 ? r.crop : {0, 0, 1, 1}, ratio = c.ratio, portrait = c.portrait}
	app.mode = .Picture
	ui.preview_reset(&app.preview)
}

// Enter applies, Escape leaves: before every other key.
crop_keys :: proc(app: ^App) {
	c := &app.edit.crop
	if !c.on { return }
	if ui.key_press(.Escape) { c.on = false; return }
	if ui.key_press(.Return) { crop_apply(app) }
}

crop_apply :: proc(app: ^App) {
	c := &app.edit.crop
	c.on = false
	p := current_path(app)
	r := recipe_of(app, p)
	full := c.rect.x <= 0.001 && c.rect.y <= 0.001 && c.rect.z >= 0.999 && c.rect.w >= 0.999
	before := r
	r.crop = full ? {} : c.rect
	// (a resize after the crop keeps its scale, not its pixels: the new part at the old size was stretched)
	if s := slot_of(app, p); s != nil && r.size.x > 0 && r.size.y > 0 {
		r.size = crop_resized(before, r, s.picture.source, s.turn)
	}
	recipe_set(app, p, r)
	ui.preview_reset(&app.preview)
}

// The picture's width over its height as shown (the preview's content).
@(private = "file")
shown_aspect :: proc(app: ^App) -> f32 {
	size := app.shown.hi - app.shown.lo
	return size.y > 0 ? size.x / size.y : 1
}

// The ratio asked, as width over height of the picture's pixels (0: free).
@(private = "file")
ratio_of :: proc(app: ^App) -> f32 {
	c := &app.edit.crop
	q := CROP_RATIOS[clamp(c.ratio, 0, len(CROP_RATIOS) - 1)]
	switch {
	case q.x == 0: return 0
	case q.x < 0:  return c.portrait ? 1 / shown_aspect(app) : shown_aspect(app)
	}
	return c.portrait ? q.y / q.x : q.x / q.y
}

// The frame made to the ratio, around its centre, inside the picture.
@(private = "file")
fit_ratio :: proc(app: ^App, r: [4]f32) -> [4]f32 {
	k := ratio_of(app)
	if k <= 0 { return r }
	// (in shares: w / h = k / aspect)
	want := k / shown_aspect(app)
	out := r
	if r.z / max(r.w, 1e-6) > want { out.z = r.w * want } else { out.w = r.z / want }
	if out.z > 1 { out.z = 1; out.w = 1 / want }
	if out.w > 1 { out.w = 1; out.z = want }
	out.x = clamp(r.x + (r.z - out.z) / 2, 0, 1 - out.z)
	out.y = clamp(r.y + (r.w - out.w) / 2, 0, 1 - out.w)
	return out
}

@(private = "file")
Crop_Draw :: struct {
	lo, hi:  [2]f32,   // the picture, screen pixels
	rect:    [4]f32,
	dim:     ui.Color,
	line:    ui.Color,
	thirds:  ui.Color,
	handle:  f32,
	width:   f32,
}

// Over the picture: the frame and its input, then the bar of its ratios.
crop_build :: proc(app: ^App, res: ui.Preview_Result) {
	c := &app.edit.crop
	if res.box == nil { return }
	k := max(ui.scale(), 0.01)
	lo, hi := app.shown.lo, app.shown.hi
	size := hi - lo
	// (pct(1): covers the whole picture area in frame pixels at any DPI scale; fixed_w/px are already frame pixels)
	ui.next({fixed_x = 0, fixed_y = 0, width = ui.pct(1), height = ui.pct(1)})
	b := ui.build_box({.Clickable}, "###crop")
	sig := ui.signal(b)
	m := ui.mouse_pos()
	frame_lo := lo + {c.rect.x, c.rect.y} * size
	frame_hi := frame_lo + {c.rect.z, c.rect.w} * size
	grab := crop_grab_at(m, frame_lo, frame_hi, CROP_GRAB_PX * k)
	b.cursor = crop_cursor(c.grab != .None ? c.grab : grab)
	if sig.pointer_pressed { c.grab, c.from = grab, c.rect }
	if sig.dragging && c.grab != .None && size.x > 0 && size.y > 0 {
		// (sig.drag_delta and size are both in frame pixels)
		d := sig.drag_delta / size
		c.rect = crop_dragged(app, c.from, c.grab, d)
		ui.wake_within(&app.main.state, 1)
	}
	if !sig.dragging && !sig.pointer_pressed { c.grab = .None }
	if sig.double_clicked { crop_apply(app); return }
	cd := ui.frame_new(Crop_Draw)
	cd^ = {lo = lo, hi = hi, rect = c.rect, dim = {0, 0, 0, CROP_DIM}, line = {1, 1, 1, 0.95}, thirds = {1, 1, 1, 0.45}, handle = 7 * k, width = max(1, math.round(1.5 * k))}
	b.custom, b.custom_user = crop_draw, cd
}

// The bar of the ratios and the buttons, in a row of its own above the picture (viewer.odin), at its left.
crop_bar :: proc(app: ^App) {
	em := ui.font_size()
	ui.next({width = ui.fill(), height = ui.px(ui.dense(em * 2.2) + em * 0.8), axis = .X, cross = .Center})
	if ui.row(.Center) {
		ui.space(ui.SPACE_3)
		ui.next({width = ui.children_sum(), height = ui.px(ui.dense(em * 2.2)), axis = .X, cross = .Center, radius = em * 0.5})
		ui.push_tags("bar")
		bar := ui.build_box({.Draw_Background, .Draw_Border, .Clickable}, "###crop_bar")
		ui.pop_tags()
		if ui.parent(bar) { crop_bar_items(app) }
	}
}

@(private = "file")
crop_bar_items :: proc(app: ^App) {
	c := &app.edit.crop
	ui.space(ui.SPACE_2)
	words := make([]string, len(CROP_RATIO_WORDS), context.temp_allocator)
	for w, i in CROP_RATIO_WORDS { words[i] = i18n.tr(w) }
	if ui.segmented("###crop_ratio", words, &c.ratio) { c.rect = fit_ratio(app, c.rect) }
	ui.space(ui.CONTROL_GAP)
	if ui.button("crop_swap", i18n.tr("Swap"), o = {disabled = c.ratio == 0, tip = i18n.tr("Portrait or landscape")}).clicked {
		c.portrait = !c.portrait
		c.rect = fit_ratio(app, c.rect)
	}
	ui.space(ui.CONTROL_GAP)
	if ui.button("crop_cancel", i18n.tr("Cancel"), o = {tip = ui.key_tip(i18n.tr("Leave the crop"), {.Escape, {}})}).clicked { c.on = false }
	if ui.button("crop_apply", i18n.tr("Crop"), o = {intent = .Primary, tip = ui.key_tip(i18n.tr("Crop the picture"), {.Return, {}})}).clicked { crop_apply(app) }
	ui.space(ui.SPACE_2)
}

// What the pointer at `m` takes: a corner, an edge, the inside, or nothing.
crop_grab_at :: proc(m, lo, hi: [2]f32, reach: f32) -> Crop_Grab {
	near :: proc(a, b, reach: f32) -> bool { return abs(a - b) <= reach }
	inside_x := m.x >= lo.x - reach && m.x <= hi.x + reach
	inside_y := m.y >= lo.y - reach && m.y <= hi.y + reach
	if !inside_x || !inside_y { return .None }
	l, r, t, b := near(m.x, lo.x, reach), near(m.x, hi.x, reach), near(m.y, lo.y, reach), near(m.y, hi.y, reach)
	switch {
	case t && l: return .Top_Left
	case t && r: return .Top_Right
	case b && l: return .Bottom_Left
	case b && r: return .Bottom_Right
	case l:      return .Left
	case r:      return .Right
	case t:      return .Top
	case b:      return .Bottom
	}
	return .Move
}

@(private = "file")
crop_cursor :: proc(g: Crop_Grab) -> platform.Cursor {
	switch g {
	case .None:                       return .Crosshair
	case .Move:                       return .Move
	case .Left, .Right:               return .Resize_H
	case .Top, .Bottom:               return .Resize_V
	case .Top_Left, .Bottom_Right:    return .Resize_NWSE
	case .Top_Right, .Bottom_Left:    return .Resize_NESW
	}
	return .Arrow
}

// The frame after a drag of `d` (shares) by its grab, inside the picture, at least CROP_LEAST, at the ratio asked.
crop_dragged :: proc(app: ^App, from: [4]f32, g: Crop_Grab, d: [2]f32) -> [4]f32 {
	x0, y0, x1, y1 := from.x, from.y, from.x + from.z, from.y + from.w
	switch g {
	case .None:
	case .Move:
		w, h := from.z, from.w
		x0 = clamp(from.x + d.x, 0, 1 - w)
		y0 = clamp(from.y + d.y, 0, 1 - h)
		return {x0, y0, w, h}
	case .Left:         x0 += d.x
	case .Right:        x1 += d.x
	case .Top:          y0 += d.y
	case .Bottom:       y1 += d.y
	case .Top_Left:     x0 += d.x; y0 += d.y
	case .Top_Right:    x1 += d.x; y0 += d.y
	case .Bottom_Left:  x0 += d.x; y1 += d.y
	case .Bottom_Right: x1 += d.x; y1 += d.y
	}
	x0, x1 = clamp(min(x0, x1 - CROP_LEAST), 0, 1), clamp(max(x1, x0 + CROP_LEAST), 0, 1)
	y0, y1 = clamp(min(y0, y1 - CROP_LEAST), 0, 1), clamp(max(y1, y0 + CROP_LEAST), 0, 1)
	k := ratio_of(app)
	if k > 0 {
		want := k / shown_aspect(app)
		w, h := x1 - x0, y1 - y0
		// (an edge across sets the height, one down the width; a corner follows the larger change)
		by_width := g == .Left || g == .Right || ((g != .Top && g != .Bottom) && abs(d.x) >= abs(d.y) * want)
		if by_width { h = w / want } else { w = h * want }
		// (bound w and h together from the anchor so hitting an image border keeps the ratio and never shifts the anchor)
		left_fixed := g != .Left && g != .Top_Left && g != .Bottom_Left
		top_fixed := g != .Top && g != .Top_Left && g != .Top_Right
		max_w := f32(1)
		if g != .Top && g != .Bottom { max_w = left_fixed ? (1 - from.x) : (from.x + from.z) }
		max_h := f32(1)
		if g != .Left && g != .Right { max_h = top_fixed ? (1 - from.y) : (from.y + from.w) }
		limit_w := min(max_w, max_h * want)
		min_w := min(limit_w, max(CROP_LEAST, CROP_LEAST * want))
		w = clamp(w, min_w, limit_w)
		h = w / want
		if g == .Top || g == .Bottom { x0 = from.x + (from.z - w) / 2 } else if !left_fixed { x0 = from.x + from.z - w } else { x0 = from.x }
		if g == .Left || g == .Right { y0 = from.y + (from.w - h) / 2 } else if !top_fixed { y0 = from.y + from.w - h } else { y0 = from.y }
		x0, y0 = clamp(x0, 0, 1 - w), clamp(y0, 0, 1 - h)
		return {x0, y0, w, h}
	}
	return {x0, y0, x1 - x0, y1 - y0}
}

@(private = "file")
crop_draw :: proc(b: ^ui.Box, user: rawptr, dc: ^draw.Context) {
	cd := (^Crop_Draw)(user)
	size := cd.hi - cd.lo
	// (on whole pixels: two bands that meet at a fraction of a pixel both cover it, and their seam shows)
	f0 := round2(cd.lo + {cd.rect.x, cd.rect.y} * size)
	f1 := round2(cd.lo + {cd.rect.x + cd.rect.z, cd.rect.y + cd.rect.w} * size)
	// the outside, darkened: four bands around the frame
	draw.rect(dc, {cd.lo, {cd.hi.x, f0.y}}, cd.dim)
	draw.rect(dc, {{cd.lo.x, f1.y}, cd.hi}, cd.dim)
	draw.rect(dc, {{cd.lo.x, f0.y}, {f0.x, f1.y}}, cd.dim)
	draw.rect(dc, {{f1.x, f0.y}, {cd.hi.x, f1.y}}, cd.dim)
	// the thirds
	for i in 1 ..= 2 {
		x := f0.x + (f1.x - f0.x) * f32(i) / 3
		y := f0.y + (f1.y - f0.y) * f32(i) / 3
		draw.rect(dc, {{x - cd.width / 2, f0.y}, {x + cd.width / 2, f1.y}}, cd.thirds)
		draw.rect(dc, {{f0.x, y - cd.width / 2}, {f1.x, y + cd.width / 2}}, cd.thirds)
	}
	draw.rect(dc, {f0, f1}, cd.line, 0, border = cd.width)
	// the handles: the corners and the middles of the edges
	h := cd.handle
	mid := (f0 + f1) / 2
	points := [8][2]f32{f0, {f1.x, f0.y}, {f0.x, f1.y}, f1, {mid.x, f0.y}, {mid.x, f1.y}, {f0.x, mid.y}, {f1.x, mid.y}}
	for p in points { draw.rect(dc, {p - h / 2, p + h / 2}, cd.line, h * 0.2) }
}

// The resize of `after` (its crop changed from `before`'s) at the scale `before`'s resize had on its own crop: what
// the person set stays a share of the part kept. `source`: the file's pixels, `turn`: the view's.
crop_resized :: proc(before, after: develop.Recipe, source: [2]int, turn: int) -> [2]int {
	part :: proc(r: develop.Recipe, source: [2]int, turn: int) -> [2]f32 {
		o := r
		o.quarters += turn
		o.size, o.canvas = {}, {}
		s := develop.size_of(o, source.x, source.y)
		return {f32(max(s.x, 1)), f32(max(s.y, 1))}
	}
	old, now := part(before, source, turn), part(after, source, turn)
	scale := [2]f32{f32(before.size.x), f32(before.size.y)} / old
	return {max(1, int(math.round(now.x * scale.x))), max(1, int(math.round(now.y * scale.y)))}
}

@(private = "file")
round2 :: proc(v: [2]f32) -> [2]f32 { return {math.round(v.x), math.round(v.y)} }

// The frame's words for a test or the status: its pixels.
crop_words :: proc(app: ^App) -> string {
	c := &app.edit.crop
	size := app.shown.hi - app.shown.lo
	return fmt.tprintf("%d × %d", int(c.rect.z * size.x), int(c.rect.w * size.y))
}
