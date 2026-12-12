# Development

## Setup

```sh
git clone --recurse-submodules https://github.com/sachahjkl/galerie
cd galerie
nix develop        # the pinned Formula compiler, prebuilt trame_native, the git hooks
```

Without Nix: Formula (`ext/trame/flake.nix`), clang and lld, fontconfig (prebuilt `trame_native` downloads from
the toolkit's release; `cargo` only for `notices` or local native builds).

## galerietool

Every step is a command of `tools/galerietool`. `./build.sh` and `build.bat` are its shortcuts for `build`.

```sh
formula build --emit obj --collection trame=ext/trame/src --collection vendor=ext/trame/vendor tools/galerietool -o build/galerietool.o
cc -no-pie build/galerietool.o -lm -ldl -lpthread -o build/galerietool
rm -f build/galerietool.o
./build/galerietool help
```

| Command | What it does |
|---|---|
| `build [release]` | the toolkit's native library (text, WebP, JPEG) when its sources changed, then `build/galerie` (debug; `release`: optimised) |
| `test [names]` | the tests of `src`, `src/picture` and `src/develop`, with no window of the system |
| `shots [--out folder]` | the README's and the site's pictures: the program's own frames, headless, on pictures the tests paint |
| `check` | the changelog and the roadmap, the scopes, the translations, the flake pin, `formula check` for this system and Windows and of the tool, the tests, a release build |
| `changelog new <type> <text>`, `check`, `preview` | a fragment of `changelog.d/`, their check, what the next version brings |
| `logo` | `assets/logo*.png`, `assets/galerie.ico` and `.project/image.png`, drawn by the toolkit's paint package |
| `notices [--check]` | `THIRD-PARTY-NOTICES`: the licences of the toolkit, its fonts and icons, Formula's standard library, the native library's crates (libwebp among them); `check` checks it is up to date |
| `site build\|check\|card` | the site; `check` also checks that each system's browser is offered its own download |
| `i18n fr [-check]` | `i18n/fr.txt` from the code's texts |

Set `TRAME=<folder>` to use another Trame checkout. The Nix package reads Trame directly from the store.
The tool writes native libraries and the Windows runtime to the application's `build/` directory.

The flake's package does not read the submodule: `nix run github:sachahjkl/galerie` fetches a tarball, which has no
submodule. It takes the toolkit from the input `trame` of `flake.nix`, pinned to a commit. A move of the
submodule moves the pin too: set the input's url to `github:sachahjkl/trame/<the submodule's commit>`, then
`nix flake lock`. `check` refuses a pin that is not the submodule's commit.

## A change

- Comments and commit messages are in English. Comments say why.
- A change of design changes its intent file in `src/md` in the same commit.
- A change a person sees has its fragment in `changelog.d/`.
