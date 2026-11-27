package galerie

// A picture's file dragged out to another program (src/md/features/drag-out.md): from a cell of the strip, a card of
// the grid, or from the picture with Ctrl held (a plain drag pans it). Past the system's threshold ui.drag_out_files
// starts the system's drag with the file, once per press; headless, ui.Drag_Out records the path.

import "gt:ui"

// A box's drag of the file at `path`: the system's drag once the pointer moved past the threshold.
drag_out_follow :: proc(app: ^App, b: ^ui.Box, sig: ui.Signal, path: string) {
	_, _ = ui.drag_out_files(&app.drag_out, b, sig, {path}, {.Copy, .Link})
}

// With Ctrl held, a box over the picture takes the press: its drag is the file's, not a pan.
drag_out_over_picture :: proc(app: ^App, path: string) {
	if .Ctrl not_in app.main.state.mods && app.drag_out.key == 0 { return }
	ui.next({fixed_x = 0, fixed_y = 0, width = ui.pct(1), height = ui.pct(1), cursor = .Grab})
	b := ui.build_box({.Clickable}, "###drag_out")
	drag_out_follow(app, b, ui.signal(b), path)
}
