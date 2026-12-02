package galerie

// The program's tests: the whole program, headless (no window of the system, no system dialog), on pictures the tests
// paint into their own folders (src/fixture). One interface at a time: -define:ODIN_TEST_THREADS=1 (galerietool test
// does it). Every test also checks the day-one rule: no decode ever ran on the interface's thread.

import "base:runtime"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strings"
import "core:testing"
import config "gt:config"
import debug "gt:debug"
import host "gt:host"
import image "gt:image"
import "gt:platform"
import "gt:testkit"
import session "gt:testkit/session"
import "gt:ui"
import exif "gt:exif"
import fixture "fixture"

// The program on `path`, in a session that ends with the test.
start :: proc(t: ^testing.T, path: string, size := [2]int{1000, 700}, prefs: []string = nil, loc := #caller_location) -> (s: ^session.Session, app: ^App) {
	context.allocator = runtime.heap_allocator()
	app = app_open({path = path, headless = true, size = size, pref_args = test_prefs(prefs)})
	if !testing.expect(t, app != nil, "galerie opens", loc = loc) { session.stop_test(t, "no application", loc) }
	testing.cleanup(t, proc(p: rawptr) {
		app := (^App)(p)
		// (the day-one rule, at the end of every test: the interface's thread decoded nothing)
		assert(app.loader.on_ui == 0, "a picture was decoded on the interface's thread")
		app_close(app)
	}, app)
	s = session.attach(t, {win = app.main.win, state = &app.main.state, renderer = &app.shared.r, user = app, allocator = context.allocator,
		frame = proc(user: rawptr) { host.host_frame(&(^App)(user).main) }}, loc)
	return
}

// A test's preferences: the dark appearance first, then the test's own (a later one wins). The system's mode is the
// desktop's: a CI runner without one is light, a developer's desktop may be dark, and a pixel test read either.
test_prefs :: proc(prefs: []string) -> []string {
	out := make([dynamic]string, 0, len(prefs) + 2, context.temp_allocator)
	append(&out, "--pref", "appearance.mode=dark")
	append(&out, ..prefs)
	return out[:]
}

// A folder of the samples, in the test's own folder.
samples :: proc(t: ^testing.T) -> string {
	// (in the system's form: the test folder may come with a "/" on Windows)
	dir, _ := filepath.clean(testkit.temp_folder(t, "galerie"), context.temp_allocator)
	testing.expect(t, fixture.write_samples(dir), "the samples are written")
	return dir
}

// In the system's form (its separators), as the listing names the file.
sample_path :: proc(dir: string, s: fixture.Sample) -> string {
	return fmt.tprintf("%s%s%s", dir, filepath.SEPARATOR_STRING, fixture.SAMPLE_NAMES[s])
}

// The picture shown is decoded, and its first frame drawn.
shown_ready :: proc(s: ^session.Session, app: ^App) -> bool {
	sl := slot_of(app, current_path(app))
	return sl != nil && sl.state == .Ready && sl.texture != 0 && app.index >= 0 && !app.folder.listing
}

@(private = "file")
Index :: struct { app: ^App, at: int }

@(private = "file")
shown_at :: proc(s: ^session.Session, w: Index) -> bool { return w.app.index == w.at && shown_ready(s, w.app) }

@(test)
a_picture_opens_with_its_folder :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Bubbles))
	session.wait_until(s, Index{app, int(fixture.Sample.Bubbles)}, shown_at, "the animation is shown, in its place in the folder")
	testing.expect_value(t, len(app.folder.entries), len(fixture.Sample) - (image.webp_available() ? 0 : 1))
	// (by name, the numbers as numbers: "10 Field" last)
	testing.expect_value(t, app.folder.entries[len(app.folder.entries) - 1].name, fixture.SAMPLE_NAMES[.Field])
	sl := slot_of(app, current_path(app))
	testing.expect_value(t, len(sl.picture.frames), 8)
	session.wait_text(s, "8 frames")

	// the arrows go through the folder; the camera's picture shows upright and says what the camera wrote
	session.key(s, .Left)
	session.key(s, .Left)
	session.wait_until(s, Index{app, int(fixture.Sample.Harbour)}, shown_at, "the camera's picture is shown")
	h := slot_of(app, current_path(app))
	testing.expect_value(t, h.picture.meta.orientation, 6)
	testing.expect(t, h.picture.source.x > h.picture.source.y, "the picture stored lying shows upright: wider than tall")
	session.wait_text(s, fixture.CAMERA_MODEL)
	session.wait_text(s, "1/320 s · f/5.6 · ISO 200 · 35 mm")
	session.save_png(s, "harbour.png")   // (build/session/: what the window showed)

	// before the first, the last (the settings go round by default)
	session.key(s, .Home)
	session.key(s, .Left)
	session.wait_until(s, Index{app, len(app.folder.entries) - 1}, shown_at, "the last picture after the first")
	testing.expect(t, app.loader.decodes > 0, "the loader decoded")
}

// The pictures after the one shown are decoded before they are asked: the next one is there at once.
@(test)
the_next_pictures_are_read_ahead :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the first picture is shown")
	ahead :: proc(s: ^session.Session, app: ^App) -> bool {
		for k in 1 ..= LOAD_AHEAD {
			sl := slot_of(app, app.folder.entries[app.index + k].path)
			if sl == nil || sl.state != .Ready || sl.texture == 0 && k == 1 { return false }
		}
		return true
	}
	session.wait_until(s, app, ahead, "the next pictures are decoded and the next one's texture made")
	session.key(s, .Right)
	testing.expect_value(t, app.index, 1)
	testing.expect(t, shown_ready(s, app), "the next picture is shown at the frame of its key")
}

// The wheel zooms around the pointer: the pixel under it stays under it.
@(test)
the_wheel_zooms_at_the_pointer :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	session.frames(s, 2)
	at := app.shown.lo + (app.shown.hi - app.shown.lo) * [2]f32{0.3, 0.4}
	session.move(s, at)
	session.frames(s, 2)
	testing.expect(t, app.shown.on, "the pointer is on the picture")
	before := app.shown.at
	// (the wheel away from the person: in; past the window's size, where the picture no longer stays centred)
	session.wheel(s, at, {0, -6})
	session.frames(s, 3)
	testing.expect(t, app.shown.hi.x - app.shown.lo.x > app.shown.view.x, fmt.tprintf("the picture is zoomed past the window (%v)", app.preview.zoom))
	session.move(s, at + 0.01)
	session.frames(s, 2)
	after := app.shown.at
	testing.expectf(t, abs(after.x - before.x) <= 1 && abs(after.y - before.y) <= 1, "the same pixel under the pointer: %v then %v", before, after)
	// 1 shows one pixel of the picture per pixel of the screen; 0 fits it again
	session.key(s, .N1)
	session.frames(s, 2)
	sl := slot_of(app, current_path(app))
	testing.expectf(t, abs((app.shown.hi.x - app.shown.lo.x) - f32(sl.picture.source.x)) < 1.5, "one to one: %v wide on the screen, %d pixels", app.shown.hi.x - app.shown.lo.x, sl.picture.source.x)
	session.key(s, .N0)
	session.frames(s, 2)
	testing.expect_value(t, app.preview.zoom, 1)
}

// The grid shows every picture as a card with its thumbnail; Enter shows the card's picture large.
@(test)
the_grid_shows_the_folder :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	session.key(s, .G)
	testing.expect_value(t, app.mode, Mode.Grid)
	thumbs_ready :: proc(s: ^session.Session, app: ^App) -> bool {
		for e in app.folder.entries {
			if session.find(s, fmt.tprintf("card%d", e.id)) == nil { return false }
			th := thumb_of(app, e, 0)
			if th == nil || th.state != .Ready { return false }
		}
		return true
	}
	session.wait_until(s, app, thumbs_ready, "every card has its thumbnail")
	session.save_png(s, "grid.png")
	session.key(s, .Right)
	session.key(s, .Return)
	testing.expect_value(t, app.mode, Mode.Picture)
	session.wait_until(s, Index{app, 1}, shown_at, "the card's picture is shown")
}

// Delete puts the picture in the trash (the test's own); Ctrl+Z puts it back.
@(test)
a_picture_goes_to_the_trash_and_back :: proc(t: ^testing.T) {
	dir := samples(t)
	// (the trash of the test, never the person's)
	data := testkit.temp_folder(t, "galerie-data")
	old := os.get_env("XDG_DATA_HOME", context.temp_allocator)
	_ = os.set_env("XDG_DATA_HOME", data)
	defer _ = os.set_env("XDG_DATA_HOME", old)
	path := sample_path(dir, .Dusk)
	s, app := start(t, path)
	session.wait_until(s, app, shown_ready, "the picture is shown")
	n := len(app.folder.entries)
	session.key(s, .Delete)
	Gone :: struct { app: ^App, n: int }
	session.wait_until(s, Gone{app, n - 1}, proc(s: ^session.Session, g: Gone) -> bool { return len(g.app.folder.entries) == g.n }, "the picture left the folder")
	testing.expect(t, !os.exists(path), "the file is in the trash")
	testing.expect(t, app.folder.entries[0].name != fixture.SAMPLE_NAMES[.Dusk], "the next picture is first")
	session.wait_text(s, "Ctrl+Z puts it back")
	session.key(s, .Z, {.Ctrl})
	session.wait_until(s, Gone{app, n}, proc(s: ^session.Session, g: Gone) -> bool { return len(g.app.folder.entries) == g.n && !g.app.folder.listing }, "the picture is back")
	testing.expect(t, os.exists(path), "the file is back")
	testing.expect_value(t, current_path(app), path)
}

// R turns a JPEG in its metadata: its pixels' bytes are the same; Ctrl+Z turns it back.
@(test)
a_jpeg_turns_without_touching_its_pixels :: proc(t: ^testing.T) {
	dir := samples(t)
	path := sample_path(dir, .Harbour)
	before, _ := os.read_entire_file_from_path(path, context.temp_allocator)
	s, app := start(t, path)
	session.wait_until(s, app, shown_ready, "the picture is shown")
	session.key(s, .R)
	Turned :: struct { path: string, o: int }
	turned :: proc(s: ^session.Session, w: Turned) -> bool {
		data, err := os.read_entire_file_from_path(w.path, context.temp_allocator)
		return err == nil && exif.read(data, context.temp_allocator).orientation == w.o
	}
	session.wait_until(s, Turned{path, 3}, turned, "the file says a half turn")
	// (the file holds the turn: its pixels are read again with it, and the picture shows standing)
	standing :: proc(s: ^session.Session, app: ^App) -> bool {
		sl := slot_of(app, current_path(app))
		if sl == nil || sl.state != .Ready { return false }
		w, h := sl.picture.source.x, sl.picture.source.y
		if ((sl.turn % 4) + 4) % 2 == 1 { w, h = h, w }
		return h > w
	}
	session.wait_until(s, app, proc(s: ^session.Session, app: ^App) -> bool {
		sl := slot_of(app, current_path(app))
		return sl != nil && sl.state == .Ready && sl.turn == 0 && len(app.undo) > 0 && standing(s, app)
	}, "the picture read again from the file, taller than wide")
	after, _ := os.read_entire_file_from_path(path, context.temp_allocator)
	testing.expect_value(t, len(after), len(before))
	diff := 0
	for i in 0 ..< len(after) { if after[i] != before[i] { diff += 1 } }
	testing.expect_value(t, diff, 1)   // (one byte: the orientation's)
	session.key(s, .Z, {.Ctrl})
	session.wait_until(s, Turned{path, 6}, turned, "the file says a quarter again")
	// (the view turns back at once, before the file is written: the picture read again from the file has no view turn of
	// its own. Waiting for "wider than tall" alone took the slot of before, still turned in the view)
	session.wait_until(s, app, proc(s: ^session.Session, app: ^App) -> bool {
		sl := slot_of(app, current_path(app))
		return sl != nil && sl.state == .Ready && sl.turn == 0 && !standing(s, app)
	}, "the picture read again from the file, wider than tall")
	testing.expect_value(t, slot_of(app, path).turn, 0)
}

// A folder dropped on the window opens at its first picture.
@(test)
a_dropped_folder_opens :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, "")
	session.wait_text(s, "Open a picture or a folder")
	data: platform.Drag_Data
	append(&data.files, dir)
	defer delete(data.files)
	platform.drop_inject(app.main.win, .Drop_Enter, {100, 100}, &data)
	platform.drop_inject(app.main.win, .Drop, {100, 100})
	session.wait_until(s, Index{app, 0}, shown_at, "the folder's first picture is shown")
	testing.expect_value(t, app.folder.entries[0].name, fixture.SAMPLE_NAMES[.Dusk])
}

// The order of the settings: by size, the largest first; the picture shown keeps its place.
@(test)
the_order_follows_the_settings :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	testing.expect_value(t, app.index, 0)
	pref_set_string(app, SORT_PREF, "size")
	pref_toggle(app, REVERSE_PREF, true)
	largest_first :: proc(s: ^session.Session, app: ^App) -> bool {
		if app.folder.listing { return false }
		for i in 1 ..< len(app.folder.entries) {
			if app.folder.entries[i - 1].size < app.folder.entries[i].size { return false }
		}
		return true
	}
	session.wait_until(s, app, largest_first, "the largest first")
	testing.expect_value(t, current_path(app), sample_path(dir, .Dusk))
	testing.expect_value(t, app.folder.entries[app.index].name, fixture.SAMPLE_NAMES[.Dusk])
}

// The debug panel names the folder and acts on the program.
@(test)
the_debug_panel_reads_and_acts :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	sb := strings.builder_make(context.temp_allocator)
	debug.list(&app.main.state, &sb)
	testing.expect(t, strings.contains(strings.to_string(sb), "01 Dusk.png"), "the panel names the picture")
	testing.expect_value(t, debug.press(&app.main.state, "Galerie/Loader/Drop the pictures"), "")
	session.wait_until(s, app, shown_ready, "the picture comes back")
	_ = ui.now_ms()
}

// The natural order: numbers as numbers, letters without case.
@(test)
names_sort_as_a_person_reads_them :: proc(t: ^testing.T) {
	testing.expect(t, natural_compare("2.png", "10.png") < 0)
	testing.expect(t, natural_compare("img10", "IMG9") > 0)
	testing.expect(t, natural_compare("a", "B") < 0)
	testing.expect(t, natural_compare("x007", "x7") > 0)
	testing.expect_value(t, natural_compare("same", "same"), 0)
}

// On a screen of twice the pixels, 1 still shows one pixel of the picture per pixel of the screen: the toolkit's boxes
// are in the screen's pixels, so the picture is as wide on the screen as it is in its file (and as the toolkit's own
// 1:1 button shows it).
@(test)
one_to_one_is_the_screens_pixels :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	session.set_dpi(s, 2)
	session.frames(s, 2)
	sl := slot_of(app, current_path(app))
	session.key(s, .N1)
	session.frames(s, 2)
	wide := app.shown.hi.x - app.shown.lo.x
	testing.expectf(t, abs(wide - f32(sl.picture.source.x)) < 1.5, "one to one at 200 %%: %v wide, %d pixels (the view %v, the zoom %v)", wide, sl.picture.source.x, app.shown.view, app.preview.zoom)
	// (the toolkit's 1:1 sets the same zoom)
	z := app.preview.zoom
	session.key(s, .N0)
	session.frames(s, 2)
	fit := ui.preview_fit({f32(sl.picture.source.x), f32(sl.picture.source.y)}, app.shown.view, false)
	testing.expectf(t, abs(z - 1 / fit) < 1e-3, "the key's zoom %v, the toolkit's 1:1 %v", z, 1 / fit)
}

// A picture the window around the one shown left keeps its pixels for a step back, not its texture: the graphics
// memory holds the window's pictures alone.
@(test)
a_picture_left_behind_lets_its_texture_go :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the first picture is shown")
	first := current_path(app)
	for k in 1 ..= LOAD_BEHIND + 2 {
		session.key(s, .Right)
		session.wait_until(s, Index{app, k}, shown_at, "the next picture is shown")
	}
	sl := slot_of(app, first)
	testing.expect(t, sl == nil || sl.texture == 0, "the first picture's texture is gone")
	for _, other in app.loader.slots {
		if other.texture != 0 { testing.expect(t, other.used == app.loader.follows, "a texture is a picture of the window's") }
	}
}

// A picture opened by a path in another form (a "/" on Windows, a "." step) takes its place in its folder, under the
// listing's name, and is decoded once.
@(test)
a_path_in_another_form_finds_its_place :: proc(t: ^testing.T) {
	dir := samples(t)
	given := fmt.tprintf("%s/./%s", dir, fixture.SAMPLE_NAMES[.Bubbles])
	s, app := start(t, given)
	session.wait_until(s, Index{app, int(fixture.Sample.Bubbles)}, shown_at, "the picture is shown in its place")
	testing.expect_value(t, current_path(app), sample_path(dir, .Bubbles))
	testing.expect(t, slot_of(app, given) == nil, "no slot under the other form")
}

@(test)
compact_rows_toggles_with_ctrl_shift_alt_r :: proc(t: ^testing.T) {
	s, app := start(t, "")
	session.frames(s, 2)
	testing.expect(t, config.float_of(&app.prefs, "appearance.density") >= 1, "starts at default density")
	session.key(s, .R, {.Ctrl, .Shift, .Alt})
	testing.expect(t, config.float_of(&app.prefs, "appearance.density") < 1, "Ctrl+Shift+Alt+R enables compact rows")
	session.key(s, .R, {.Ctrl, .Shift, .Alt})
	testing.expect(t, config.float_of(&app.prefs, "appearance.density") >= 1, "Ctrl+Shift+Alt+R restores default density")
}
