package galerie

// The strip under the picture: the folder's pictures in a row, the one shown framed and kept in the middle
// (src/md/features/strip.md). The row is the toolkit's ui.cell_row: only the cells in view are built, a folder of ten
// thousand pictures builds the same few cells as one of ten. The wheel over it moves the row, never the picture's
// zoom; a click shows a picture; a right click opens its menu; a drag takes the file out to another program.

import "core:fmt"
import "core:math"
import "gt:draw"
import lucide "gt:lucide"
import "gt:ui"

// The strip's height and a cell's gap, in ems.
STRIP_EM     :: 5.2
STRIP_GAP_EM :: 0.3

// The strip with its rule above it, in a band whose rule and ground go on to the side panels' dividers
// (strip_band_draw): the views' frame keeps a gutter of two pixels each side of a divider, where the rule stopped short.
strip_band_build :: proc(app: ^App, em: f32) {
	ui.next({width = ui.fill(), height = ui.children_sum(), axis = .Y})
	band := ui.build_box({}, "###strip_band")
	if ui.parent(band) {
		ui.hline(ui.fill())
		strip_build(app, em)
	}
	app.strip_band = {box = band, views = &app.views, well = ui.color("well")}
}

// Where the band ends this frame: drawn by the frame around the views (view.odin), under them.
Strip_Band :: struct {
	box:   ^ui.Box,      // this build's band (nil: no strip)
	views: ^ui.Views,
	well:  ui.Color,     // the strip's ground
}

// The band's rule and ground in the gutters between it and the dividers of the side panels: from the window's frame,
// drawn before the views, which cover it but in the gutters.
strip_band_draw :: proc(b: ^ui.Box, user: rawptr, dc: ^draw.Context) {
	sb := (^Strip_Band)(user)
	if sb.box == nil || sb.box.first == nil || sb.box.last_build != sb.box.first.last_build { return }
	r := sb.box.rect
	rule := sb.box.first.rect   // (the hline's)
	// (the rule as ui.hline's box draws it: a groove at its middle in the machined finish, a line of the border's colour
	// in the flat one)
	p := max(1, math.round(ui.scale()))
	y := math.round((rule.min.y + rule.max.y) * 0.5) - p
	if rule.max.y - rule.min.y <= p { y = rule.min.y }
	for e in ([2]ui.View_Edge{.Left, .Right}) {
		line, ok := ui.view_dock_line(sb.views, e)
		if !ok { continue }
		lo, hi := e == .Left ? line.max.x : r.max.x, e == .Left ? r.min.x : line.min.x
		if hi <= lo || hi - lo > 8 * p { continue }
		draw.rect(dc, {{lo, rule.max.y}, {hi, r.max.y}}, sb.well)
		ui.machined_groove(dc, {lo, y}, {hi, y})
	}
}

strip_build :: proc(app: ^App, em: f32) {
	n := len(app.folder.entries)
	h := math.round(em * STRIP_EM)
	gap := math.round(em * STRIP_GAP_EM)
	ui.next({width = ui.fill(), height = ui.px(h), bg = ui.color("well"), flags = {.Draw_Background}})
	if cells, ok := ui.cell_row("###strip", &app.strip, n, {cell = h - 2 * gap, gap = gap, chosen = app.index}); ok {
		for i in cells.first ..< cells.last { strip_cell(app, em, i) }
	}
}

@(private = "file")
strip_cell :: proc(app: ^App, em: f32, i: int) {
	e := app.folder.entries[i]
	st := &app.strip
	radius := em * 0.35
	cell := st.cell
	side := max(st.height - 2 * st.gap, 1)
	ui.cell_row_next(st, i)
	ui.next_merge({radius = radius})
	cb := ui.build_box({.Clickable, .Draw_Hot_Effects}, fmt.tprintf("###cell%d", e.id))
	ui.a11y_default(cb, {role = .Button, name = e.name})
	sig := ui.signal(cb)
	if sig.clicked { go_to(app, i) }
	if sig.right_clicked { go_to(app, i); picture_menu_open(app) }
	drag_out_follow(app, cb, sig, e.path)
	if ui.parent(cb) { strip_cell_inside(app, e, i, cell, side, radius) }
}

@(private = "file")
strip_cell_inside :: proc(app: ^App, e: Entry, i: int, cell, side, radius: f32) {
	// (the picture inset by the frame and a pixel: the frame is drawn after it, on top, and no side of it is covered)
	k := max(ui.scale(), 0.01)
	ring := ring_px()
	inset := (ring + max(1, math.round(k))) / k
	t := thumb_of(app, e, cell * k)
	if t != nil && t.state == .Ready {
		// (width and height said too: thumb_picture sizes a box whose width is not said, and the place went with it)
		ui.next({fixed_x = inset, fixed_y = inset, fixed_w = cell - 2 * inset, fixed_h = side - 2 * inset, width = ui.px(cell - 2 * inset), height = ui.px(side - 2 * inset)})
		_ = ui.thumb_picture(fmt.tprintf("###t%d", e.id), t, max(radius - inset, 0))
	} else {
		ui.next({fixed_x = inset, fixed_y = inset, fixed_w = cell - 2 * inset, fixed_h = side - 2 * inset, font = ui.lucide_icons(), font_size = cell * 0.35, text_align = .Center})
		if ui.tags("weak") { ui.label(fmt.tprintf("%s###i%d", lucide.IMAGE, e.id)) }
	}
	if i == app.index {
		r := ui.frame_new(Ring)
		r^ = {color = ui.color("accent"), width = ring, radius = radius * k}
		ui.next({fixed_x = 0, fixed_y = 0, fixed_w = cell, fixed_h = side, width = ui.px(cell), height = ui.px(side)})
		_ = ui.custom(fmt.tprintf("###ring%d", e.id), ring_draw, r)
	}
}

// The frame's width around the picture shown, in the screen's pixels.
ring_px :: proc() -> f32 { return max(2, math.round(2 * ui.scale())) }

// A frame around the picture shown.
Ring :: struct {
	color:  ui.Color,
	width:  f32,
	radius: f32,
}

ring_draw :: proc(b: ^ui.Box, user: rawptr, dc: ^draw.Context) {
	r := (^Ring)(user)
	draw.rect(dc, b.rect, r.color, r.radius, border = r.width)
}
