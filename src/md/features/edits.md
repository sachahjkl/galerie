# Edits

What galerie changes on the disk runs on one thread, one change at a time, in the order asked: two turns of the same
JPEG in a row read and write the file in that order.

- **The trash.** The system's (`platform.move_to_trash`): the desktop's trash can put it back too. Ctrl+Z puts it back
  where it was (`platform.put_back`), never over a file that took its name since.
- **A turn.** A JPEG gets it in its metadata (data/metadata.md). A picture not decoded yet, or let go by the
  loader, goes to the edits' thread too: the job reads the file and turns the view alone when the file does not take
  it. (A guess by the name undid a turn of a ".jpeg" in the view only, the file left turned.) Any other kind keeps its pixels: the turn stays in the
  view, by path, while galerie runs. Re-encoding a PNG or a WebP to turn it was refused: a WebP loses quality, and both
  lose their other chunks. Writing a turn for them waits for the export (ROADMAP).
- **The clipboard.** The edits worker decodes the original path at full size and prepares the PNG. The loader's
  preview can be smaller, so the copy does not use or retain its pixels. The window submits the prepared write.
  Submission only transfers ownership. A matching write reply confirms success or reports failure for the original
  path, even after navigation. Each accepted copy keeps its own ID until its reply or window closure.
  If submission is refused, the edits worker reclaims the preparation. Shutdown also reclaims preparations that
  never reached the window or still await disposal.
- Edits and clipboard jobs enter the same worker queue without taking its mutex in a frame.
- **A drawing.** The toolkit's mark editor (`ui.mark_editor_dialog`) on the picture shown; Done saves
  "<name> (drawn).png" beside it, a number added when the name is taken, and the folder is listed again on it.
- **Undo.** Ctrl+Z puts back the last trash or turn; UNDO_KEPT changes are kept.

Headless tests wait for the reloaded JPEG to report the new orientation. A fixture worker then reads the file to
check what the edit wrote. The frame wait reads only application state.
