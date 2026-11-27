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
import fsx "gt:fsx"
import host "gt:host"
import i18n "gt:i18n"
import "gt:platform"
import png "gt:png"
import tasks "gt:tasks"
import "gt:ui"
import exif "gt:exif"
import develop "develop"
import picture "picture"

// The changes Ctrl+Z puts back, the last first.
UNDO_KEPT :: 50

Undo_Kind :: enum u8 { Trash, Turn, Recipe, Rename }

// One change to put back (app.undo) or to do again (app.redo).
Undo :: struct {
	kind:     Undo_Kind,
	path:     string,           // owned: the picture (Rename: its name after)
	in_trash: string,           // owned: Trash, where it went; Rename: its name before
	quarters: int,              // Turn: clockwise
	recipe:   develop.Recipe,   // Recipe: the edits before (in app.redo: after)
}

@(private = "file")
Edit_Kind :: enum u8 { Trash, Put_Back, Turn, Copy, Save_Drawn, Rename, Paste }

@(private = "file")
Edit_Job :: struct {
	app:      ^App,
	kind:     Edit_Kind,
	path:     string,    // owned
	in_trash: string,    // owned
	quarters: int,
	undoing:  bool,      // an undo: it is not put on the list again
	redoing:  bool,      // a redo: its undo keeps the redo list
	to:       string,    // owned: Rename's new path; Paste's folder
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
	j.to = strings.clone(job.to, heap)
	if !tasks.add(&app.edits, edit_work, j) { edit_free(j) }
}

edit_lost :: proc(data: rawptr) { edit_free((^Edit_Job)(data)) }

@(private = "file")
edit_free :: proc(j: ^Edit_Job) {
	heap := runtime.heap_allocator()
	delete(j.path, heap)
	delete(j.in_trash, heap)
	delete(j.to, heap)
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
turn_path :: proc(app: ^App, path: string, quarters: int, undoing: bool, keep_redo := false) {
	s := slot_of(app, path)
	if s != nil { s.turn += quarters }
	ui.preview_reset(&app.preview)
	// (a picture not decoded yet, or let go by the loader, goes to the edits' thread too: the job reads the file and
	// turns the view alone when it is not a JPEG that takes it. Guessing by its name undid a turn written in a
	// ".jpeg" file in the view only, the file left turned)
	if s == nil || s.state == .Asked || s.picture.format == .Jpeg {
		edit(app, {kind = .Turn, path = path, quarters = quarters, undoing = undoing, redoing = keep_redo})
		return
	}
	view_turn(app, path, quarters)
	if !undoing { undo_push(app, {kind = .Turn, path = path, quarters = quarters}, keep_redo) }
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

// F2: the picture shown renamed, its new name typed in the toolkit's prompt (rename_follow reads the answer).
rename_ask :: proc(app: ^App) {
	p := current_path(app)
	if p == "" { return }
	heap := runtime.heap_allocator()
	delete(app.rename_path, heap)
	app.rename_path = strings.clone(p, heap)
	name := filepath.base(p)
	ui.line_edit_set(&app.rename_field, name)
	// (the stem chosen, as a file manager does: the extension stays unless the person goes there)
	app.rename_field.mark, app.rename_field.cursor = 0, len(filepath.stem(name))
	ui.prompt_open(RENAME_PROMPT, &app.rename_field, {title = i18n.tr("Rename the picture"), note = i18n.tr("Its new name, in the same folder."), act = i18n.tr("Rename")})
}

RENAME_PROMPT :: "galerie_rename"

// At each build: the rename's answer.
rename_follow :: proc(app: ^App) {
	if ui.prompt_answer(RENAME_PROMPT) != .Confirmed || app.rename_path == "" { return }
	name := strings.trim_space(string(app.rename_field.buf[:]))
	if name == "" || name == filepath.base(app.rename_path) || strings.contains_any(name, "/\\") { return }
	to := fmt.tprintf("%s%c%s", filepath.dir(app.rename_path), filepath.SEPARATOR, name)
	edit(app, {kind = .Rename, path = app.rename_path, to = to})
}

// Ctrl+V: the picture on the clipboard saved as a new PNG in the folder shown, then shown.
paste_new :: proc(app: ^App) {
	dir := app.folder.dir
	if dir == "" && current_path(app) != "" { dir = filepath.dir(current_path(app)) }
	if dir == "" { return }
	edit(app, {kind = .Paste, to = dir})
}

// Ctrl+Z: the last change put back; it goes to the redo list.
undo_last :: proc(app: ^App) {
	if len(app.undo) == 0 { return }
	u := pop(&app.undo)
	defer undo_free(u)
	redo := u
	switch u.kind {
	case .Trash:  edit(app, {kind = .Put_Back, path = u.path, in_trash = u.in_trash, undoing = true})
	case .Turn:   turn_path(app, u.path, -u.quarters, true)
	case .Recipe:
		redo.recipe = recipe_of(app, u.path)
		recipe_restore(app, u.path, u.recipe)
	case .Rename: edit(app, {kind = .Rename, path = u.path, to = u.in_trash, undoing = true})
	}
	append(&app.redo, undo_clone(redo))
}

// Ctrl+Y: the last change put back done again; its undo keeps the rest of the redo list.
redo_last :: proc(app: ^App) {
	if len(app.redo) == 0 { return }
	r := pop(&app.redo)
	defer undo_free(r)
	switch r.kind {
	case .Trash:  edit(app, {kind = .Trash, path = r.path, redoing = true})
	case .Turn:   turn_path(app, r.path, r.quarters, false, keep_redo = true)
	case .Recipe: recipe_set(app, r.path, r.recipe, keep_redo = true)
	case .Rename: edit(app, {kind = .Rename, path = r.in_trash, to = r.path, redoing = true})
	}
}

// A change done: its undo. A change of the person's own (not a redo) ends the redo list.
undo_push :: proc(app: ^App, u: Undo, keep_redo := false) {
	if len(app.undo) >= UNDO_KEPT {
		undo_free(app.undo[0])
		ordered_remove(&app.undo, 0)
	}
	append(&app.undo, undo_clone(u))
	if !keep_redo { redo_clear(app) }
}

@(private = "file")
undo_clone :: proc(u: Undo) -> Undo {
	heap := runtime.heap_allocator()
	c := u
	c.path = strings.clone(u.path, heap)
	c.in_trash = strings.clone(u.in_trash, heap)
	return c
}

redo_clear :: proc(app: ^App) {
	for r in app.redo { undo_free(r) }
	clear(&app.redo)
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
	redo_clear(app)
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
		// (a person's file: on the disk when it returns, its mode and owner kept, a link written through)
		j.ok = fsx.write_atomic(j.path, out, fsx.DOCUMENT)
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
	case .Rename:
		// (never over another file: a name taken is refused)
		if os.exists(j.to) { return }
		j.ok = os.rename(j.path, j.to) == nil
	case .Paste:
		img, got := platform.clipboard_get_image(j.app.main.win, heap)
		if !got { return }
		defer delete(img.rgba, heap)
		defer delete(img.png, heap)
		stamp := time.now()
		y, mo, d := time.date(stamp)
		hh, mm, ss := time.clock(stamp)
		base_name := fmt.tprintf("%s%cPasted %04d-%02d-%02d %02d.%02d.%02d.png", j.to, filepath.SEPARATOR, y, int(mo), d, hh, mm, ss)
		j.out = free_name(base_name, "", heap)
		data := img.png != nil ? img.png : png.encode(img.rgba, img.size.x, img.size.y, allocator = heap)
		if img.png == nil { defer delete(data, heap) }
		j.ok = fsx.write_atomic(j.out, data, fsx.DOCUMENT)
	case .Save_Drawn:
		j.out = free_name(j.path, "drawn", heap)
		data := png.encode(j.rgba, j.size.x, j.size.y, allocator = heap)
		defer delete(data, heap)
		j.ok = fsx.write_atomic(j.out, data, fsx.DOCUMENT)
	}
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
		name: string
		switch {
		case word == "" && n == 1: name = fmt.tprintf("%s.png", stem)
		case word == "":           name = fmt.tprintf("%s (%d).png", stem, n)
		case n == 1:               name = fmt.tprintf("%s (%s).png", stem, word)
		case:                      name = fmt.tprintf("%s (%s %d).png", stem, word, n)
		}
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
		undo_push(app, {kind = .Trash, path = j.path, in_trash = j.in_trash}, j.redoing)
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
			// (the file holds the turn now: its pixels are decoded again with it, and the view's turn is the view's own;
			// an edit's pixels too)
			loader_forget(app, j.path)
			edit_forget(app, j.path)
			if current_path(app) == j.path { loader_follow(app) }
		}
		if !j.undoing { undo_push(app, {kind = .Turn, path = j.path, quarters = j.quarters}, j.redoing) }
	case .Copy:
		if !j.ok { say(app, i18n.tr("%s cannot be copied"), name); return }
		platform.clipboard_set(app.main.win, {image = platform.Clipboard_Image{rgba = j.rgba, size = j.size, png = j.png}})
		ui.announce(&app.announcer, .Good, i18n.tr("The picture is copied"))
	case .Rename:
		if !j.ok { say(app, i18n.tr("%s cannot be renamed: the name is taken or the folder refuses"), name); return }
		edit_renamed(app, j.path, j.to)
		if !j.undoing { undo_push(app, {kind = .Rename, path = j.to, in_trash = j.path}, j.redoing) }
		folder_list(app, j.to)
	case .Paste:
		if !j.ok { say(app, i18n.tr("The clipboard holds no picture")); return }
		ui.announce(&app.announcer, .Good, fmt.tprintf(i18n.tr("Pasted as %s"), filepath.base(j.out)))
		folder_list(app, j.out)
	case .Save_Drawn:
		if !j.ok { say(app, i18n.tr("%s cannot be written"), filepath.base(j.out)); return }
		ui.announce(&app.announcer, .Good, fmt.tprintf(i18n.tr("Saved as %s"), filepath.base(j.out)))
		folder_list(app, j.out)
	}
}

// A picture renamed: its slot, its edits and its view's turn follow it.
@(private = "file")
edit_renamed :: proc(app: ^App, from, to: string) {
	heap := runtime.heap_allocator()
	loader_rename(app, from, to)
	if r, edited := app.edit.recipes[from]; edited {
		recipe_restore(app, from, {})
		recipe_restore(app, to, r)
	}
	if q, turned := app.turns[from]; turned {
		if k, _ := delete_key(&app.turns, from); k != "" { delete(k, heap) }
		view_turn(app, to, q)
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
