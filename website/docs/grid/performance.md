---
title: Flutter data grid performance at a million rows
description: Benchmarks of the Lumaviz Flutter data grid with 1,000,000 rows × 20 columns. Frame times for flings, jumps and sideways scrolling, sort times off the UI isolate, and how to keep your own grid fast.
image: images/grid.png
---

# Performance

The grid's release gates are performance budgets, measured with 1,000,000 rows × 20 columns: an id, pinned; a name; and 18 numbers, every cell computed from the row index, so nothing is stored per row or cell.

## Benchmarks

| Scenario | Gate | Mac (M4 Pro) | Pixel 7 Pro |
| --- | --- | --- | --- |
| Fling, 160 px a frame | p95 frame under 8 ms | 2.1 ms | 6.2 ms |
| Jump through every row | (no gate) | 6.1 ms p95 | 15.1 ms p95 |
| Across every column and back | (no gate) | 1.6–2.6 ms p95 | 11.7–12.8 ms p95 |
| The same, right to left | (no gate) | 1.6–2.0 ms p95 | 11.7–13.8 ms p95 |
| Sort 100,000 rows, numbers | Under 100 ms, off the UI isolate | 11 ms | 44 ms |
| Sort 100,000 rows, text | Under 100 ms, off the UI isolate | 28 ms | **142 ms**, a known miss |
| Sort 1M rows, numbers | (no gate) | 45 ms; longest gap between frames 8.3 ms | 281 ms; 16.7 ms |
| Sort 1M rows, text | (no gate) | 244 ms; longest gap between frames 8.3 ms | 755 ms; 25 ms |
| Content-sized rows, fling | p95 frame under 8 ms | 3.0 ms | **9.5 ms**, a known miss |

8.3 ms is a whole frame at 120 Hz. A jump lands every frame on rows never shown before, harder than any fling. Sort times run from the call to `sortBy` to the frame that shows the new first row; the longest gap between frames meanwhile says whether scrolling would have stuttered, and 8.3 ms means no frame was missed.

The Pixel 7 Pro, a 2022 flagship at 120 Hz, misses two gates: 100,000 rows of text sort in 142 ms, with all sorting off the UI isolate, and a fling over content-sized rows has a p95 of 9.5 ms. About half of that text sort is spent waiting for the background isolates, which run the same merge about twice as slowly as the UI thread would. The rest is reading the values and drawing the result. The other reference phones are measured against the same gates before a release; every run is in the [benchmark results](https://github.com/lumaviz/lumaviz-flutter/blob/main/apps/bench/results/summary.md).

## How it's measured

A benchmark app, `apps/bench` in the repository, runs the scenarios in profile mode, in a fresh process for each grid setup, in an 800 × 600 window on the Mac and full screen on the phone, and records UI and raster thread times for every frame. Before each scenario it keeps the UI thread busy for 300 ms, as a touch raises a phone's clocks. Every result is in the [benchmark results](https://github.com/lumaviz/lumaviz-flutter/blob/main/apps/bench/results/summary.md).

## Why it's fast

- **Only cells on screen are built.** The grid has its own viewport on Flutter's `TwoDimensionalViewport`, which builds and lays out only the cells in view, plus a small margin. A new sort, filter or grouping lays out the cells in view first, and the margin a frame later.
- **Two render objects a cell.** A text cell pads, aligns and draws one paragraph, with the grid's text styles worked out once a build. Under a `SelectionArea` it is a `Text`, so its text can be selected.
- **No object per row or cell.** Your list is read in place. A sort, a filter or a grouping is an `Int32List` of row indices, and the selection one bit per row.
- **Work off the UI isolate.** Numbers sort with a radix sort on 64-bit keys in a background isolate. Text over 5,000 rows sorts in runs of a quarter of the column, each in its own background isolate as soon as it is read, its keys packed into integers, and one more isolate merges them. Searches over 5,000 rows match in a background isolate too.
- **Slices after each frame.** Reading a million values for a sort, a filter, a grouping or a CSV export is split into slices, one after each frame, each as long as the frame leaves free (2 to 10 ms), so the grid keeps scrolling while it works.
- **Logarithmic row lookups.** Content-sized rows keep their heights per data row, with a Fenwick tree over the order shown, so finding the row at a scroll offset is O(log n).

## Keeping your grid fast

- Use `LvDataGrid.indexed` over typed lists when you have millions of rows, so there's no object per row to allocate or collect.
- Keep `value` and `cellValue` cheap: they run for every cell that comes into view, and for every row in a sort or filter.
- A `cellBuilder` runs for every cell that comes into view, too: keep its widgets light, and use the default text cell where it's enough.
- With content-sized rows, set `sizesRow: false` on columns that never wrap, so their cells aren't built while out of view.
- A `compare` or an `LvGridFilter.where` runs on the UI isolate. Over many rows, prefer the built-in sorts and filters, which work in slices and isolates.
- On the web there are no background isolates: a text sort over a million rows pauses the page for a moment. Sort on a server, or keep web grids smaller.
