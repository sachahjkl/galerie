# The folder

A picture opened brings its folder: the person goes through the pictures beside it without asking for them.

## The listing

- A task reads the folder (its entries' names, sizes and dates in one pass of the system's directory reading), keeps
  what galerie shows (by extension: a file named `.jpg` that is not a JPEG fails at its decode, and says so), sorts it
  and finds the picture opened. The interface takes ownership of the list and sends the previous list back to the
  lister for disposal. Replacing the list does not copy or free its entries on the interface thread.
- Each listing has a ticket. Only the newest listing asked replaces the folder: a slow folder read after a fast one
  never puts an old list back.
- Finder queues documents before the host polls for events. The folder can still be idle at that point.
  Wait for the ticket to change and for that listing to finish before checking the selected entry.
- The lister identifies folders by their file type. A folder with an image extension still opens at its first
  picture. It cannot give that picture the speculative decode of the folder itself.
- Another order (the settings) lists the folder again around the picture shown. Sorting on the interface's thread was
  refused: a folder of fifty thousand pictures would hold a frame.
- An entry's identity is its path's hash: the grid's rows and the strip's cells keep their state through a new listing.

## The order

- By name, as a person reads (`ascii.compare_natural_latin`): letters without case or Latin accents (`été` before
  `Étude`), digits as numbers (`2` before `10`), fewer leading zeros first on a tie. Equal keys of date or size fall
  back to the name, so the order is total and stable from one listing to the next.
- Reversed by a switch, whatever the key.

## The picture shown

- `index` in the folder, or, before the listing came, the path opened (`opening`). Its decode starts at the open, not
  at the listing: a large folder on a slow disk does not delay the first picture.
- A path has one form, the listing's. An open cleans its path at once (the system's separators, no `.` nor `..`: a
  string step, no disk). The listing finds the picture opened by that form, or by `desktop.same_path` on Windows (case,
  a short 8.3 folder name: it reads the disk, so on the listing's thread), and its slot takes the listing's name
  (`loader_rename`): the picture keeps its place and is not decoded again.
- Use Formula's native path syntax from command-line and Finder input through listing, labels and rename.
  On Unix, backslashes and a name such as `C:` are literal. A rename keeps the same parent and accepts only one name.
  On Windows, use backslashes in stored paths so they match the listing. Keep a bare drive relative to its current
  directory when joining a name, and omit the drive prefix from a drive-relative picture label.
- A picture that leaves (the trash) hands its place to the next one, or the last.
- On a new listing, compare the selected paths before releasing the old listing or the opening path.
  Keep the view geometry if the paths match. The geometry cannot borrow either path across frames.
  While a folder opens, keep the current picture until the worker selects its replacement.
- Going round (the settings, on by default): after the last comes the first. The loader's read-ahead goes round too.
