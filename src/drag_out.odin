package galerie

// A picture's file dragged out to another program (src/md/features/drag-out.md): from a cell of the strip, or from the
// picture with Ctrl held (a plain drag pans it). Past the system's threshold the system's drag starts with the file;
// it holds the thread until it ends, as the toolkit's file tree does. Headless, the drag is noted, never started.

import "core:strings"
import "gt:platform"
import "gt:ui"

// One drag a press: the box whose press already started one.
Drag_Out :: struct {
	key:     ui.Key,
	started: bool,
}

// A box's drag of the file at `path`: the system's drag once the pointer moved past the threshold.
drag_out_follow :: proc(app: ^App, b: ^ui.Box, sig: ui.Signal, path: string) {
	d := &app.drag_out
	if !sig.dragging {
		if d.key == b.key { d^ = {} }
		return
	}
	if d.key == b.key && d.started { return }
	limit := platform.drag_threshold(app.main.win)
	if abs(sig.drag_delta.x) < limit.x && abs(sig.drag_delta.y) < limit.y { return }
	d^ = {key = b.key, started = true}
	if app.headless {
		append(&app.dragged, strings.clone(path))
		return
	}
	data: platform.Drag_Data
	data.files = make([dynamic]string, 0, 1, context.temp_allocator)
	append(&data.files, path)
	_, _ = platform.drag_start(app.main.win, data, {.Copy, .Link})
}

// With Ctrl held, a box over the picture takes the press: its drag is the file's, not a pan.
drag_out_over_picture :: proc(app: ^App, path: string) {
	if .Ctrl not_in app.main.state.mods && app.drag_out.key == 0 { return }
	ui.next({fixed_x = 0, fixed_y = 0, width = ui.pct(1), height = ui.pct(1), cursor = .Grab})
	b := ui.build_box({.Clickable}, "###drag_out")
	drag_out_follow(app, b, ui.signal(b), path)
}
