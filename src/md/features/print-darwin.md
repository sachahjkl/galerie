# Print ownership and shutdown on macOS

The interface captures Trame's panel owner generation for each Print command before it submits the request. The worker
passes that generation to Trame. A close retires the generation. If the close is cancelled, only a new command can
use the replacement generation. No request can look up a window to replace the one it was given.

The request owns its path, recipe and completion link. The worker and the interface release their shares independently.
The worker publishes its result before waking the interface. A worker that finishes after the host closes can release
its input without reading the application or its window.

After the final close decision, close each State's post queue and invalidate its native panel owner. A closed queue
releases blocked publishers. Join the direct producers while AppKit still services native completions. The worker
then borrows each closed State and discards its replies, so their loss callbacks run without touching a live frame.
Application replies carry their own loss callbacks because the queue can retain them after their workers stop.

On the interface thread, detach picker persistence before closing each host. Finish the detached storage writes
on a shutdown worker before closing the preferences writer and releasing the program's profile lock. A detached
view uses the same queue and picker sequence for its own host. It does not stop the application's workers or
retire the main window's print owner. If a worker cannot start, keep the resources its work still needs.

PrintCore can stall in a spool call even after the panel owner is invalidated. The final close shares one deadline
across the print join, native teardown and storage flush while AppKit processes completions. A refusal leaves the
worker's inputs with the app. If an admitted worker exceeds the deadline, Trame exits the process with code 124
before the interface can free anything that worker still uses.
