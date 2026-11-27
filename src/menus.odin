package galerie

// The context menu: a right click on the picture, a card of the grid or a cell of the strip shows that picture and
// opens its menu. Its items are the actions of actions.odin (their labels, keys and icons), then the system's own
// actions for the file:
//
//   Copy the picture             Ctrl+C
//   Copy the path                Ctrl+Shift+C
//   Turn right / left            R, Shift+R
//   Draw on a copy…              Ctrl+E
//   Show in folder
//   Open with  ▸                 the applications the system knows for the picture, with their icons (ui.Open_With)
//   Move to the trash            Delete

import i18n "gt:i18n"
import "gt:ui"

PICTURE_MENU   :: "galerie_picture_menu"
OPEN_WITH_MENU :: "galerie_open_with_menu"

// The menus' least width, in ems.
MENU_WIDTH_EM :: 16

// The menu of the picture shown, at the pointer.
picture_menu_open :: proc(app: ^App) {
	p := current_path(app)
	if p == "" { return }
	ui.shell_menu_clear(&app.shell_menu)
	open_with_ask(app, p)
	if !app.headless {
		excluded := ui.SHELL_MENU_DEFAULT_EXCLUDE
		_ = ui.shell_menu_query(&app.shell_menu, &app.main.state, {paths = {p}, exclude_verbs = excluded[:]})
	}
	ui.menu_open(PICTURE_MENU, ui.mouse_pos())
}

// The menus, when one is open: at the end of the window's build.
menus_build :: proc(app: ^App, em: f32) {
	if current_path(app) == "" { return }
	if ui.menu(PICTURE_MENU, em * MENU_WIDTH_EM) {
		app.menu_was_open = true
		item(app, .Copy)
		item(app, .Copy_Path)
		ui.menu_separator()
		item(app, .Rotate_Right)
		item(app, .Rotate_Left)
		item(app, .Draw)
		ui.menu_separator()
		item(app, .Reveal)
		if ui.menu_submenu(i18n.tr("Open with"), icon = ACTIONS[.Open_With].icon) { open_with_items(app) }
		ui.menu_separator()
		item(app, .Trash)
		_ = ui.shell_menu_items(&app.shell_menu, prefix = "sh", separator = true, win = app.main.win, invoke = !app.headless)
	} else if app.menu_was_open {
		app.menu_was_open = false
		ui.shell_menu_clear(&app.shell_menu)
	}
	if ui.menu(OPEN_WITH_MENU, em * MENU_WIDTH_EM) { open_with_items(app) }
}

// A line of a menu: an action, its keys and its icon from the table, greyed when it cannot act.
@(private = "file")
item :: proc(app: ^App, a: Action) {
	c := ACTIONS[a]
	sig := ui.menu_item(i18n.tr(c.label), ui.command_shortcut(c), disabled = !action_enabled(app, a), icon = c.icon)
	ui.act_command(sig.box, c.id)   // (a menu filtered by its letters builds no row: act_command takes nil)
	if sig.clicked { action_run(app, a) }
}

// The applications for the picture, with their icons, its default first. The one chosen starts through launch: the
// tests note it, and a failure is said in the status bar as the other launches'.
@(private = "file")
open_with_items :: proc(app: ^App) {
	if !ui.open_with_items(&app.open_with, "ow") { return }
	if h, ok := ui.open_with_chosen(&app.open_with); ok { launch(app, .Open_With, app.open_with.path, h.id, h.name) }
}
