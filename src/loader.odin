package galerie

// The pictures around the one shown, read and decoded on the loader's threads before they are asked
// (src/md/features/loading.md). The interface's thread only names what it wants (loader_follow, when the picture shown
// changes), takes what comes back (load_done) and makes the textures; it never reads a file or decodes. What leaves the
// window around the picture shown is dropped: a decode not started yet never starts, an answer that comes late is let go.

import "base:runtime"
import "core:os"
import "core:strings"
import "core:sync"
import "core:time"
import base "gt:base"
import host "gt:host"
import "gt:render"
import tasks "gt:tasks"
import "gt:ui"
import picture "picture"

// Decodes at a time: the picture shown and its neighbours, side by side.
LOAD_THREADS :: 3
// The pictures read ahead in the way the person goes, and behind.
LOAD_AHEAD  :: 2
LOAD_BEHIND :: 1
// The pixels kept, all slots together: past it, the least recently wanted outside the window go.
LOAD_BUDGET :: 1536 << 20

Slot_State :: enum u8 { Asked, Ready, Failed }

Load_Failure :: enum u8 { None, File, Format, Damaged }

// One picture of the window around the one shown.
Slot :: struct {
	path:      string,             // owned (the heap's)
	state:     Slot_State,
	failure:   Load_Failure,
	picture:   picture.Picture,    // Ready: its pixels (the heap's)
	texture:   render.Texture,     // made at the first frame that shows it, or ahead (loader_upload_ahead)
	frame:     int,                // the animation's frame in the texture
	frame_due: f64,                // ui clock, ms: when the next frame shows
	used:      u64,                // the follow that last wanted it
	turn:      int,                // quarters the view adds (a turn the file does not hold)
	ticket:    ^Load_Ticket,       // Asked: its job's
	file_size: i64,
	read_ms:   f64,
	decode_ms: f64,
}

// What a slot and its job share: the slot let go before its decode started cancels it. Each holds a reference; the
// last to let go frees it. (The job alone freed it before: a job that ended while the window closed, its answer
// refused, freed it under a slot that still wrote its flag.)
Load_Ticket :: struct {
	cancelled: bool,   // (atomic)
	refs:      int,    // (atomic) the slot's and the job's
}

@(private = "file")
ticket_release :: proc(t: ^Load_Ticket) {
	if sync.atomic_sub(&t.refs, 1) == 1 { free(t, runtime.heap_allocator()) }
}

Loader :: struct {
	pool:      tasks.Pool,
	slots:     map[string]^Slot,
	follows:   u64,
	max_side:  int,     // the renderer's largest texture
	ui_thread: int,     // the interface's thread: a decode there is counted (the tests' day-one check)
	decodes:   int,     // decodes done (the tests, the debug panel)
	on_ui:     int,     // decodes that ran on the interface's thread: never
	direction: int,     // the way the person goes: +1 or -1
}

@(private = "file")
Load_Job :: struct {
	app:       ^App,
	ticket:    ^Load_Ticket,
	path:      string,   // owned (the heap's)
	max_side:  int,
	headless:  bool,
	// the answer
	picture:   picture.Picture,
	failure:   Load_Failure,
	file_size: i64,
	thread:    int,
	read_ms:   f64,
	decode_ms: f64,
	ran:       bool,
}

// Each decode thread's fonts, for a drawing's texts (a font.State is one thread's). Made at its first drawing, for the
// rest of the thread's life.
@(private = "file", thread_local) load_fonts: host.Worker_Fonts

loader_start :: proc(l: ^Loader, max_side: int) {
	l.max_side = max_side
	l.direction = 1
	l.ui_thread = sync.current_thread_id()
	l.slots = make(map[string]^Slot)
	// (the newest first: the picture the person landed on comes before those they went past)
	tasks.start(&l.pool, {threads = LOAD_THREADS, newest_first = true})
}

// Before the renderer goes: the jobs' answers find no window, the textures are destroyed.
loader_stop :: proc(app: ^App) {
	l := &app.loader
	tasks.stop(&l.pool, proc(data: rawptr) { load_job_free((^Load_Job)(data)) })
	for _, s in l.slots { slot_free(app, s) }
	delete(l.slots)
	l.slots = nil
}

// The slot of a path, nil when it is not in the window.
slot_of :: proc(app: ^App, path: string) -> ^Slot {
	if path == "" { return nil }
	return app.loader.slots[path] or_else nil
}

// The window around the picture shown: asked when missing, the shown one first; what left it goes when the budget
// says. Called when the picture shown changes, never per frame.
loader_follow :: proc(app: ^App) {
	l := &app.loader
	l.follows += 1
	f := &app.folder
	want := make([dynamic]string, context.temp_allocator)
	if p := current_path(app); p != "" { append(&want, p) }
	n := len(f.entries)
	if n > 0 && app.index >= 0 {
		step :: proc(app: ^App, at, by: int) -> int {
			n := len(app.folder.entries)
			i := at + by
			if app.settings.wrap { return ((i % n) + n) % n }
			return i >= 0 && i < n ? i : -1
		}
		for k in 1 ..= LOAD_AHEAD {
			if i := step(app, app.index, k * l.direction); i >= 0 { append(&want, f.entries[i].path) }
		}
		for k in 1 ..= LOAD_BEHIND {
			if i := step(app, app.index, -k * l.direction); i >= 0 { append(&want, f.entries[i].path) }
		}
	}
	// (the asks go in reverse: the pool takes the newest first, so the picture shown, asked last, decodes first)
	#reverse for path in want {
		s := l.slots[path] or_else nil
		if s == nil { s = slot_ask(app, path) }
		s.used = l.follows
	}
	loader_trim(app, want[:])
}

@(private = "file")
slot_ask :: proc(app: ^App, path: string) -> ^Slot {
	heap := runtime.heap_allocator()
	l := &app.loader
	s := new(Slot, heap)
	s.path = strings.clone(path, heap)
	s.state = .Asked
	s.turn = app.turns[path] or_else 0
	s.ticket = new(Load_Ticket, heap)
	s.ticket.refs = 2
	l.slots[s.path] = s
	job := new(Load_Job, heap)
	job^ = {app = app, ticket = s.ticket, path = strings.clone(path, heap), max_side = l.max_side, headless = app.headless}
	if !tasks.add(&l.pool, load_work, job) { load_job_free(job) }
	return s
}

// The slots outside the window: one still asked is cancelled at once; a ready one stays while the pixels kept are
// under the budget, the least recently wanted going first.
@(private = "file")
loader_trim :: proc(app: ^App, want: []string) {
	l := &app.loader
	wanted :: proc(want: []string, p: string) -> bool {
		for w in want { if w == p { return true } }
		return false
	}
	held := 0
	gone := make([dynamic]^Slot, context.temp_allocator)
	for _, s in l.slots {
		if wanted(want, s.path) { held += slot_bytes(s); continue }
		if s.state == .Asked { append(&gone, s); continue }
		held += slot_bytes(s)
		// (its pixels stay for a step back; its texture goes: the graphics memory holds the window's pictures alone,
		// four 50 MP pictures with their mips are a gigabyte already. A step back makes it again in one upload)
		if s.texture != 0 {
			render.destroy_texture(&app.shared.r, s.texture)
			s.texture = 0
		}
	}
	for held > LOAD_BUDGET {
		oldest: ^Slot
		for _, s in l.slots {
			if wanted(want, s.path) || s.state == .Asked { continue }
			already := false
			for g in gone { if g == s { already = true } }
			if already { continue }
			if oldest == nil || s.used < oldest.used { oldest = s }
		}
		if oldest == nil { break }
		append(&gone, oldest)
		held -= slot_bytes(oldest)
	}
	for s in gone {
		delete_key(&l.slots, s.path)
		slot_free(app, s)
	}
}

slot_bytes :: proc(s: ^Slot) -> int {
	n := 0
	for f in s.picture.frames { n += len(f.pixels) }
	return n
}

@(private = "file")
slot_free :: proc(app: ^App, s: ^Slot) {
	heap := runtime.heap_allocator()
	// (its job, still out, sees the slot is gone)
	if s.ticket != nil {
		sync.atomic_store(&s.ticket.cancelled, true)
		ticket_release(s.ticket)
	}
	if s.texture != 0 { render.destroy_texture(&app.shared.r, s.texture) }
	picture.destroy(&s.picture, heap)
	delete(s.path, heap)
	free(s, heap)
}

// The slot of `from` is the slot of `to` now: the same file, named in the listing's form.
loader_rename :: proc(app: ^App, from, to: string) {
	l := &app.loader
	s := l.slots[from] or_else nil
	if s == nil || from == to { return }
	if other := l.slots[to] or_else nil; other != nil { return }
	heap := runtime.heap_allocator()
	delete_key(&l.slots, from)
	delete(s.path, heap)
	s.path = strings.clone(to, heap)
	l.slots[s.path] = s
}

// Every slot let go (the folder is another; a file changed under the picture shown).
loader_forget :: proc(app: ^App, path: string) {
	l := &app.loader
	if s := l.slots[path] or_else nil; s != nil {
		delete_key(&l.slots, path)
		slot_free(app, s)
	}
}

@(private = "file")
load_work :: proc(data: rawptr) {
	job := (^Load_Job)(data)
	heap := runtime.heap_allocator()
	defer if !ui.post(&job.app.main.state, load_done, job) { load_job_free(job) }
	if sync.atomic_load(&job.ticket.cancelled) { return }
	job.ran = true
	job.thread = sync.current_thread_id()
	base.blocking("galerie.load")
	start := time.tick_now()
	bytes, err := os.read_entire_file_from_path(job.path, heap)
	if err != nil { job.failure = .File; return }
	defer delete(bytes, heap)
	job.file_size = i64(len(bytes))
	job.read_ms = time.duration_milliseconds(time.tick_since(start))
	// (a read from a slow disk is long: a picture flown past meanwhile is not decoded)
	if sync.atomic_load(&job.ticket.cancelled) { return }
	start = time.tick_now()
	fonts := host.worker_fonts(&load_fonts, job.headless)
	p, failure := picture.decode(bytes, {max_side = job.max_side, fonts = &fonts.state, face = fonts.face}, heap)
	job.decode_ms = time.duration_milliseconds(time.tick_since(start))
	switch failure {
	case .None:           job.picture = p
	case .Unknown_Format: job.failure = .Format
	case .Damaged:        job.failure = .Damaged
	}
}

// On the interface's thread: the picture goes to its slot, if it is still wanted.
@(private = "file")
load_done :: proc(data: rawptr, _: u64) {
	job := (^Load_Job)(data)
	app := job.app
	defer load_job_free(job)
	l := &app.loader
	if job.ran {
		l.decodes += 1
		if job.thread == l.ui_thread { l.on_ui += 1 }
	}
	if sync.atomic_load(&job.ticket.cancelled) { return }
	s := l.slots[job.path] or_else nil
	if s == nil || s.ticket != job.ticket {
		// (its slot renamed meanwhile, loader_rename: found by its ticket among the few slots)
		s = nil
		for _, o in l.slots { if o.ticket == job.ticket { s = o; break } }
		if s == nil { return }
	}
	ticket_release(s.ticket)
	s.ticket = nil
	s.file_size, s.read_ms, s.decode_ms = job.file_size, job.read_ms, job.decode_ms
	if job.failure != .None {
		s.state, s.failure = .Failed, job.failure
	} else {
		s.state = .Ready
		s.picture, job.picture = job.picture, {}
		s.frame, s.frame_due = 0, ui.now_ms() + f64(s.picture.frames[0].delay_ms)
	}
	if s.path == current_path(app) { picture_arrived(app, s) }
	host.host_settle(&app.main)
}

@(private = "file")
load_job_free :: proc(job: ^Load_Job) {
	heap := runtime.heap_allocator()
	picture.destroy(&job.picture, heap)
	delete(job.path, heap)
	ticket_release(job.ticket)
	free(job, heap)
}

// The texture of a ready slot, made now if it is not (its first frame, or the frame the animation is at).
slot_texture :: proc(app: ^App, s: ^Slot) -> render.Texture {
	if s.state != .Ready { return 0 }
	if s.texture == 0 {
		r := &app.shared.r
		w, h := s.picture.size.x, s.picture.size.y
		s.texture = render.create_texture_rgba(r, w, h)
		if s.texture == 0 { return 0 }
		render.update_texture_rgba(r, s.texture, 0, 0, w, h, s.picture.frames[s.frame].pixels)
	}
	return s.texture
}

// After a frame that showed the picture: one neighbour's texture made, so that the next picture shows at once.
loader_upload_ahead :: proc(app: ^App) {
	cur := slot_of(app, current_path(app))
	if cur == nil || cur.texture == 0 { return }
	for _, s in app.loader.slots {
		if s.state == .Ready && s.texture == 0 && s.used == app.loader.follows {
			_ = slot_texture(app, s)
			return
		}
	}
}

// An animation's next frame when its time came; the time until the one after (0: none, or a still picture).
slot_animate :: proc(app: ^App, s: ^Slot, playing: bool) -> (wait_ms: f64) {
	if s.state != .Ready || len(s.picture.frames) < 2 || s.texture == 0 { return 0 }
	now := ui.now_ms()
	if !playing {
		s.frame_due = now + f64(s.picture.frames[s.frame].delay_ms)
		return 0
	}
	if now >= s.frame_due {
		// (a frame late by more than its delay, after a pause, goes on from now: no frames shown in a burst)
		s.frame = (s.frame + 1) % len(s.picture.frames)
		s.frame_due = max(s.frame_due, now - f64(s.picture.frames[s.frame].delay_ms)) + f64(s.picture.frames[s.frame].delay_ms)
		render.update_texture_rgba(&app.shared.r, s.texture, 0, 0, s.picture.size.x, s.picture.size.y, s.picture.frames[s.frame].pixels)
	}
	return max(1, s.frame_due - now)
}
