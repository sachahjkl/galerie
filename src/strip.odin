package galerie

// The strip under the picture: the folder's pictures in a row, the one shown lit and kept in the middle
// (src/md/features/strip.md). Only the cells in view are built, each at its place in the row (fixed_x): a folder of
// ten thousand pictures builds the same few cells as one of ten. The wheel scrolls it; a click shows a picture.

import "core:fmt"
import "core:math"
import "gt:draw"
import lucide "gt:lucide"
import "gt:ui"

// The strip's height and a cell's gap, in ems.
STRIP_EM     :: 5.2
STRIP_GAP_EM :: 0.3
// How fast the strip follows the picture shown, and its wheel.
STRIP_RATE :: 18.0

Strip_View :: struct {
	scroll:   f32,    // where the row starts, logical pixels from its left (the target)
	shown:    f32,    // where it is drawn this frame (going to scroll)
	followed: int,    // the picture shown when the strip last centred on it
	free:     bool,   // the wheel moved it: it stays where the person put it until another picture shows
}

strip_build :: proc(app: ^App, em: f32) {
	f := &app.folder
	n := len(f.entries)
	st := &app.strip
	h := math.round(em * STRIP_EM)
	gap := math.round(em * STRIP_GAP_EM)
	cell := h - 2 * gap
	pitch := cell + gap
	width: f32 = 0
	if b := ui.prev_box("###strip"); b != nil { width = b.rect.max.x - b.rect.min.x }
	total := f32(n) * pitch + gap
	// (the picture shown in the middle, unless the person scrolled it away; never past the row's ends)
	if st.followed != app.index { st.free, st.followed = false, app.index }
	if !st.free && app.index >= 0 { st.scroll = f32(app.index) * pitch + gap + cell / 2 - width / 2 }
	st.scroll = clamp(st.scroll, 0, max(0, total - width))
	ui.next({width = ui.fill(), height = ui.px(h), bg = ui.color("well")})
	b := ui.build_box({.Draw_Background, .Clip, .Clickable, .Scroll_Self}, "###strip")
	sig := ui.signal(b)
	if sig.scrolled != {} {
		d := sig.scrolled.y != 0 ? sig.scrolled.y : sig.scrolled.x
		st.scroll = clamp(st.scroll + d * pitch * 2, 0, max(0, total - width))
		st.free = true
	}
	st.shown = ui.anim(ui.key_from_string(0, "galerie_strip"), st.scroll, STRIP_RATE)
	if math.abs(st.shown - st.scroll) > 0.5 { ui.wake_within(&app.main.state, 1) }
	if n == 0 || width <= 0 { return }
	if ui.parent(b) { strip_cells(app, em, cell, pitch, gap, width) }
}

@(private = "file")
strip_cells :: proc(app: ^App, em, cell, pitch, gap, width: f32) {
	f := &app.folder
	st := &app.strip
	n := len(f.entries)
	first := max(0, int((st.shown - gap) / pitch))
	last := min(n, int((st.shown + width) / pitch) + 1)
	for i in first ..< last {
		e := f.entries[i]
		x := f32(i) * pitch + gap - st.shown
		ui.next({fixed_x = x, fixed_y = gap, fixed_w = cell, fixed_h = cell, radius = em * 0.35})
		cb := ui.build_box({.Clickable, .Draw_Hot_Effects}, fmt.tprintf("###cell%d", e.id))
		ui.a11y_default(cb, {role = .Button, name = e.name})
		if ui.signal(cb).clicked { go_to(app, i) }
		if i == app.index {
			r := ui.frame_new(Ring)
			r^ = {color = ui.color("accent"), width = max(2, math.round(2 * ui.scale())), radius = em * 0.35}
			cb.custom, cb.custom_user = ring_draw, r
		}
		if ui.parent(cb) {
			t := thumb_of(app, e, cell * ui.scale())
			if t != nil && t.state == .Ready {
				ui.next({width = ui.fill(), height = ui.fill()})
				_ = ui.thumb_picture(fmt.tprintf("###t%d", e.id), t, em * 0.25)
			} else {
				ui.next({width = ui.fill(), height = ui.fill(), font = ui.lucide_icons(), font_size = cell * 0.35, text_align = .Center})
				if ui.tags("weak") { ui.label(fmt.tprintf("%s###i%d", lucide.IMAGE, e.id)) }
			}
		}
	}
}

// A ring around the picture shown.
Ring :: struct {
	color:  ui.Color,
	width:  f32,
	radius: f32,
}

ring_draw :: proc(b: ^ui.Box, user: rawptr, dc: ^draw.Context) {
	r := (^Ring)(user)
	draw.rect(dc, b.rect, r.color, r.radius, border = r.width)
}
