package galerie

// The edits that leave the file alone (src/md/features/develop.md): a recipe by picture while galerie runs, its
// preview made on the develop pool (a reduced pass, then the full one), the edited texture drawn in place of the
// picture, one undo a change. The interface's thread names the recipe and makes the texture of the answer; it never
// passes over the pixels.

import "base:runtime"
import "core:os"
import "core:strings"
import "core:sync"
import base "gt:base"
import "gt:draw"
import host "gt:host"
import image "gt:image"
import "gt:render"
import tasks "gt:tasks"
import "gt:ui"
import develop "develop"
import picture "picture"

// The reduced preview's longer side: a pass over it is tens of milliseconds, a slider follows the hand.
DEVELOP_PREVIEW_SIDE :: 1280
// The changes of one control within this time are one undo (a slider dragged).
UNDO_JOIN_MS :: 800
// What a filter's key sets; the edit panel's sliders set any amount.
SHARPEN_DEFAULT :: 0.6
BLUR_DEFAULT    :: 3.0
DENOISE_DEFAULT :: 0.5

// A picture's pixels for its edits, decoded once by the first job and shared by count with the jobs after it.
Develop_Source :: struct {
	refs:   int,           // (atomic)
	path:   string,        // the heap's
	full:   image.Image,   // the picture as the loader shows it (turned by its file, no larger than a texture)
	small:  image.Image,   // the same, DEVELOP_PREVIEW_SIDE at most
	source: [2]int,        // the file's own pixels, turned by its file
}

@(private = "file")
source_release :: proc(s: ^Develop_Source) {
	if s == nil { return }
	if sync.atomic_sub(&s.refs, 1) != 1 { return }
	heap := runtime.heap_allocator()
	image.destroy(&s.full, heap)
	image.destroy(&s.small, heap)
	delete(s.path, heap)
	free(s, heap)
}

// What a preview is of: the picture, its recipe and the view's turn.
Develop_Want :: struct {
	recipe: develop.Recipe,
	turn:   int,
}

Edit_View :: struct {
	recipes:  map[string]develop.Recipe,   // by path (keys owned)
	pool:     tasks.Pool,
	asked:    u64,              // (atomic: the jobs read it) the newest ticket
	want:     Develop_Want,     // what the newest ticket is of
	want_path: string,          // owned
	waiting:  bool,             // asked, not sent: the source is on its way
	building: string,           // owned: the path whose source a job is making ("": none)
	source:   ^Develop_Source,  // the picture shown's, one reference
	texture:  render.Texture,
	tex_size: [2]int,
	shown:    Develop_Want,     // what the texture shows
	shown_path: string,         // owned
	shown_full: bool,
	answers:  int,              // (tests) answers taken
	// GPU LUT preview: one 256-entry texture updated when tone adjustments change
	lut_tex:     render.Texture,
	lut_table:   image.Lut,
	lut_version: u64,
	lut_valid:   bool,
	// one undo a gesture
	join_control: string,       // not owned: a control's id, a constant ("": the gesture ended)
	join_ms:  f64,
	join_held: bool,            // the pointer was held at the last build (edit_gesture_follow)
	crop:     Crop_View,        // crop.odin
}

edit_start :: proc(app: ^App) {
	app.edit.recipes = make(map[string]develop.Recipe)
	// (one thread, the newest first: a slider dragged asks many; only the last one matters)
	tasks.start(&app.edit.pool, {threads = 1, newest_first = true})
}

edit_stop :: proc(app: ^App) {
	ev := &app.edit
	tasks.stop(&ev.pool, proc(data: rawptr) { develop_job_free((^Develop_Job)(data)) })
	if ev.texture != 0 { render.destroy_texture(&app.shared.r, ev.texture) }
	if ev.lut_tex != 0 { render.destroy_texture(&app.shared.r, ev.lut_tex) }
	source_release(ev.source)
	heap := runtime.heap_allocator()
	for k in ev.recipes { delete(k, heap) }
	delete(ev.recipes)
	delete(ev.want_path, heap)
	delete(ev.building, heap)
	delete(ev.shown_path, heap)
	ev^ = {}
}

// The pixels kept for a picture's edits let go: its file changed (a turn written).
edit_forget :: proc(app: ^App, path: string) {
	ev := &app.edit
	if ev.source != nil && ev.source.path == path {
		source_release(ev.source)
		ev.source = nil
	}
	// (what is wanted is asked again from the new file)
	if ev.want_path == path { ev.want = {turn = min(int)} }
}

// The recipe of a picture ({}: none).
recipe_of :: proc(app: ^App, path: string) -> develop.Recipe {
	if path == "" { return {} }
	return app.edit.recipes[path] or_else {}
}

recipe_edited :: proc(app: ^App, path: string) -> bool { return !develop.is_none(recipe_of(app, path)) }

// The recipe of a picture set: one undo, unless `control` is the one changed last, in the same press of the pointer
// (a slider dragged, however slowly) or within UNDO_JOIN_MS without one (its keys held). The redo list goes: a new
// change starts a new future.
recipe_set :: proc(app: ^App, path: string, r: develop.Recipe, control := "", keep_redo := false) {
	if path == "" { return }
	ev := &app.edit
	before := recipe_of(app, path)
	if before == r { return }
	now := ui.now_ms()
	held := app.main.state.active_key[.Left] != 0
	joined := control != "" && control == ev.join_control && (held || now - ev.join_ms < UNDO_JOIN_MS) && len(app.undo) > 0 &&
		app.undo[len(app.undo) - 1].kind == .Recipe && app.undo[len(app.undo) - 1].path == path
	if !joined { undo_push(app, {kind = .Recipe, path = path, recipe = before}, keep_redo) }
	ev.join_control, ev.join_ms = control, now
	recipe_restore(app, path, r)
}

// At each build: a press let go ends the gesture, so the next drag of the same slider is an undo of its own.
edit_gesture_follow :: proc(app: ^App) {
	ev := &app.edit
	held := app.main.state.active_key[.Left] != 0
	if ev.join_held && !held { ev.join_control = "" }
	ev.join_held = held
}

// The recipe of a picture put as it was, with no undo of its own (an undo's).
recipe_restore :: proc(app: ^App, path: string, r: develop.Recipe) {
	ev := &app.edit
	heap := runtime.heap_allocator()
	if develop.is_none(r) {
		if key, _ := delete_key(&ev.recipes, path); key != "" { delete(key, heap) }
	} else if k, v, just, _ := map_entry(&ev.recipes, path); just {
		k^ = strings.clone(path, heap)
		v^ = r
	} else {
		v^ = r
	}
	host.host_settle(&app.main)
}

// The picture shown's recipe changed by `change` (a menu's act, a key).
recipe_change :: proc(app: ^App, change: proc(r: ^develop.Recipe)) {
	p := current_path(app)
	if p == "" { return }
	r := recipe_of(app, p)
	change(&r)
	recipe_set(app, p, r)
}

// What the viewer draws for a picture with edits: the edited texture, its size at one to one, whether it is ready.
// Called by the viewer each frame; asks a preview only when what is wanted changed.
edit_texture :: proc(app: ^App, s: ^Slot, r: develop.Recipe) -> (tex: render.Texture, content: [2]f32, size: [2]f32, ok: bool) {
	ev := &app.edit
	want := Develop_Want{r, s.turn}
	if ev.want_path != s.path || ev.want != want { develop_ask(app, s, want) }
	full := r
	full.quarters += s.turn
	sz := develop.size_of(full, s.picture.source.x, s.picture.source.y)
	content = {f32(sz.x), f32(sz.y)}
	// (the texture of an older want of this picture stays until the newest comes: the slider's last step shows, never
	// the unedited picture between two)
	if ev.texture == 0 || ev.shown_path != s.path { return }
	if ev.shown != want {
		old := ev.shown.recipe
		old.quarters += ev.shown.turn
		osz := develop.size_of(old, s.picture.source.x, s.picture.source.y)
		content = {f32(osz.x), f32(osz.y)}
	}
	return ev.texture, content, {f32(ev.tex_size.x), f32(ev.tex_size.y)}, true
}

// GPU filters for the pointwise colour portion of a recipe (develop.split_gpu), in the exact order develop.colour
// applies them: tones LUT, saturation, hue, BT.601 grayscale, invert. Updates the 256-entry LUT texture only when the
// table changes. Returns the number of filters written into `out` (at most 5).
edit_gpu_filters :: proc(app: ^App, gpu: develop.Recipe, out: []draw.Filter) -> (n: int) {
	ev := &app.edit
	if lut, identity := develop.tone_lut(gpu.adjust); !identity {
		if ev.lut_tex == 0 {
			ev.lut_tex = draw.lut_texture(&app.shared.r, &lut)
			ev.lut_table, ev.lut_valid = lut, ev.lut_tex != 0
			ev.lut_version += 1
		} else if !ev.lut_valid || ev.lut_table != lut {
			draw.lut_texture_update(&app.shared.r, ev.lut_tex, &lut)
			ev.lut_table, ev.lut_valid = lut, true
			ev.lut_version += 1
		}
		if ev.lut_tex != 0 && n < len(out) {
			out[n] = draw.filter_lut(ev.lut_tex, ev.lut_version)
			n += 1
		}
	}
	if gpu.adjust.saturation != 0 && n < len(out) {
		out[n] = draw.filter_saturate(1 + clamp(gpu.adjust.saturation, -1, 1))
		n += 1
	}
	if gpu.adjust.hue != 0 && n < len(out) {
		out[n] = draw.filter_hue_rotate(gpu.adjust.hue)
		n += 1
	}
	if .Grayscale in gpu.toggles && n < len(out) {
		// (matches image.grayscale's BT.601 weights: (77 r + 150 g + 29 b + 128) >> 8)
		r, g, b: f32 = 77.0 / 256.0, 150.0 / 256.0, 29.0 / 256.0
		out[n] = draw.filter_matrix({r, g, b, 0, 0, r, g, b, 0, 0, r, g, b, 0, 0, 0, 0, 0, 1, 0})
		n += 1
	}
	if .Invert in gpu.toggles && n < len(out) {
		out[n] = draw.filter_invert(1)
		n += 1
	}
	return n
}

// Whether the current picture's edits are ready on screen: GPU-only colour edits are ready immediately; recipes with
// a CPU stage wait for the develop worker's full pass.
edit_ready :: proc(app: ^App) -> bool {
	p := current_path(app)
	r := recipe_of(app, p)
	cpu, _ := develop.split_gpu(r)
	if develop.is_none(cpu) { return true }
	ev := &app.edit
	return ev.texture != 0 && ev.shown_path == p && ev.shown.recipe == cpu && ev.shown_full
}

////////////////////////////////
// The develop pool

@(private = "file")
Develop_Job :: struct {
	app:      ^App,
	ticket:   u64,
	path:     string,            // owned
	want:     Develop_Want,
	max_side: int,
	source:   ^Develop_Source,   // one reference (nil: the job makes it)
}

@(private = "file")
Develop_Answer :: struct {
	app:     ^App,
	ticket:  u64,
	path:    string,            // owned
	want:    Develop_Want,
	pixels:  image.Image,       // the heap's
	full:    bool,
	source:  ^Develop_Source,   // a made source, one reference for the interface (nil: none made)
	failed:  bool,
}

@(private = "file")
develop_ask :: proc(app: ^App, s: ^Slot, want: Develop_Want) {
	ev := &app.edit
	heap := runtime.heap_allocator()
	sync.atomic_add(&ev.asked, 1)
	ev.want = want
	if ev.want_path != s.path {
		delete(ev.want_path, heap)
		ev.want_path = strings.clone(s.path, heap)
	}
	if ev.source != nil && ev.source.path != s.path {
		source_release(ev.source)
		ev.source = nil
	}
	if ev.source == nil && ev.building == s.path {
		// (its source is coming: the newest want is sent when it comes)
		ev.waiting = true
		return
	}
	ev.waiting = false
	job := new(Develop_Job, heap)
	job^ = {app = app, ticket = sync.atomic_load(&ev.asked), path = strings.clone(s.path, heap), want = want, max_side = app.loader.max_side}
	if ev.source != nil {
		sync.atomic_add(&ev.source.refs, 1)
		job.source = ev.source
	} else {
		delete(ev.building, heap)
		ev.building = strings.clone(s.path, heap)
	}
	if !tasks.add(&ev.pool, develop_work, job) { develop_job_free(job) }
}

@(private = "file")
develop_job_free :: proc(j: ^Develop_Job) {
	heap := runtime.heap_allocator()
	source_release(j.source)
	delete(j.path, heap)
	free(j, heap)
}

@(private = "file")
develop_work :: proc(data: rawptr) {
	j := (^Develop_Job)(data)
	app := j.app
	heap := runtime.heap_allocator()
	defer develop_job_free(j)
	base.blocking("galerie.develop")
	made: ^Develop_Source
	if j.source == nil {
		made = source_make(j.path, j.max_side)
		if made == nil {
			post_answer(app, {ticket = j.ticket, path = j.path, want = j.want, failed = true})
			return
		}
		// (one for this job, one for the interface's answer)
		made.refs = 2
		j.source = made
	}
	src := j.source
	r := j.want.recipe
	r.quarters += j.want.turn
	k := f32(src.small.width) / f32(max(src.source.x, 1))
	small := develop.apply(src.small, r, k, heap)
	// (a picture no larger than the preview: the reduced pass is the full one)
	whole := src.full.width == src.small.width
	post_answer(app, {ticket = j.ticket, path = j.path, want = j.want, pixels = small, source = made, full = whole})
	// (a newer ask came meanwhile: the full pass would be thrown away)
	if sync.atomic_load(&app.edit.asked) != j.ticket || whole { return }
	k = f32(src.full.width) / f32(max(src.source.x, 1))
	full := develop.apply(src.full, r, k, heap)
	post_answer(app, {ticket = j.ticket, path = j.path, want = j.want, pixels = full, full = true})
}

@(private = "file")
post_answer :: proc(app: ^App, a: Develop_Answer) {
	heap := runtime.heap_allocator()
	ans := new(Develop_Answer, heap)
	ans^ = a
	ans.app = app
	ans.path = strings.clone(a.path, heap)
	if !ui.post(&app.main.state, develop_done, ans) { answer_free(ans) }
}

@(private = "file")
answer_free :: proc(a: ^Develop_Answer) {
	heap := runtime.heap_allocator()
	image.destroy(&a.pixels, heap)
	source_release(a.source)
	delete(a.path, heap)
	free(a, heap)
}

// The file read and decoded as the loader does it, and its reduced copy.
@(private = "file")
source_make :: proc(path: string, max_side: int) -> ^Develop_Source {
	heap := runtime.heap_allocator()
	bytes, err := os.read_entire_file_from_path(path, heap)
	if err != nil { return nil }
	defer delete(bytes, heap)
	p, failure := picture.decode(bytes, {max_side = max_side, still = true}, heap)
	if failure != .None { return nil }
	s := new(Develop_Source, heap)
	s.path = strings.clone(path, heap)
	s.source = p.source
	s.full = {pixels = p.frames[0].pixels, width = p.size.x, height = p.size.y}
	p.frames[0].pixels = nil
	picture.destroy(&p, heap)
	longest := max(s.full.width, s.full.height)
	if longest > DEVELOP_PREVIEW_SIDE {
		f := f32(DEVELOP_PREVIEW_SIDE) / f32(longest)
		s.small = image.resize(s.full, max(1, int(f32(s.full.width) * f)), max(1, int(f32(s.full.height) * f)), .Box, heap)
	} else {
		s.small = image.clone(s.full, heap)
	}
	return s
}

// On the interface's thread: a made source kept, the newest answer's pixels to the texture.
@(private = "file")
develop_done :: proc(data: rawptr, _: u64) {
	a := (^Develop_Answer)(data)
	app := a.app
	ev := &app.edit
	heap := runtime.heap_allocator()
	defer answer_free(a)
	if a.source != nil {
		if ev.building == a.path {
			delete(ev.building, heap)
			ev.building = ""
		}
		if a.path == ev.want_path && ev.source == nil {
			ev.source, a.source = a.source, nil
			if ev.waiting {
				if s := slot_of(app, ev.want_path); s != nil { develop_ask(app, s, ev.want) }
			}
		}
	}
	if a.failed || a.ticket != sync.atomic_load(&ev.asked) || a.path != ev.want_path { return }
	// (the full answer after the reduced one; a reduced one never replaces the full one of the same ask)
	if !a.full && ev.shown_full && ev.shown == a.want && ev.shown_path == a.path { return }
	r := &app.shared.r
	w, h := a.pixels.width, a.pixels.height
	if ev.texture == 0 || ev.tex_size != {w, h} {
		if ev.texture != 0 { render.destroy_texture(r, ev.texture) }
		ev.texture = render.create_texture_rgba(r, w, h)
		ev.tex_size = {w, h}
	}
	if ev.texture == 0 { return }
	render.update_texture_rgba(r, ev.texture, 0, 0, w, h, a.pixels.pixels)
	ev.shown = a.want
	ev.shown_full = a.full
	if ev.shown_path != a.path {
		delete(ev.shown_path, heap)
		ev.shown_path = strings.clone(a.path, heap)
	}
	ev.answers += 1
	host.host_settle(&app.main)
}
