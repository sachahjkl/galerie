// galerie: a whole folder of pictures at a glance, each one large and sharp, its details beside it. src/md/README.md
// says how it is built.
package galerie

import "core:fmt"
import "core:os"
import "core:strings"
import "gt:cli"
import host "gt:host"
import instance "gt:instance"
import "gt:platform"
import prefs_page "gt:prefs_page"
import "gt:process"
import setup "gt:setup"

APP_VERSION :: "0.3.3"
APP_NAME    :: "galerie"
APP_TITLE   :: "Galerie"
APP_FOLDER  :: "FromentSoftware" + platform.USER_DIR_SEPARATOR + APP_TITLE

main :: proc() {
	cli.exit(run(os.args[1:]))
}

USAGE :: `galerie: look at your pictures

  galerie [picture or folder]   a window on this picture, its folder beside it (a folder: its first picture); a
                                running galerie opens it in its own window
  galerie --setup        the window, the install's dialog open: install galerie for you, repair or upgrade the
                         install, or uninstall it (also in the settings: Installation)
  galerie --install      install this copy for you: the program, its launcher in the applications menu, its icons,
                         galerie on the PATH
  galerie --uninstall    take the install away (your settings stay)
  galerie --status       what is installed, and whether galerie runs (exit 0 installed, 2 to repair, 1 not installed)
  galerie version        the version
  --pref name=value      a preference for this run only
`

run :: proc(given: []string) -> cli.Exit {
	// (--install, --uninstall and --status: no window; --setup: the window, the install's dialog open)
	cmd, args := setup.command_of(given)
	if setup.command_alone(cmd) { return setup.command_run(cmd, setup_options(), process.console_write) }
	setup_asked := cmd == .Setup
	path := ""
	prefs := make([dynamic]string, context.temp_allocator)
	for i := 0; i < len(args); i += 1 {
		a := args[i]
		switch {
		case a == "version" || a == "--version":
			// (the program's name and its version: what the toolkit's console launcher check expects)
			fmt.println(APP_NAME, APP_VERSION)
			return .Done
		case a == "help" || a == "-h" || a == "--help":
			fmt.print(USAGE)
			return .Done
		case a == "--pref" && i + 1 < len(args):
			i += 1
			append(&prefs, "--pref", args[i])
			continue
		case strings.has_prefix(a, "--pref="):
			append(&prefs, a)
			continue
		}
		if path != "" || strings.has_prefix(a, "-") {
			fmt.eprint(USAGE)
			return .Usage
		}
		// (absolute: the workers read it whatever the working folder becomes, and a second start hands it to the
		// first, which runs in another folder)
		abs, err := os.get_absolute_path(a, context.allocator)
		path = err == nil ? abs : a
	}

	// One window per person: a second start hands its picture to the first, which opens it, and ends. Its launcher's
	// activation token goes with it: the first's window comes up with it on Wayland.
	message := app_message_make(platform.activation_token_from_env(context.temp_allocator), path, setup_asked)
	outcome, owner := instance.acquire({name = app_instance_name()}, transmute([]u8)message)
	if outcome == .Forwarded { return .Done }

	p := host.program_start({name = APP_NAME, folder = APP_FOLDER, version = APP_VERSION})
	context.logger = p.logger
	defer host.program_end(&p)

	app := app_open({path = path, pref_args = prefs[:], last_crash = p.last_crash})
	if app == nil {
		if outcome == .First { instance.owner_stop(&owner) }
		fmt.eprintln("galerie: no window could be opened")
		return .Failed
	}
	server: ^instance.Server
	if outcome == .First { server = instance.serve_start(owner, app_message, app) }
	platform.show_window(app.main.win)
	// (the install read on a task; offered at the start on Windows only: Linux has Nix or `galerie --install`)
	prefs_page.install_offer(&app.install, &app.main.state, offer = SETUP_AT_START && !setup_asked)
	if setup_asked { prefs_page.install_open(&app.install) }
	for !app.quit && !platform.is_closed(app.main.win) {
		host.hosts_wait({&app.main})
		app_step(app)
	}
	// (the instance let go before the end: a restart, an update or the installed copy starts after it, and owns it)
	instance.serve_stop(server)
	app_close(app)
	return .Done
}
