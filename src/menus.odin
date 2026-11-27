package galerie

// The menus (src/md/features/menus.md): the menu bar in the title bar (File, Edit, View, Image) and the context menu
// of a picture (a right click on the picture, a cell of the strip or a card of the grid). Every line is an action of
// the table (actions.odin): its words, its keys, its icon, greyed when it cannot act, checked when it is a switch on.

import "core:fmt"
import "core:path/filepath"
import i18n "gt:i18n"
import "gt:ui"

PICTURE_MENU   :: "galerie_picture_menu"
OPEN_WITH_MENU :: "galerie_open_with_menu"

// The menus' least width, in ems.
MENU_WIDTH_EM :: 16

// The entries of the menu bar, in the title bar after the icon.
menu_bar :: proc(app: ^App, em: f32) {
	if m := ui.menu_bar_button(fmt.tprintf("%s###mb_file", i18n.tr("File"))); ui.menu(m, em * MENU_WIDTH_EM) { file_menu(app) }
	if m := ui.menu_bar_button(fmt.tprintf("%s###mb_edit", i18n.tr("Edit"))); ui.menu(m, em * MENU_WIDTH_EM) { edit_menu(app) }
	if m := ui.menu_bar_button(fmt.tprintf("%s###mb_view", i18n.tr("View"))); ui.menu(m, em * MENU_WIDTH_EM) { view_menu(app) }
	if m := ui.menu_bar_button(fmt.tprintf("%s###mb_image", i18n.tr("Image"))); ui.menu(m, em * MENU_WIDTH_EM) { image_menu(app) }
}

@(private = "file")
file_menu :: proc(app: ^App) {
	item(app, .Open)
	item(app, .Open_Folder)
	if ui.menu_submenu(i18n.tr("Recent pictures"), icon = ACTIONS[.Open].icon, disabled = len(app.settings.recent) == 0) {
		for path, i in app.settings.recent {
			if ui.menu_item(fmt.tprintf("%s###recent%d", filepath.base(path), i)).clicked { open_path(app, path) }
		}
	}
	ui.menu_separator()
	item(app, .Save_As)
	item(app, .Export)
	item(app, .Print)
	ui.menu_separator()
	item(app, .Properties)
	item(app, .Reveal)
	if ui.menu_submenu(i18n.tr("Open with"), icon = ACTIONS[.Open_With].icon, disabled = current_path(app) == "") {
		open_with_ask(app, current_path(app))
		open_with_items(app)
	}
	item(app, .Wallpaper)
	item(app, .Trash)
	ui.menu_separator()
	item(app, .Settings)
	item(app, .Quit)
}

@(private = "file")
edit_menu :: proc(app: ^App) {
	item(app, .Undo)
	item(app, .Redo)
	ui.menu_separator()
	item(app, .Copy)
	item(app, .Copy_Path)
	item(app, .Paste)
	ui.menu_separator()
	item(app, .Rename)
	item(app, .Draw)
}

@(private = "file")
view_menu :: proc(app: ^App) {
	item(app, .Zoom_In)
	item(app, .Zoom_Out)
	item(app, .Fit)
	item(app, .Fill)
	item(app, .Actual)
	ui.menu_separator()
	item(app, .Full_Screen)
	item(app, .Slideshow)
	item(app, .Play)
	ui.menu_separator()
	item(app, .Strip)
	item(app, .Grid)
	item(app, .Info)
	item(app, .Adjust)
	ui.menu_separator()
	if ui.menu_submenu(i18n.tr("Backdrop"), icon = ACTIONS[.Backdrop_Theme].icon) {
		item(app, .Backdrop_Theme)
		item(app, .Backdrop_Black)
		item(app, .Backdrop_Grey)
		item(app, .Backdrop_White)
	}
	if ui.menu_submenu(i18n.tr("Order"), icon = ACTIONS[.Sort_Name].icon) {
		item(app, .Sort_Name)
		item(app, .Sort_Date)
		item(app, .Sort_Size)
		ui.menu_separator()
		item(app, .Sort_Reverse)
	}
	item(app, .Show_Hidden)
}

@(private = "file")
image_menu :: proc(app: ^App) {
	item(app, .Rotate_Left)
	item(app, .Rotate_Right)
	item(app, .Flip_Across)
	item(app, .Flip_Down)
	ui.menu_separator()
	item(app, .Crop)
	item(app, .Resize)
	item(app, .Canvas)
	ui.menu_separator()
	item(app, .Adjust)
	if ui.menu_submenu(i18n.tr("Filters"), icon = ACTIONS[.Auto_Levels].icon) { filter_items(app) }
	ui.menu_separator()
	item(app, .Revert)
}

@(private = "file")
filter_items :: proc(app: ^App) {
	item(app, .Auto_Levels)
	item(app, .Grayscale)
	item(app, .Invert)
	ui.menu_separator()
	item(app, .Sharpen)
	item(app, .Blur)
	item(app, .Denoise)
}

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

// The menus opened at the pointer, when one is open: at the end of the window's build.
menus_build :: proc(app: ^App, em: f32) {
	if current_path(app) == "" { return }
	if ui.menu(PICTURE_MENU, em * MENU_WIDTH_EM) {
		app.menu_was_open = true
		item(app, .Copy)
		item(app, .Copy_Path)
		ui.menu_separator()
		// (in the order of the Image menu: a person finds each line where the other menu has it)
		item(app, .Rotate_Left)
		item(app, .Rotate_Right)
		item(app, .Flip_Across)
		item(app, .Flip_Down)
		item(app, .Crop)
		item(app, .Adjust)
		if ui.menu_submenu(i18n.tr("Filters"), icon = ACTIONS[.Auto_Levels].icon) { filter_items(app) }
		item(app, .Draw)
		ui.menu_separator()
		item(app, .Save_As)
		item(app, .Export)
		ui.menu_separator()
		item(app, .Reveal)
		if ui.menu_submenu(i18n.tr("Open with"), icon = ACTIONS[.Open_With].icon) { open_with_items(app) }
		item(app, .Properties)
		item(app, .Wallpaper)
		ui.menu_separator()
		item(app, .Rename)
		item(app, .Trash)
		_ = ui.shell_menu_items(&app.shell_menu, prefix = "sh", separator = true, win = app.main.win, invoke = !app.headless)
	} else if app.menu_was_open {
		app.menu_was_open = false
		ui.shell_menu_clear(&app.shell_menu)
	}
	if ui.menu(OPEN_WITH_MENU, em * MENU_WIDTH_EM) { open_with_items(app) }
}

// A line of a menu: an action, its keys and its icon from the table, greyed when it cannot act, checked when on.
@(private = "file")
item :: proc(app: ^App, a: Action) {
	c := ACTIONS[a]
	sig := ui.menu_item(i18n.tr(c.label), ui.command_shortcut(c), checked = c.toggle && action_on(app, a), disabled = !action_enabled(app, a), icon = c.icon)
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
