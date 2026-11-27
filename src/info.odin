package galerie

// The details of the picture shown, in a panel docked at the window's right (a view of the toolkit: the person floats
// it, docks it elsewhere or opens it in a window of its own, and the views remember where): the file, its pixels, what
// the camera wrote, the histogram, and the colour under the pointer (src/md/features/details.md). Everything here was
// read by the loader: the panel reads no file.

import "core:fmt"
import "core:math"
import "core:path/filepath"
import "core:strings"
import "core:time"
import "gt:draw"
import i18n "gt:i18n"
import lucide "gt:lucide"
import "gt:timefmt"
import "gt:ui"
import exif "gt:exif"

INFO_VIEW :: "info"
// The panels' width, in ems. The edit panel is at the left, the details at the right: each alone in its zone, no row
// of tabs (two tabs in one zone of 19 ems scrolled, one cut to its outline; wider, the zone's moves took the room).
PANEL_EM :: 19

info_register :: proc(app: ^App) {
	ui.view_register(&app.views, INFO_VIEW, info_view, {title = i18n.later("Details"), icon = lucide.INFO, home = .Panel, home_place = {edge = .Right}, extent_em = PANEL_EM, min_width_em = 13})
	// (open at the first start; then as the person left it)
	_ = ui.view_restore(&app.views, INFO_VIEW, app, first_start_open = true)
}

info_shown :: proc(app: ^App) -> bool { return ui.view_is_open(&app.views, INFO_VIEW) }

info_toggle :: proc(app: ^App) {
	if info_shown(app) {
		ui.view_close(&app.views, INFO_VIEW)
	} else {
		ui.view_open(&app.views, INFO_VIEW, app)
	}
}

@(private = "file")
info_view :: proc(v: ^ui.View, app: ^App) {
	em := ui.font_size()
	ui.next({width = ui.fill(), height = ui.fill(), axis = .Y})
	scroll := ui.build_box({.Clip, .View_Scroll_Y, .View_Clamp_Y, .Allow_Overflow_Y, .Scrollbar_Left}, "###info_scroll")
	if ui.parent(scroll) {
		ui.next({width = ui.fill(), height = ui.children_sum()})
		if ui.row() {
			ui.space(ui.SPACE_3)
			ui.next({width = ui.fill(), height = ui.children_sum(), axis = .Y})
			if ui.column() { info_body(app, em) }
			ui.space(ui.SPACE_3)
		}
	}
}

@(private = "file")
info_body :: proc(app: ^App, em: f32) {
	path := current_path(app)
	s := slot_of(app, path)
	// (nothing shown: one weak line, so that the panel does not look broken; the body says what to do)
	if path == "" {
		ui.space(ui.SPACE_3)
		if ui.tags("weak") { ui.label(fmt.tprintf("%s###info_none", i18n.tr("No picture is open."))) }
		return
	}
	heading(i18n.tr("File"), em)
	field(i18n.tr("Name"), filepath.base(path), "name")
	// (its name: the whole path is a key away, Ctrl+Shift+C)
	field(i18n.tr("Folder"), filepath.base(filepath.dir(path)), "folder")
	if app.index >= 0 && app.index < len(app.folder.entries) {
		e := app.folder.entries[app.index]
		field(i18n.tr("Size"), timefmt.size(e.size), "size")
		field(i18n.tr("Changed"), timefmt.moment(f64(e.modified), f64(time.to_unix_nanoseconds(time.now())) / 1e6, timefmt.local_offset_minutes()), "changed")
	}
	if s == nil || s.state != .Ready { return }
	p := &s.picture
	field(i18n.tr("Kind"), format_name(p.format), "kind")
	field(i18n.tr("Pixels"), fmt.tprintf("%d × %d (%.1f MP)", p.source.x, p.source.y, f64(p.source.x * p.source.y) / 1e6), "pixels")
	if p.size != p.source { field(i18n.tr("Shown at"), fmt.tprintf("%d × %d", p.size.x, p.size.y), "reduced") }
	if len(p.frames) > 1 {
		total := 0
		for f in p.frames { total += f.delay_ms }
		field(i18n.tr("Animation"), fmt.tprintf(i18n.tr("%d frames, %.1f s"), len(p.frames), f64(total) / 1000), "frames")
	}
	if !p.opaque { field(i18n.tr("Transparency"), i18n.tr("yes"), "alpha") }
	camera(p.meta, em)
	heading(i18n.tr("Histogram"), em)
	h := ui.frame_new(Histogram_Draw)
	h^ = {counts = &p.histogram.counts, most = p.histogram.most}
	ui.next({width = ui.fill(), height = ui.px(math.round(em * 6)), radius = em * 0.3, bg = ui.color("well")})
	hb := ui.custom("###histogram", histogram_draw, h, {.Draw_Background})
	ui.a11y_default(hb, {role = .Image, name = i18n.tr("Histogram")})
	pixel_field(app, em)
}

// What the camera wrote: shown only when there is some.
@(private = "file")
camera :: proc(m: exif.Info, em: f32) {
	if !m.found { return }
	words := make([dynamic]string, context.temp_allocator)
	if e := exif.exposure_words(m.exposure); e != "" { append(&words, e) }
	if m.f_number > 0 { append(&words, fmt.tprintf("f/%.3g", m.f_number)) }
	if m.iso > 0 { append(&words, fmt.tprintf("ISO %d", m.iso)) }
	if m.focal > 0 {
		f := fmt.tprintf("%.4g mm", m.focal)
		if m.focal_35 > 0 && f64(m.focal_35) != m.focal { f = fmt.tprintf(i18n.tr("%s (%d mm in 35 mm)"), f, m.focal_35) }
		append(&words, f)
	}
	if m.bias != 0 { append(&words, fmt.tprintf("%+.2g EV", m.bias)) }
	device := strings.trim_space(strings.concatenate({m.make, " ", m.model}, context.temp_allocator))
	// (many cameras repeat their make in their model: "Canon Canon EOS R6")
	if m.make != "" && strings.has_prefix(m.model, m.make) { device = m.model }
	if device == "" && len(words) == 0 && m.taken == "" && !m.gps && m.artist == "" && m.copyright == "" { return }
	heading(i18n.tr("Camera"), em)
	if device != "" { field(i18n.tr("Camera"), device, "device") }
	if m.lens != "" { field(i18n.tr("Lens"), m.lens, "lens") }
	if len(words) > 0 { field(i18n.tr("Exposure"), strings.join(words[:], " · ", context.temp_allocator), "exposure") }
	if m.flash >= 0 { field(i18n.tr("Flash"), m.flash & 1 != 0 ? i18n.tr("fired") : i18n.tr("did not fire"), "flash") }
	if m.taken != "" { field(i18n.tr("Taken"), taken_words(m.taken), "taken") }
	if m.software != "" { field(i18n.tr("Software"), m.software, "software") }
	if m.artist != "" { field(i18n.tr("Author"), m.artist, "artist") }
	if m.copyright != "" { field(i18n.tr("Copyright"), m.copyright, "copyright") }
	if m.description != "" { field(i18n.tr("Description"), m.description, "description") }
	if m.gps {
		field(i18n.tr("Place"), place_words(m.latitude, m.longitude), "place")
		if m.altitude != 0 { field(i18n.tr("Altitude"), fmt.tprintf("%.0f m", m.altitude), "altitude") }
	}
}

// "2026:05:01 18:30:00" as "2026-05-01 18:30".
@(private = "file")
taken_words :: proc(s: string) -> string {
	if len(s) < 16 { return s }
	return fmt.tprintf("%s-%s-%s %s", s[0:4], s[5:7], s[8:10], s[11:16])
}

// Degrees as a map reads them: 48.858222° N, 2.294500° E.
place_words :: proc(lat, lon: f64) -> string {
	return fmt.tprintf("%.6f° %s, %.6f° %s", abs(lat), lat < 0 ? "S" : "N", abs(lon), lon < 0 ? "W" : "E")
}

// The colour under the pointer: its square, its value, where it is.
@(private = "file")
pixel_field :: proc(app: ^App, em: f32) {
	// (only where a pointer can be on the picture's own pixels: not over the grid or the settings, where "Point at the
	// picture" asked for what cannot be done, nor over an edited picture, whose pixels are the worker's)
	if app.settings_open || app.mode != .Picture || recipe_edited(app, current_path(app)) { return }
	heading(i18n.tr("Under the pointer"), em)
	sh := app.shown
	if !sh.on {
		if ui.tags("weak") {
			ui.next({width = ui.fill()})
			ui.label(fmt.tprintf("%s###pixel_none", i18n.tr("Point at the picture")))
		}
		return
	}
	c := sh.color
	ui.next({width = ui.fill(), height = ui.px(em * 1.8)})
	if ui.row(.Center) {
		ui.next({width = ui.px(em * 1.4), height = ui.px(em * 1.4), radius = em * 0.25, bg = ui.Color{f32(c.r) / 255, f32(c.g) / 255, f32(c.b) / 255, 1}, border = ui.color("border")})
		_ = ui.build_box({.Draw_Background, .Draw_Border}, "###swatch")
		ui.space(ui.SPACE_2)
		ui.next({width = ui.fill(), flags = {.Selectable}})
		ui.label(fmt.tprintf("#%02X%02X%02X###pixel_hex", c.r, c.g, c.b))
	}
	field(i18n.tr("Colour"), fmt.tprintf("%d, %d, %d", c.r, c.g, c.b), "pixel_rgb")
	if c.a != 255 { field(i18n.tr("Opacity"), fmt.tprintf("%d %%", int(math.round(f32(c.a) / 2.55))), "pixel_alpha") }
	field(i18n.tr("At"), fmt.tprintf("%d, %d", sh.at.x, sh.at.y), "pixel_at")
}

@(private = "file")
heading :: proc(text: string, em: f32) {
	ui.space(ui.SPACE_2)
	ui.next({width = ui.fill(), font_size = em * 0.8})
	if ui.tags("weak") { ui.label(fmt.tprintf("%s###h_%s", strings.to_upper(text, context.temp_allocator), text)) }
	ui.space(ui.SPACE_1)
}

// A line: what it is, and its value (selectable, to copy it).
@(private = "file")
field :: proc(label, value, id: string) {
	em := ui.font_size()
	ui.next({width = ui.fill(), axis = .X, height = ui.children_sum()})
	if ui.row() {
		ui.next({width = ui.px(em * 6.2)})
		if ui.tags("weak") { ui.label(fmt.tprintf("%s###l_%s", label, id)) }
		ui.next({width = ui.fill()})
		_ = ui.paragraph(fmt.tprintf("%s###v_%s", value, id))
	}
}

@(private = "file")
Histogram_Draw :: struct {
	counts: ^[4][256]u32,
	most:   u32,
}

// Red, green and blue as three translucent areas over the luma's grey one, each column a level, the height its count
// against the largest of the three colours' (a square root: the few levels a flat sky fills do not flatten the rest).
@(private = "file")
histogram_draw :: proc(b: ^ui.Box, user: rawptr, dc: ^draw.Context) {
	h := (^Histogram_Draw)(user)
	if h.most == 0 { return }
	r := b.rect
	pad := (r.max.y - r.min.y) * 0.06
	lo, hi := [2]f32{r.min.x + pad, r.min.y + pad}, [2]f32{r.max.x - pad, r.max.y - pad}
	colors := [4]draw.Color{{0.95, 0.25, 0.25, 0.45}, {0.3, 0.85, 0.35, 0.45}, {0.3, 0.45, 1, 0.45}, {0.7, 0.7, 0.7, 0.35}}
	top := math.sqrt(f32(h.most))
	w := (hi.x - lo.x) / 256
	for ch in ([4]int{3, 0, 1, 2}) {
		for level in 0 ..< 256 {
			v := math.sqrt(f32(h.counts[ch][level])) / top
			if v <= 0 { continue }
			x := lo.x + f32(level) * w
			draw.rect(dc, {{x, hi.y - min(v, 1) * (hi.y - lo.y)}, {x + w + 0.5, hi.y}}, colors[ch])
		}
	}
}
