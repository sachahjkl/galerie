package galerie

// The program's own panel in the toolkit's debug window (Ctrl+Alt+Shift+D, gt:debug): the folder, the picture shown
// and the loader's window around it, the caches, the view's switches, and acts a person or a tool presses. It reads
// only what the interface's thread holds already: no system call.

import debug "gt:debug"

debug_panel_register :: proc(app: ^App) {
	debug.panel(&app.main.state, "Galerie", debug_panel, app)
}

@(private = "file")
debug_panel :: proc(app: ^App) {
	if debug.section("Folder") {
		debug.watch("folder", app.folder.dir)
		debug.watch("pictures", len(app.folder.entries))
		debug.watch("revision", app.folder.revision)
		debug.watch("listing", app.folder.listing)
		debug.watch("index", app.index)
		debug.watch("shown", current_path(app))
		if app.folder.dir != "" && debug.act("List again") { folder_list(app, app.folder.dir) }
	}
	if debug.section("Loader") {
		l := &app.loader
		debug.watch("slots", len(l.slots))
		debug.watch("decodes", l.decodes)
		debug.watch("decodes on the interface's thread", l.on_ui)
		debug.watch("largest side", l.max_side)
		debug.watch("direction", l.direction)
		if s := slot_of(app, current_path(app)); s != nil {
			debug.watch("state", s.state)
			debug.watch("read ms", s.read_ms)
			debug.watch("decode ms", s.decode_ms)
			debug.watch("frames", len(s.picture.frames))
			debug.watch("turn", s.turn)
		}
		if debug.act("Drop the pictures") {
			for p in current_paths(app) { loader_forget(app, p) }
			loader_follow(app)
		}
	}
	if debug.section("Thumbnails") {
		debug.watch("kept", len(app.thumbs.entries))
		if debug.act("Drop the thumbnails") { thumbs_drop(app) }
	}
	if debug.section("View") {
		debug.choice("mode", &app.mode)
		debug.toggle("animations play", &app.playing)
		debug.watch("zoom", app.preview.zoom)
		debug.watch("pointer on the picture", app.shown.on)
		debug.watch("pixel", app.shown.at)
	}
}

// Every path the loader holds (copied: the slots go as they are dropped).
@(private = "file")
current_paths :: proc(app: ^App) -> []string {
	list := make([dynamic]string, context.temp_allocator)
	for p in app.loader.slots { append(&list, p) }
	return list[:]
}
