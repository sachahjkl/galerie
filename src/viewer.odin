package galerie

// The picture shown, as large as the window lets it be (src/md/features/viewer.md). The toolkit's ui.preview gives the
// gestures (the wheel zooms at the pointer, a drag moves, a double click goes from fitted to one to one); galerie draws
// the picture into the place it gives: turned as the view says, on squares where it is transparent, its pixels sharp
// once they are large. A frame draws one texture: nothing in it depends on the picture's size or the folder's.

import "core:fmt"
import "core:math"
import "core:path/filepath"
import "gt:draw"
import i18n "gt:i18n"
import lucide "gt:lucide"
import "gt:platform"
import "gt:render"
import "gt:ui"
import develop "develop"
import picture "picture"

// From this many screen pixels per pixel of the picture, its pixels are drawn as squares (a pixel peeper's view).
PIXELATED_FROM :: 3.0
// The most the zoom goes, in screen pixels per pixel of the picture.
ZOOM_MOST :: 64.0
// The squares under a transparent picture, in logical pixels.
CHECKER_PX :: 8.0
// What a notch of the wheel with Shift pans, in logical pixels.
PAN_WHEEL_PX :: 80.0
// How long "Opening…" waits before it shows: a picture read ahead comes before it.
OPENING_SHOWN_MS :: 150

// Where the picture lay in the last frame, and what the pointer is on.
Shown :: struct {
	path:     string,      // the picture (the slot's path, not owned)
	lo, hi:   [2]f32,      // its place on the screen, in the screen's pixels, as the view shows it (turned)
	view:     [2]f32,      // the preview's box, in the screen's pixels (the zoom keys' fit and fill)
	on:       bool,        // the pointer is on it
	at:       [2]int,      // the pixel under the pointer, in the picture's own pixels (as its file says it is turned)
	color:    [4]u8,
	since:    f64,         // ui clock, ms: when the picture shown was asked (for "Opening…")
}

@(private = "file")
Picture_Draw :: struct {
	texture:  render.Texture,
	checker:  render.Texture,
	quarters: int,
	size:     [2]f32,   // the texture's pixels
	opaque:   bool,
	filters:  [5]draw.Filter,
	filter_n: int,
}

viewer_build :: proc(app: ^App, em: f32, full: bool) {
	path := current_path(app)
	s := slot_of(app, path)
	if app.shown.path != path { app.shown = {path = path, since = ui.now_ms()} }
	ui.next({width = ui.fill(), height = ui.fill(), bg = backdrop_color(app), axis = .Y})
	stage := ui.build_box({.Draw_Background, .Clip}, "###stage")
	if ui.parent(stage) { stage_build(app, s, path, full) }
}

@(private = "file")
stage_build :: proc(app: ^App, s: ^Slot, path: string, full: bool) {
	switch {
	case s == nil || s.state == .Asked:
		wait := ui.now_ms() - app.shown.since
		if path != "" && wait < OPENING_SHOWN_MS { ui.wake_within(&app.main.state, int(OPENING_SHOWN_MS - wait) + 1) }
		ui.next({width = ui.fill(), height = ui.fill(), text_align = .Center})
		if ui.tags("weak") {
			words := path != "" && wait >= OPENING_SHOWN_MS ? fmt.tprintf(i18n.tr("Opening %s…"), filepath.base(path)) : ""
			ui.label(fmt.tprintf("%s###opening", words))
		}
	case s.state == .Failed:
		e := ui.Empty_State{icon = lucide.IMAGE_OFF, title = fmt.tprintf(i18n.tr("%s cannot be shown"), filepath.base(path)), note = failure_words(s.failure)}
		ui.next({width = ui.fill(), height = ui.fill()})
		_ = ui.empty_state("###failed", e)
	case:
		picture_build(app, s, full)
	}
}

@(private = "file")
picture_build :: proc(app: ^App, s: ^Slot, full: bool) {
	tex := slot_texture(app, s)
	p := &s.picture
	q := ((s.turn % 4) + 4) % 4
	content := [2]f32{f32(p.source.x), f32(p.source.y)}
	if q % 2 == 1 { content = {content.y, content.x} }
	d := ui.frame_new(Picture_Draw)
	d^ = {texture = tex, checker = app.checker, quarters = q, size = {f32(p.size.x), f32(p.size.y)}, opaque = p.opaque}
	// (with edits: geometry, auto levels and spatial filters run on the develop worker; pointwise colours and the tone
	// table run on the graphics card through draw.push_effects. The crop's frame is in shares of the picture before its
	// crop and its canvas: a canvas shown would shift it)
	r := recipe_of(app, s.path)
	if app.edit.crop.on { r.crop, r.canvas = {}, {} }
	edited := !develop.is_none(r)
	cpu_r, gpu_r := develop.split_gpu(r)
	if !develop.is_none(cpu_r) {
		if etex, econtent, esize, ok := edit_texture(app, s, cpu_r); ok {
			d^ = {texture = etex, checker = app.checker, size = esize, opaque = false}
			content = econtent
		}
	}
	if !develop.is_none(gpu_r) { d.filter_n = edit_gpu_filters(app, gpu_r, d.filters[:]) }
	// (the crop's bar above the picture, not over it: over it, it covered the frame's top edge and its handles)
	if app.edit.crop.on { crop_bar(app) }
	ui.next({width = ui.fill(), height = ui.fill()})
	area := ui.build_box({}, "###picture_area")
	if ui.parent(area) { picture_area(app, s, d, content, edited, q, full) }
}

// The picture in its area, and what is over it: the crop's frame, the drag of its file, its menu.
@(private = "file")
picture_area :: proc(app: ^App, s: ^Slot, d: ^Picture_Draw, content: [2]f32, edited: bool, q: int, full: bool) {
	ui.next({width = ui.fill(), height = ui.fill()})
	res := ui.preview("###picture", &app.preview, content, picture_draw, d, {buttons = !full && !app.slideshow && !app.edit.crop.on, no_keys = true, zoom_max = ZOOM_MOST, shift_wheel_free = true})
	// (Shift and the wheel pan across, as in every editor; the folder is the arrows' and the strip's)
	if res.box != nil && ui.pointer_on(res.box) {
		if w, _ := ui.wheel_free(); w != {} {
			along := w.y != 0 ? w.y : w.x
			app.preview.pan.x -= along * PAN_WHEEL_PX * ui.scale()
			ui.wake_within(&app.main.state, 1)
		}
	}
	where_it_lies(app, res, content)
	if app.edit.crop.on {
		crop_build(app, res)
	} else {
		drag_out_over_picture(app, s.path)
	}
	if edited { app.shown.on = false } else { pointer_pixel(app, s, q) }
	// (a right press on the picture: its menu)
	if res.box != nil && !app.edit.crop.on && ui.context_take(res.box) { picture_menu_open(app) }
	if wait := slot_animate(app, s, app.playing); wait > 0 { ui.wake_within(&app.main.state, int(wait)) }
}

// Where the preview puts the picture, as its draw will (from the box as the last frame laid it out).
@(private = "file")
where_it_lies :: proc(app: ^App, res: ui.Preview_Result, content: [2]f32) {
	if res.box == nil { return }
	r := res.box.rect
	view := r.max - r.min
	shown := content * ui.preview_fit(content, view, false) * app.preview.zoom
	pan := ui.preview_pan_clamp(app.preview.pan, shown, view)
	c := (r.min + r.max) * 0.5 + pan
	app.shown.lo, app.shown.hi = c - shown * 0.5, c + shown * 0.5
	app.shown.view = view
	app.shown.on = ui.pointer_on(res.box)
}

// The pixel under the pointer, in the picture's own pixels, and its colour (the frame shown).
@(private = "file")
pointer_pixel :: proc(app: ^App, s: ^Slot, q: int) {
	sh := &app.shown
	m := ui.mouse_pos()
	size := sh.hi - sh.lo
	if !sh.on || size.x <= 0 || size.y <= 0 { sh.on = false; return }
	u := (m - sh.lo) / size
	if u.x < 0 || u.y < 0 || u.x >= 1 || u.y >= 1 { sh.on = false; return }
	// (the view's turn undone: where that point is in the texture, which holds the picture as its file is turned)
	t: [2]f32
	switch q {
	case 0: t = u
	case 1: t = {u.y, 1 - u.x}
	case 2: t = {1 - u.x, 1 - u.y}
	case 3: t = {1 - u.y, u.x}
	}
	p := &s.picture
	sh.at = {min(int(t.x * f32(p.source.x)), p.source.x - 1), min(int(t.y * f32(p.source.y)), p.source.y - 1)}
	x, y := min(int(t.x * f32(p.size.x)), p.size.x - 1), min(int(t.y * f32(p.size.y)), p.size.y - 1)
	o := (y * p.size.x + x) * 4
	px := p.frames[s.frame].pixels
	if o + 3 < len(px) { sh.color = {px[o], px[o + 1], px[o + 2], px[o + 3]} }
}

// (the draw: the preview gives where the whole picture lies, as the view shows it)
@(private = "file")
picture_draw :: proc(dc: ^draw.Context, dst: ui.Rect, user: rawptr) {
	d := (^Picture_Draw)(user)
	if d.texture == 0 { return }
	c := (dst.min + dst.max) * 0.5
	half := (dst.max - dst.min) * 0.5
	// (turned: the texture is drawn upright into the rectangle the turn brings onto dst, under a turn about its centre)
	if d.quarters % 2 == 1 { half = {half.y, half.x} }
	rect := ui.Rect{c - half, c + half}
	if d.quarters != 0 {
		a := f32(d.quarters) * math.PI / 2
		cs, sn := math.cos(a), math.sin(a)
		m := draw.Affine{a = cs, b = sn, c = -sn, d = cs}
		m.e = c.x - (m.a * c.x + m.c * c.y)
		m.f = c.y - (m.b * c.x + m.d * c.y)
		draw.push_transform(dc, m)
	}
	defer if d.quarters != 0 { draw.pop_transform(dc) }
	if !d.opaque && d.checker != 0 {
		before := draw.set_image_filter(dc, .Nearest)
		draw.image_tiled(dc, d.checker, rect, {rect.min, rect.min + 2 * CHECKER_PX * ui.scale()})
		_ = draw.set_image_filter(dc, before)
	}
	// (large pixels: squares, as an editor shows them; smaller: smooth, its mips when it is reduced)
	// (GPU colour filters wrap only the picture texture, never the transparency checkerboard behind it)
	k := (rect.max.x - rect.min.x) / max(d.size.x, 1)
	if d.filter_n > 0 { draw.push_effects(dc, rect, {alpha = 1, filters = d.filters[:d.filter_n]}) }
	before := draw.set_image_filter(dc, k >= PIXELATED_FROM ? .Pixelated : .Smooth)
	draw.image(dc, d.texture, rect)
	_ = draw.set_image_filter(dc, before)
	if d.filter_n > 0 { draw.pop_layer(dc) }
}

// The colour behind the picture.
backdrop_color :: proc(app: ^App) -> Maybe(ui.Color) {
	switch app.settings.backdrop {
	case .Theme: return ui.color("background")
	case .Black: return ui.Color{0, 0, 0, 1}
	case .Grey:  return ui.Color{0.18, 0.18, 0.18, 1}
	case .White: return ui.Color{1, 1, 1, 1}
	}
	return nil
}

failure_words :: proc(f: Load_Failure) -> string {
	switch f {
	case .None:    return ""
	case .File:    return i18n.tr("The file cannot be read.")
	case .Format:  return i18n.tr("It is not a picture Galerie reads.")
	case .Damaged: return i18n.tr("It is damaged, or its kind of picture is one Galerie does not read yet.")
	}
	return ""
}

////////////////////////////////
// The zoom's steps: fitted, filling the window, one to one

// The picture shown, its zoom set so that one of its pixels is one pixel of the screen.
zoom_actual :: proc(app: ^App) {
	content, view, ok := zoom_sizes(app)
	if !ok { return }
	// (the boxes are in the screen's pixels, as the toolkit's 1:1: dividing by the scale showed half the pixels at 200 %)
	fit := ui.preview_fit(content, view, false)
	ui.preview_zoom_to(&app.preview, 1 / fit, 0, 1e9, {})
}

// The picture as large as it fills the window, cut at its sides.
zoom_fill :: proc(app: ^App) {
	content, view, ok := zoom_sizes(app)
	if !ok { return }
	fit := ui.preview_fit(content, view, false)
	fill := max(view.x / content.x, view.y / content.y)
	ui.preview_zoom_to(&app.preview, fill / fit, 0, 1e9, {})
}

zoom_by :: proc(app: ^App, factor: f32) {
	ui.preview_zoom_to(&app.preview, app.preview.zoom * factor, ui.PREVIEW_ZOOM_MIN, 1e9, {})
}

@(private = "file")
zoom_sizes :: proc(app: ^App) -> (content, view: [2]f32, ok: bool) {
	s := slot_of(app, current_path(app))
	if s == nil || s.state != .Ready { return }
	p := s.picture
	content = {f32(p.source.x), f32(p.source.y)}
	if ((s.turn % 4) + 4) % 2 == 1 { content = {content.y, content.x} }
	view = app.shown.view
	return content, view, view.x > 0 && view.y > 0 && content.x > 0 && content.y > 0
}

////////////////////////////////
// The slideshow

// The window full screen, a picture after another at the settings' pace; any key but the arrows ends it.
slideshow_toggle :: proc(app: ^App) {
	app.slideshow = !app.slideshow
	win := app.main.win
	if app.slideshow {
		app.mode = .Picture
		app.full_before = platform.is_fullscreen(win)
		if !app.full_before && !app.headless { platform.set_fullscreen(win, true) }
		app.slide_due = ui.now_ms() + app.settings.slide_ms
		ui.announce(&app.announcer, .Info, i18n.tr("Slideshow: Esc ends it"), in_window = true)
	} else if !app.full_before && !app.headless {
		platform.set_fullscreen(win, false)
	}
}

// At each build: the next picture when its time came (a picture not decoded yet is waited for).
slideshow_follow :: proc(app: ^App) {
	if !app.slideshow { return }
	now := ui.now_ms()
	if now >= app.slide_due {
		s := slot_of(app, current_path(app))
		if s != nil && s.state == .Asked { ui.wake_within(&app.main.state, 50); return }
		if !step(app, 1) { slideshow_toggle(app); return }
	}
	ui.wake_within(&app.main.state, int(app.slide_due - now) + 1)
}

// Whether the window is full screen (the chrome goes).
is_full :: proc(app: ^App) -> bool { return app.slideshow || platform.is_fullscreen(app.main.win) }

// The picture's place in the window, for a test: its centre on the screen, in the screen's pixels.
picture_centre :: proc(app: ^App) -> [2]f32 { return (app.shown.lo + app.shown.hi) * 0.5 }

// The format's name, for the panel and the status bar.
format_name :: proc(f: picture.Format) -> string { return picture.FORMAT_NAMES[f] }
