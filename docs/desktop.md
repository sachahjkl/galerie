# Galerie on the desktop

## Windows

Unzip the archive and start `galerie.exe`: its Setup offers to install it for you. Install copies it to
`%LOCALAPPDATA%\Programs\galerie` and writes a launcher in the Start menu, `galerie` on your PATH and the Settings >
Apps entry. The same dialog repairs, upgrades (start the newer `galerie.exe`) or removes the install: `galerie --setup`,
Settings > Apps > Galerie > Uninstall, or Galerie's own settings, page Installation, which also says where everything
is. Keep standalone runs the copy where it is, and the Setup does not ask again.

With the PATH comes `galerie.com` beside `galerie.exe`: in cmd or PowerShell `galerie` runs `galerie.com`, which gives
the install's commands their output and their exit code, and gives the prompt back at once for `galerie picture.jpg`.

## Linux

`galerie --install` installs the downloaded program for you: the program in `~/.local/share/galerie`, and

- a launcher in the applications menu, with its icons;
- a link `~/.local/bin/galerie`, so that `galerie` works in a terminal.

```sh
tar -xzf galerie-0.1.0-linux-x64.tar.gz
./galerie-0.1.0-linux-x64/galerie --install      # or --setup: the dialog, which says what is there
galerie --status                                 # what is there, and whether galerie runs
galerie --uninstall                              # takes it all away; the settings stay
```

Galerie needs Vulkan (any driver, Mesa included), fontconfig and libxkbcommon.

## macOS

**Mac (Apple Silicon, macOS 13 or later):** Download the DMG and its `.sha256` file from the [latest release](https://github.com/sachahjkl/galerie/releases/latest).
In Terminal, run `shasum -a 256` followed by the DMG path. Compare the result with the hash in the `.sha256` file.
If the checksum matches, open the DMG and drag Galerie to Applications.
Use **Settings > Updates** to check for a signed update. Galerie reopens the selected picture after a restart.
Finish any drawing or crop before you restart. Save a copy of edited pictures and undo their edits before restarting.
The app has an ad hoc signature. Apple has not notarized it. macOS can block the first launch.
Use Finder's **Open With** menu to open a supported picture or folder in Galerie. A multi-item request opens its
first item.

## Installation settings on Windows and Linux

Once the copy that runs is the installed one, the settings' General page shows two switches: In the applications menu
(`general.menu`) and Start with the session (`general.autostart`). They act on that install only: a copy that is not
installed (a build, Nix's) installs nothing because of a setting. The installed copy updates by itself
(`update.auto`).

## Open pictures with Galerie

The Windows and Linux install dialog has two boxes for it:

- "Open pictures with Galerie": the file managers list Galerie under Open with (on by default).
- "Galerie opens pictures by default": on Linux Galerie becomes the pictures' application; on Windows the system's
  Default apps page opens at Galerie, where you choose it (Windows lets only you set a default).

Nix's package declares the picture types itself.

## One window

On Windows and Linux, `galerie picture.jpg` sends the path to the running window and brings it to the front.
New window (Ctrl+N) starts another instance. On macOS, use Finder to send a path to the running application.
A separate command-line launch does not forward its path.

## NixOS and home-manager

The flake builds Galerie from source:

```nix
# flake.nix of your system
inputs.galerie.url = "github:sachahjkl/galerie";

# configuration.nix, or home.nix with home.packages
environment.systemPackages = [ inputs.galerie.packages.x86_64-linux.default ];
```
