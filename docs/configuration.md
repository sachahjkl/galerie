# Configuration

The settings (Ctrl+,) write `$XDG_CONFIG_HOME/FromentSoftware/Galerie/prefs` on Linux and
`%APPDATA%\FromentSoftware\Galerie\prefs` on Windows. `--pref name=value` sets one for a run only.
The settings open on Viewer. Its preview shows the selected photo backdrop.

The look, the text, the scrolling, the input, the delays, the rendering, the keys, the updates and the messages are
Trame's standard settings (its docs/settings.md). Galerie defaults to dark mode and a flat finish.
Galerie's own settings:

| Name | Default | What it does |
|---|---|---|
| `view.sort` | `name` | the order of a folder's pictures: `name` (numbers as numbers), `date`, `size` |
| `view.sort_reverse` | `false` | the last first: Z to A, the newest first, the largest first |
| `view.strip` | `true` | the strip of thumbnails under the picture (Ctrl+B) |
| `view.backdrop` | `theme` | behind the picture: `theme`, `black`, `grey`, `white` |
| `view.wrap` | `true` | after the last picture comes the first, before the first the last |
| `view.slideshow_seconds` | `4` | how long each picture shows in the slideshow (F5) |
| `view.hidden` | `false` | a folder's pictures whose names start with a dot are listed too (Ctrl+H) |
| `files.recent` | `""` | the pictures opened last, the newest first, one path a line (File > Recent); galerie writes it |
| `window.width` | `1200` | the window's width at its first start, in logical pixels |
| `window.height` | `800` | the window's height at its first start, in logical pixels |
