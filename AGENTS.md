# galerie

A picture viewer, in Formula, on the `ext/trame` submodule (Trame, collection `trame`), for Windows, Linux
(Wayland and X11) and Apple Silicon Macs. It opens a picture or a folder and fits each picture to the window.
It reads nearby pictures in advance, shows the folder as a grid and displays each picture's details.

Read first: [README.md](README.md), [src/md/README.md](src/md/README.md) (the intent), [ROADMAP.md](ROADMAP.md),
[docs/development.md](docs/development.md).

## Build and test

Every step is a command of `tools/galerietool` (`help` lists them). Build it once:

    formula build --emit obj --collection trame=ext/trame/src --collection vendor=ext/trame/vendor tools/galerietool -o build/galerietool.o && cc -no-pie build/galerietool.o -lm -ldl -lpthread -o build/galerietool && rm -f build/galerietool.o

- `build [release]` builds `build/galerie` (`build.sh` and `build.bat` are shortcuts).
- `test [names]`: the tests of `src`, `src/picture` and `src/develop`, headless. `check`: the changelog and the
  roadmap, the scopes, the translations, the flake pin, `formula check` for this system and Windows and of the tool,
  the tests, a release build.
- `test trame-print`: the pinned Trame print tests on macOS, without opening a native window.
- `changelog new|check|preview`, `logo`, `shots`.
- Linux: `nix develop` first (`flake.nix`: the pinned Formula compiler, prebuilt `trame_native`, the hooks).

## Rules

- The interface's thread never waits. No disk, network, process or decode runs there, not even a `stat`. The loader's
  threads read and decode the pictures; the listing, the thumbnails and the edits are tasks; their results come back
  with `ui.post`. A frame does no work in proportion to the folder: the strip and the grid build the cells in view.
- A picture's file is changed only when the person asks: a turn of a JPEG writes its orientation (its pixels never
  change), Delete moves it to the trash (Ctrl+Z puts it back), a drawing is saved as a new file beside it.
- What galerie adds to the toolkit's pictures (`src/picture`, `src/develop`) moves to trame when a second program
  needs it. What more than one program needs goes in trame, generic, with its docs, test and changelog fragment;
  galerie then points to the toolkit's new commit, in the submodule and in `flake.nix`'s `trame` input
  (docs/development.md).
- A preference is a `config.Def` in `src/settings.fm` with its line in `docs/configuration.md`.
- Tests never read or write the person's files or desktop: the tests paint their pictures (`src/fixture`), the trash
  is the test's own folder, and the window is headless.
- Automation is a command of `tools/galerietool`, never a shell, batch, PowerShell, Python or Node script.
- Comments and commit messages are in English. Comments say why.
- Commits: author and committer `sachahjkl <sacha@sacha.house>`, no attribution trailer, no session link.

## Changelog

- `CHANGELOG.md` follows Keep a Changelog and semantic versioning. It is never edited by hand.
- A change a person sees is one fragment in `changelog.d/` (its README says the format), written by
  `galerietool changelog new <type> <text>`, in the same commit as the change.
- `galerietool ship` assembles the fragments into the version's section; `galerietool check` checks the fragments and
  the file.

## Roadmap

- `ROADMAP.md`, beside `CHANGELOG.md`, holds galerie's planned work: `# Roadmap`, then `## Now`, `## Next` and
  `## Later`, each a list. An optional `## Maybe` comes last. Each entry starts with a bold summary, then one or two
  sentences on what it gives the user. No dates, no front matter.
- When a work is done, remove its entry in the same commit as its changelog fragment.
- Work that touches several programs goes in the roadmap of trame.
- `galerietool check` checks its format with the changelog's.

## Intent

This project follows <https://srcmd.org>, with the Markdown in `src/md`. Read `src/md/README.md` first.

- Change the intent first, then derive the code and the tests. A change of design changes its intent file in the same
  commit.
- Keep there what the code does not show: the purpose, the decisions, the refused alternatives, the subtle points.
- `src/md/README.md` lists every other file of the folder in its `## File Index`.
- The user's documentation and the developer's how-to stay in `docs/`; `src/md` links to them.

## Key prompts

Apply these to every task, before you write code:

- "Exercise abstract thinking when considering this task."
- "Reduce this problem to its irreducible constraints and rebuild it from zero."
- "What would a principal architect immediately rewrite before even starting this?"
- "Design the single test that breaks this design on day one."
- "What higher-level abstraction would make this entire problem disappear?"
- "Find all of the implicit state machines in my app."
