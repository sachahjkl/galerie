package galerie

// The thumbnails of the strip and the grid. The cache is the toolkit's ui.Thumb_Cache (gui_toolkit's
// src/md/features/thumbnails.md): only the cards built ask, newest first, THUMB_THREADS at a time; an ask whose card left
// the view is dropped before it is read; the least used go over the budget; a texture is made at its first draw. A
// thumbnail is kept by its file's path, size and date (ui.thumb_key): a file changed gets a new one.
//
// A thumbnail is made by galerie's picture.thumbnail, not by the toolkit's ui.file_thumbnail_make: it turns the
// picture as its metadata says and draws a drawing (SVG), which the toolkit's does not yet (src/md/features/strip.md).
// It never asks the system's thumbnail cache: galerie reads the picture itself.

import "base:runtime"
import "core:os"
import "core:strings"
import base "gt:base"
import tasks "gt:tasks"
import "gt:ui"
import picture "picture"

THUMB_THREADS :: 2
THUMB_PX      :: 256
THUMBS_KEPT   :: 600

thumbs_options :: proc() -> ui.Thumb_Options {
	return {side = THUMB_PX, most_count = THUMBS_KEPT, most_bytes = THUMBS_KEPT * THUMB_PX * THUMB_PX * 4, asks = THUMB_THREADS}
}

thumbs_start :: proc(app: ^App) {
	ui.thumb_cache_init(&app.thumbs, thumbs_options())
	tasks.start(&app.thumb_pool, {threads = THUMB_THREADS, newest_first = true})
}

// Before the renderer goes: the asks out are let go, the textures destroyed.
thumbs_stop :: proc(app: ^App) {
	tasks.stop(&app.thumb_pool, proc(data: rawptr) { thumb_free((^Thumb_Job)(data)) })
	ui.thumb_cache_destroy(&app.thumbs)
}

// The thumbnail of an entry, asked when its card is built: nil until the cache knows it.
thumb_of :: proc(app: ^App, e: Entry, px: f32) -> ^ui.Thumb {
	return ui.thumb_cache_get(&app.thumbs, ui.thumb_key(e.path, e.size, e.modified), e.path, px)
}

// Every thumbnail made again (the debug panel's act).
thumbs_drop :: proc(app: ^App) { ui.thumb_cache_clear(&app.thumbs) }

// After the cards of a build: the cache's asks sent, the least used dropped.
thumbs_frame :: proc(app: ^App) { ui.thumb_cache_frame(&app.thumbs, thumb_ask, app) }

@(private = "file")
Thumb_Job :: struct {
	app:    ^App,
	ticket: u64,
	path:   string,   // owned
	side:   int,
	rgba:   []u8,     // owned: the answer (nil: none)
	size:   [2]int,
}

@(private = "file")
thumb_ask :: proc(user: rawptr, path: string, side: int, ticket: u64) {
	app := (^App)(user)
	a := runtime.heap_allocator()
	job := new(Thumb_Job, a)
	job^ = {app = app, ticket = ticket, path = strings.clone(path, a), side = side}
	if !tasks.add(&app.thumb_pool, thumb_run, job) { thumb_free(job) }
}

@(private = "file")
thumb_run :: proc(data: rawptr) {
	job := (^Thumb_Job)(data)
	heap := runtime.heap_allocator()
	defer if !ui.post(&job.app.main.state, thumb_done, job) { thumb_free(job) }
	base.blocking("galerie.thumbnail")
	bytes, err := os.read_entire_file_from_path(job.path, heap)
	if err != nil { return }
	defer delete(bytes, heap)
	rgba, w, h, ok := picture.thumbnail(bytes, job.side, allocator = heap)
	if ok { job.rgba, job.size = rgba, {w, h} }
}

@(private = "file")
thumb_free :: proc(job: ^Thumb_Job) {
	a := runtime.heap_allocator()
	delete(job.path, a)
	delete(job.rgba, a)
	free(job, a)
}

// The answer, on the interface's thread: the pixels (copied by the cache), or none (the card keeps its icon).
@(private = "file")
thumb_done :: proc(data: rawptr, _: u64) {
	job := (^Thumb_Job)(data)
	defer thumb_free(job)
	if job.rgba != nil {
		ui.thumb_cache_answer(&job.app.thumbs, job.ticket, job.rgba, job.size.x, job.size.y)
	} else {
		ui.thumb_cache_failed(&job.app.thumbs, job.ticket)
	}
}
