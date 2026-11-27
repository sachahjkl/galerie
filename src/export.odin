package galerie

// A picture with its edits written as a new file (src/md/features/export.md): Save as (one picture, a name chosen),
// Export (one picture or the folder, a format, a size, the metadata, a folder), Print. The work runs on the export
// pool, one picture after another, with its count posted back and a cancel read between two pictures. The interface's
// thread reads no file and encodes nothing.

import "base:runtime"
import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strings"
import "core:sync"
import base "gt:base"
import exif "gt:exif"
import fsx "gt:fsx"
import i18n "gt:i18n"
import image "gt:image"
import lucide "gt:lucide"
import "gt:platform"
import tasks "gt:tasks"
import "gt:ui"
import develop "develop"
import picture "picture"

EXPORT_VIEW :: "export"

// The dialog's choices, kept between two exports while galerie runs.
Export_Form :: struct {
	all:      int,      // 0: the picture shown; 1: every picture of the folder
	format:   int,      // develop.Format
	quality:  f32,      // 1 .. 100
	lossless: bool,     // WebP
	sized:    bool,     // a longest side
	longest:  int,      // pixels
	keep:     bool,     // the camera's metadata kept
	folder:   string,   // owned: where the files go ("": beside each picture)
}

Export_View :: struct {
	pool:    tasks.Pool,
	form:    Export_Form,
	run:     ^Export_Run,   // the run going (nil: none); its final answer frees it
	done:    int,           // pictures gone through by the run going, or the last (written or failed)
	failed:  int,           // of them, those that could not be written
	stopping: bool,         // Stop was pressed: the picture being made is the last
	total:   int,
	last:    string,        // owned: the last file written
	written: [dynamic]string,   // owned: every file written (the tests read it)
	printed: int,           // (tests) prints asked headless
}

@(private = "file")
Export_Item :: struct {
	path:   string,           // owned
	recipe: develop.Recipe,   // its edits, the view's turn added
}

// One run: its pictures, its options, the flag Cancel sets. Its final answer frees it.
Export_Run :: struct {
	app:      ^App,
	items:    []Export_Item,
	options:  develop.Encode_Options,
	longest:  int,
	folder:   string,   // owned ("": beside each picture)
	exact:    string,   // owned: Save as's file ("": names made from each picture's)
	cancel:   bool,     // (atomic)
	print:    bool,     // the one picture printed, not written
	// the answer
	done:     int,
	failed:   int,
	written:  [dynamic]string,   // owned
	status:   platform.Print_Status,
}

@(private = "file")
Export_Progress :: struct {
	app:    ^App,
	run:    ^Export_Run,
	done:   int,
	failed: int,
	last:   string,   // owned
}

export_start :: proc(app: ^App) {
	tasks.start(&app.export.pool, {threads = 1})
	app.export.form = {quality = 90, keep = true, longest = 2048}
	ui.view_register(&app.views, EXPORT_VIEW, export_view, {title = i18n.later("Export"), icon = lucide.SHARE, width_em = 34})
}

export_stop :: proc(app: ^App) {
	ex := &app.export
	if ex.run != nil { sync.atomic_store(&ex.run.cancel, true) }
	tasks.stop(&ex.pool, proc(data: rawptr) { run_free((^Export_Run)(data)) })
	heap := runtime.heap_allocator()
	delete(ex.form.folder, heap)
	delete(ex.last, heap)
	for w in ex.written { delete(w, heap) }
	delete(ex.written)
	ex^ = {}
}

@(private = "file")
run_free :: proc(r: ^Export_Run) {
	heap := runtime.heap_allocator()
	for it in r.items { delete(it.path, heap) }
	delete(r.items, heap)
	delete(r.folder, heap)
	delete(r.exact, heap)
	for w in r.written { delete(w, heap) }
	delete(r.written)
	free(r, heap)
}

// What the status bar says while an export runs ("": none).
export_words :: proc(app: ^App) -> string {
	ex := &app.export
	if ex.run == nil { return "" }
	if ex.run.print { return i18n.tr("Printing…") }
	if ex.stopping { return i18n.tr("Stopping the export…") }
	return fmt.tprintf(i18n.tr("Exporting %d of %d…"), min(ex.done + 1, ex.total), ex.total)
}

export_running :: proc(app: ^App) -> bool { return app.export.run != nil }

// The edits of a picture as an export applies them: its recipe and the turn of the view (the file's own orientation
// is read with the file).
@(private = "file")
item_of :: proc(app: ^App, path: string) -> Export_Item {
	r := recipe_of(app, path)
	r.quarters += app.turns[path] or_else 0
	return {path = strings.clone(path, runtime.heap_allocator()), recipe = r}
}

// Starts a run on the export pool.
export_run :: proc(app: ^App, paths: []string, options: develop.Encode_Options, longest := 0, folder := "", exact := "", print := false) -> bool {
	ex := &app.export
	if ex.run != nil || len(paths) == 0 { return false }
	heap := runtime.heap_allocator()
	r := new(Export_Run, heap)
	r^ = {app = app, options = options, longest = longest, folder = strings.clone(folder, heap), exact = strings.clone(exact, heap), print = print}
	r.items = make([]Export_Item, len(paths), heap)
	for p, i in paths { r.items[i] = item_of(app, p) }
	r.written = make([dynamic]string, heap)
	ex.run, ex.done, ex.failed, ex.total, ex.stopping = r, 0, 0, len(paths), false
	if !tasks.add(&ex.pool, export_work, r) {
		ex.run = nil
		run_free(r)
		return false
	}
	return true
}

// Stop: the run reads it between the steps of a picture (read, edit, encode, write), so the picture being made is
// dropped before it is written; the dialog says so at once.
export_cancel :: proc(app: ^App) {
	if r := app.export.run; r != nil {
		sync.atomic_store(&r.cancel, true)
		app.export.stopping = true
	}
}

@(private = "file")
export_work :: proc(data: rawptr) {
	r := (^Export_Run)(data)
	app := r.app
	heap := runtime.heap_allocator()
	defer if !ui.post(&app.main.state, export_done, r) { run_free(r) }
	base.blocking("galerie.export")
	for it, i in r.items {
		if sync.atomic_load(&r.cancel) { break }
		free_all(context.temp_allocator)
		out, ok := export_one(r, it, heap)
		// (a picture stopped midway is neither written nor failed: it is not counted)
		if sync.atomic_load(&r.cancel) && !ok { break }
		if ok && out != "" { append(&r.written, out) } else if !ok { r.failed += 1 }
		r.done = i + 1
		p := new(Export_Progress, heap)
		p^ = {app = app, run = r, done = r.done, failed = r.failed, last = strings.clone(out, heap)}
		if !ui.post(&app.main.state, export_progress, p) { delete(p.last, heap); free(p, heap) }
	}
}

// One picture: read, decoded at its full size, edited, reduced, encoded, written (or printed). The path written. Stop
// is read between the steps: a large picture takes seconds.
@(private = "file")
export_one :: proc(r: ^Export_Run, it: Export_Item, heap: runtime.Allocator) -> (out: string, ok: bool) {
	stopped :: proc(r: ^Export_Run) -> bool { return sync.atomic_load(&r.cancel) }
	bytes, err := os.read_entire_file_from_path(it.path, heap)
	if err != nil || stopped(r) { delete(bytes, heap); return }
	defer delete(bytes, heap)
	p, failure := picture.decode(bytes, {still = true}, heap)
	if failure != .None { return }
	// (the decoded pixels are the edit's: no copy of the whole picture)
	src := image.Image{pixels = p.frames[0].pixels, width = p.size.x, height = p.size.y}
	p.frames[0].pixels = nil
	picture.destroy(&p, heap)
	if stopped(r) { image.destroy(&src, heap); return }
	img := develop.apply_owned(src, it.recipe, 1, heap)
	defer image.destroy(&img, heap)
	if stopped(r) { return }
	if r.longest > 0 && max(img.width, img.height) > r.longest {
		k := f32(r.longest) / f32(max(img.width, img.height))
		small := image.resize(img, max(1, int(f32(img.width) * k + 0.5)), max(1, int(f32(img.height) * k + 0.5)), .Lanczos3, heap)
		image.destroy(&img, heap)
		img = small
	}
	if r.print {
		if r.app.headless { return "", true }
		r.status = platform.print_image(r.app.main.win, filepath.base(it.path), img.pixels, {img.width, img.height})
		return "", r.status == .Printed || r.status == .Cancelled
	}
	o := r.options
	o.metadata = o.metadata != nil ? exif.tiff_of(bytes) : nil
	data := develop.encode(img, o, heap)
	if data == nil || stopped(r) { delete(data, heap); return }
	defer delete(data, heap)
	// (Save as: the name the save dialog asked to write over; an export: a name claimed, nobody's)
	target := r.exact != "" ? strings.clone(r.exact, heap) : export_name(it.path, r.folder, develop.FORMAT_EXTENSIONS[o.format], heap)
	if target == "" { return }
	if !fsx.write_atomic(target, data, fsx.DOCUMENT) {
		// (a full disk: the temporary file is gone already, the name claimed goes too)
		if r.exact == "" { _ = os.remove(target) }
		delete(target, heap)
		return
	}
	return target, true
}

// "<folder>/<stem><ext>", a number added when the name is taken, claimed (claim_name): an export never writes over a
// file, its own of a moment before or another program's. "": every name taken.
export_name :: proc(path, folder, ext: string, allocator: runtime.Allocator) -> string {
	dir := folder != "" ? folder : filepath.dir(path)
	stem := filepath.stem(filepath.base(path))
	for n in 1 ..< 10000 {
		name := n == 1 ? fmt.tprintf("%s%s", stem, ext) : fmt.tprintf("%s (%d)%s", stem, n, ext)
		full := fmt.tprintf("%s%c%s", dir, filepath.SEPARATOR, name)
		if claim_name(full) { return strings.clone(full, allocator) }
	}
	return ""
}

@(private = "file")
export_progress :: proc(data: rawptr, _: u64) {
	p := (^Export_Progress)(data)
	heap := runtime.heap_allocator()
	defer { delete(p.last, heap); free(p, heap) }
	ex := &p.app.export
	if ex.run != p.run { return }
	ex.done, ex.failed = p.done, p.failed
	ui.wake_within(&p.app.main.state, 1)
}

@(private = "file")
export_done :: proc(data: rawptr, _: u64) {
	r := (^Export_Run)(data)
	app := r.app
	ex := &app.export
	heap := runtime.heap_allocator()
	defer run_free(r)
	if ex.run == r { ex.run, ex.stopping = nil, false }
	ex.done, ex.failed = r.done, r.failed
	for w in r.written { append(&ex.written, strings.clone(w, heap)) }
	if len(r.written) > 0 {
		delete(ex.last, heap)
		ex.last = strings.clone(r.written[len(r.written) - 1], heap)
	}
	cancelled := sync.atomic_load(&r.cancel)
	switch {
	case r.print && app.headless: ex.printed += 1
	case r.print:
		#partial switch r.status {
		case .Unsupported: say(app, i18n.tr("Printing is not offered on this system"))
		case .Failed:      say(app, i18n.tr("The picture could not be printed"))
		}
	case cancelled:
		ui.announce(&app.announcer, .Info, fmt.tprintf(i18n.tr("Export stopped: %d of %d written"), len(r.written), len(r.items)))
	case r.failed > 0:
		ui.announce(&app.announcer, .Bad, fmt.tprintf(i18n.tr("%d of %d pictures could not be written"), r.failed, len(r.items)))
	case len(r.written) == 1:
		ui.announce(&app.announcer, .Good, fmt.tprintf(i18n.tr("Saved as %s"), filepath.base(r.written[0])))
	case len(r.written) > 1:
		ui.announce(&app.announcer, .Good, fmt.tprintf(i18n.tr("%d pictures exported"), len(r.written)))
	}
	// (a file written in the folder shown shows in it)
	if len(r.written) > 0 && filepath.dir(r.written[0]) == app.folder.dir {
		if p := current_path(app); p != "" { folder_list(app, p) }
	}
	ui.wake_within(&app.main.state, 1)
}

////////////////////////////////
// What the interface asks

// Ctrl+Shift+S: a name chosen in the save dialog; the format is its extension's (none known: PNG).
save_as_ask :: proc(app: ^App) {
	p := current_path(app)
	if p == "" { return }
	ext := strings.to_lower(filepath.ext(p), context.temp_allocator)
	if ext != ".png" && ext != ".jpg" && ext != ".jpeg" && ext != ".webp" && ext != ".bmp" { ext = ".png" }
	name := fmt.tprintf("%s (edited)%s", filepath.stem(filepath.base(p)), ext)
	ui.file_dialog(&app.main.state, .Save, {owner = app.main.win, title = i18n.tr("Save a copy as"), suggested_name = name, start_dir = filepath.dir(p), filters = SAVE_FILTERS[:], overwrite_prompt = true, remember_id = "save"}, save_chosen, app)
}

@(rodata) SAVE_PNG := [?]string{"*.png"}
@(rodata) SAVE_JPEG := [?]string{"*.jpg", "*.jpeg"}
@(rodata) SAVE_WEBP := [?]string{"*.webp"}
@(rodata) SAVE_BMP := [?]string{"*.bmp"}
SAVE_FILTERS := [?]platform.File_Filter{{name = "PNG", patterns = SAVE_PNG[:]}, {name = "JPEG", patterns = SAVE_JPEG[:]}, {name = "WebP", patterns = SAVE_WEBP[:]}, {name = "BMP", patterns = SAVE_BMP[:]}}

@(private = "file")
save_chosen :: proc(r: platform.Dialog_Result, user: rawptr) {
	app := (^App)(user)
	if r.status != .Chosen || len(r.paths) == 0 { return }
	save_as(app, current_path(app), r.paths[0])
}

// The picture at `from` with its edits written at `to`, in the format of its extension, its metadata kept.
save_as :: proc(app: ^App, from, to: string) -> bool {
	f := format_of_name(to)
	target := to
	if strings.to_lower(filepath.ext(to), context.temp_allocator) != develop.FORMAT_EXTENSIONS[f] && f == .Png && filepath.ext(to) == "" {
		target = fmt.tprintf("%s.png", to)
	}
	paths := [1]string{from}
	return export_run(app, paths[:], {format = f, quality = 92, metadata = {0}}, exact = target)
}

format_of_name :: proc(name: string) -> develop.Format {
	switch strings.to_lower(filepath.ext(name), context.temp_allocator) {
	case ".jpg", ".jpeg", ".jpe", ".jfif": return .Jpeg
	case ".webp": return .Webp
	case ".bmp", ".dib": return .Bmp
	}
	return .Png
}

// Ctrl+P: the edited picture through the system's print dialog, on the export pool (the dialog waits for the person).
print_current :: proc(app: ^App) {
	p := current_path(app)
	if p == "" { return }
	paths := [1]string{p}
	_ = export_run(app, paths[:], {}, print = true)
}

export_open :: proc(app: ^App) {
	ui.view_open(&app.views, EXPORT_VIEW, app)
}

// At each build: nothing to follow but the dialog, which reads the run itself.
export_follow :: proc(app: ^App) {
	if export_running(app) { ui.wake_within(&app.main.state, 200) }
}

// The export's run of the dialog's choices.
export_from_form :: proc(app: ^App) -> bool {
	f := &app.export.form
	paths := make([dynamic]string, context.temp_allocator)
	if f.all == 1 {
		for e in app.folder.entries { append(&paths, e.path) }
	} else if p := current_path(app); p != "" {
		append(&paths, p)
	}
	o := develop.Encode_Options{format = develop.Format(clamp(f.format, 0, len(develop.Format) - 1)), quality = int(f.quality), lossless = f.lossless}
	// (a non-nil block says "keep": each picture's own is read with its file)
	if f.keep { o.metadata = {0} }
	return export_run(app, paths[:], o, longest = f.sized ? max(f.longest, 1) : 0, folder = f.folder)
}

@(private = "file")
export_view :: proc(v: ^ui.View, app: ^App) {
	ex := &app.export
	running := ex.run != nil
	if ui.dialog_body("export_body") {
		if ui.disabled(running) { export_form(app) }
		export_count(app)
	}
	if ui.dialog_buttons("export_buttons") {
		if running {
			if ui.button("export_stop", i18n.tr("Stop"), o = {disabled = ex.stopping}).clicked { export_cancel(app) }
		} else {
			if ui.button("export_close", i18n.tr("Close")).clicked { ui.view_end(v, ui.VIEW_CANCELLED) }
			if ui.button("export_go", i18n.tr("Export"), o = {intent = .Primary}).clicked { _ = export_from_form(app) }
		}
	}
}

@(private = "file")
export_form :: proc(app: ^App) {
	f := &app.export.form
	{
		if ui.form_row(i18n.tr("Pictures")) {
			words := [?]string{i18n.tr("The picture shown"), fmt.tprintf(i18n.tr("The folder (%d)"), len(app.folder.entries))}
			// (as wide as the row: the controls of the form start on one column)
			ui.next({width = ui.fill()})
			_ = ui.segmented("###export_all", words[:], &f.all)
		}
		if ui.form_row(i18n.tr("Format")) {
			words := [?]string{"PNG", "JPEG", "WebP", "BMP"}
			ui.next({width = ui.fill()})
			_ = ui.segmented("###export_format", words[:], &f.format)
		}
		lossy := develop.Format(f.format) == .Jpeg || (develop.Format(f.format) == .Webp && !f.lossless)
		if lossy {
			if ui.form_row(i18n.tr("Quality")) {
				ui.next({width = ui.fill()})
				_ = ui.slider("###export_quality", &f.quality, 1, 100, 1, "%.0f", 90)
			}
		}
		if develop.Format(f.format) == .Webp { _ = ui.checkbox("export_lossless", i18n.tr("Lossless: every pixel as it is"), &f.lossless) }
		_ = ui.checkbox("export_sized", i18n.tr("No larger than"), &f.sized)
		if f.sized {
			if ui.form_row(i18n.tr("Longest side")) { _ = ui.drag_number("###export_longest", &f.longest, 16, 65535) }
		}
		_ = ui.checkbox("export_keep", i18n.tr("Keep the camera's details (EXIF)"), &f.keep)
		if ui.form_row(i18n.tr("Folder")) {
			dest := f.folder != "" ? f.folder : i18n.tr("Beside each picture")
			ui.next({width = ui.fill()})
			ui.label(fmt.tprintf("%s###export_where", dest))
			if ui.button("export_choose", i18n.tr("Choose…")).clicked {
				ui.file_dialog(&app.main.state, .Folder, {owner = app.main.win, title = i18n.tr("Export to a folder"), remember_id = "export"}, export_folder_chosen, app)
			}
			if f.folder != "" && ui.button("export_beside", i18n.tr("Beside")).clicked {
				delete(f.folder, runtime.heap_allocator())
				f.folder = ""
			}
		}
	}
}

@(private = "file")
export_count :: proc(app: ^App) {
	ex := &app.export
	running := ex.run != nil
	{
		if running || ex.total > 0 {
			ui.space(ui.SPACE_2)
			ui.next({width = ui.fill(), height = ui.px(ui.font_size() * 0.5)})
			ui.progress("###export_progress", ex.total > 0 ? f32(ex.done) / f32(ex.total) : 0)
			if ui.tags("weak") {
				// (written counts what is on the disk: a picture that failed is said apart, never counted as written)
				written := ex.done - ex.failed
				words: string
				switch {
				case running && ex.stopping: words = fmt.tprintf(i18n.tr("Stopping: %d of %d written"), written, ex.total)
				case running:                words = fmt.tprintf(i18n.tr("%d of %d written"), written, ex.total)
				case:                        words = fmt.tprintf(i18n.tr("Done: %d of %d written"), written, ex.total)
				}
				if ex.failed > 0 { words = fmt.tprintf(i18n.tr("%s, %d failed"), words, ex.failed) }
				ui.label(fmt.tprintf("%s###export_count", words))
			}
		}
	}
}

@(private = "file")
export_folder_chosen :: proc(r: platform.Dialog_Result, user: rawptr) {
	app := (^App)(user)
	if r.status != .Chosen || len(r.paths) == 0 { return }
	heap := runtime.heap_allocator()
	delete(app.export.form.folder, heap)
	app.export.form.folder = strings.clone(r.paths[0], heap)
}
