package galerie

// The pictures of the README and the site: the program's own frames, headless, on pictures the test paints
// (src/fixture). Opt-in: `galerietool shots` builds the tests with -define:GALERIE_SHOTS=<folder> and runs this one
// alone; a plain test run returns at once.

import "base:runtime"
import "core:fmt"
import "core:os"
import "core:testing"
import host "gt:host"
import "gt:testkit"
import session "gt:testkit/session"
import fixture "fixture"

SHOTS :: #config(GALERIE_SHOTS, "")

@(private = "file")
SHOT_SIZE :: [2]int{1280, 800}

@(private = "file")
shot_start :: proc(t: ^testing.T, path: string, prefs: []string = nil) -> (s: ^session.Session, app: ^App) {
	context.allocator = runtime.heap_allocator()
	app = app_open({path = path, headless = true, size = SHOT_SIZE, pref_args = prefs})
	testing.cleanup(t, proc(p: rawptr) { app_close((^App)(p)) }, app)
	s = session.attach(t, {win = app.main.win, state = &app.main.state, renderer = &app.shared.r, user = app, allocator = context.allocator,
		frame = proc(user: rawptr) { host.host_frame(&(^App)(user).main) }}, #location())
	return
}

@(private = "file")
save :: proc(s: ^session.Session, name: string) {
	session.frames(s, 4)   // (what the last change set off settles: the halos, the fades)
	session.save_png(s, name)
	from := session.out_path(s, name)
	data, err := os.read_entire_file_from_path(from, context.temp_allocator)
	if err == nil { _ = os.write_entire_file(fmt.tprintf("%s/%s", SHOTS, name), data) }
}

// The strip's thumbnails in view are made.
@(private = "file")
strip_ready :: proc(s: ^session.Session, app: ^App) -> bool {
	if !shown_ready(s, app) { return false }
	for e in app.folder.entries {
		th := thumb_of(app, e, 0)
		if th == nil || th.state != .Ready { return false }
	}
	return true
}

@(test)
shots :: proc(t: ^testing.T) {
	when SHOTS == "" { return }
	dir := fmt.tprintf("%s/Holidays", testkit.temp_folder(t, "galerie-shots"))
	testing.expect(t, os.make_directory(dir) == nil, "the samples' folder is made")
	testing.expect(t, fixture.write_samples(dir, 3), "the samples are written")
	dusk := fmt.tprintf("%s/%s", dir, fixture.SAMPLE_NAMES[.Dusk])
	{
		s, app := shot_start(t, dusk)
		session.wait_until(s, app, strip_ready, "the picture and the strip are drawn")
		// (the pointer on the sun: the colour under it in the details)
		k := app.main.state.scale
		session.move(s, (app.shown.lo + (app.shown.hi - app.shown.lo) * [2]f32{0.68, 0.46}) * k)
		save(s, "main.png")
		session.key(s, .K, {.Ctrl})
		session.type_text(s, "turn")
		save(s, "palette.png")
		session.key(s, .Escape)
		session.key(s, .Right)
		session.wait_until(s, app, shown_ready, "the camera's picture is drawn")
		save(s, "details.png")
		session.key(s, .Left)
		session.wait_until(s, app, shown_ready, "the first picture again")
		// (the wheel on the sun's edge until its pixels are squares)
		at := (app.shown.lo + (app.shown.hi - app.shown.lo) * [2]f32{0.62, 0.40}) * k
		session.move(s, at)
		for _ in 0 ..< 12 { session.wheel(s, at, {0, -1}); session.frames(s, 1) }
		session.move(s, at + 3)
		save(s, "zoom.png")
		session.key(s, .N0)
		session.key(s, .G)
		session.wait_until(s, app, strip_ready, "the grid's thumbnails are drawn")
		save(s, "grid.png")
		session.key(s, .G)
		session.key(s, .Comma, {.Ctrl})
		session.wait_until(s, app, proc(s: ^session.Session, app: ^App) -> bool { return app.settings_open }, "the settings open")
		save(s, "settings.png")
	}
	{
		s, app := shot_start(t, dusk, {"--pref", "appearance.mode=light"})
		session.wait_until(s, app, strip_ready, "the picture is drawn, light")
		save(s, "light.png")
	}
	{
		s, _ := shot_start(t, "")
		session.wait_text(s, "Open a picture or a folder")
		save(s, "empty.png")
	}
}
