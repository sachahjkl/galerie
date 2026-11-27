# A file dragged out

A picture's file goes to another program by a drag: an editor, a chat, a file manager, a mail.

- From a cell of the strip (or a card of the grid): a press and a move past the system's threshold
  (`platform.drag_threshold`) start the system's drag with the file. The strip's cells have nothing else to drag.
- From the picture, with Ctrl held: a plain drag pans the picture (the viewer's gesture at any zoom past fit). While
  Ctrl is down, a box over the picture takes the press, so the drag is the file's. The modifier is read from the last
  build's state: the box is there before the press.
- `platform.drag_start` holds the interface's thread until the drop: the system's own loop runs, as for the toolkit's
  file tree. It is the one call that waits there, and the toolkit's documentation asks for it there.
- One drag a press (`Drag_Out`): the press that started one starts no other until it is let go.
- Headless, the drag is noted in `App.dragged`, never started: the tests check what would have gone.
