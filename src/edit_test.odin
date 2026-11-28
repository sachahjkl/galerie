package galerie

// The menus, the edits that leave the file alone, the crop, the export, the rename: the whole program, headless.

import "base:runtime"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strings"
import "core:testing"
import exif "gt:exif"
import image "gt:image"
import session "gt:testkit/session"
import "gt:testkit"
import develop "develop"

// The edited picture is on the screen: GPU-only colour edits are ready immediately, CPU edits wait for the worker.
@(private = "file")
edit_shown :: proc(s: ^session.Session, app: ^App) -> bool {
	return edit_ready(app)
}

// The menu bar's Image menu flips the picture; Ctrl+Z puts it back, Ctrl+Y does it again; the file is untouched.
@(test)
the_menu_bar_edits_and_undo_redo :: proc(t: ^testing.T) {
	dir := samples(t)
	path := sample_path(dir, .Dusk)
	before, _ := os.read_entire_file_from_path(path, context.temp_allocator)
	s, app := start(t, path)
	session.wait_until(s, app, shown_ready, "the picture is shown")
	session.click(s, "mb_image")
	session.wait_text(s, "Flip left to right")
	session.save_png(s, "menu_image.png")
	session.click_text(s, "Flip left to right")
	testing.expect(t, recipe_of(app, path).flip.x, "flipped in the recipe")
	session.wait_until(s, app, edit_shown, "the flipped picture is drawn")
	session.key(s, .Z, {.Ctrl})
	testing.expect(t, !recipe_edited(app, path), "undone")
	session.key(s, .Y, {.Ctrl})
	testing.expect(t, recipe_of(app, path).flip.x, "done again")
	after, _ := os.read_entire_file_from_path(path, context.temp_allocator)
	testing.expect(t, string(after) == string(before), "the file is untouched")
}

// Grayscale and tone LUT adjustments preview on the graphics card without running the CPU develop worker, and match
// the pixels develop.apply writes; a spatial filter (blur) runs on the worker.
@(test)
an_edit_is_previewed_on_gpu_and_worker :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	session.frames(s, 2)
	c := (app.shown.lo + app.shown.hi) * 0.5
	sample_y := int(c.y * 0.6 + app.shown.lo.y * 0.4)
	base_px := session.pixel(session.capture(s), int(c.x), sample_y)

	// Tone LUT (exposure +1 EV) previews on the GPU with zero develop worker answers.
	recipe_set(app, current_path(app), {adjust = {exposure = 1}})
	session.frames(s, 3)
	testing.expect_value(t, app.edit.answers, 0)
	lit_px := session.pixel(session.capture(s), int(c.x), sample_y)
	lut, _ := develop.tone_lut({exposure = 1})
	testing.expectf(t, abs(int(lit_px.r) - int(lut[base_px.r][0])) <= 3 && abs(int(lit_px.g) - int(lut[base_px.g][1])) <= 3 && abs(int(lit_px.b) - int(lut[base_px.b][2])) <= 3,
		"exposure LUT on GPU: base %v -> got %v, want %v", base_px, lit_px, [3]u8{lut[base_px.r][0], lut[base_px.g][1], lut[base_px.b][2]})

	// Grayscale also previews on the GPU without waking the develop worker.
	recipe_set(app, current_path(app), {})
	session.key(s, .G, {.Shift})
	testing.expect(t, .Grayscale in recipe_of(app, current_path(app)).toggles)
	session.frames(s, 3)
	testing.expect_value(t, app.edit.answers, 0)
	px := session.pixel(session.capture(s), int(c.x), sample_y)
	testing.expectf(t, abs(int(px.r) - int(px.b)) <= 3 && abs(int(px.g) - int(px.b)) <= 3, "grey on the screen: %v", px)

	// A spatial filter (blur) runs on the develop worker, never on the UI thread.
	session.key(s, .B, {.Shift})
	session.wait_until(s, app, edit_shown, "the blurred picture is drawn")
	testing.expect(t, app.edit.answers > 0, "blur ran on the develop worker")
	testing.expect_value(t, app.loader.on_ui, 0)
}

// A slider dragged is one undo; another control is another.
@(test)
a_gesture_is_one_undo :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	p := current_path(app)
	n := len(app.undo)
	for v in ([?]f32{0.2, 0.4, 0.6}) { recipe_set(app, p, {adjust = {exposure = v}}, "exposure") }
	testing.expect_value(t, len(app.undo), n + 1)
	recipe_set(app, p, {adjust = {exposure = 0.6, contrast = 0.3}}, "contrast")
	testing.expect_value(t, len(app.undo), n + 2)
	undo_last(app)
	undo_last(app)
	testing.expect(t, !recipe_edited(app, p), "two undos: none")
	testing.expect_value(t, len(app.redo), 2)
	// (a slow drag: the press held, seconds between its steps, is still one undo; let go, the next drag is another)
	n = len(app.undo)
	app.main.state.active_key[.Left] = 1
	edit_gesture_follow(app)
	for v in ([?]f32{0.1, 0.2, 0.3}) {
		recipe_set(app, p, {adjust = {saturation = v}}, "saturation")
		app.edit.join_ms -= 10 * UNDO_JOIN_MS
	}
	testing.expect_value(t, len(app.undo), n + 1)
	app.main.state.active_key[.Left] = 0
	edit_gesture_follow(app)
	app.main.state.active_key[.Left] = 1
	recipe_set(app, p, {adjust = {saturation = 0.5}}, "saturation")
	testing.expect_value(t, len(app.undo), n + 2)
	app.main.state.active_key[.Left] = 0
}

// C, a frame dragged from its corner, Enter: the picture is that part; its size at one to one is the crop's.
@(test)
a_crop_is_drawn_and_applied :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	session.key(s, .C)
	testing.expect(t, app.edit.crop.on, "the crop is on")
	session.frames(s, 2)
	session.save_png(s, "crop.png")
	lo, hi := app.shown.lo, app.shown.hi
	k := app.main.state.scale
	session.drag(s, hi * k - 1, (lo + (hi - lo) * 0.5) * k)
	session.frames(s, 2)
	r := app.edit.crop.rect
	testing.expectf(t, r.z < 0.6 && r.w < 0.6 && r.x == 0 && r.y == 0, "the corner dragged to the middle: %v", r)
	session.key(s, .Return)
	testing.expect(t, !app.edit.crop.on, "Enter applies")
	rec := recipe_of(app, current_path(app))
	testing.expect(t, rec.crop.z > 0, "the recipe has the crop")
	session.wait_until(s, app, edit_shown, "the cropped picture is drawn")
	sl := slot_of(app, current_path(app))
	want := develop.size_of(rec, sl.picture.source.x, sl.picture.source.y)
	testing.expect(t, want.x < sl.picture.source.x / 2 + 2, "the crop's size is half")
}

// On a HiDPI screen (187.5%), the right, bottom and corner crop handles are all reachable, track the pointer 1:1, and
// a fixed aspect ratio holds even when dragged past an image border.
@(test)
crop_handles_track_1_to_1_on_hidpi :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.set_dpi(s, 1.875)
	session.wait_until(s, app, shown_ready, "the picture is shown")
	session.key(s, .C)
	testing.expect(t, app.edit.crop.on, "the crop is on")
	session.frames(s, 3)

	lo, hi := app.shown.lo, app.shown.hi
	size := hi - lo
	testing.expect(t, size.x > 0 && size.y > 0, "the picture is laid out")

	// Right-edge handle: drag left by 25% of the picture width -> width becomes ~0.75 (1:1 tracking, not scaled).
	right_mid := [2]f32{hi.x - 1, (lo.y + hi.y) * 0.5}
	session.drag(s, right_mid, {right_mid.x - size.x * 0.25, right_mid.y})
	session.frames(s, 2)
	r := app.edit.crop.rect
	testing.expectf(t, abs(r.x) < 0.01 && abs(r.z - 0.75) < 0.04, "right handle dragged 25%% left: %v", r)

	// Bottom-right corner handle: drag up-left by 20% -> width ~0.55, height ~0.80.
	br := lo + {r.x + r.z, r.y + r.w} * size - {1, 1}
	session.drag(s, br, br - size * 0.2)
	session.frames(s, 2)
	r = app.edit.crop.rect
	testing.expectf(t, abs(r.z - 0.55) < 0.05 && abs(r.w - 0.80) < 0.05, "bottom-right corner dragged 20%%: %v", r)

	// Top-right corner handle: drag down by 20% -> y ~0.20, height ~0.60.
	tr := lo + {r.x + r.z, r.y} * size + {-1, 1}
	session.drag(s, tr, {tr.x, tr.y + size.y * 0.2})
	session.frames(s, 2)
	r = app.edit.crop.rect
	testing.expectf(t, abs(r.y - 0.20) < 0.05 && abs(r.w - 0.60) < 0.05, "top-right corner dragged 20%% down: %v", r)

	// Fixed 1:1 ratio dragged past the right/bottom border must preserve the 1:1 pixel ratio.
	app.edit.crop.ratio = 2   // 1:1
	app.edit.crop.rect = {0.2, 0.2, 0.3, 0.3 * (size.x / size.y)}
	session.frames(s, 2)
	r = app.edit.crop.rect
	br = lo + {r.x + r.z, r.y + r.w} * size
	session.drag(s, br, hi + {200, 200})
	session.frames(s, 2)
	r = app.edit.crop.rect
	aspect := (r.z * size.x) / max(r.w * size.y, 1e-6)
	testing.expectf(t, abs(aspect - 1.0) < 0.02, "1:1 ratio kept against border: aspect=%v rect=%v", aspect, r)
}

// The folder exported to JPEG, no larger than 100 pixels, the camera's details kept and upright; the originals stay.
@(test)
the_folder_is_exported :: proc(t: ^testing.T) {
	dir := samples(t)
	out := testkit.temp_folder(t, "galerie-export")
	s, app := start(t, sample_path(dir, .Harbour))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	recipe_set(app, current_path(app), {toggles = {.Invert}})
	f := &app.export.form
	f.all, f.format, f.quality, f.sized, f.longest, f.keep = 1, int(develop.Format.Jpeg), 80, true, 100, true
	f.folder = strings.clone(out, runtime.heap_allocator())   // (the App's: freed by it)
	session.key(s, .E, {.Ctrl, .Shift})
	session.wait_text(s, "Keep the camera")
	session.save_png(s, "export_dialog.png")
	testing.expect(t, export_from_form(app), "the export starts")
	session.wait_until(s, app, proc(s: ^session.Session, app: ^App) -> bool { return !export_running(app) }, "the export ends")
	testing.expect_value(t, app.export.failed, 0)
	testing.expect_value(t, len(app.export.written), len(app.folder.entries))
	for w in app.export.written {
		testing.expect_value(t, filepath.dir(w), filepath.dir(fmt.tprintf("%s/x", out)))
		data, err := os.read_entire_file_from_path(w, context.temp_allocator)
		testing.expect(t, err == nil)
		img, _, ok := image.decode(data, context.temp_allocator)
		testing.expectf(t, ok && max(img.width, img.height) <= 100, "%s: %v × %v", w, img.width, img.height)
		if strings.contains(w, "Harbour") {
			info := exif.read(data, context.temp_allocator)
			testing.expectf(t, info.model != "" && info.orientation == 1, "the camera's details kept, upright: %q %d", info.model, info.orientation)
			testing.expect(t, img.width > img.height, "turned as its file said: wider than tall")
		}
	}
	testing.expect(t, os.exists(sample_path(dir, .Harbour)), "the original stays")
}

// An export into a folder that has the names already writes beside them, never over them; the camera's details left
// out are left out, its place too.
@(test)
an_export_never_writes_over_a_file :: proc(t: ^testing.T) {
	dir := samples(t)
	out := testkit.temp_folder(t, "galerie-export-again")
	taken := fmt.tprintf("%s%c02 Harbour.jpg", out, filepath.SEPARATOR)
	_ = os.write_entire_file(taken, transmute([]u8)string("someone's file"))
	s, app := start(t, sample_path(dir, .Harbour))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	f := &app.export.form
	f.all, f.format, f.keep = 0, int(develop.Format.Jpeg), false
	f.folder = strings.clone(out, runtime.heap_allocator())
	for _ in 0 ..< 2 {
		testing.expect(t, export_from_form(app), "the export starts")
		session.wait_until(s, app, proc(s: ^session.Session, app: ^App) -> bool { return !export_running(app) }, "the export ends")
	}
	kept, _ := os.read_entire_file_from_path(taken, context.temp_allocator)
	testing.expect_value(t, string(kept), "someone's file")
	testing.expect_value(t, len(app.export.written), 2)
	for w, i in app.export.written {
		testing.expect_value(t, filepath.base(w), i == 0 ? "02 Harbour (2).jpg" : "02 Harbour (3).jpg")
		data, _ := os.read_entire_file_from_path(w, context.temp_allocator)
		info := exif.read(data, context.temp_allocator)
		testing.expectf(t, !info.gps && info.model == "", "%s: no place, no camera (%v %q)", w, info.gps, info.model)
	}
}

// A turn after a crop and a flip turns the edited picture: the crop keeps the same part, the flip the same side.
@(test)
a_turn_turns_the_edits :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	p := current_path(app)
	recipe_set(app, p, {crop = {0, 0, 0.5, 0.25}, flip = {true, false}})
	session.key(s, .R)
	r := recipe_of(app, p)
	testing.expect_value(t, r.crop, [4]f32{0.75, 0, 0.25, 0.5})
	testing.expect_value(t, r.flip, [2]bool{false, true})
	session.key(s, .Z, {.Ctrl})
	r = recipe_of(app, p)
	testing.expect_value(t, r.crop, [4]f32{0, 0, 0.5, 0.25})
	testing.expect_value(t, r.flip, [2]bool{true, false})
}

// Save as writes the edited picture in the format of its name; Ctrl+P prints it (headless: counted).
@(test)
save_as_and_print :: proc(t: ^testing.T) {
	dir := samples(t)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	recipe_set(app, current_path(app), {size = {120, 75}})
	to := fmt.tprintf("%s/copy.webp", testkit.temp_folder(t, "galerie-save"))
	testing.expect(t, save_as(app, current_path(app), to))
	session.wait_until(s, app, proc(s: ^session.Session, app: ^App) -> bool { return !export_running(app) }, "written")
	data, err := os.read_entire_file_from_path(to, context.temp_allocator)
	testing.expect(t, err == nil, "the copy is written")
	img, _, ok := image.decode(data, context.temp_allocator)
	if image.webp_available() { testing.expectf(t, ok && img.width == 120 && img.height == 75, "its size is the recipe's: %v × %v", img.width, img.height) }
	session.key(s, .P, {.Ctrl})
	session.wait_until(s, app, proc(s: ^session.Session, app: ^App) -> bool { return app.export.printed == 1 }, "printed")
}

// F2 renames the picture; Ctrl+Z gives it its name back.
@(test)
a_picture_is_renamed_and_back :: proc(t: ^testing.T) {
	dir := samples(t)
	path := sample_path(dir, .Dusk)
	s, app := start(t, path)
	session.wait_until(s, app, shown_ready, "the picture is shown")
	session.key(s, .F2)
	session.wait_text(s, "Rename the picture")
	session.key(s, .A, {.Ctrl})
	session.type_text(s, "Evening.png")
	session.key(s, .Return)
	to := fmt.tprintf("%s%cEvening.png", dir, filepath.SEPARATOR)
	session.wait_until(s, to, proc(s: ^session.Session, to: string) -> bool { return os.exists(to) }, "renamed")
	testing.expect(t, !os.exists(path), "the old name is gone")
	session.wait_until(s, app, proc(s: ^session.Session, app: ^App) -> bool { return !app.folder.listing && strings.has_suffix(current_path(app), "Evening.png") }, "shown under its new name")
	session.key(s, .Z, {.Ctrl})
	session.wait_until(s, path, proc(s: ^session.Session, p: string) -> bool { return os.exists(p) }, "its name back")
}

// A right click on the picture opens its menu with the edits, the copies and Set as wallpaper.
@(test)
the_picture_has_its_menu :: proc(t: ^testing.T) {
	dir := samples(t)
	path := sample_path(dir, .Dusk)
	s, app := start(t, path)
	session.wait_until(s, app, shown_ready, "the picture is shown")
	k := app.main.state.scale
	// (the pointer there first, as a hand moves it before it clicks: what is under it is known from the last frame)
	session.move(s, picture_centre(app) * k)
	session.frames(s, 2)
	session.click_at(s, picture_centre(app) * k, .Right)
	session.wait_text(s, "Save a copy as…")
	session.wait_text(s, "Flip left to right")
	session.wait_text(s, "Set as wallpaper")
	session.save_png(s, "context_menu.png")
	session.click_text(s, "Set as wallpaper")
	testing.expect_value(t, len(app.opened), 1)
	if len(app.opened) == 1 { testing.expect_value(t, app.opened[0], fmt.tprintf("Wallpaper:%s", path)) }
}

// A picture whose name starts with a dot is listed only when asked (Ctrl+H).
@(test)
hidden_pictures_are_listed_when_asked :: proc(t: ^testing.T) {
	dir := samples(t)
	data, _ := os.read_entire_file_from_path(sample_path(dir, .Dusk), context.temp_allocator)
	_ = os.write_entire_file(fmt.tprintf("%s/.hidden.png", dir), data)
	s, app := start(t, sample_path(dir, .Dusk))
	session.wait_until(s, app, shown_ready, "the picture is shown")
	n := len(app.folder.entries)
	session.key(s, .H, {.Ctrl})
	Count :: struct { app: ^App, n: int }
	session.wait_until(s, Count{app, n + 1}, proc(s: ^session.Session, c: Count) -> bool { return !c.app.folder.listing && len(c.app.folder.entries) == c.n }, "the hidden picture listed")
}
