package galerie

// The program's state: the window, its settings, the folder, the loader and the view. Everything here belongs to the
// interface's thread; the workers' answers arrive through ui.post (folder.odin, loader.odin, thumbs.odin, edits.odin).
// Reading the preferences, the themes file and the last crash at the start is the one exception to "no file on this
// thread": they size and style the window before it is shown. Whatever else waits on the system is a task.

import "base:runtime"
import "core:fmt"
import "core:log"
import "core:path/filepath"
import "core:slice"
import "core:strings"
import config "gt:config"
import crash_bar "gt:crash_bar"
import desktop "gt:desktop"
import "gt:devtools"
import "gt:font"
import host "gt:host"
import i18n "gt:i18n"
import "gt:platform"
import prefs_page "gt:prefs_page"
import process "gt:process"
import "gt:render"
import setup "gt:setup"
import tasks "gt:tasks"
import "gt:ui"
import picture "picture"

// galerie's own texts in each language it speaks besides English (the toolkit's are the toolkit's).
PROGRAM_CATALOGUES :: []i18n.Catalog{{"fr", #load("../i18n/fr.txt", string)}}
CHANGELOG :: #load("../CHANGELOG.md", string)

// What the body shows (src/md/README.md, "State machines").
Mode :: enum u8 {
	Picture,   // one picture, as large as the window lets it be
	Grid,      // the folder's pictures as cards
}

App :: struct {
	shared:        host.Shared,
	main:          host.Host,
	headless:      bool,   // the tests: no window of the system, no system dialog, no file of the person's
	frame:         u64,
	quit:          bool,
	launch_after:  string,   // the program started again once this one ends (an update, Restart); owned
	exe:           string,   // this program's file, read once at the start (an update puts a new one in its place); owned
	pool:          tasks.Pool,   // what waits on the system: the launches, the applications of "Open with" (launch.odin)
	install:       prefs_page.Install,   // the install: its offer, its dialog, the settings' page (integration.odin)
	opened:        [dynamic]string,      // headless: what a launch would have started (owned)
	drag_out:      ui.Drag_Out,          // drag_out.odin

	// the settings and what follows them
	prefs:         config.Prefs,
	prefs_writer:  config.User_Writer,
	prefs_path:    string,   // owned
	settings:      Settings,
	standard:      prefs_page.Standard_Watch,
	themes_file:   prefs_page.Themes_File,
	theme_shown:   ui.Theme_Shown,
	placement:     prefs_page.Placement_Keeper,
	licence:       prefs_page.Licence,
	updates:       prefs_page.Updates,
	changelog:     prefs_page.Changelog,
	settings_open: bool,
	settings_page: prefs_page.Page,

	// the window's tools
	keymap:        ui.Keymap,
	views:         ui.Views,
	palette:       ui.Command_Palette,
	palette_state: Palette_State,
	sheet:         ui.Shortcuts_Sheet,
	announcer:     ui.Announcer,
	crash_bar:     crash_bar.Bar,
	devtools:      ^devtools.Server,
	status:        string,   // a message of the status bar (owned), until status_until (ui clock, ms)
	status_until:  f64,
	open_with:     ui.Open_With,   // the applications that open the picture, with their icons
	shell_menu:    ui.Shell_Menu,  // the system's shell actions for the picture (menus.odin)
	menu_was_open: bool,

	// the pictures
	folder:        Folder,
	index:         int,        // the picture shown in the folder (-1: none, or the one opened before its listing came)
	opening:       string,     // the picture opened, until its folder's listing says where it is (owned)
	recent:        bool,       // the picture opened goes to the desktop's recent files when it shows
	loader:        Loader,
	thumbs:        ui.Thumb_Cache,
	thumb_pool:    tasks.Pool,
	edits:         tasks.Pool,          // the file's own changes, one at a time, in their order (edits.odin)
	lister:        tasks.Pool,          // the folder's listings, the newest first (folder.odin)
	undo:          [dynamic]Undo,       // what Ctrl+Z puts back (edits.odin)
	redo:          [dynamic]Undo,       // what Ctrl+Y does again
	edit:          Edit_View,           // the edits that leave the file alone (edit.odin)
	export:        Export_View,         // save as, export, print (export.odin)
	rename_field:  ui.Line_Edit,
	size_form:     Size_Form,           // the resize and canvas dialogs (adjust.odin)
	rename_path:   string,              // owned: the picture the rename prompt is for
	paste_dir:     string,              // owned: where the picture pasted goes, while the clipboard's answer comes
	strip_band:    Strip_Band,          // this build's strip band, for the frame's draw (strip.odin)
	turns:         map[string]int,      // quarters a picture is turned in the view only, by path (keys owned)

	// the view of them
	mode:          Mode,
	preview:       ui.Preview,
	shown:         Shown,          // where the picture lay in the last frame, and what the pointer is on (viewer.odin)
	playing:       bool,           // animations play (Space pauses them)
	slideshow:     bool,
	slide_due:     f64,            // ui clock, ms: the next picture of the slideshow
	full_before:   bool,           // the window was full screen before the slideshow made it so
	checker:       render.Texture, // the squares under a transparent picture
	grid:          Grid_View,      // grid.odin
	strip:         ui.Cell_Row,    // strip.odin
}

App_Options :: struct {
	path:       string,     // a picture or a folder to open at once ("": none)
	headless:   bool,
	size:       [2]int,     // the window's (0: the settings')
	pref_args:  []string,   // --pref name=value
	last_crash: string,     // the last session's crash report ("": none)
}

app_open :: proc(o: App_Options) -> ^App {
	context.allocator = runtime.heap_allocator()
	app := new(App)
	app.headless = o.headless
	app.index = -1
	app.playing = true
	// (read once: after an update the file is the new program, and a restart reads no file on this thread)
	app.exe = strings.clone(process.executable_path())
	crash_bar.init(&app.crash_bar, o.last_crash)
	_, problems := prefs_open(&app.prefs, o.pref_args, read_file = !o.headless)
	for p in problems { log.warnf("galerie: %s", p) }
	app.settings = prefs_read(&app.prefs)
	if !o.headless {
		prefs_page.language_start(&app.prefs, PROGRAM_CATALOGUES)
		app.prefs_path = prefs_file(context.allocator)
		config.user_writer_start(&app.prefs_writer, &app.prefs, app.prefs_path)
	}
	prefs_page.themes_file_init(&app.themes_file, o.headless ? "" : themes_file(), themes())
	// (the announcer is set up with the window: the install says through it when the desktop refuses a setting)
	prefs_page.install_init(&app.install, &app.prefs, setup_options(), &app.announcer)
	// (the tests read none of the person's associations: no application)
	if o.headless { app.open_with.handlers_of = proc(_: string, _: runtime.Allocator) -> []desktop.Handler { return nil } }

	// (before the first window: Wayland and the taskbar group the windows by it)
	if !o.headless { platform.set_app_id(APP_NAME) }
	size := o.size != {} ? o.size : app.settings.size
	if !host.host_open(&app.main, &app.shared, {title = APP_TITLE, size = size, integrated_title = !o.headless && !app.settings.system_title, headless = o.headless}, view_build, app) {
		app_free(app)
		return nil
	}
	h := &app.main
	// (headless too: the tests and the screenshots see the title bar a person sees, its window buttons at its end)
	if o.headless { platform.set_integrated_title(h.win, !app.settings.system_title) }
	// (offered where the system can draw a title bar: Windows, X11, a Wayland compositor with server-side ones)
	if r := config.ref_of(&app.prefs, prefs_page.SYSTEM_TITLE_PREF); r != config.NO_REF {
		config.entry(&app.prefs, r).def.hidden = !platform.system_title_available(h.win)
	}
	// (the vendor signs the install's dialog and page; a texture of this window's renderer)
	prefs_page.install_vendor_mark(&app.install, &app.shared.r, VENDOR_MARK_PNG)
	// (the person's emoji font, read at the start: the tests' fonts are compiled in)
	if !o.headless {
		if path := config.string_of(&app.prefs, prefs_page.EMOJI_FONT_PREF); path != "" { font.set_emoji_source(&app.shared.fonts, path) }
	}
	tasks.start(&app.pool, {threads = 1, grow = 2})
	tasks.start(&app.edits, {threads = 1})
	tasks.start(&app.lister, {threads = 1, newest_first = true})
	if !o.headless {
		ui.views_init(&app.views, {path = views_path()})
	} else {
		ui.views_init(&app.views, {})
	}
	// (the desktop's icons: one picture of the logo, in the title bar and wherever the toolkit draws it)
	ui.set_logo(&h.state, {ICON_PNGS[1].png, ICON_PNGS[2].png, ICON_PNGS[3].png})
	ui.set_views(&h.state, &app.views)
	ui.views_set_windows(&app.views, host.view_windows(h.shared))
	info_register(app)
	ui.keymap_known(&app.keymap, slice.enumerated_array(&ACTIONS))
	ui.keymap_use(&h.state, &app.keymap)
	app.announcer = {mode = announce_mode(app), window = h.win, state = &h.state}
	prefs_page.standard_watch(&app.standard, &app.prefs, &h.state, {renderer = &app.shared.r, fonts = &app.shared.fonts, partial_redraw = &h.partial_redraw, pacer = &h.pacer, keymap = &app.keymap})
	h.state.icon_font = ui.lucide_icons()
	h.params = app_params
	h.input = app_input
	h.close_asked = proc(h: ^host.Host) { (^App)(h.user).quit = true }
	licence_init(app)
	if !o.headless {
		// (what each file dialog remembers: read on the chores, written by its own thread)
		ui.file_dialog_memory(&h.state, file_dialogs_path())
		platform.drop_target_enable(h.win, true)
		app.devtools = devtools.start_from_env(h.win, APP_NAME)
		h.before_input = proc(h: ^host.Host) { app := (^App)(h.user); devtools.service(app.devtools, &h.state, &app.shared.r) }
		prefs_page.placement_restore(&app.placement, &app.prefs, h.win)
		updates_init(app)
		app.changelog.english = CHANGELOG
		prefs_page.changelog_after_update(&app.changelog, &app.prefs, APP_VERSION, &app.announcer, proc(user: rawptr) {
			app := (^App)(user)
			app.settings_open = true
			prefs_page.show(&app.settings_page, &app.prefs, settings_options(app), prefs_page.CHANGELOG_PAGE)
		}, app)
	}
	palette_init(app)
	app.turns = make(map[string]int)
	app.checker = checker_texture(&app.shared.r)
	loader_start(&app.loader, render.max_texture_size(&app.shared.r))
	edit_start(app)
	export_start(app)
	adjust_register(app)
	thumbs_start(app)
	debug_panel_register(app)
	if o.path != "" { open_path(app, o.path) }
	return app
}

// One turn of the program's loop after the wait: the window's frame and what the program follows between frames.
app_step :: proc(app: ^App) {
	app_updates_follow(app)
	if !app.headless {
		prefs_page.placement_track(&app.placement, &app.prefs, app.main.win, ui.now_ms())
		config.user_writer_save(&app.prefs_writer, &app.prefs)
		if config.user_writer_failed(&app.prefs_writer) { say(app, i18n.tr("The preferences cannot be written")) }
	}
	if !app.quit && !platform.is_closed(app.main.win) { host.host_frame(&app.main) }
}

app_close :: proc(app: ^App) {
	context.allocator = runtime.heap_allocator()
	if !app.headless && app.main.win != nil { prefs_page.placement_keep(&app.placement, &app.prefs, app.main.win) }
	ui.post_close(&app.main.state)
	// (their answers find the window closed: each job frees what it was given; the textures are the renderer's)
	loader_stop(app)
	edit_stop(app)
	export_stop(app)
	thumbs_stop(app)
	folder_stop(app)
	tasks.stop(&app.edits, edit_lost)
	tasks.stop(&app.pool)
	prefs_page.updates_stop(&app.updates)
	devtools.stop(app.devtools)
	if app.checker != 0 { render.destroy_texture(&app.shared.r, app.checker) }
	ui.shell_menu_destroy(&app.shell_menu)   // (its icons' textures are this renderer's)
	ui.open_with_destroy(&app.open_with)     // (so are its applications' icons)
	// (a dialog's answer comes to the window's state: the chores end before it does)
	ui.chores_stop()
	// (the install's thread waited for, before the window's state goes; its vendor's mark is this renderer's)
	prefs_page.install_end(&app.install)
	prefs_page.changelog_destroy(&app.changelog)
	crash_bar.destroy(&app.crash_bar)
	ui.views_destroy(&app.views)
	host.host_close(&app.main)
	// (the window closed and the instance let go: the installed copy the install opened starts now, and owns it)
	prefs_page.install_launch(&app.install)
	launch := app.launch_after
	app.launch_after = ""
	app_free(app)
	if launch != "" {
		if !setup.launch(launch, nil) { log.errorf("galerie: %s does not start", launch) }
		delete(launch)
	}
}

@(private = "file")
app_free :: proc(app: ^App) {
	folder_destroy(&app.folder)
	delete(app.opening)
	undo_clear(app)
	delete(app.undo)
	delete(app.redo)
	ui.line_edit_destroy(&app.rename_field)
	delete(app.rename_path)
	delete(app.paste_dir)
	for k in app.turns { delete(k) }
	delete(app.turns)
	grid_destroy(&app.grid)
	delete(app.status)
	delete(app.exe)
	for o in app.opened { delete(o) }
	delete(app.opened)
	ui.drag_out_destroy(&app.drag_out)
	ui.palette_destroy(&app.palette)
	ui.shortcuts_sheet_destroy(&app.sheet)
	prefs_page.destroy(&app.settings_page)
	prefs_page.themes_file_destroy(&app.themes_file)
	licence_destroy(app)
	settings_free(&app.settings)
	prefs_page.standard_unwatch(&app.standard)
	ui.keymap_destroy(&app.keymap)
	if !app.headless { config.user_writer_stop(&app.prefs_writer, &app.prefs) }
	prefs_page.placement_keeper_destroy(&app.placement)
	config.prefs_destroy(&app.prefs)
	delete(app.prefs_path)
	free(app)
}

// What each build is given: the theme of the settings and the base style.
@(private = "file")
app_params :: proc(h: ^host.Host, bp: ^ui.Build_Params) {
	app := (^App)(h.user)
	choice := prefs_page.appearance_choice(app.settings.look)
	if ui.theme_show(&app.shared.theme, app.themes_file.all[:], choice, &app.theme_shown, render.blend_space(&app.shared.r)) {
		platform.set_dark_title(h.win, !app.theme_shown.light)
		h.background = ui.theme_lookup(&app.shared.theme, {}, "background")
	}
	bp.base = ui.Style{pref = {.X = ui.text_size(), .Y = ui.px(28)}, font = app.shared.font, font_size = app.settings.look.font_size, text_pad = 6, cursor = .Arrow}
}

// Where "Copied" and its kin are said: the settings' choice; a headless window (the tests) keeps them in itself, never
// on the person's desktop.
announce_mode :: proc(app: ^App) -> ui.Announce_Mode {
	return app.headless ? .Window : app.settings.messages
}

// window.system_title: the system's title bar, or galerie's own, switched at once.
app_title_follow :: proc(app: ^App) {
	platform.set_integrated_title(app.main.win, !app.settings.system_title)
}

////////////////////////////////
// What is shown

// A picture or a folder opened (the command line, the dialog, a drop, a second start): its folder is listed on a task;
// a picture starts decoding at once, before the listing says where it is.
open_path :: proc(app: ^App, given: string) {
	context.allocator = runtime.heap_allocator()
	// (one form for a path: the system's separators, no "." nor ".." — a pure string step. "C:\a/b.png" from a test,
	// a script or a dialog was never equal to the listing's "C:\a\b.png", and the picture lost its place in its folder.
	// What only the disk knows, a short 8.3 name or a case, the listing settles on its thread: listing_work)
	path, _ := filepath.clean(given, context.temp_allocator)
	app.settings_open = false
	delete(app.opening)
	app.opening = ""
	app.recent = false
	if picture.name_shows(path) {
		app.opening = strings.clone(path)
		app.recent = true
		app.index = -1
		app.mode = .Picture
		picture_changed(app)
	}
	folder_list(app, path)
	host.host_settle(&app.main)
}

// The picture at `index` of the folder becomes the one shown (-1: none).
go_to :: proc(app: ^App, index: int) {
	context.allocator = runtime.heap_allocator()
	n := len(app.folder.entries)
	i := index
	if i >= n { i = n - 1 }
	if n == 0 { i = -1 }
	same := i >= 0 && current_path(app) == app.folder.entries[i].path
	if i >= 0 && app.index >= 0 && i != app.index {
		// (the way the person goes: a step back reads ahead backwards; a wrap from the last to the first is a step on)
		d := i - app.index
		if app.settings.wrap && abs(d) == n - 1 { d = -d }
		app.loader.direction = d < 0 ? -1 : 1
	}
	app.index = i
	delete(app.opening)
	app.opening = ""
	if !same { picture_changed(app) } else { loader_follow(app) }
}

// The next or previous picture, by `by` (wrapping round when the settings say so). False: there is none.
step :: proc(app: ^App, by: int) -> bool {
	n := len(app.folder.entries)
	if n == 0 || app.index < 0 { return false }
	i := app.index + by
	if app.settings.wrap {
		i = ((i % n) + n) % n
	} else if i < 0 || i >= n {
		return false
	}
	if i == app.index { return false }
	go_to(app, i)
	return true
}

// Another picture is shown: it fits the window, the loader reads around it, the title names it.
@(private = "file")
picture_changed :: proc(app: ^App) {
	ui.preview_reset(&app.preview)
	app.shown = {}
	app.slide_due = ui.now_ms() + app.settings.slide_ms
	loader_follow(app)
	app_title(app)
	if s := slot_of(app, current_path(app)); s != nil && s.state != .Asked { picture_arrived(app, s) }
	host.host_settle(&app.main)
}

// The picture shown, from the folder, or the one opened before its listing came ("": none).
current_path :: proc(app: ^App) -> string {
	if app.index >= 0 && app.index < len(app.folder.entries) { return app.folder.entries[app.index].path }
	return app.opening
}

// The picture shown came: its animation starts from its first frame.
picture_arrived :: proc(app: ^App, s: ^Slot) {
	if s.state == .Ready {
		s.frame_due = ui.now_ms() + f64(s.picture.frames[s.frame].delay_ms)
		// (the picture the person opened, not each one gone through: a key held through a folder wrote the desktop's
		// list once per picture)
		if app.recent && !app.headless { launch(app, .Recent, s.path, id = mime_of(s.picture.format)) }
		if app.recent { recent_note(app, s.path) }
		app.recent = false
	}
	app.slide_due = ui.now_ms() + app.settings.slide_ms
}

// The picture opened goes first in File > Recent (a preference galerie writes, files.recent).
recent_note :: proc(app: ^App, path: string) {
	lines := make([dynamic]string, context.temp_allocator)
	append(&lines, path)
	for r in app.settings.recent {
		if r != path && len(lines) < RECENT_KEPT { append(&lines, r) }
	}
	pref_set_string(app, RECENT_PREF, strings.join(lines[:], "\n", context.temp_allocator))
}

mime_of :: proc(f: picture.Format) -> string {
	switch f {
	case .Png:     return "image/png"
	case .Jpeg:    return "image/jpeg"
	case .Webp:    return "image/webp"
	case .Bmp:     return "image/bmp"
	case .Gif:     return "image/gif"
	case .Svg:     return "image/svg+xml"
	case .Unknown:
	}
	return "application/octet-stream"
}

// The window's title: the picture's name.
@(private = "file")
app_title :: proc(app: ^App) {
	p := current_path(app)
	title := p == "" ? APP_TITLE : strings.concatenate({filepath.base(p), " – ", APP_TITLE}, context.temp_allocator)
	platform.set_title(app.main.win, title)
}

// Shows a message in the status bar for a few seconds.
say :: proc(app: ^App, format: string, args: ..any) {
	delete(app.status, runtime.heap_allocator())
	app.status = fmt.aprintf(format, ..args, allocator = runtime.heap_allocator())
	app.status_until = ui.now_ms() + STATUS_SHOWN_MS
	ui.wake_within(&app.main.state, STATUS_SHOWN_MS + 1)
}

STATUS_SHOWN_MS :: 3000

// A picture or a folder dropped on the window opens.
@(private = "file")
app_input :: proc(h: ^host.Host, events: []platform.Event) -> []platform.Event {
	app := (^App)(h.user)
	kept := make([dynamic]platform.Event, 0, len(events), context.temp_allocator)
	for e in events {
		#partial switch e.kind {
		case .Drop_Enter, .Drop_Over, .Drop_Leave, .Drop:
			// (Linux gives a drag's files at its drop only: until then, take it, and look at the drop)
			effect: Maybe(platform.Drop_Effect) = .Copy
			if e.kind == .Drop {
				d := platform.drop_data(h.win)
				if d != nil && len(d.files) > 0 {
					open_path(app, d.files[0])
				} else {
					effect = nil
				}
			}
			platform.drop_set_effect(h.win, effect)
			if e.kind == .Drop || e.kind == .Drop_Leave { platform.drop_data_release(h.win) }
			continue
		}
		append(&kept, e)
	}
	return kept[:]
}

// The squares under a transparent picture: two greys, two by two, drawn tiled and sharp.
@(private = "file")
checker_texture :: proc(r: ^render.Renderer) -> render.Texture {
	t := render.create_texture_rgba(r, 2, 2, mips = false)
	if t == 0 { return 0 }
	a, b := u8(0x99), u8(0x66)
	px := [16]u8{a, a, a, 255, b, b, b, 255, b, b, b, 255, a, a, a, 255}
	render.update_texture_rgba(r, t, 0, 0, 2, 2, px[:])
	return t
}

// galerie's own theme, first of the list: a neutral dark that leaves a picture's colours alone, a gilded accent; a
// paper light.
THEME_GALERIE :: ui.Theme_Def{"Galerie",
	{{0x0e0f12ff, 0x141519ff, 0x1a1c21ff, 0x1a1c21ff, 0x23252bff, 0x2c2f36ff}, {0x565a63ff, 0x8f939cff, 0xe9eaedff, 0xffffffff},
		{0xe0b25aff, 0x8fa9c9ff, 0xa99bc4ff, 0x56a55eff, 0xf5b324ff, 0xe5534bff, 0x95c3c8ff, 0xd9907aff}},
	{{0xecebe8ff, 0xf6f5f2ff, 0xffffffff, 0xffffffff, 0xefeeeaff, 0xe0ded9ff}, {0xa09d97ff, 0x6c6962ff, 0x1c1b19ff, 0x000000ff},
		{0x9a6a12ff, 0x3d6a9eff, 0x6b56a3ff, 0x2f8f46ff, 0xc98a10ff, 0xd03b31ff, 0x2f7c86ff, 0xa64a42ff}},
	.Both, nil, false, 0, {}}

// The themes the window can show: galerie's, then the toolkit's (gui_toolkit docs/themes.md).
themes :: proc() -> []ui.Theme_Def {
	@(static) list: [len(ui.THEMES) + 1]ui.Theme_Def
	if list[0].name == "" {
		list[0] = THEME_GALERIE
		copy(list[1:], ui.THEMES[:])
	}
	return list[:]
}
