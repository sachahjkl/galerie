# The details

- A view of the toolkit, home at the window's right (`home = .Panel`): the person floats it, docks it elsewhere, opens
  it in a window of its own; the views remember it. Open at the first start, then as the person left it.
- The docked details share the window background with the title and status bars. Floating details keep their own surface.
- It reads what the loader and the listing hold: no file. A picture not decoded yet shows its file's lines only.
- The modification date uses the wall-clock sample from Trame's time worker.
- The inspector leads with the histogram and capture facts when the file has them. General file facts follow.
  The pixel readout appears when the pointer is over a picture. The status bar shows it while the details are closed.
- The histogram: red, green and blue as translucent areas over the luma's grey one, the square root of each count, so
  that a sky's few levels do not flatten the rest. Its counts are made on the loader's thread with the decode.
- The place is said in degrees, as a map reads them. A map is on the roadmap.
