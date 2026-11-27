package galerie

// The preferences: one registry (gt:config). The user's file is $XDG_CONFIG_HOME/FromentSoftware/Galerie/prefs;
// `--pref name=value` overrides it for one run. The look, the text, the scrolling, the input, the delays, the rendering,
// the keys, the updates and the messages are the toolkit's standard settings (prefs_page.standard_register); galerie adds
// its own after them. Each one here has its line in docs/configuration.md (settings_test.odin checks it).

import "core:strings"
import config "gt:config"
import i18n "gt:i18n"
import "gt:platform"
import prefs_page "gt:prefs_page"
import "gt:ui"

SORT_PREF      :: "view.sort"
REVERSE_PREF   :: "view.sort_reverse"
STRIP_PREF     :: "view.strip"
BACKDROP_PREF  :: "view.backdrop"
WRAP_PREF      :: "view.wrap"
SLIDE_PREF     :: "view.slideshow_seconds"
HIDDEN_PREF    :: "view.hidden"
RECENT_PREF    :: "files.recent"

// The pictures File > Recent keeps.
RECENT_KEPT :: 10

// The order of a folder's pictures.
Sort :: enum u8 { Name, Date, Size }
SORT_NAMES := [Sort]string{.Name = "name", .Date = "date", .Size = "size"}

// What is behind a picture: the theme's background, or a neutral one that does not tint what is seen.
Backdrop :: enum u8 { Theme, Black, Grey, White }
BACKDROP_NAMES := [Backdrop]string{.Theme = "theme", .Black = "black", .Grey = "grey", .White = "white"}

// (the choices' words, for the settings page: English, translated where they are shown)
@(private = "file") SORT_CHOICES := [?]string{"name", "date", "size"}
@(private = "file") SORT_LABELS := [?]string{i18n.later("Name"), i18n.later("Date"), i18n.later("Size")}
@(private = "file") BACKDROP_CHOICES := [?]string{"theme", "black", "grey", "white"}
@(private = "file") BACKDROP_LABELS := [?]string{i18n.later("The theme's"), i18n.later("Black"), i18n.later("Grey"), i18n.later("White")}

// galerie's identity in the standard settings: its theme and its name; the rest is the toolkit's.
@(private = "file")
standard_defaults :: proc() -> prefs_page.Standard_Defaults {
	d := prefs_page.STANDARD_DEFAULTS
	d.theme, d.app_name = "Galerie", APP_TITLE
	return d
}

// Registered in English before the language is known: the settings page translates them where it shows them.
PREF_DEFS := [?]config.Def{
	{name = SORT_PREF, title = i18n.later("Order"), description = i18n.later("The order of a folder's pictures: by name (numbers in their order: 2 before 10), by the date they were changed, or by their size."), kind = .String, default = {s = "name"}, choices = SORT_CHOICES[:], choice_labels = SORT_LABELS[:], tags = {"sort", "order", "name", "date", "size"}},
	{name = REVERSE_PREF, title = i18n.later("Reverse order"), description = i18n.later("The last first: Z to A, the newest first, the largest first."), kind = .Bool, default = {b = false}, tags = {"sort", "descending", "newest"}},
	{name = STRIP_PREF, title = i18n.later("Thumbnails under the picture"), description = i18n.later("A strip of the folder's pictures under the one shown. Ctrl+B shows or hides it."), kind = .Bool, default = {b = true}, tags = {"strip", "film", "thumbnails", "filmstrip"}},
	{name = BACKDROP_PREF, title = i18n.later("Behind the picture"), description = i18n.later("The colour around a picture and under its transparent parts. A neutral one leaves the picture's colours as they are."), kind = .String, default = {s = "theme"}, choices = BACKDROP_CHOICES[:], choice_labels = BACKDROP_LABELS[:], tags = {"background", "backdrop", "black", "grey", "colour"}},
	{name = WRAP_PREF, title = i18n.later("Go round"), description = i18n.later("After the last picture of the folder comes the first, and before the first the last."), kind = .Bool, default = {b = true}, tags = {"loop", "wrap", "cycle", "next"}},
	{name = SLIDE_PREF, title = i18n.later("Slideshow delay"), description = i18n.later("How long each picture shows in the slideshow (F5), in seconds."), kind = .Int, default = {i = 4}, min = 1, max = 120, bounded = true, value_kind = .Duration, unit = .Second, tags = {"slideshow", "delay", "seconds", "interval"}},
	{name = HIDDEN_PREF, title = i18n.later("Hidden pictures"), description = i18n.later("A folder's pictures whose names start with a dot are listed too. Ctrl+H shows or hides them."), kind = .Bool, default = {b = false}, tags = {"hidden", "dot files", "all"}},
	{name = RECENT_PREF, title = i18n.later("Recent pictures"), description = i18n.later("The pictures opened last, the newest first, one path a line: File > Recent."), kind = .String, default = {s = ""}, hidden = true, tags = {"recent", "history"}},
	{name = "window.width", title = i18n.later("Width"), description = i18n.later("The window's width at its first start, in logical pixels."), kind = .Int, default = {i = 1200}, min = 320, max = 6000, bounded = true, value_kind = .Length, unit = .Pixel, tags = {"size", "window"}},
	{name = "window.height", title = i18n.later("Height"), description = i18n.later("The window's height at its first start, in logical pixels."), kind = .Int, default = {i = 800}, min = 240, max = 6000, bounded = true, value_kind = .Length, unit = .Pixel, tags = {"size", "window"}},
}

// The values the program reads, copied out of the registry (prefs_read).
Settings :: struct {
	sort:         Sort,
	reverse:      bool,
	strip:        bool,
	backdrop:     Backdrop,
	wrap:         bool,
	slide_ms:     f64,
	hidden:       bool,
	recent:       [dynamic]string,   // owned, the newest first
	look:         prefs_page.Appearance,
	size:         [2]int,
	system_title: bool,
	messages:     ui.Announce_Mode,
}

prefs_file :: proc(allocator := context.temp_allocator) -> string {
	return strings.concatenate({platform.user_dir(.Config, APP_FOLDER, context.temp_allocator), "/prefs"}, allocator)
}

// The user's own themes, beside the preferences (prefs_page.Themes_File).
themes_file :: proc(allocator := context.temp_allocator) -> string {
	return strings.concatenate({platform.user_dir(.Config, APP_FOLDER, context.temp_allocator), "/themes.txt"}, allocator)
}

// Where the palette remembers what the person chose, and the views how each panel and dialog is shown.
palette_choices_path :: proc(allocator := context.temp_allocator) -> string {
	return strings.concatenate({platform.user_dir(.State, APP_FOLDER, context.temp_allocator), "/palette_choices.txt"}, allocator)
}

views_path :: proc(allocator := context.temp_allocator) -> string {
	return strings.concatenate({platform.user_dir(.State, APP_FOLDER, context.temp_allocator), "/views.txt"}, allocator)
}

// Where the file dialogs remember their folder, their size and their recent folders (ui.file_dialog_memory).
file_dialogs_path :: proc(allocator := context.temp_allocator) -> string {
	return strings.concatenate({platform.user_dir(.State, APP_FOLDER, context.temp_allocator), "/file_dialogs.txt"}, allocator)
}

// The registry, the user's file read in unless `read_file` is false (the tests), then `args`' --pref. Returns the
// arguments that are not preferences, and what was wrong.
prefs_open :: proc(p: ^config.Prefs, args: []string, read_file := true, descriptions := context.allocator) -> (rest: [dynamic]string, problems: [dynamic]string) {
	p^ = config.prefs_make()
	prefs_page.standard_register(p, prefs_page.STANDARD_ALL, standard_defaults(), descriptions)
	config.register(p, PREF_DEFS[:])
	prefs_page.changelog_register(p)   // (the version last started: What's new after an update)
	file_problems: [dynamic]string
	if read_file { _, file_problems = config.load_file(p, prefs_file(), .User) }
	rest, problems = config.apply_args(p, args, context.temp_allocator)
	append(&problems, ..file_problems[:])
	return
}

prefs_read :: proc(p: ^config.Prefs, allocator := context.allocator) -> (s: Settings) {
	s.sort = .Name
	for name, k in SORT_NAMES { if config.string_of(p, SORT_PREF) == name { s.sort = k } }
	s.backdrop = .Theme
	for name, k in BACKDROP_NAMES { if config.string_of(p, BACKDROP_PREF) == name { s.backdrop = k } }
	s.reverse = config.bool_of(p, REVERSE_PREF)
	s.strip = config.bool_of(p, STRIP_PREF)
	s.wrap = config.bool_of(p, WRAP_PREF)
	s.slide_ms = f64(config.int_of(p, SLIDE_PREF)) * 1000
	s.hidden = config.bool_of(p, HIDDEN_PREF)
	s.recent = make([dynamic]string, allocator)
	for line in strings.split_lines(config.string_of(p, RECENT_PREF), context.temp_allocator) {
		if line != "" && len(s.recent) < RECENT_KEPT { append(&s.recent, strings.clone(line, allocator)) }
	}
	s.look = prefs_page.appearance_read(p, allocator)
	s.system_title = config.bool_of(p, prefs_page.SYSTEM_TITLE_PREF)
	s.size = {int(config.int_of(p, "window.width")), int(config.int_of(p, "window.height"))}
	s.messages = prefs_page.announce_mode(p)
	return
}

settings_free :: proc(s: ^Settings) {
	prefs_page.appearance_destroy(&s.look)
	for r in s.recent { delete(r) }
	delete(s.recent)
	s^ = {}
}
