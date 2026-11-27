package galerie

// The grid: the folder's pictures as cards, rows of them in a virtual list (the toolkit's ui.vlist): only the rows in
// view are built (src/md/features/grid.md). The arrows move the picture shown card by card, Enter or a double click
// shows it large; Ctrl and the wheel, or + and -, change the cards' size.

import "core:fmt"
import "core:math"
import i18n "gt:i18n"
import lucide "gt:lucide"
import "gt:ui"

// The cards' sides the zoom goes through, in ems; the first one at the start.
@(rodata) CARD_SIDES := [?]f32{9, 6, 7.5, 12, 15, 19}
CARD_GAP_EM  :: 0.5
CARD_NAME_EM :: 1.5

Grid_View :: struct {
	vl:          ui.Virtual_List,
	ids:         [dynamic]u64,   // the rows' identities: the first card's id and the row's length
	ids_version: u64,
	made_for:    [2]u64,         // the folder's revision and the cards per row the ids were made for
	cols:        int,            // cards per row, as the last build laid them out
	side:        int,            // CARD_SIDES' index
	focus:       bool,           // the next build gives the grid the keyboard
}

grid_destroy :: proc(g: ^Grid_View) {
	ui.vlist_destroy(&g.vl)
	delete(g.ids)
}

grid_build :: proc(app: ^App, em: f32) {
	g := &app.grid
	f := &app.folder
	n := len(f.entries)
	if n == 0 {
		ui.next({width = ui.fill(), height = ui.fill()})
		_ = ui.empty_state("###no_pictures", {icon = lucide.IMAGES, title = i18n.tr("No pictures in this folder")})
		return
	}
	side := math.round(em * CARD_SIDES[clamp(g.side, 0, len(CARD_SIDES) - 1)])
	gap := math.round(em * CARD_GAP_EM)
	card_h := side + math.round(em * CARD_NAME_EM)
	width: f32 = side * 4
	if b := ui.prev_box("###grid"); b != nil && b.size.x > 0 { width = b.size.x }
	cols := max(1, int((width - gap - em) / (side + gap)))
	g.cols = cols
	grid_ids(g, f, cols)
	g.vl.sel = app.index >= 0 ? app.index / cols : -1
	g.vl.list.no_typeahead = true
	ui.next({width = ui.fill(), height = ui.fill()})
	rows, ok := ui.vlist("###grid", &g.vl, g.ids[:], ids_version = g.ids_version)
	if !ok { return }
	if g.focus && g.vl.key != 0 {
		ui.set_focus(g.vl.key)
		g.focus = false
	}
	for r in rows.first ..< rows.last {
		ui.next({height = ui.px(card_h + gap), cross = .Center})
		row := ui.list_row(&g.vl, r, "", selectable = false)
		if ui.parent(row.box) {
			ui.space(CARD_GAP_EM)
			for c in 0 ..< cols {
				at := r * cols + c
				if at >= n { break }
				card(app, at, side, card_h, em)
				ui.space(CARD_GAP_EM)
			}
		}
	}
}

// The rows' identities, made again only when the folder or the cards per row changed.
@(private = "file")
grid_ids :: proc(g: ^Grid_View, f: ^Folder, cols: int) {
	if g.made_for == {f.revision, u64(cols)} && len(g.ids) > 0 { return }
	g.made_for = {f.revision, u64(cols)}
	n := len(f.entries)
	rows := (n + cols - 1) / cols
	resize(&g.ids, rows)
	for r in 0 ..< rows { g.ids[r] = f.entries[r * cols].id ~ u64(cols) }
	g.ids_version += 1
}

@(private = "file")
card :: proc(app: ^App, at: int, side, height, em: f32) {
	e := app.folder.entries[at]
	shown := at == app.index
	ui.next({width = ui.px(side), height = ui.px(height), axis = .Y, radius = em * 0.4, bg = shown ? ui.color("track") : nil})
	b := ui.build_box({.Clickable, .Draw_Hot_Effects, .Draw_Background}, fmt.tprintf("###card%d", e.id))
	ui.a11y_default(b, {role = .Button, name = e.name})
	sig := ui.signal(b)
	if sig.clicked { go_to(app, at) }
	if sig.double_clicked {
		go_to(app, at)
		app.mode = .Picture
	}
	if sig.right_clicked {
		go_to(app, at)
		picture_menu_open(app)
	}
	drag_out_follow(app, b, sig, e.path)
	if ui.parent(b) { card_body(app, e, shown, side, em) }
}

@(private = "file")
card_body :: proc(app: ^App, e: Entry, shown: bool, side, em: f32) {
	pad := math.round(em * 0.35)
	ui.space(pad / em)
	ui.next({width = ui.fill(), height = ui.px(side - 2 * pad)})
	if ui.row() {
		ui.space(pad / em)
		t := thumb_of(app, e, (side - 2 * pad) * ui.scale())
		if t != nil && t.state == .Ready {
			ui.next({width = ui.fill(), height = ui.fill()})
			_ = ui.thumb_picture("###thumb", t, em * 0.3)
		} else {
			ui.next({width = ui.fill(), height = ui.fill(), font = ui.lucide_icons(), font_size = side * 0.3, text_align = .Center})
			if ui.tags("weak") { ui.label(fmt.tprintf("%s###icon", lucide.IMAGE)) }
		}
		ui.space(pad / em)
	}
	ui.next({width = ui.fill(), height = ui.fill(), text_align = .Center, font_size = em * 0.85})
	if shown {
		ui.label(fmt.tprintf("%s###name", e.name))
	} else if ui.tags("weak") {
		ui.label(fmt.tprintf("%s###name", e.name))
	}
}

// The grid's keys, when it has the keyboard: the arrows move the picture shown, Enter shows it large, + and - the cards.
grid_keys :: proc(app: ^App) {
	g := &app.grid
	n := len(app.folder.entries)
	if n == 0 { return }
	cols := max(1, g.cols)
	at := max(app.index, 0)
	switch {
	case ui.key_press(.Right): go_to(app, min(at + 1, n - 1))
	case ui.key_press(.Left):  go_to(app, max(at - 1, 0))
	case ui.key_press(.Down):  go_to(app, min(at + cols, n - 1))
	case ui.key_press(.Up):    go_to(app, max(at - cols, 0))
	case ui.key_press(.Home):  go_to(app, 0)
	case ui.key_press(.End):   go_to(app, n - 1)
	case ui.key_press(.Return): app.mode = .Picture
	case ui.key_press(.Equal) || ui.key_press(.Equal, {.Shift}) || ui.key_press(.Num_Add): grid_zoom(app, 1)
	case ui.key_press(.Minus) || ui.key_press(.Num_Subtract): grid_zoom(app, -1)
	}
}

// The cards one size larger or smaller.
grid_zoom :: proc(app: ^App, by: int) {
	// (the sizes in their order of size: the first of CARD_SIDES is the start, not the smallest)
	order := [len(CARD_SIDES)]int{1, 2, 0, 3, 4, 5}
	k := 0
	for o, i in order { if o == app.grid.side { k = i } }
	app.grid.side = order[clamp(k + by, 0, len(order) - 1)]
}
