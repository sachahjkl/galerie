# A file dragged out

A picture's file goes to another program by a drag: an editor, a chat, a file manager, a mail.

- From a cell of the strip (or a card of the grid): a press and a move past the system's threshold
  (`ui.drag_out_files`) start the system's drag with the file. The strip's cells have nothing else to drag.
- From the picture, with Ctrl held: a plain drag pans the picture (the viewer's gesture at any zoom past fit). While
  Ctrl is down, a box over the picture takes the press, so the drag is the file's. The modifier is read from the last
  build's state: the box is there before the press.
- `ui.drag_out_files` calls `platform.drag_start`, which holds the interface's thread until the drop: the system's own
  loop runs, as for the toolkit's file tree. It is the one call that waits there, and the toolkit's documentation asks
  for it there.
- One drag a press (`ui.Drag_Out`): the press that started one starts no other until it is let go.
- Headless, `ui.Drag_Out` records the paths in `app.drag_out.recorded` instead of starting a system drag: the tests
  check what would have gone.
