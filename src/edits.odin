package galerie

// What galerie changes on the disk, one change at a time on the edits' thread, in the order asked
// (src/md/features/edits.md): a picture to the trash and back, a turn written in a JPEG's metadata (its pixels never
// touched), the picture on the clipboard, a copy drawn on. Each answer comes back with ui.post; Ctrl+Z undoes the last
// change that has an undo.

import "base:runtime"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strings"
import "core:time"
import base "gt:base"
import host "gt:host"
import i18n "gt:i18n"
import "gt:platform"
import png "gt:png"
import tasks "gt:tasks"
import "gt:ui"
import exif "exif"
import picture "picture"

// The changes Ctrl+Z puts back, the last first.
UNDO_KEPT :: 50

Undo_Kind :: enum u8 { Trash, Turn }

Undo :: struct {
	kind:     Undo_Kind,
	path:     string,   // owned: the picture
	in_trash: string,   // owned: Trash, where it went
	quarters: int,      // Turn: clockwise
}

@(private = "file")
Edit_Kind :: enum u8 { Trash, Put_Back, Turn, Copy, Save_Drawn }

@(private = "file")
Edit_Job :: struct {
	app:      ^App,
	kind:     Edit_Kind,
	path:     string,    // owned
	in_trash: string,    // owned
	quarters: int,
	undoing:  bool,      // an undo: it is not put on the list again
	rgba:     []u8,      // owned: Save_Drawn's picture; Copy's answer
	size:     [2]int,
	// the answers
	ok:       bool,
	turned:   exif.Write_Result,
	file:     [2]i64,    // the file after the change: its size, its date (ms)
	png:      []u8,      // owned: Copy's
	out:      string,    // owned: Save_Drawn's file
}

@(private = "file")
edit :: proc(app: ^App, job: Edit_Job) {
	heap := runtime.heap_allocator()
	j := new(Edit_Job, heap)
	j^ = job
	j.app = app
	j.path = strings.clone(job.path, heap)
	j.in_trash = strings.clone(job.in_trash, heap)
	if !tasks.add(&app.edits, edit_work, j) { edit_free(j) }
}

edit_lost :: proc(data: rawptr) { edit_free((^Edit_Job)(data)) }

@(private = "file")
edit_free :: proc(j: ^Edit_Job) {
	heap := runtime.heap_allocator()
	delete(j.path, heap)
	delete(j.in_trash, heap)
	delete(j.rgba, heap)
	delete(j.png, heap)
	delete(j.out, heap)
	free(j, heap)
}

////////////////////////////////
// What the interface asks

// The picture shown to the trash; Ctrl+Z puts it back.
trash_current :: proc(app: ^App) {
	if p := current_path(app); p != "" { edit(app, {kind = .Trash, path = p}) }
}

// The picture shown turned by quarters, clockwise. The view turns at once; a JPEG's file gets it in its metadata, any
// other keeps its pixels and is turned in the view for as long as galerie runs.
turn_current :: proc(app: ^App, quarters: int) {
	p := current_path(app)
	if p == "" { return }
	turn_path(app, p, quarters, false)
}

@(private = "file")
turn_path :: proc(app: ^App, path: string, quarters: int, undoing: bool) {
	s := slot_of(app, path)
	if s != nil { s.turn += quarters }
	ui.preview_reset(&app.preview)
	// (a picture not decoded yet, or let go by the loader, goes to the edits' thread too: the job reads the file and
	// turns the view alone when it is not a JPEG that takes it. Guessing by its name undid a turn written in a
	// ".jpeg" file in the view only, the file left turned)
	if s == nil || s.state == .Asked || s.picture.format == .Jpeg {
		edit(app, {kind = .Turn, path = path, quarters = quarters, undoing = undoing})
		return
	}
	view_turn(app, path, quarters)
	if !undoing { undo_push(app, {kind = .Turn, path = path, quarters = quarters}) }
}

// A turn the file does not hold: kept by path for the pictures decoded again.
@(private = "file")
view_turn :: proc(app: ^App, path: string, quarters: int) {
	heap := runtime.heap_allocator()
	if k, v, just, _ := map_entry(&app.turns, path); just {
		k^ = strings.clone(path, heap)
		v^ = quarters
	} else {
		v^ += quarters
	}
}

// The picture shown on the clipboard, at its whole size (read and decoded again on the edits' thread: the slot's pixels
// may be reduced, and stay the interface's).
copy_current :: proc(app: ^App) {
	if p := current_path(app); p != "" { edit(app, {kind = .Copy, path = p}) }
}

// The picture shown in the toolkit's mark editor; Done saves a copy beside it, "<name> (drawn).png".
draw_on_current :: proc(app: ^App) {
	s := slot_of(app, current_path(app))
	if s == nil || s.state != .Ready { return }
	done :: proc(rgba: []u8, size: [2]int, ok: bool, user: rawptr) {
		app := (^App)(user)
		if !ok { return }
		p := current_path(app)
		if p == "" { delete(rgba, runtime.heap_allocator()); return }
		heap := runtime.heap_allocator()
		j := new(Edit_Job, heap)
		j^ = {app = app, kind = .Save_Drawn, path = strings.clone(p, heap), rgba = rgba, size = size}
		if !tasks.add(&app.edits, edit_work, j) { edit_free(j) }
	}
	p := s.picture
	ui.mark_editor_dialog(&app.main.state, p.frames[s.frame].pixels, p.size.x, p.size.y, {}, done, app, i18n.tr("Draw on a copy"))
}

// Ctrl+Z: the last change put back.
undo_last :: proc(app: ^App) {
	if len(app.undo) == 0 { return }
	u := pop(&app.undo)
	defer undo_free(u)
	switch u.kind {
	case .Trash: edit(app, {kind = .Put_Back, path = u.path, in_trash = u.in_trash, undoing = true})
	case .Turn:  turn_path(app, u.path, -u.quarters, true)
	}
}

@(private = "file")
undo_push :: proc(app: ^App, u: Undo) {
	heap := runtime.heap_allocator()
	if len(app.undo) >= UNDO_KEPT {
		undo_free(app.undo[0])
		ordered_remove(&app.undo, 0)
	}
	append(&app.undo, Undo{kind = u.kind, path = strings.clone(u.path, heap), in_trash = strings.clone(u.in_trash, heap), quarters = u.quarters})
}

@(private = "file")
undo_free :: proc(u: Undo) {
	heap := runtime.heap_allocator()
	delete(u.path, heap)
	delete(u.in_trash, heap)
}

undo_clear :: proc(app: ^App) {
	for u in app.undo { undo_free(u) }
	clear(&app.undo)
}

////////////////////////////////
// On the edits' thread

@(private = "file")
edit_work :: proc(data: rawptr) {
	j := (^Edit_Job)(data)
	heap := runtime.heap_allocator()
	defer if !ui.post(&j.app.main.state, edit_done, j) { edit_free(j) }
	base.blocking("galerie.edit")
	switch j.kind {
	case .Trash:
		j.in_trash, j.ok = platform.move_to_trash(j.path, heap)
	case .Put_Back:
		j.ok = platform.put_back(j.in_trash, j.path)
	case .Turn:
		bytes, err := os.read_entire_file_from_path(j.path, heap)
		if err != nil { return }
		defer delete(bytes, heap)
		info := exif.read(bytes, context.temp_allocator)
		t := exif.orientation_turn(info.orientation)
		t.quarters += j.quarters
		out, result := exif.set_orientation(bytes, exif.turn_orientation(t), heap)
		j.turned = result
		if result == .Refused { j.ok = true; return }
		defer delete(out, heap)
		j.ok = write_beside(j.path, out)
		if j.ok { j.file = file_stamp(j.path) }
	case .Copy:
		bytes, err := os.read_entire_file_from_path(j.path, heap)
		if err != nil { return }
		defer delete(bytes, heap)
		p, failure := picture.decode(bytes, {still = true}, heap)
		if failure != .None { return }
		defer picture.destroy(&p, heap)
		j.rgba = p.frames[0].pixels
		p.frames[0].pixels = nil
		j.size = p.size
		j.png = png.encode(j.rgba, j.size.x, j.size.y, .Fast, heap)
		j.ok = true
	case .Save_Drawn:
		j.out = free_name(j.path, "drawn", heap)
		data := png.encode(j.rgba, j.size.x, j.size.y, allocator = heap)
		defer delete(data, heap)
		j.ok = os.write_entire_file(j.out, data) == nil
	}
}

// Writes `data` in place of `path`: beside it first, then renamed over it, so that a failure leaves the file whole.
// A link is followed (the file it names is written, the link stays a link) and the file keeps its permissions. Its
// date becomes now: the thumbnails know a changed file by it.
write_beside :: proc(path: string, data: []u8) -> bool {
	target := path
	for _ in 0 ..< 8 {
		fi, err := os.lstat(target, context.temp_allocator)
		if err != nil || fi.type != .Symlink { break }
		to, link_err := os.read_link(target, context.temp_allocator)
		if link_err != nil { return false }
		if !filepath.is_abs(to) { to, _ = filepath.join({filepath.dir(target), to}, context.temp_allocator) }
		target = to
	}
	fi, err := os.stat(target, context.temp_allocator)
	if err != nil { return false }
	tmp := fmt.tprintf("%s.galerie-%d", target, time.now()._nsec)
	if os.write_entire_file(tmp, data) != nil {
		_ = os.remove(tmp)
		return false
	}
	if os.chmod(tmp, fi.mode) != nil || os.rename(tmp, target) != nil {
		_ = os.remove(tmp)
		return false
	}
	return true
}

@(private = "file")
file_stamp :: proc(path: string) -> [2]i64 {
	fi, err := os.stat(path, context.temp_allocator)
	if err != nil { return {} }
	return {fi.size, time.to_unix_nanoseconds(fi.modification_time) / 1e6}
}

// "<stem> (<word>).png" beside `path`, with a number when that name is taken.
@(private = "file")
free_name :: proc(path, word: string, allocator: runtime.Allocator) -> string {
	dir := filepath.dir(path)
	stem := filepath.stem(filepath.base(path))
	for n in 1 ..< 1000 {
		name := n == 1 ? fmt.tprintf("%s (%s).png", stem, word) : fmt.tprintf("%s (%s %d).png", stem, word, n)
		full := fmt.tprintf("%s%c%s", dir, filepath.SEPARATOR, name)
		if !os.exists(full) { return strings.clone(full, allocator) }
	}
	return fmt.aprintf("%s%c%s (%s).png", dir, filepath.SEPARATOR, stem, word, allocator = allocator)
}

////////////////////////////////
// The answers, on the interface's thread

@(private = "file")
edit_done :: proc(data: rawptr, _: u64) {
	j := (^Edit_Job)(data)
	app := j.app
	defer edit_free(j)
	defer host.host_settle(&app.main)
	name := filepath.base(j.path)
	switch j.kind {
	case .Trash:
		if !j.ok { say(app, i18n.tr("%s cannot go to the trash"), name); return }
		at := entry_index(app, j.path)
		shown := current_path(app) == j.path
		loader_forget(app, j.path)
		folder_remove(&app.folder, at)
		if shown {
			if len(app.folder.entries) == 0 { go_to(app, -1) } else {
				app.index = -1
				go_to(app, min(at, len(app.folder.entries) - 1))
			}
		} else if at >= 0 && at < app.index {
			app.index -= 1
		}
		undo_push(app, {kind = .Trash, path = j.path, in_trash = j.in_trash})
		ui.announce(&app.announcer, .Info, fmt.tprintf(i18n.tr("%s is in the trash"), name), i18n.tr("Ctrl+Z puts it back"), action = proc(user: rawptr) { undo_last((^App)(user)) }, user = app)
	case .Put_Back:
		if !j.ok { say(app, i18n.tr("%s cannot be put back: a file has its name"), name); return }
		folder_list(app, j.path)
		say(app, i18n.tr("%s is back"), name)
	case .Turn:
		if !j.ok {
			say(app, i18n.tr("%s cannot be written: it is turned in the view only"), name)
			view_turn(app, j.path, j.quarters)
		} else if j.turned == .Refused {
			view_turn(app, j.path, j.quarters)
		} else {
			entry_stamp(app, j.path, j.file)
		}
		if !j.undoing { undo_push(app, {kind = .Turn, path = j.path, quarters = j.quarters}) }
	case .Copy:
		if !j.ok { say(app, i18n.tr("%s cannot be copied"), name); return }
		platform.clipboard_set(app.main.win, {image = platform.Clipboard_Image{rgba = j.rgba, size = j.size, png = j.png}})
		ui.announce(&app.announcer, .Good, i18n.tr("The picture is copied"))
	case .Save_Drawn:
		if !j.ok { say(app, i18n.tr("%s cannot be written"), filepath.base(j.out)); return }
		ui.announce(&app.announcer, .Good, fmt.tprintf(i18n.tr("Saved as %s"), filepath.base(j.out)))
		folder_list(app, j.out)
	}
}

// Where a path is in the folder (-1: not there). The picture shown is looked at first: the edits are its.
entry_index :: proc(app: ^App, path: string) -> int {
	if app.index >= 0 && app.index < len(app.folder.entries) && app.folder.entries[app.index].path == path { return app.index }
	for e, i in app.folder.entries { if e.path == path { return i } }
	return -1
}

// A file changed by an edit: its new size and date, so that its thumbnail is made again.
@(private = "file")
entry_stamp :: proc(app: ^App, path: string, file: [2]i64) {
	if file == {} { return }
	if i := entry_index(app, path); i >= 0 {
		app.folder.entries[i].size, app.folder.entries[i].modified = file[0], file[1]
	}
}
