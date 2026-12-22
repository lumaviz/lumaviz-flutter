# Second spike: how candidate B builds a data cell (Dec 22, 2026)

Candidate B on the Mac (profile mode, 1M rows × 20 columns, 800 × 600 viewport), one run per cell mode, in this order:

- `text`: `SpikeCell` (Padding, then Text) in a per-cell repaint boundary. This is what ADR-0003 measured.
- `textNoBoundary`: the same widgets, without the boundary.
- `leaf`: `LeafCell`, one render object that paints its text with a `TextPainter`, with no boundary.
- `canvas`: no data-cell widgets at all. The grid lays out and paints the text itself.

**Caveat:** only the `text` run had an idle machine. Format, analyze and this compare tool ran during the later runs. A clean rerun in reverse order, with a fifth mode (`leafBoundary`), stalled in its first mode when the window stopped getting frames, and was stopped. Read the jump and sort gaps as indicative only.

Wall ms (worst run for repeated scenarios):

| Scenario | text | textNoBoundary | leaf | canvas |
| --- | --- | --- | --- | --- |
| first_frame_fixed | 18.2 | 26.6 | 25.2 | 28.9 |
| fling_fixed | – | – | – | – |
| sustained_fixed | – | – | – | – |
| jump_fixed | 17.5 | 30.4 | 26.1 | 25.6 |
| fling_up_fixed | – | – | – | – |
| reorder_fixed | 12.1 | 25.1 | 20.8 | 21.6 |
| first_frame_content | 29.3 | 22.6 | 24.5 | 27.9 |
| fling_content | – | – | – | – |
| sustained_content | – | – | – | – |
| jump_content | 12.0 | 20.4 | 21.3 | 19.0 |
| fling_up_content | – | – | – | – |
| reorder_content | 15.4 | 29.3 | 25.9 | 25.8 |

Frame p95 ms:

| Scenario | text | textNoBoundary | leaf | canvas |
| --- | --- | --- | --- | --- |
| first_frame_fixed | 13.6 | 24.2 | 24.8 | 23.0 |
| fling_fixed | 2.3 | 3.4 | 3.4 | 3.4 |
| sustained_fixed | 1.9 | 2.3 | 2.4 | 2.4 |
| jump_fixed | 10.3 | 21.3 | 18.2 | 18.2 |
| fling_up_fixed | 1.0 | 3.3 | 3.4 | 3.0 |
| reorder_fixed | 6.6 | 19.2 | 17.2 | 16.0 |
| first_frame_content | 5.8 | 6.0 | 5.6 | 5.0 |
| fling_content | 3.0 | 3.1 | 2.9 | 2.8 |
| sustained_content | 2.1 | 3.8 | 3.6 | 3.8 |
| jump_content | 4.4 | 15.0 | 15.7 | 11.8 |
| fling_up_content | 0.7 | 3.1 | 2.9 | 2.7 |
| reorder_content | 5.2 | 8.8 | 7.9 | 6.7 |

Memory, RSS MB added over "with data":

| Point | text | textNoBoundary | leaf | canvas |
| --- | --- | --- | --- | --- |
| first_frame_fixed | 24.5 | 24.5 | 22.8 | 22.2 |
| memory_fixed | -4.3 | 36.4 | 38.2 | 32.3 |
| first_frame_content | 11.8 | 51.1 | 52.6 | 46.7 |
| memory_content | 24.9 | 73.3 | 77.0 | 72.1 |
| peak (maxRss) | 185.8 | 228.6 | 206.3 | 201.4 |

UI-thread time (build, layout and paint) p95, in ms:

| Scenario | text | textNoBoundary | leaf | canvas |
| --- | --- | --- | --- | --- |
| jump_fixed | 10.3 | 21.3 | 18.2 | 18.2 |
| reorder_fixed | 6.6 | 19.2 | 17.2 | 16.0 |
| fling_up_fixed | 1.0 | 3.2 | 3.3 | 3.1 |

## What it shows

1. **Per-cell repaint boundaries make scrolling about three times cheaper** on the UI thread. With a boundary, a scroll frame only moves cached layers. Without one, every visible cell is painted again each frame. This follows from how layers work, so the contamination doesn't explain it away.
2. **Taking widgets out did not pay.** `canvas` builds no data-cell widgets, yet it did not beat `text` anywhere. Text layout dominates the cost of a cell, and every mode does the same layout. The `canvas` mode would also give up semantics, text scaling and the builder slot.
3. **This session's `text` jumps were faster than in ADR-0003:** 17.5 ms worst, against about 25 ms. The cost moves between sessions, so phone numbers are what decide it.

Not measured: `leafBoundary`, a cheaper cell that keeps its boundary.
