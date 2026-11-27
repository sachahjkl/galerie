package galerie

// The edit panel (A): the colour adjustments and the filters of the picture shown, as sliders, a panel of the views
// beside the details; and the dialogs of a size: Resize and Canvas size. Each change is the recipe's
// (src/md/features/develop.md): previewed on a worker, one undo a gesture.

import "core:fmt"
import "core:math"
import i18n "gt:i18n"
import image "gt:image"
import lucide "gt:lucide"
import "gt:ui"
import develop "develop"

ADJUST_VIEW :: "adjust"
// The sliders' labels' column, in ems: the rest of the row is the slider's and its value's.
ADJUST_LABEL_EM :: 6.8
RESIZE_VIEW :: "resize"
CANVAS_VIEW :: "canvas"

// The resize and canvas dialogs' fields, set when they open.
Size_Form :: struct {
	size:      [2]int,
	keep:      bool,    // the ratio kept
	ratio:     f32,     // width over height when it opened
	filter:    int,     // image.Filter
	anchor:    int,     // 0 .. 8, the old picture's place in the canvas, by thirds
	fill:      int,     // the canvas's colour: transparent, black, white
}

adjust_register :: proc(app: ^App) {
	ui.view_register(&app.views, ADJUST_VIEW, adjust_view, {title = i18n.later("Adjust"), icon = lucide.SLIDERS_HORIZONTAL, home = .Panel, home_place = {edge = .Left}, extent_em = PANEL_EM, min_width_em = 14})
	ui.view_register(&app.views, RESIZE_VIEW, resize_view, {title = i18n.later("Resize"), icon = lucide.SCALING, width_em = 24})
	ui.view_register(&app.views, CANVAS_VIEW, canvas_view, {title = i18n.later("Canvas size"), icon = lucide.FRAME, width_em = 24})
}

adjust_shown :: proc(app: ^App) -> bool { return ui.view_is_open(&app.views, ADJUST_VIEW) }

adjust_toggle :: proc(app: ^App) {
	if adjust_shown(app) { ui.view_close(&app.views, ADJUST_VIEW) } else { ui.view_open(&app.views, ADJUST_VIEW, app) }
}

@(private = "file")
adjust_view :: proc(v: ^ui.View, app: ^App) {
	em := ui.font_size()
	ui.next({width = ui.fill(), height = ui.fill(), axis = .Y})
	scroll := ui.build_box({.Clip, .View_Scroll_Y, .View_Clamp_Y, .Allow_Overflow_Y, .Scrollbar_Left}, "###adjust_scroll")
	if ui.parent(scroll) {
		ui.next({width = ui.fill(), height = ui.children_sum()})
		if ui.row() {
			ui.space(ui.SPACE_3)
			ui.next({width = ui.fill(), height = ui.children_sum(), axis = .Y})
			if ui.column() { adjust_body(app, em) }
			ui.space(ui.SPACE_3)
		}
	}
}

@(private = "file")
adjust_body :: proc(app: ^App, em: f32) {
	path := current_path(app)
	s := slot_of(app, path)
	if s == nil || s.state != .Ready {
		ui.space(ui.SPACE_3)
		if ui.tags("weak") { ui.label(fmt.tprintf("%s###adjust_none", i18n.tr("Open a picture to edit it."))) }
		return
	}
	r := recipe_of(app, path)
	before := r
	control := ""   // the control changed in this build: a drag of one is one undo
	a := &r.adjust
	if a.gamma == 0 { a.gamma = 1 }
	if a.white == 0 { a.white = 1 }
	heading(i18n.tr("Light"), "light")
	slide(&control, i18n.tr("Exposure"), "exposure", &a.exposure, -3, 3, 0, "%+.2f EV")
	slide(&control, i18n.tr("Brightness"), "brightness", &a.brightness, -1, 1, 0, "%+.2f")
	slide(&control, i18n.tr("Contrast"), "contrast", &a.contrast, -1, 1, 0, "%+.2f")
	slide(&control, i18n.tr("Gamma"), "gamma", &a.gamma, 0.2, 3, 1, "%.2f")
	heading(i18n.tr("Levels"), "levels")
	slide(&control, i18n.tr("Black"), "black", &a.black, 0, 0.9, 0, "%.2f")
	slide(&control, i18n.tr("White"), "white", &a.white, 0.1, 1, 1, "%.2f")
	toggle(&control, i18n.tr("Auto levels"), "auto", &r, .Auto_Levels)
	heading(i18n.tr("Colour"), "colour")
	slide(&control, i18n.tr("Saturation"), "saturation", &a.saturation, -1, 1, 0, "%+.2f")
	slide(&control, i18n.tr("Hue"), "hue", &a.hue, -0.5, 0.5, 0, "%+.2f")
	toggle(&control, i18n.tr("Grayscale"), "gray", &r, .Grayscale)
	toggle(&control, i18n.tr("Invert"), "invert", &r, .Invert)
	heading(i18n.tr("Detail"), "detail")
	slide(&control, i18n.tr("Sharpen"), "sharpen", &r.sharpen, 0, 2, 0, "%.2f")
	slide(&control, i18n.tr("Blur"), "blur", &r.blur, 0, 30, 0, "%.1f px")
	slide(&control, i18n.tr("Noise"), "denoise", &r.denoise, 0, 1, 0, "%.2f")
	// (gamma 1 and white 1 are none: kept as zero, so that an untouched recipe stays none)
	if a.gamma == 1 { a.gamma = 0 }
	if a.white == 1 { a.white = 0 }
	if r != before { recipe_set(app, path, r, control) }
	ui.space(ui.SPACE_3)
	// (one under the other, as wide as the panel: their words never wrap in a narrow panel)
	ui.next({width = ui.fill()})
	if ui.button("adjust_save", i18n.tr("Save a copy…"), icon = lucide.SAVE, o = {intent = .Primary, icon_font = ui.lucide_icons()}).clicked { action_run(app, .Save_As) }
	ui.space(ui.SPACE_1)
	ui.next({width = ui.fill()})
	if ui.button("adjust_revert", i18n.tr("Revert"), icon = lucide.ROTATE_CCW, o = {disabled = develop.is_none(before), icon_font = ui.lucide_icons()}).clicked { recipe_set(app, path, {}) }
	ui.space(ui.SPACE_3)
}

@(private = "file")
heading :: proc(text, id: string) {
	ui.space(ui.SPACE_3)
	if ui.tags("weak") {
		ui.next({width = ui.fill(), font_size = ui.font_size() * 0.8})
		ui.label(fmt.tprintf("%s###adjust_h_%s", text, id))
	}
	ui.space(ui.SPACE_1)
}

// A slider of the panel: its label, its value, a double click puts back `none`. The control changed last is noted so
// that a drag is one undo.
@(private = "file")
slide :: proc(control: ^string, label, id: string, v: ^f32, lo, hi, none: f32, format: string) {
	if ui.dense_row(label, fmt.tprintf("adjust_row_%s", id), ui.font_size() * ADJUST_LABEL_EM) {
		ui.next({width = ui.fill()})
		if ui.slider(fmt.tprintf("###adjust_%s", id), v, lo, hi, 0, format, none) { control^ = id }
	}
}

@(private = "file")
toggle :: proc(control: ^string, label, id: string, r: ^develop.Recipe, t: develop.Toggle) {
	on := t in r.toggles
	if ui.checkbox(fmt.tprintf("adjust_%s", id), label, &on) {
		if on { r.toggles += {t} } else { r.toggles -= {t} }
		control^ = ""
	}
}

////////////////////////////////
// Resize and canvas size

// The picture's size before the recipe's resize and canvas: what the dialogs start from.
@(private = "file")
size_before :: proc(app: ^App) -> (size: [2]int, ok: bool) {
	s := slot_of(app, current_path(app))
	if s == nil || s.state != .Ready { return }
	r := recipe_of(app, s.path)
	r.quarters += s.turn
	r.size, r.canvas = {}, {}
	return develop.size_of(r, s.picture.source.x, s.picture.source.y), true
}

resize_open :: proc(app: ^App) {
	size, ok := size_before(app)
	if !ok { return }
	r := recipe_of(app, current_path(app))
	f := &app.size_form
	f^ = {size = r.size.x > 0 ? r.size : size, keep = true, ratio = f32(size.x) / f32(max(size.y, 1)), filter = int(r.resample)}
	ui.view_open(&app.views, RESIZE_VIEW, app)
}

canvas_open :: proc(app: ^App) {
	s := slot_of(app, current_path(app))
	if s == nil || s.state != .Ready { return }
	r := recipe_of(app, s.path)
	full := r
	full.quarters += s.turn
	full.canvas = {}
	size := develop.size_of(full, s.picture.source.x, s.picture.source.y)
	f := &app.size_form
	f^ = {size = r.canvas.x > 0 ? r.canvas : size, anchor = (r.anchor.y + 1) * 3 + (r.anchor.x + 1)}
	if r.fill == {0, 0, 0, 255} { f.fill = 1 } else if r.fill == {255, 255, 255, 255} { f.fill = 2 }
	ui.view_open(&app.views, CANVAS_VIEW, app)
}

@(private = "file")
resize_view :: proc(v: ^ui.View, app: ^App) {
	f := &app.size_form
	if ui.dialog_body("resize_body") {
		before := f.size
		if ui.form_row(i18n.tr("Width")) { _ = ui.drag_number("###resize_w", &f.size.x, 1, 65535) }
		if ui.form_row(i18n.tr("Height")) { _ = ui.drag_number("###resize_h", &f.size.y, 1, 65535) }
		if f.keep && f.size != before {
			if f.size.x != before.x { f.size.y = max(1, int(math.round(f32(f.size.x) / f.ratio))) } else { f.size.x = max(1, int(math.round(f32(f.size.y) * f.ratio))) }
		}
		_ = ui.checkbox("resize_keep", i18n.tr("Keep the ratio"), &f.keep)
		if ui.form_row(i18n.tr("Resampling")) {
			words := [?]string{i18n.tr("Sharp (Lanczos)"), i18n.tr("Smooth (bilinear)"), i18n.tr("Average (box)")}
			_ = ui.dropdown("###resize_filter", words[:], &f.filter)
		}
		if ui.form_row(i18n.tr("Quick")) {
			for pct in ([?]int{25, 50, 200}) {
				if ui.button(fmt.tprintf("resize_%d", pct), fmt.tprintf("%d %%", pct)).clicked {
					base, _ := size_before(app)
					f.size = {max(1, base.x * pct / 100), max(1, base.y * pct / 100)}
				}
				ui.space(ui.CONTROL_GAP)
			}
		}
	}
	if ui.dialog_buttons("resize_buttons") {
		if ui.button("resize_cancel", i18n.tr("Cancel")).clicked { ui.view_end(v, ui.VIEW_CANCELLED) }
		if ui.button("resize_ok", i18n.tr("Resize"), o = {intent = .Primary}).clicked {
			p := current_path(app)
			r := recipe_of(app, p)
			base, _ := size_before(app)
			r.size = f.size == base ? {} : f.size
			r.resample = image.Filter(clamp(f.filter, 0, len(image.Filter) - 1))
			recipe_set(app, p, r)
			ui.view_end(v, 1)
		}
	}
}

@(private = "file")
canvas_view :: proc(v: ^ui.View, app: ^App) {
	f := &app.size_form
	if ui.dialog_body("canvas_body") {
		if ui.form_row(i18n.tr("Width")) { _ = ui.drag_number("###canvas_w", &f.size.x, 1, 65535) }
		if ui.form_row(i18n.tr("Height")) { _ = ui.drag_number("###canvas_h", &f.size.y, 1, 65535) }
		if ui.form_row(i18n.tr("Picture at")) {
			// (a grid of three by three: where the picture sits in the new canvas)
			ui.next({width = ui.children_sum(), height = ui.children_sum(), axis = .Y})
			if ui.column() {
				for row in 0 ..< 3 {
					ui.next({width = ui.children_sum(), height = ui.children_sum()})
					if ui.row() {
						for col in 0 ..< 3 {
							k := row * 3 + col
							_ = ui.radio(fmt.tprintf("canvas_at%d", k), "", &f.anchor, k)
						}
					}
				}
			}
		}
		if ui.form_row(i18n.tr("Added space")) {
			words := [?]string{i18n.tr("Transparent"), i18n.tr("Black"), i18n.tr("White")}
			_ = ui.dropdown("###canvas_fill", words[:], &f.fill)
		}
	}
	if ui.dialog_buttons("canvas_buttons") {
		if ui.button("canvas_cancel", i18n.tr("Cancel")).clicked { ui.view_end(v, ui.VIEW_CANCELLED) }
		if ui.button("canvas_ok", i18n.tr("Set the canvas"), o = {intent = .Primary}).clicked {
			p := current_path(app)
			r := recipe_of(app, p)
			r.canvas = f.size
			r.anchor = {f.anchor % 3 - 1, f.anchor / 3 - 1}
			fills := [3]image.Color{{0, 0, 0, 0}, {0, 0, 0, 255}, {255, 255, 255, 255}}
			r.fill = fills[clamp(f.fill, 0, 2)]
			recipe_set(app, p, r)
			ui.view_end(v, 1)
		}
	}
}
