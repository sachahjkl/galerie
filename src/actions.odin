package galerie

// Every act of the program, named once: its label, group, keys and icon (gui_toolkit's commands). The same table gives
// the keys, the tools' tips, the command palette (Ctrl+K) and the sheet of the keys (F1).

import "core:slice"
import i18n "gt:i18n"
import lucide "gt:lucide"
import "gt:platform"
import prefs_page "gt:prefs_page"
import "gt:ui"

Action :: enum u8 {
	Open,
	Open_Folder,
	Next,
	Previous,
	First,
	Last,
	Go_To,
	Zoom_In,
	Zoom_Out,
	Fit,
	Actual,
	Fill,
	Rotate_Right,
	Rotate_Left,
	Grid,
	Info,
	Strip,
	Slideshow,
	Play,
	Trash,
	Undo,
	Copy,
	Copy_Path,
	Open_With,
	Reveal,
	Draw,
	Sort_Name,
	Sort_Date,
	Sort_Size,
	Sort_Reverse,
	Settings,
	Shortcuts,
	// the program's own (program_actions.odin): the suite's commands, by its ids and keys
	New_Window,
	Minimize,
	Maximize,
	Full_Screen,
	Check_Updates,
	Update_Install,
	Update_Restart,
	About,
	Website,
	Report,
	Changelog,
	Settings_Folder,
	Version_Copy,
	Theme_Next,
	Theme_Previous,
	Density,
	Animations,
	Text_Bigger,
	Text_Smaller,
	Text_Reset,
	Restart,
	Quit,
}

ACTIONS := [Action]ui.Command{
	.Open          = {id = "open", label = i18n.later("Open a picture…"), group = i18n.later("Pictures"), keys = {{.O, {.Ctrl}}}, icon = lucide.FOLDER_OPEN, tags = {"file", "load", "image", "photo"}, scope = .Window},
	.Open_Folder   = {id = "open_folder", label = i18n.later("Open a folder…"), group = i18n.later("Pictures"), keys = {{.O, {.Ctrl, .Shift}}}, icon = lucide.FOLDER, tags = {"directory", "album", "gallery"}, scope = .Window},
	.Next          = {id = "next", label = i18n.later("Next picture"), group = i18n.later("Go"), keys = {{.Right, {}}, {.Page_Down, {}}, {.Space, {}}}, icon = lucide.CHEVRON_RIGHT, tags = {"forward", "following"}},
	.Previous      = {id = "previous", label = i18n.later("Previous picture"), group = i18n.later("Go"), keys = {{.Left, {}}, {.Page_Up, {}}, {.Backspace, {}}}, icon = lucide.CHEVRON_LEFT, tags = {"back"}},
	.First         = {id = "first", label = i18n.later("First picture"), group = i18n.later("Go"), keys = {{.Home, {}}}, icon = lucide.CHEVRONS_LEFT, tags = {"start", "beginning"}},
	.Last          = {id = "last", label = i18n.later("Last picture"), group = i18n.later("Go"), keys = {{.End, {}}}, icon = lucide.CHEVRONS_RIGHT, tags = {"end"}},
	.Go_To         = {id = "go_to", label = i18n.later("Go to a picture by its name…"), group = i18n.later("Go"), keys = {{.G, {.Ctrl}}}, icon = lucide.SEARCH, tags = {"find", "jump", "name"}, scope = .Window},
	.Zoom_In       = {id = "zoom_in", label = i18n.later("Zoom in"), group = i18n.later("View"), keys = {{.Equal, {}}, {.Equal, {.Shift}}, {.Num_Add, {}}}, icon = lucide.ZOOM_IN, tags = {"bigger", "magnify", "enlarge"}},
	.Zoom_Out      = {id = "zoom_out", label = i18n.later("Zoom out"), group = i18n.later("View"), keys = {{.Minus, {}}, {.Num_Subtract, {}}}, icon = lucide.ZOOM_OUT, tags = {"smaller", "reduce"}},
	.Fit           = {id = "fit", label = i18n.later("Fit the window"), group = i18n.later("View"), keys = {{.N0, {}}, {.N0, {.Ctrl}}}, icon = lucide.MINIMIZE_2, tags = {"zoom", "whole", "best fit", "reset"}},
	.Actual        = {id = "actual", label = i18n.later("Actual pixels (1:1)"), group = i18n.later("View"), keys = {{.N1, {}}, {.N1, {.Ctrl}}}, icon = lucide.SCAN, tags = {"zoom", "100%", "one to one", "native", "original size"}},
	.Fill          = {id = "fill", label = i18n.later("Fill the window"), group = i18n.later("View"), keys = {{.N2, {}}}, icon = lucide.MAXIMIZE_2, tags = {"zoom", "cover", "crop", "fill"}},
	.Rotate_Right  = {id = "rotate_right", label = i18n.later("Turn right"), group = i18n.later("Picture"), keys = {{.R, {}}, {.R, {.Ctrl}}}, icon = lucide.ROTATE_CW, tags = {"rotate", "clockwise", "orientation", "portrait", "landscape"}},
	.Rotate_Left   = {id = "rotate_left", label = i18n.later("Turn left"), group = i18n.later("Picture"), keys = {{.R, {.Shift}}, {.R, {.Ctrl, .Shift}}}, icon = lucide.ROTATE_CCW, tags = {"rotate", "anticlockwise", "counterclockwise", "orientation"}},
	.Grid          = {id = "grid", label = i18n.later("Show the folder as a grid"), group = i18n.later("View"), keys = {{.G, {}}}, icon = lucide.LAYOUT_GRID, tags = {"thumbnails", "overview", "contact sheet", "browse"}, toggle = true},
	.Info          = {id = "info", label = i18n.later("Show the details"), group = i18n.later("View"), keys = {{.I, {}}}, icon = lucide.INFO, tags = {"exif", "metadata", "camera", "histogram", "properties", "panel"}, toggle = true, scope = .Window},
	.Strip         = {id = "strip", label = i18n.later("Show the thumbnails"), group = i18n.later("View"), keys = {{.B, {.Ctrl}}}, icon = lucide.GALLERY_HORIZONTAL, tags = {"filmstrip", "strip", "film"}, toggle = true, scope = .Window},
	.Slideshow     = {id = "slideshow", label = i18n.later("Slideshow"), group = i18n.later("View"), keys = {{.F5, {}}}, icon = lucide.PRESENTATION, tags = {"diaporama", "play", "full screen", "presentation"}, toggle = true, scope = .Window},
	.Play          = {id = "play", label = i18n.later("Play animations"), group = i18n.later("View"), keys = {{.P, {}}}, icon = lucide.PLAY, tags = {"gif", "pause", "animation", "movie"}, toggle = true},
	.Trash         = {id = "trash", label = i18n.later("Move to the trash"), group = i18n.later("Picture"), keys = {{.Delete, {}}}, icon = lucide.TRASH_2, tags = {"delete", "remove", "erase", "bin", "recycle"}},
	.Undo          = {id = "undo", label = i18n.later("Undo"), group = i18n.later("Picture"), keys = {{.Z, {.Ctrl}}}, icon = lucide.UNDO_2, tags = {"back", "revert", "restore", "put back"}},
	.Copy          = {id = "copy", label = i18n.later("Copy the picture"), group = i18n.later("Picture"), keys = {{.C, {.Ctrl}}}, icon = lucide.COPY, tags = {"clipboard", "image"}},
	.Copy_Path     = {id = "copy_path", label = i18n.later("Copy the path"), group = i18n.later("Picture"), keys = {{.C, {.Ctrl, .Shift}}}, icon = lucide.LINK, tags = {"clipboard", "file name", "location"}},
	.Open_With     = {id = "open_with", label = i18n.later("Open with another application…"), group = i18n.later("Picture"), icon = lucide.APP_WINDOW, tags = {"editor", "external", "default app", "gimp"}},
	.Reveal        = {id = "reveal", label = i18n.later("Show in folder"), group = i18n.later("Picture"), icon = lucide.FOLDER_SEARCH, tags = {"file manager", "explorer", "where"}},
	.Draw          = {id = "draw", label = i18n.later("Draw on a copy…"), group = i18n.later("Picture"), keys = {{.E, {.Ctrl}}}, icon = lucide.PEN_TOOL, tags = {"annotate", "mark", "arrow", "highlight", "blur", "crop", "edit"}},
	.Sort_Name     = {id = "sort_name", label = i18n.later("Order by name"), group = i18n.later("Order"), icon = lucide.ARROW_DOWN_A_Z, tags = {"sort", "alphabetical"}, toggle = true},
	.Sort_Date     = {id = "sort_date", label = i18n.later("Order by date"), group = i18n.later("Order"), icon = lucide.CALENDAR, tags = {"sort", "time", "newest", "oldest"}, toggle = true},
	.Sort_Size     = {id = "sort_size", label = i18n.later("Order by size"), group = i18n.later("Order"), icon = lucide.ARROW_DOWN_WIDE_NARROW, tags = {"sort", "largest", "smallest", "bytes"}, toggle = true},
	.Sort_Reverse  = {id = "sort_reverse", label = i18n.later("Reverse the order"), group = i18n.later("Order"), icon = lucide.ARROW_UP_DOWN, tags = {"sort", "descending", "ascending"}, toggle = true},
	.Settings      = {id = "settings", label = i18n.later("Settings"), group = i18n.later("Galerie"), keys = {{.Comma, {.Ctrl}}}, icon = lucide.SETTINGS, tags = {"preferences", "options", "configure"}, scope = .Window},
	.Shortcuts     = {id = "shortcuts", label = i18n.later("Keyboard shortcuts"), group = i18n.later("Galerie"), keys = {{.F1, {}}}, icon = lucide.KEYBOARD, tags = {"help", "keys", "hotkeys"}, scope = .Window},
	.New_Window    = {id = "app_new_window", label = i18n.later("New window"), group = i18n.later("Window"), keys = {{.N, {.Ctrl}}}, icon = lucide.APP_WINDOW, tags = {"another window", "open"}, scope = .Window},
	.Minimize      = {id = "app_minimize", label = i18n.later("Minimize window"), group = i18n.later("Window"), keys = {{.F9, {.Alt}}}, icon = lucide.ARROW_DOWN, tags = {"hide", "iconify", "taskbar"}, scope = .Window},
	.Maximize      = {id = "app_maximize", label = i18n.later("Maximize window"), group = i18n.later("Window"), keys = {{.F10, {.Alt}}}, icon = lucide.MONITOR, tags = {"restore", "whole screen", "zoom window"}, scope = .Window},
	.Full_Screen   = {id = "app_full_screen", label = i18n.later("Full screen"), group = i18n.later("Window"), keys = {{.F11, {}}}, icon = lucide.FILM, tags = {"fullscreen", "kiosk", "whole screen"}, scope = .Window},
	.Check_Updates = {id = "app_update_check", label = i18n.later("Check for updates"), group = i18n.later("Galerie"), keys = {{.U, {.Ctrl, .Alt}}}, icon = lucide.DOWNLOAD, tags = {"upgrade", "new version", "release"}, scope = .Window},
	.Update_Install = {id = "app_update_install", label = i18n.later("Install the update"), group = i18n.later("Galerie"), keys = {{.U, {.Ctrl, .Shift, .Alt}}}, icon = lucide.HARD_DRIVE_DOWNLOAD, tags = {"upgrade", "download", "new version"}, scope = .Window},
	.Update_Restart = {id = "app_update_restart", label = i18n.later("Restart to update"), group = i18n.later("Galerie"), keys = {{.Q, {.Ctrl, .Shift, .Alt}}}, icon = lucide.FILE_DOWN, tags = {"relaunch", "upgrade", "new version"}, scope = .Window},
	.About         = {id = "app_about", label = i18n.later("About Galerie"), group = i18n.later("Galerie"), keys = {{.F1, {.Shift}}}, icon = lucide.LIGHTBULB, tags = {"version", "credits", "info"}, scope = .Window},
	.Website       = {id = "app_website", label = i18n.later("Open the website"), group = i18n.later("Galerie"), keys = {{.F1, {.Ctrl}}}, icon = lucide.GLOBE, tags = {"site", "home page", "web"}, scope = .Window},
	.Report        = {id = "app_report", label = i18n.later("Report a problem"), group = i18n.later("Galerie"), keys = {{.F1, {.Ctrl, .Shift}}}, icon = lucide.BUG, tags = {"bug", "issue", "feedback", "help"}, scope = .Window},
	.Changelog     = {id = "app_changelog", label = i18n.later("Release notes"), group = i18n.later("Galerie"), keys = {{.F2, {.Shift}}}, icon = lucide.SCROLL_TEXT, tags = {"changelog", "what is new", "changes", "releases"}, scope = .Window},
	.Settings_Folder = {id = "app_settings_folder", label = i18n.later("Open settings folder"), group = i18n.later("Galerie"), keys = {{.Comma, {.Ctrl, .Shift}}}, icon = lucide.WRENCH, tags = {"configuration", "config", "preferences file"}, scope = .Window},
	.Version_Copy  = {id = "app_version_copy", label = i18n.later("Copy the version"), group = i18n.later("Galerie"), keys = {{.V, {.Ctrl, .Shift, .Alt}}}, icon = lucide.CODE, tags = {"about", "number", "clipboard"}, scope = .Window},
	.Theme_Next    = {id = "app_theme_next", label = i18n.later("Next theme"), group = i18n.later("Appearance"), keys = {{.Period, {.Ctrl, .Shift, .Alt}}}, icon = lucide.PALETTE, tags = {"color", "colour", "dark", "light", "look"}, scope = .Window},
	.Theme_Previous = {id = "app_theme_previous", label = i18n.later("Previous theme"), group = i18n.later("Appearance"), keys = {{.Comma, {.Ctrl, .Shift, .Alt}}}, icon = lucide.PALETTE, tags = {"color", "colour", "dark", "light", "look"}, scope = .Window},
	.Density       = {id = "app_density", label = i18n.later("Compact rows"), group = i18n.later("Appearance"), keys = {{.D, {.Ctrl, .Shift, .Alt}}}, icon = lucide.MENU, tags = {"density", "comfortable", "spacing"}, scope = .Window},
	.Animations    = {id = "app_animations", label = i18n.later("Animations"), group = i18n.later("Appearance"), keys = {{.A, {.Ctrl, .Shift, .Alt}}}, icon = lucide.PLAY, tags = {"motion", "transitions", "on or off"}, scope = .Window},
	.Text_Bigger   = {id = "app_text_bigger", label = i18n.later("Larger text"), group = i18n.later("Appearance"), keys = {{.Equal, {.Ctrl, .Alt}}}, icon = lucide.TYPE, tags = {"font size", "bigger", "interface", "scale"}, scope = .Window},
	.Text_Smaller  = {id = "app_text_smaller", label = i18n.later("Smaller text"), group = i18n.later("Appearance"), keys = {{.Minus, {.Ctrl, .Alt}}}, icon = lucide.TYPE, tags = {"font size", "interface", "scale"}, scope = .Window},
	.Text_Reset    = {id = "app_text_reset", label = i18n.later("Default text size"), group = i18n.later("Appearance"), keys = {{.N0, {.Ctrl, .Alt}}}, icon = lucide.TYPE, tags = {"font size", "reset", "interface", "scale"}, scope = .Window},
	.Restart       = {id = "app_restart", label = i18n.later("Restart Galerie"), group = i18n.later("Galerie"), keys = {{.Q, {.Ctrl, .Shift}}}, icon = lucide.ZAP, tags = {"relaunch", "reload", "reboot", "start again"}, scope = .Window},
	.Quit          = {id = "app_quit", label = i18n.later("Quit Galerie"), group = i18n.later("Galerie"), keys = {{.Q, {.Ctrl}}}, icon = lucide.POWER, tags = {"exit", "close", "leave"}, scope = .Window},
}

// Whether the act can be done now.
action_enabled :: proc(app: ^App, a: Action) -> bool {
	viewing := !app.settings_open
	shown := viewing && current_path(app) != ""
	s := slot_of(app, current_path(app))
	ready := shown && s != nil && s.state == .Ready
	many := viewing && len(app.folder.entries) > 1
	picture_mode := viewing && app.mode == .Picture
	switch a {
	// (in the grid the arrows, Home and End are the grid's: grid_keys)
	case .Next, .Previous, .First, .Last:     return many && picture_mode
	case .Zoom_In, .Zoom_Out, .Fit, .Actual, .Fill: return ready && picture_mode
	case .Rotate_Right, .Rotate_Left, .Trash, .Copy, .Copy_Path, .Open_With, .Reveal: return shown
	case .Draw:          return ready
	case .Play:          return ready && len(s.picture.frames) > 1
	case .Undo:          return viewing && len(app.undo) > 0
	case .Go_To:         return len(app.folder.entries) > 0
	case .Grid, .Slideshow: return viewing && len(app.folder.entries) > 0
	case .Sort_Name, .Sort_Date, .Sort_Size, .Sort_Reverse, .Info, .Strip: return true
	case .Check_Updates:  return has_updater(app)
	case .Update_Install: return update_available(app)
	case .Update_Restart: return update_installed(app)
	case .Open, .Open_Folder, .Settings, .Shortcuts, .Restart, .Quit, .New_Window, .Minimize, .Maximize, .Full_Screen, .About,
	     .Website, .Report, .Changelog, .Settings_Folder, .Version_Copy, .Theme_Next, .Theme_Previous, .Density,
	     .Animations, .Text_Bigger, .Text_Smaller, .Text_Reset:
		return true
	}
	return false
}

// Whether a switch of the table is on.
action_on :: proc(app: ^App, a: Action) -> bool {
	#partial switch a {
	case .Grid:         return app.mode == .Grid
	case .Info:         return info_shown(app)
	case .Strip:        return app.settings.strip
	case .Slideshow:    return app.slideshow
	case .Play:         return app.playing
	case .Sort_Name:    return app.settings.sort == .Name
	case .Sort_Date:    return app.settings.sort == .Date
	case .Sort_Size:    return app.settings.sort == .Size
	case .Sort_Reverse: return app.settings.reverse
	}
	return false
}

action_run :: proc(app: ^App, a: Action) {
	if !action_enabled(app, a) { return }
	switch a {
	case .Open:
		app.settings_open = false
		ui.file_dialog(&app.main.state, .Open, {owner = app.main.win, title = i18n.tr("Open a picture"), filters = IMAGE_FILTERS[:], all_files = true, remember_id = "open"}, open_chosen, app)
	case .Open_Folder:
		app.settings_open = false
		ui.file_dialog(&app.main.state, .Folder, {owner = app.main.win, title = i18n.tr("Open a folder"), remember_id = "open"}, open_chosen, app)
	case .Next:          _ = step(app, 1)
	case .Previous:      _ = step(app, -1)
	case .First:         go_to(app, 0)
	case .Last:          go_to(app, len(app.folder.entries) - 1)
	case .Go_To:         palette_open_on(app, .Go_To)
	case .Zoom_In:       zoom_by(app, ui.PREVIEW_ZOOM_STEP)
	case .Zoom_Out:      zoom_by(app, 1 / f32(ui.PREVIEW_ZOOM_STEP))
	case .Fit:           ui.preview_reset(&app.preview)
	case .Actual:        zoom_actual(app)
	case .Fill:          zoom_fill(app)
	case .Rotate_Right:  turn_current(app, 1)
	case .Rotate_Left:   turn_current(app, -1)
	case .Grid:
		app.mode = app.mode == .Grid ? .Picture : .Grid
		if app.mode == .Grid { app.grid.focus = true }
	case .Info:          info_toggle(app)
	case .Strip:         pref_toggle(app, STRIP_PREF, !app.settings.strip)
	case .Slideshow:     slideshow_toggle(app)
	case .Play:          app.playing = !app.playing
	case .Trash:         trash_current(app)
	case .Undo:          undo_last(app)
	case .Copy:          copy_current(app)
	case .Copy_Path:     act_copy_path(app)
	case .Open_With:     act_open_with(app)
	case .Reveal:        act_reveal(app)
	case .Draw:          draw_on_current(app)
	case .Sort_Name:     sort_set(app, "name")
	case .Sort_Date:     sort_set(app, "date")
	case .Sort_Size:     sort_set(app, "size")
	case .Sort_Reverse:  pref_toggle(app, REVERSE_PREF, !app.settings.reverse)
	case .Settings:      settings_toggle(app)
	// (the sheet adds the toolkit's palette command itself)
	case .Shortcuts:     ui.shortcuts_sheet_open(&app.sheet, slice.enumerated_array(&ACTIONS), i18n.tr("Galerie's keys"))
	case .New_Window:    act_new_window(app)
	case .Minimize:      act_minimize(app)
	case .Maximize:      act_maximize(app)
	case .Full_Screen:   act_full_screen(app)
	case .Check_Updates: act_update_check(app)
	case .Update_Install: act_update_install(app)
	case .Update_Restart: app_restart(app)
	case .About:         act_about(app)
	case .Website:       act_website(app)
	case .Report:        act_report(app)
	case .Changelog:     act_changelog(app)
	case .Settings_Folder: act_settings_folder(app)
	case .Version_Copy:  act_version_copy(app)
	case .Theme_Next:    act_theme_next(app)
	case .Theme_Previous: act_theme_previous(app)
	case .Density:       act_density(app)
	case .Animations:    act_animations(app)
	case .Text_Bigger:   act_text_bigger(app)
	case .Text_Smaller:  act_text_smaller(app)
	case .Text_Reset:    act_text_reset(app)
	case .Restart:       app_restart(app)
	case .Quit:          app.quit = true
	}
}

// A switch of the settings set as the settings page sets it (program_actions.odin's pref_set_string).
pref_toggle :: proc(app: ^App, name: string, on: bool) { pref_set_string(app, name, on ? "true" : "false") }

@(private = "file")
sort_set :: proc(app: ^App, name: string) { pref_set_string(app, SORT_PREF, name) }

// The keys of the window's actions (scope .Window): in every page, before anything else reads a key. The palette's
// first: its keys are the toolkit's, read by its own reader.
window_keys :: proc(app: ^App) {
	if palette_keys(app) { return }
	for a in Action {
		if ACTIONS[a].scope != .Window { continue }
		if ui.command_pressed(ACTIONS[a], !action_enabled(app, a)) { action_run(app, a); return }
	}
}

// The keys of the pictures' actions, when nothing else has the keyboard.
actions_keys :: proc(app: ^App) {
	for a in Action {
		if ACTIONS[a].scope == .Window { continue }
		if ui.command_pressed(ACTIONS[a], !action_enabled(app, a)) { action_run(app, a); return }
	}
}

// Escape: the slideshow ends, else full screen, else the grid goes back to the picture.
escape_key :: proc(app: ^App) {
	if !ui.key_press(.Escape) { return }
	switch {
	case app.slideshow:                    slideshow_toggle(app)
	case platform.is_fullscreen(app.main.win): platform.set_fullscreen(app.main.win, false)
	case app.mode == .Grid && current_path(app) != "": app.mode = .Picture
	}
}

// (package arrays: the dialog reads them on another thread, after the build that asked)
@(rodata) IMAGE_PATTERNS := [?]string{"*.png", "*.jpg", "*.jpeg", "*.jpe", "*.jfif", "*.webp", "*.gif", "*.bmp", "*.svg"}
IMAGE_FILTERS := [?]platform.File_Filter{{name = "Pictures", patterns = IMAGE_PATTERNS[:]}}

@(private = "file")
open_chosen :: proc(r: platform.Dialog_Result, user: rawptr) {
	if r.status != .Chosen || len(r.paths) == 0 { return }
	open_path((^App)(user), r.paths[0])
}

// The palette is the toolkit's: its commands source lists the actions, prefs_page's settings source the settings (`:`).
Palette_State :: struct {
	disabled: [Action]bool,   // the actions that cannot act, as the commands source last took them
	version:  u64,
	made_for: Palette_Key,
	made:     bool,
	settings: prefs_page.Palette_Settings,
	sources:  Palette_Sources,   // `@` the folder's pictures (palette_sources.odin)
}

// What action_enabled reads: when one moves, `disabled` is read again.
Palette_Key :: struct {
	index:    int,
	revision: u64,
	state:    Slot_State,
	settings: bool,
	mode:     Mode,
	undo:     int,
	updates:  [3]bool,   // an updater, an update on offer, one in place
}

palette_init :: proc(app: ^App) {
	if !app.headless { ui.palette_memory_open(&app.palette, &app.main.state, palette_choices_path()) }
	open :: proc(user: rawptr) { (^App)(user).settings_open = true }
	options :: proc(user: rawptr) -> prefs_page.Page_Options { return settings_options((^App)(user)) }
	prefs_page.palette_settings_add(&app.palette, &app.palette_state.settings, &app.prefs, &app.settings_page, options, open, app)
	palette_sources_add(app)
}

@(private = "file")
palette_give :: proc(app: ^App) {
	ps := &app.palette_state
	s := slot_of(app, current_path(app))
	key := Palette_Key{
		app.index, app.folder.revision, s != nil ? s.state : .Asked, app.settings_open, app.mode, len(app.undo),
		{has_updater(app), update_available(app), update_installed(app)},
	}
	if !ps.made || key != ps.made_for {
		for a in Action { ps.disabled[a] = !action_enabled(app, a) }
		ps.made_for, ps.made = key, true
		ps.version += 1
	}
	ui.palette_commands(&app.palette, slice.enumerated_array(&ACTIONS), slice.enumerated_array(&ps.disabled), {version = ps.version})
}

// Ctrl+K and Ctrl+Shift+P: the palette opens or closes. True when they were pressed.
palette_keys :: proc(app: ^App) -> bool {
	if !ui.palette_keys(&app.palette) { return false }
	palette_give(app)
	return true
}

// The palette's choice and what can act kept while the palette is open: at each build.
actions_build :: proc(app: ^App) {
	if c, ok := ui.palette_chosen(&app.palette); ok {
		if i, is := ui.palette_chosen_command(&app.palette, c); is && i >= 0 && i < len(Action) { action_run(app, Action(i)) }
	}
	if ui.palette_is_open(&app.palette) { palette_give(app) }
}
