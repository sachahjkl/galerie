package galerie

// The folder shown: its pictures in the order the settings say, read and sorted on the lister's thread, never on the
// interface's thread (src/md/data/folder.md). (Its own pool, not the toolkit's chores: a listing must never wait
// behind a dialog's work, and the newest asked runs first.) An open names a picture or a folder; the listing that comes back says where that
// picture is in it. Until it comes, the picture asked is shown alone: its decode starts at once, beside the listing.

import "base:runtime"
import "core:hash"
import "core:os"
import "core:path/filepath"
import "core:slice"
import "core:strings"
import "core:time"
import base "gt:base"
import desktop "gt:desktop"
import host "gt:host"
import i18n "gt:i18n"
import tasks "gt:tasks"
import "gt:ui"
import picture "picture"

// A picture of the folder. Its strings are the heap's, the folder's own.
Entry :: struct {
	name:     string,
	path:     string,
	size:     i64,
	modified: i64,   // milliseconds since 1970 (the thumbnails' key: a changed file gets a new one)
	id:       u64,   // the path's hash: the grid's and the strip's identities
}

Folder :: struct {
	dir:      string,             // owned; "": none
	entries:  [dynamic]Entry,
	revision: u64,                // moves with every new listing and every entry removed
	ticket:   u64,                // the listing asked last: an older answer is dropped
	listing:  bool,               // a listing is on its way
	failed:   bool,               // the folder could not be read
}

// One listing, carried to the task and back. Its memory is the heap's: it crosses threads.
@(private = "file")
Listing :: struct {
	app:     ^App,
	ticket:  u64,
	path:    string,   // what was opened: a picture or a folder (owned)
	sort:    Sort,
	reverse: bool,
	hidden:  bool,     // the names that start with a dot are listed too
	// the answer
	dir:     string,   // owned
	entries: []Entry,  // owned, each string too
	index:   int,      // where the picture opened is (0 for a folder; -1: not in it)
	ok:      bool,
}

// Lists the folder of `path` (a picture: its folder, and where it is in it; a folder: its pictures from the first).
folder_list :: proc(app: ^App, path: string) {
	heap := runtime.heap_allocator()
	f := &app.folder
	f.ticket += 1
	f.listing = true
	l := new(Listing, heap)
	l^ = {app = app, ticket = f.ticket, path = strings.clone(path, heap), sort = app.settings.sort, reverse = app.settings.reverse, hidden = app.settings.hidden}
	if !tasks.add(&app.lister, listing_work, l) { listing_free(l) }
}

// When the program ends: what waits is let go.
folder_stop :: proc(app: ^App) { tasks.stop(&app.lister, proc(data: rawptr) { listing_free((^Listing)(data)) }) }

// The settings' order changed: the folder is listed again around the picture shown.
folder_sort_again :: proc(app: ^App) {
	if app.folder.dir == "" { return }
	if p := current_path(app); p != "" { folder_list(app, p) } else { folder_list(app, app.folder.dir) }
}

@(private = "file")
listing_work :: proc(data: rawptr) {
	l := (^Listing)(data)
	defer if !ui.post(&l.app.main.state, listing_done, l) { listing_free(l) }
	context.allocator = runtime.heap_allocator()
	base.blocking("galerie.listing")
	dir := l.path
	opened := ""
	if !os.is_directory(l.path) {
		dir = filepath.dir(l.path)
		opened = l.path
	}
	infos, err := os.read_all_directory_by_path(dir, context.temp_allocator)
	if err != nil { return }
	list := make([dynamic]Entry)
	for fi in infos {
		if fi.type == .Directory || !picture.name_shows(fi.name) { continue }
		// (a hidden picture opened by its path is shown, its folder's other hidden ones not)
		if !l.hidden && strings.has_prefix(fi.name, ".") && fi.fullpath != opened { continue }
		append(&list, Entry{
			name = strings.clone(fi.name), path = strings.clone(fi.fullpath), size = fi.size,
			modified = time.to_unix_nanoseconds(fi.modification_time) / 1e6,
			id = hash.fnv64a(transmute([]u8)fi.fullpath),
		})
	}
	entries_sort(list[:], l.sort, l.reverse)
	l.index = opened == "" ? 0 : -1
	// (the listing's form wins: on Windows the same file may be named with another case or a short 8.3 folder,
	// which desktop.same_path settles, reading the disk: here, never on the interface's thread)
	for e, i in list { if opened != "" && (e.path == opened || desktop.same_path(e.path, opened)) { l.index = i; break } }
	l.dir = strings.clone(dir)
	l.entries = list[:]
	l.ok = true
}

// In `sort`'s order, the reverse when asked; equal keys by name.
entries_sort :: proc(list: []Entry, sort: Sort, reverse: bool) {
	switch sort {
	case .Name:
		slice.sort_by(list, proc(a, b: Entry) -> bool { return natural_compare(a.name, b.name) < 0 })
	case .Date:
		slice.sort_by(list, proc(a, b: Entry) -> bool { return a.modified != b.modified ? a.modified < b.modified : natural_compare(a.name, b.name) < 0 })
	case .Size:
		slice.sort_by(list, proc(a, b: Entry) -> bool { return a.size != b.size ? a.size < b.size : natural_compare(a.name, b.name) < 0 })
	}
	if reverse { slice.reverse(list) }
}

// Names as a person orders them: the letters without case, the digits as numbers (2 before 10).
natural_compare :: proc(a, b: string) -> int {
	i, j := 0, 0
	for i < len(a) && j < len(b) {
		ca, cb := a[i], b[j]
		if is_digit(ca) && is_digit(cb) {
			si, sj := i, j
			for i < len(a) && a[i] == '0' { i += 1 }
			for j < len(b) && b[j] == '0' { j += 1 }
			ni, nj := i, j
			for i < len(a) && is_digit(a[i]) { i += 1 }
			for j < len(b) && is_digit(b[j]) { j += 1 }
			// (more digits is larger; as many: the first that differs)
			if i - ni != j - nj { return i - ni < j - nj ? -1 : 1 }
			if c := strings.compare(a[ni:i], b[nj:j]); c != 0 { return c }
			if i - si != j - sj { return i - si < j - sj ? -1 : 1 }   // (fewer leading zeros first)
			continue
		}
		la, lb := lower(ca), lower(cb)
		if la != lb { return la < lb ? -1 : 1 }
		i += 1
		j += 1
	}
	switch {
	case i < len(a): return 1
	case j < len(b): return -1
	}
	return strings.compare(a, b)
}

@(private = "file") is_digit :: proc(c: u8) -> bool { return c >= '0' && c <= '9' }
@(private = "file") lower :: proc(c: u8) -> u8 { return c >= 'A' && c <= 'Z' ? c + 32 : c }

// On the interface's thread: the newest listing replaces the folder; the picture shown keeps its place.
@(private = "file")
listing_done :: proc(data: rawptr, _: u64) {
	l := (^Listing)(data)
	app := l.app
	defer listing_free(l)
	f := &app.folder
	if l.ticket != f.ticket { return }
	f.listing = false
	if !l.ok {
		f.failed = true
		say(app, i18n.tr("%s cannot be read"), l.path)
		host.host_settle(&app.main)
		return
	}
	folder_clear(f)
	f.failed = false
	f.dir, l.dir = l.dir, ""
	for e in l.entries { append(&f.entries, e) }
	delete(l.entries, runtime.heap_allocator())
	l.entries = nil
	f.revision += 1
	switch {
	case l.index >= 0:
		// (the picture opened, named in another form than the listing's: its slot takes the listing's name, so that it
		// is not decoded again)
		if app.index < 0 && app.opening != "" && app.opening != f.entries[l.index].path {
			loader_rename(app, app.opening, f.entries[l.index].path)
		}
		go_to(app, l.index)
	case len(f.entries) > 0:
		// (the picture opened is not one of the folder's: the first)
		go_to(app, 0)
	case:
		go_to(app, -1)
	}
	host.host_settle(&app.main)
}

@(private = "file")
listing_free :: proc(l: ^Listing) {
	heap := runtime.heap_allocator()
	delete(l.path, heap)
	delete(l.dir, heap)
	for e in l.entries { entry_free(e) }
	delete(l.entries, heap)
	free(l, heap)
}

entry_free :: proc(e: Entry) {
	heap := runtime.heap_allocator()
	delete(e.name, heap)
	delete(e.path, heap)
}

folder_clear :: proc(f: ^Folder) {
	heap := runtime.heap_allocator()
	for e in f.entries { entry_free(e) }
	clear(&f.entries)
	delete(f.dir, heap)
	f.dir = ""
}

folder_destroy :: proc(f: ^Folder) {
	folder_clear(f)
	delete(f.entries)
}

// The entry at `i` leaves the folder (it went to the trash); the order of the others stays.
folder_remove :: proc(f: ^Folder, i: int) {
	if i < 0 || i >= len(f.entries) { return }
	entry_free(f.entries[i])
	ordered_remove(&f.entries, i)
	f.revision += 1
}
