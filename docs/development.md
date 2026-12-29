# Development

## Setup

```sh
git clone --recurse-submodules https://github.com/sachahjkl/galerie
cd galerie
nix develop        # the pinned Formula compiler, prebuilt trame_native, the git hooks
```

On Linux without Nix, install Formula (`ext/trame/flake.nix`), Clang, LLD and fontconfig.
Trame can reuse a prebuilt native archive on Linux. Install Cargo for `notices` or local native builds.

## galerietool

Every step is a command of `tools/galerietool`. `./build.sh` and `build.bat` are its shortcuts for `build`.

Build the tool on Linux:

```sh
mkdir -p build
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
| `check` | Changelog, roadmap, scopes, translations, flake pin, host and tool source checks, headless tests, release build. Linux also checks the Windows and Darwin targets. |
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

## Apple Silicon

Use an Apple Silicon Mac with macOS 13 or later. Install the Xcode command-line tools, native ARM64 Rust and Cargo,
and the Formula compiler from Trame's pin. If Formula is outside its source tree, set `FORMULA_ROOT` to the matching
Formula sources.

```sh
export MACOSX_DEPLOYMENT_TARGET=13.0
mkdir -p build
formula build tools/galerietool --target darwin --emit obj \
  --collection trame=ext/trame/src --collection vendor=ext/trame/vendor -o build/galerietool.o
clang -arch arm64 -mmacosx-version-min=13.0 build/galerietool.o -framework AppKit -framework QuartzCore -lobjc -o build/galerietool
./build/galerietool build
./build/galerie --version
./build/galerietool test
```

Trame builds the ARM64 native archive locally in `build/native/darwin-arm64/`. The version command prints
`galerie x.y.z`. The tests run without a system window.

CI opens two PNGs through Launch Services in a temporary debug bundle. It checks the path, size and displayed pixels.
Trame then builds the release executable and tests installation from `build/macos/Galerie.dmg`.
Open the DMG in Finder and drag
`Galerie.app` to Applications. Use Finder's **Open With** menu to open a supported picture or folder. Galerie
opens the first item of a multi-item Finder request.

The test bundle uses an ad hoc signature and has no notarization. To prepare a local test bundle, use Trame's
packager with a separate bundle identifier. Choose an output directory that does not contain the app or the DMG.

```sh
./build/galerietool build release
version=$(./build/galerie --version)
./build/trame macos build/galerie -name:Galerie -id:software.froment.galerie.local \
  "-version:${version#galerie }" -icon:assets/logo_256.png \
  -documents:assets/documents.plist -out:build/macos-local
```

The Mac build has no in-app installer, setup commands or in-place updater. The Apple Silicon workflow supplies the test DMG.
Finder sends open requests to the app. A separate command-line launch does not forward its path to a running instance.

## A change

- Comments and commit messages are in English. Comments say why.
- A change of design changes its intent file in `src/md` in the same commit.
- A change a person sees has its fragment in `changelog.d/`.
