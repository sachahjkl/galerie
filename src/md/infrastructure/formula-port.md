# Pure-Formula port

The pure-Formula build (`src_fm/`, `build.fm`, `tests_fm/`) runs Galerie with zero Odin, C, Rust, or Zig dependencies. It builds directly on `gui_toolkit`'s Formula stack (`gt:host`, `gt:ui`, `gt:render`, `gt:fsx`, `gt:tasks`, `gt:config`, `gt:prefs_page`, `gt:shortcuts`) and Formula's standard library (`formula:image`, `formula:sort`, `formula:temporal`).

## Irreducible constraints

- **Zero UI-thread blocking**: Folder listing (`gt:fsx.submit_list_async`), image decoding (`formula:image` plus pure-Formula TGA), bilinear thumbnail downscaling, and lossless PNG/QOI/BMP/PPM export (`gt:fsx.write_file_atomic`) run on `gt:tasks` worker threads.
- **Race-free teardown**: Each worker owns its scratch arena and channel (`CH_SCAN`, `CH_DECODE_FULL`, `CH_DECODE_THUMB_BASE + 0..3`, `CH_EXPORT`, `CH_CONFIG_SAVE`). Shutdown calls `gt:tasks.pool_cancel_and_wait` on every channel before releasing any buffer.
- **Bounded pixel memory**: Decoded thumbnails and full images live in explicit byte-budgeted `Lru_Cache` instances backed by `os.memory_allocate` / `os.memory_free`. Eviction removes the least-recently-used unpinned slot until `used_bytes + needed <= byte_budget`.
- **O(visible) frame cost**: Grid rendering computes `[first_row, last_row)` from scroll offset and lays out only visible cards via `gt:ui.image_box`. Catalog sorting (`formula:sort.pdq_sort`), fuzzy filtering (`gt:ui.fuzzy_score`), non-destructive transforms, and 256-bin R/G/B/Luma histograms recompute only on data or view changes.

## State machines

- **View mode**: `Grid` <-> `Loupe` (`G`, double-click, or `Enter`; `Escape` returns from Loupe to Grid).
- **Zoom mode**: `Fit` (`.Contain`), `One_To_One` (`.Pixel`), or `Custom` (`zoom_factor` with drag pan). Ratios at or above 3x switch to `.Nearest` filtering so pixels stay square.
- **Non-destructive edit**: Each `Catalog_Entry` stores `Image_Transform` (`rotation_steps` 0..3, `flip_h`, `flip_v`). Transformed RGBA8 pixels are materialized once into `transform_buf` when the selection or transform changes; source files remain untouched until async export.

## Headless verification

- CLI flags `--frames=N`, `--seed=N`, `--bench`, and `--loupe` drive the full UI headlessly with zero OS windows.
- `tests_fm/test_galerie.fm` exercises real PNG/BMP/QOI/PPM/TGA disk round-trips on live `gt:tasks` workers, tight-budget LRU eviction, 4x90-degree rotation and flip round-trips with histogram invariance, synthetic keyboard/mouse UI flows, and a 1,000-image scrolled grid check.

## Refused alternatives

- **Single shared channel for all thumbnail decodes**: `gt:tasks` cancels older jobs on the same channel, which would starve parallel card loading. Dedicated slot channels (`THUMB_JOB_SLOTS :: 4`) let multiple thumbnails decode concurrently while keeping `pool_cancel_and_wait` deterministic.
- **Per-frame histogram or sort passes**: Scanning full images or sorting 1,000+ entries every frame breaks the fixed frame budget. Both run strictly on change.
