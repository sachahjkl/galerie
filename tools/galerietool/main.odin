// galerietool: the project's machinery, one program, whatever the shell.
//
//   odin run tools/galerietool -collection:gt=ext/gui_toolkit/src -out:build/galerietool -- <command>
//   (build.sh and build.bat are its shortcuts for `build`)
//
// What it needs is on the path: git, odin, tar; gh for what is published; cwebp for the site; cargo only for
// `notices` or a local native build. GT=<folder>: another checkout of gui_toolkit (its root, not its src).
package galerietool

import changelog "gt:changelog"
import cli "gt:cli"
import release "gt:release"
import toolbox "gt:toolbox"
import galerie_licence "../../src/licence"
import galerie_update "../../src/update"

REPOSITORY :: "https://github.com/sachahjkl/galerie"
when ODIN_OS == .Windows {
	PROGRAM :: "build/galerie.exe"
} else {
	PROGRAM :: "build/galerie"
}

project :: proc() -> toolbox.Project {
	return {
		name = "galerie", repository = REPOSITORY, changelog = "CHANGELOG.md",
		version_file = "src/main.odin", version_line = "APP_VERSION :: ", program = PROGRAM,
		title = "Galerie", description = DESCRIPTION,
		publisher = "Froment Software", copyright = "Copyright (c) 2026 sachahjkl",
		// (WebP read, as the suite's other programs; only the icons galerie names are compiled in; the DevTools
		// endpoint in a release too, for the live test; screen readers on Windows through AccessKit)
		features = {.Webp, .Jpeg, .Lucide_Subset, .Devtools, .Accessibility},
		// (galerie.com, the console launcher: a file, or none, opens a window and gives the prompt back; the install's
		// commands and the help wait and give their output and exit code through)
		launcher = {default_rule = "detach", others = "install,--install,uninstall,--uninstall,status,--status,version,--version,help,-h,--help"},
	}
}

// What galerie does for the person, in one line: the site, the archive, the Windows resource.
DESCRIPTION :: "Image viewer"

// The `licence` and `paddle` commands: galerie's licence (src/licence), its development pair, its Paddle catalogue.
LICENCE_TOOL :: toolbox.Licence_Tool{
	product  = galerie_licence.PRODUCT,
	// (the development pair's private key, public on purpose: "galerie-dev-licence-test-seed-1!")
	dev_seed = "Z2FsZXJpZS1kZXYtbGljZW5jZS10ZXN0LXNlZWQtMSE",
	hint     = "Open this file with Galerie (Settings > General > Licence, Choose a file), or paste the key there.",
	paddle   = {name = "Galerie User License", description = "A personal, perpetual licence of Galerie, the picture viewer.", amounts = "supporter=1500", currency = "EUR"},
}

// What goes beside the program in a release's archive: the file, and its name there (on Windows, the Agility SDK
// licence accompanies the embedded D3D12 runtime).
when ODIN_OS == .Windows {
	@(rodata)
	RELEASE_FILES := [?][2]string{
		{"README.md", "README.md"}, {"LICENSE", "LICENSE"}, {"CHANGELOG.md", "CHANGELOG.md"},
		{"THIRD-PARTY-NOTICES", "THIRD-PARTY-NOTICES"},
		{"ext/gui_toolkit/src/lucide/LICENSE.txt", "LUCIDE-LICENSE.txt"},
		{"ext/gui_toolkit/build/D3D12/LICENSE-Agility-SDK.txt", "LICENSE-Agility-SDK.txt"},
	}
} else {
	@(rodata)
	RELEASE_FILES := [?][2]string{
		{"README.md", "README.md"}, {"LICENSE", "LICENSE"}, {"CHANGELOG.md", "CHANGELOG.md"},
		{"THIRD-PARTY-NOTICES", "THIRD-PARTY-NOTICES"},
		{"ext/gui_toolkit/src/lucide/LICENSE.txt", "LUCIDE-LICENSE.txt"},
	}
}

// galerie's texts, from its code, into i18n/<language>.txt (the program embeds them: src/app.odin).
I18N := toolbox.I18n_Catalogues{dirs = {"src"}, folder = "i18n"}

commands :: proc() -> []toolbox.Command {
	p := project()
	b := toolbox.build_commands(build_options())
	r := release.commands({project = p, dist = "build/dist", files = RELEASE_FILES[:], check = proc() -> cli.Exit { return toolbox.ended(toolbox.program_check(build_options())) }, update = galerie_update.PRODUCT})
	l := toolbox.licence_commands(LICENCE_TOOL)
	list := make([dynamic]toolbox.Command, context.temp_allocator)
	append(&list,
		b[0], b[1], b[2],
		toolbox.Command{name = "shots", usage = "[--out folder]: the pictures of the README and the site, the program's own frames, headless", run = run_shots},
		toolbox.logo_command(logo()),
		r[0], r[1], r[2],
		toolbox.Command{name = "update", usage = "keygen <file> | pubkey | manifest <program> <version> - <out> | verify <manifest> -: galerie's update key and manifests", run = proc(args: []string) -> cli.Exit { return toolbox.update_command(galerie_update.PRODUCT, args) }},
		changelog.command(p),
		toolbox.i18n_command(I18N),
		toolbox.notices_command(p),
		site_command(),
		l[0], l[1],
	)
	return list[:]
}

main :: proc() {
	toolbox.tool_main("galerietool", commands(), toolbox.ROOT_MARK_DEFAULT)
}
