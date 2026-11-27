package galerie

// The window, built each frame from the App: the title bar (the window's own, with the menus and the tools), the last
// crash's bar, then the views' frame around the picture or the grid (or the settings, or the empty view) and the strip
// under the picture, and the status bar. The details are a panel of the views' frame, between the two bars. Full screen keeps the picture alone. A frame computes
// nothing in proportion to the folder: the strip and the grid build the cells in view only.

import "core:fmt"
import "core:path/filepath"
import crash_bar "gt:crash_bar"
import host "gt:host"
import i18n "gt:i18n"
import lucide "gt:lucide"
import prefs_page "gt:prefs_page"
import "gt:ui"

// The heights of the bars, in ems.
TOOL_EM   :: 2.1
STATUS_EM :: 1.9
// Logical pixels past the machined halo's reach before the title bar's rule.
HALO_ROOM_PX :: 2

view_build :: proc(h: ^host.Host, size: host.Vec2) {
	app := (^App)(h.user)
	app.frame += 1
	em := ui.font_size()
	// (the user's themes file: a task looks at it now and then; app_params shows what it read)
	if prefs_page.themes_file_poll(&app.themes_file, &h.state) { host.host_settle(h) }
	full := is_full(app)
	// The window, top to bottom: the title bar (the menus, the tools, the window's buttons) across the whole width, the
	// views' frame (the details' panel beside the pictures, never beside the title bar), the status bar across. Since
	// the frame's side zones go its full height, a title bar inside it ended where a side panel began.
	ui.next({width = ui.fill(), height = ui.fill(), axis = .Y})
	page := ui.build_box({.Draw_Background}, "###page")
	if ui.parent(page) {
		if !full {
			build_title(app, em)
			ui.hline(ui.fill())
			crash_bar.bar(&app.crash_bar, {name = APP_TITLE, version = APP_VERSION, repository = "sachahjkl/galerie"})
		}
		ui.next({width = ui.fill(), height = ui.fill(), axis = .Y})
		frame := ui.build_box({}, "###frame")
		// (the strip's band goes on under the dividers' gutters: drawn from here, under the views)
		app.strip_band = {}
		frame.custom, frame.custom_user = strip_band_draw, &app.strip_band
		if ui.parent(frame) {
			// (the dialogs and the views: the details' panel, the palette, the keys' sheet, around and over the pictures)
			if ui.views_frame(&app.views) {
				window_keys(app)
				switch {
				case app.settings_open: settings_keys(app)
				case app.edit.crop.on:
					crop_keys(app)
					actions_keys(app)
				case:
					escape_key(app)
					if app.mode == .Grid { grid_keys(app) }
					actions_keys(app)
				}
				actions_build(app)
				slideshow_follow(app)
				rename_follow(app)
				paste_follow(app)
				edit_gesture_follow(app)
				export_follow(app)
				ui.next({width = ui.fill(), height = ui.fill(), axis = .Y})
				if ui.column() { build_body(app, em, full) }
				menus_build(app, em)
				// (the install's dialog and the settings' Installation page; headless, nothing is read or offered)
				install_follow(app)
			}
		}
		if !full {
			ui.hline(ui.fill())
			build_status(app, em)
		}
	}
	thumbs_frame(app)
	loader_upload_ahead(app)
}

@(private = "file")
build_body :: proc(app: ^App, em: f32, full: bool) {
	// (the viewer says what the pointer is on; another body has no picture under it)
	if app.settings_open || app.mode == .Grid { app.shown.on = false }
	switch {
	case app.settings_open:
		settings_build(app)
	case current_path(app) == "" && len(app.folder.entries) == 0:
		empty_view(app)
	case app.mode == .Grid:
		grid_build(app, em)
	case:
		viewer_build(app, em, full)
		if app.settings.strip && !full && len(app.folder.entries) > 1 { strip_band_build(app, em) }
	}
}

// An icon of Lucide, `width` wide.
@(private = "file")
glyph :: proc(g: string, width: f32, fg: Maybe(ui.Color) = nil, size: f32 = 0) {
	ui.next({width = ui.px(width), height = ui.pct(1), font = ui.lucide_icons(), font_size = size > 0 ? size : ui.font_size(), text_align = .Center, fg = fg})
	ui.build_box({.Draw_Text, .No_Text_Trunc}, fmt.tprintf("%s###g%d", g, ui.parent_box().child_count))
}

// A tool for an action of the table: its glyph, its label and keys as its tip, its act name (the palette's Shift+Enter
// on the action comes to it), lit while a switch is on.
@(private = "file")
tool :: proc(app: ^App, a: Action, em: f32) {
	c := ACTIONS[a]
	ui.next({width = ui.px(em * TOOL_EM), height = ui.px(em * TOOL_EM), radius = em * 0.4})
	sig := ui.button(c.id, icon = c.icon, o = {tip = ui.command_tip(c), icon_font = ui.lucide_icons(), disabled = !action_enabled(app, a), lit = action_on(app, a)})
	ui.act_command(sig.box, c.id)
	if sig.clicked { action_run(app, a) }
}

@(private = "file")
build_title :: proc(app: ^App, em: f32) {
	ui.next({width = ui.fill(), height = ui.px(ui.dense(em * TOOL_EM) + 2 * (ui.MACHINED_OVERFLOW_PX + HALO_ROOM_PX) * ui.scale())})
	if ui.title_bar("###titlebar") {
		ui.space(ui.SPACE_2)
		glyph(lucide.IMAGE, em * 1.8, ui.color("accent"), em * 1.3)
		ui.space(ui.ICON_GAP)
		if !app.settings_open {
			menu_bar(app, em)
			ui.space(ui.CONTROL_GAP)
		}
		// the title: what is shown; its empty part moves the window
		title := APP_TITLE
		switch {
		case app.settings_open:       title = i18n.tr("Settings")
		case current_path(app) != "": title = filepath.base(current_path(app))
		case app.folder.dir != "":    title = filepath.base(app.folder.dir)
		}
		ui.next({width = ui.fill(), height = ui.pct(1)})
		ui.label(fmt.tprintf("%s###title", title))
		if app.settings_open {
			ui.next({width = ui.px(em * TOOL_EM), height = ui.px(em * TOOL_EM), radius = em * 0.4})
			if ui.button("back", icon = lucide.ARROW_LEFT, o = {tip = ui.key_tip(i18n.tr("Back to the pictures"), {.Escape, {}}), icon_font = ui.lucide_icons()}).clicked { app.settings_open = false }
		} else {
			tool(app, .Open, em)
			if current_path(app) != "" || len(app.folder.entries) > 0 {
				ui.space(ui.CONTROL_GAP)
				tool(app, .Previous, em)
				tool(app, .Next, em)
				ui.space(ui.CONTROL_GAP)
				tool(app, .Rotate_Left, em)
				tool(app, .Rotate_Right, em)
				tool(app, .Crop, em)
				tool(app, .Adjust, em)
				tool(app, .Trash, em)
				ui.space(ui.CONTROL_GAP)
				tool(app, .Grid, em)
				tool(app, .Info, em)
			}
			ui.space(ui.CONTROL_GAP)
			tool(app, .Settings, em)
		}
		// (the window's own buttons at its edge; the system's title bar has its own, and window_buttons draws nothing then)
		if app.settings.system_title {
			ui.space(ui.SPACE_2)
		} else {
			ui.space(ui.TOOL_GAP)
			ui.window_buttons()
		}
	}
}

@(private = "file")
build_status :: proc(app: ^App, em: f32) {
	ui.next({width = ui.fill(), height = ui.px(ui.dense(em * STATUS_EM))})
	ui.a11y({role = .Status, live = .Polite})
	if ui.row(.Center) {
		ui.space(ui.SPACE_3)
		// (an update on offer, coming or in place: a button to act on it)
		ui.next({height = ui.px(ui.dense(em * (STATUS_EM - 0.45)))})
		if b := prefs_page.update_badge(app.updates.updater, proc(user: rawptr) { app_restart((^App)(user)) }, app); b != nil {
			ui.space(ui.CONTROL_GAP)
		}
		if ui.style({font_size = em * 0.88}) {
			if ui.tags("weak") {
				msg := app.status
				if msg == "" || ui.now_ms() > app.status_until {
					msg = ""
					n := len(app.folder.entries)
					switch {
					case app.settings_open:
					case app.folder.listing && n == 0: msg = i18n.tr("Reading the folder…")
					case n > 0 && app.index >= 0:      msg = fmt.tprintf(i18n.tr("%d of %d"), app.index + 1, n)
					}
					if app.slideshow { msg = fmt.tprintf(i18n.tr("%s · slideshow"), msg) }
					if recipe_edited(app, current_path(app)) { msg = fmt.tprintf(i18n.tr("%s · edited, the file unchanged"), msg) }
					if app.edit.crop.on { msg = fmt.tprintf(i18n.tr("%s · crop %s: Enter crops, Esc leaves"), msg, crop_words(app)) }
					if w := export_words(app); w != "" { msg = w }
				}
				ui.next({width = ui.fill(), flags = {.Selectable}})
				ui.label(fmt.tprintf("%s###status", msg))
				// (the pixel under the pointer, when the details do not show it)
				if app.shown.on && !info_shown(app) && app.mode == .Picture {
					c := app.shown.color
					ui.next({width = ui.px(em * 0.9), height = ui.px(em * 0.9), radius = em * 0.2, bg = ui.Color{f32(c.r) / 255, f32(c.g) / 255, f32(c.b) / 255, 1}})
					_ = ui.build_box({.Draw_Background}, "###status_swatch")
					ui.space(ui.SPACE_1)
					ui.label(fmt.tprintf("#%02X%02X%02X · %d, %d###status_pixel", c.r, c.g, c.b, app.shown.at.x, app.shown.at.y))
					ui.space(ui.SPACE_3)
				}
				ui.kbd("Ctrl+K")
				ui.space(ui.SPACE_1)
				ui.label(fmt.tprintf("%s###palette_hint", i18n.tr("Commands")))
			}
		}
		ui.space(ui.SPACE_3)
	}
}

@(private = "file")
empty_view :: proc(app: ^App) {
	e := ui.Empty_State{icon = lucide.IMAGES, title = i18n.tr("Open a picture or a folder"), note = i18n.tr("Drop it here, or press Ctrl+O. The whole folder comes with it."), actions = {{text = i18n.tr("Open a picture"), icon = lucide.FOLDER_OPEN, intent = .Primary}, {text = i18n.tr("Open a folder"), icon = lucide.FOLDER}}}
	if app.folder.dir != "" && !app.folder.listing {
		e.title = fmt.tprintf(i18n.tr("No pictures in %s"), filepath.base(app.folder.dir))
	}
	ui.next({width = ui.fill(), height = ui.fill()})
	switch ui.empty_state("###empty", e) {
	case 0: action_run(app, .Open)
	case 1: action_run(app, .Open_Folder)
	}
}
