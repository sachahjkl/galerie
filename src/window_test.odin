package galerie

// The window's frame: the title bar across the whole window above the details' panel, the strip's wheel, the frame
// around the picture shown in the strip.

import "core:fmt"
import "core:os"
import "core:testing"
import image "gt:image"
import png "gt:png"
import session "gt:testkit/session"

// The title bar spans the window, its buttons at the window's right edge, the details' panel under it.
@(test)
the_title_bar_spans_the_window_above_the_details :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	if !info_shown(app) { info_toggle(app) }
	session.wait_box(s, "info_scroll")
	session.frames(s, 3)
	w := app.main.state.window_size.x
	bar := session.get(s, "titlebar")
	close := session.get(s, "wb_close")
	panel := session.get(s, "info_scroll")
	testing.expectf(t, bar.rect.min.x <= 0.5 && bar.rect.max.x >= w - 0.5, "the title bar spans the window: %v of %v", bar.rect, w)
	testing.expectf(t, close.rect.max.x >= w - 0.5, "the close button at the window's right edge: %v of %v", close.rect, w)
	testing.expectf(t, panel.rect.min.y >= bar.rect.max.y, "the details under the title bar: %v, the bar %v", panel.rect, bar.rect)
	testing.expectf(t, panel.rect.min.x > close.rect.min.x - 2 * (close.rect.max.x - close.rect.min.x) || panel.rect.max.x >= w - 0.5, "the panel at the right edge: %v", panel.rect)
}

// A folder of `n` small pictures, for a strip longer than the window.
@(private = "file")
many :: proc(t: ^testing.T, n: int) -> string {
	dir := samples(t)
	img := image.create(64, 40, {200, 120, 40, 255}, context.temp_allocator)
	data := png.encode(img.pixels, 64, 40, allocator = context.temp_allocator)
	for i in 0 ..< n { _ = os.write_entire_file(fmt.tprintf("%s/z%03d.png", dir, i), data) }
	return dir
}

// The wheel over the strip moves the row, never the picture's zoom; a vertical wheel moves it across too.
@(test)
the_wheel_over_the_strip_scrolls_it :: proc(t: ^testing.T) {
	dir := many(t, 60)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	strip := session.wait_box(s, "strip")
	session.frames(s, 3)
	zoom := app.preview.zoom
	before := app.strip.scroll
	at := session.center(strip)
	session.wheel(s, at, {0, 3})
	session.frames(s, 3)
	testing.expectf(t, app.strip.scroll > before, "the vertical wheel moves the row across: %v then %v", before, app.strip.scroll)
	testing.expect_value(t, app.preview.zoom, zoom)
	mid := app.strip.scroll
	session.wheel(s, at, {-2, 0})
	session.frames(s, 3)
	testing.expectf(t, app.strip.scroll < mid, "the horizontal wheel moves it back: %v then %v", mid, app.strip.scroll)
	testing.expect_value(t, app.preview.zoom, zoom)
	testing.expect_value(t, app.index, 0)
}

// A thumbnail dragged past the threshold gives its file to the system's drag (headless: noted), once a press.
@(test)
a_thumbnail_drags_its_file_out :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, strip_thumbs_ready, "the strip's thumbnails are drawn")
	session.frames(s, 2)
	e := app.folder.entries[1]
	cell := session.get(s, fmt.tprintf("cell%d", e.id))
	from := session.center(cell)
	session.drag(s, from, from + {0, -120})
	testing.expect_value(t, len(app.drag_out.recorded), 1)
	if len(app.drag_out.recorded) == 1 { testing.expect_value(t, app.drag_out.recorded[0], e.path) }
}

// The frame of the picture shown is drawn over its thumbnail: its colour on all four sides, dark and light.
@(test)
the_frame_of_the_picture_shown_is_on_every_side_dark :: proc(t: ^testing.T) {
	// (dark said, never the system's: a CI runner without a desktop setting is light, a developer's desktop may be dark)
	frame_on_every_side(t, {"--pref", "appearance.mode=dark"}, {0xe0, 0xb2, 0x5a, 255}, "strip_frame_dark.png")
}

@(test)
the_frame_of_the_picture_shown_is_on_every_side_light :: proc(t: ^testing.T) {
	frame_on_every_side(t, {"--pref", "appearance.mode=light"}, {0x9a, 0x6a, 0x12, 255}, "strip_frame_light.png")
}

@(private = "file")
frame_on_every_side :: proc(t: ^testing.T, prefs: []string, accent: session.Color, shot: string) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Glass), prefs = prefs)
	session.wait_until(s, app, strip_thumbs_ready, "the strip's thumbnails are drawn")
	session.frames(s, 4)
	e := app.folder.entries[app.index]
	cell := session.get(s, fmt.tprintf("cell%d", e.id))
	img := session.capture(s)
	session.save_png(s, shot)
	r := cell.rect
	ring := int(ring_px())
	lo := [2]int{int(r.min.x + 0.5), int(r.min.y + 0.5)}
	hi := [2]int{int(r.max.x + 0.5), int(r.max.y + 0.5)}
	// (the middle half of each side, half the frame's width inside its edge)
	w4, h4 := (hi.x - lo.x) / 4, (hi.y - lo.y) / 4
	at := ring / 2
	sides := [4][2][2]int{
		{{lo.x + w4, lo.y + at}, {hi.x - w4, lo.y + at + 1}},
		{{lo.x + w4, hi.y - 1 - at}, {hi.x - w4, hi.y - at}},
		{{lo.x + at, lo.y + h4}, {lo.x + at + 1, hi.y - h4}},
		{{hi.x - 1 - at, lo.y + h4}, {hi.x - at, hi.y - h4}},
	}
	names := [4]string{"top", "bottom", "left", "right"}
	for side, i in sides {
		n := session.count_color(img, side[0], side[1], accent, 40)
		all := (side[1].x - side[0].x) * (side[1].y - side[0].y)
		testing.expectf(t, n * 10 >= all * 9, "the frame's %s side shows %d of %d pixels (cell %v)", names[i], n, all, r)
	}
}

// Every cell of the strip has its thumbnail.
strip_thumbs_ready :: proc(s: ^session.Session, app: ^App) -> bool {
	if !shown_ready(s, app) { return false }
	for e in app.folder.entries {
		th := thumb_of(app, e, 0)
		if th == nil || th.state != .Ready { return false }
	}
	return true
}
