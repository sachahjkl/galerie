package galerie

// galerie's own source of the command palette: `@` the folder's pictures by their names (Ctrl+G). The commands and the
// settings are the toolkit's sources (actions.odin). It answers from what the interface holds: no file is read. Its list
// is made when the palette asks (its version moves with the folder), never in a frame.

import "core:fmt"
import i18n "gt:i18n"
import lucide "gt:lucide"
import "gt:ui"

Palette_Sources :: struct {
	pictures:     ui.Palette_Source,
	pictures_for: u64,   // the folder's revision the source last answered for
}

// Once, with the palette (palette_init).
palette_sources_add :: proc(app: ^App) {
	ps := &app.palette_state.sources
	ps.pictures = {
		name = "picture", title = i18n.later("Pictures"), prefix = .Go_To, searches = true, enter = i18n.later("Show"),
		read = pictures_read, mark = pictures_mark, poll = pictures_poll, act = pictures_act, user = app,
	}
	ui.palette_add(&app.palette, &ps.pictures)
}

// The palette opened on a source.
palette_open_on :: proc(app: ^App, prefix: ui.Palette_Prefix) {
	ui.palette_open(&app.palette, fmt.tprintf("%c", ui.palette_prefix_char(prefix)))
}

// Every picture of the folder; the palette's search ranks them.
@(private = "file")
pictures_read :: proc(p: ^ui.Command_Palette, src: ^ui.Palette_Source, q: ui.Palette_Question) {
	app := (^App)(src.user)
	a: ui.Palette_Answer
	al := ui.palette_answer_allocator(&a)
	items := make([dynamic]ui.Palette_Item, al)
	for e, i in app.folder.entries {
		append(&items, ui.palette_item_clone({id = fmt.tprintf("%d", i), title = e.name, icon = lucide.IMAGE}, al))
	}
	a.items = items[:]
	ui.palette_answer(q, &a)
}

// The picture shown.
@(private = "file")
pictures_mark :: proc(src: ^ui.Palette_Source, id: string) -> bool {
	app := (^App)(src.user)
	return id == fmt.tprintf("%d", app.index)
}

@(private = "file")
pictures_poll :: proc(p: ^ui.Command_Palette, src: ^ui.Palette_Source) {
	app := (^App)(src.user)
	ps := &app.palette_state.sources
	if app.folder.revision != ps.pictures_for {
		ps.pictures_for = app.folder.revision
		src.version += 1
	}
}

@(private = "file")
pictures_act :: proc(p: ^ui.Command_Palette, src: ^ui.Palette_Source, c: ui.Palette_Choice) {
	app := (^App)(src.user)
	n := 0
	for ch in c.id { n = n * 10 + int(ch - '0') }
	if n >= 0 && n < len(app.folder.entries) {
		app.mode = .Picture
		go_to(app, n)
	}
}
