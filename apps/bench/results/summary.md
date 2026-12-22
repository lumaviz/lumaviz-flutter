# Chart baseline (Dec 22, 2026)

The numbers `lumaviz_charts` must beat. These are Mac runs only, in profile mode: an 800 × 600 window at 2x, one fresh process per candidate, the machine idle, and each scenario capped at 20 s (none hit the cap). Phone runs are owed, with the grid's, before 0.1.0.

- `columns` and `mapped` are prototypes of the planned technique (min-max decimation per pixel column; see `lib/src/decimate.dart`), not Lumaviz code. `columns` reads `Float64List`s. `mapped` reads a `List<Sample>` in place through `x` and `y` mapper functions, as RFC-0001 proposes.
- `naive` builds one `Path` through every point, every frame.
- `fl_chart` is fl\_chart 1.3.2's `LineChart`, with touch, titles, grid and animation off.

Scenarios, each 120 frames: `pan` moves a window of 10% of the data across it; `zoom` goes from all of the data to 0.1%; `full_redraw` keeps every point visible and forces a repaint each frame (60 frames).

## mac-1m: 1000000 points, viewport [800.0, 600.0] @2.0x, macos Version 27.2.1 (Build 26B131)

Frame time p95, ms (the larger of UI and raster thread):

| Scenario | columns | mapped | naive | fl_chart |
| --- | --- | --- | --- | --- |
| pan | 3.0 | 3.0 | 31.7 | 95.8 |
| zoom | 3.2 | 2.8 | 38.1 | 104.9 |
| full_redraw | 2.9 | 3.0 | 32.0 | 96.3 |

UI thread / raster thread p95, ms:

| Scenario | columns | mapped | naive | fl_chart |
| --- | --- | --- | --- | --- |
| pan | 0.6 / 3.0 | 0.6 / 3.0 | 14.4 / 31.7 | 65.7 / 95.8 |
| zoom | 2.0 / 3.2 | 2.0 / 2.8 | 14.5 / 38.1 | 65.4 / 104.9 |
| full_redraw | 2.9 / 2.9 | 3.0 / 2.9 | 15.2 / 32.0 | 65.6 / 96.3 |

First paint and memory:

| | columns | mapped | naive | fl_chart |
| --- | --- | --- | --- | --- |
| First paint, vsync to raster end (ms) | 52.5 | 16.0 | 105.6 | 203.6 |
| Converting the series for the chart (ms) | 0.0 | 29.0 | 0.0 | 35.4 |
| RSS added by converting (MB) | 0.0 | 55.0 | 0.1 | 72.0 |
| RSS added by the end (MB) | 41.6 | 81.9 | 4066.9 | 540.7 |
| Peak RSS (MB) | 165.4 | 206.3 | 4245.4 | 867.2 |

## mac-100k: 100000 points, viewport [800.0, 600.0] @2.0x, macos Version 27.2.1 (Build 26B131)

Frame time p95, ms (the larger of UI and raster thread):

| Scenario | columns | mapped | naive | fl_chart |
| --- | --- | --- | --- | --- |
| pan | 3.2 | 3.1 | 4.0 | 12.3 |
| zoom | 3.0 | 3.0 | 4.0 | 15.9 |
| full_redraw | 3.5 | 3.0 | 4.7 | 12.8 |

UI thread / raster thread p95, ms:

| Scenario | columns | mapped | naive | fl_chart |
| --- | --- | --- | --- | --- |
| pan | 0.2 / 3.2 | 0.2 / 3.1 | 1.9 / 4.0 | 6.8 / 12.3 |
| zoom | 0.4 / 3.0 | 0.5 / 3.0 | 1.9 / 4.0 | 6.8 / 15.9 |
| full_redraw | 0.6 / 3.5 | 0.6 / 3.0 | 2.2 / 4.7 | 8.1 / 12.8 |

First paint and memory:

| | columns | mapped | naive | fl_chart |
| --- | --- | --- | --- | --- |
| First paint, vsync to raster end (ms) | 14.4 | 13.9 | 14.2 | 43.3 |
| Converting the series for the chart (ms) | 0.0 | 1.0 | 0.0 | 2.1 |
| RSS added by converting (MB) | 0.0 | 4.1 | 0.0 | 8.7 |
| RSS added by the end (MB) | 32.1 | 40.2 | 548.3 | 87.3 |
| Peak RSS (MB) | 142.9 | 149.4 | 662.5 | 230.0 |

**First paint, `columns` at 1M points:** the first run measured 52.5 ms, of which 44 ms was raster. A repeat run (`mac-1m-repeat-columns.jsonl`) measured 17.0 ms: 5.1 ms on the UI thread and 11.7 ms raster. The first run came right after a fresh build, and with `mapped` run first at 100k nothing like it showed, so treat 52.5 ms as a one-off.

## What it shows

1. **Reading the app's objects in place costs nothing measurable.** With all 1M points visible, `mapped` spends 3.0 ms a frame on the UI thread, against 2.9 ms for `columns` (3.3 ms on the repeat). That answers RFC-0001's first open question on the Mac: mapped series need no cached copy. The bench's mappers are plain field reads; a mapper that parses or computes costs what the app makes it cost.
2. **The planned technique meets the 1M-point gate on the Mac:** about 3 ms p95 for pan, zoom and full redraw, against a gate of 8 ms. Most of those 3 ms is raster time, which barely changes between scenarios. On the UI thread, a full redraw of 1M points takes about 3 ms; phones are several times slower, so a per-pixel summary that both forms can share may still be needed there.
3. **The baselines to beat, at 1M points:**
   - `naive`: 32 to 38 ms frames. It also added about 4 GB of RSS, because the engine tessellates a 1M-segment path.
   - `fl_chart`: 96 to 105 ms frames, about 66 ms of them on the UI thread. It added 541 MB of RSS, including 72 MB for one `FlSpot` per point. First paint took 204 ms.
4. **At 100k points** every candidate except fl\_chart (12 to 16 ms) stays under 8 ms. First paint was 14 ms for the prototypes and 43 ms for fl\_chart; the gate is 150 ms.

## The real chart (Dec 22, 2026)

`lumaviz` is `LvCartesianChart` from `lumaviz_charts` with a line series over the bench's `Float64List` columns, with the default axes, tick labels and grid lines on. Each pan or zoom frame moves the x-axis range, so every frame also redoes layout, ticks and labels. It ran right after a fresh `columns` run on the same idle Mac (`mac-1m-chart-*`, `mac-1m-chart-repeat-*`, `mac-100k-chart-*`).

Frame time p95, ms, and (UI / raster):

| Scenario | lumaviz 1M | lumaviz 1M, repeat | columns 1M | lumaviz 100k |
| --- | --- | --- | --- | --- |
| pan | 2.3 (2.3 / 1.3) | 2.3 (2.3 / 1.4) | 2.9 (0.6 / 2.9) | 1.7 |
| zoom | 3.2 (3.2 / 1.2) | 3.1 (3.1 / 1.2) | 2.7 (2.3 / 2.7) | 1.9 |
| full\_redraw | 5.3 (5.3 / 0.5) | 4.6 (4.6 / 0.5) | 3.4 (3.4 / 3.1) | 2.5 |
| First paint (ms) | 24.4 | 21.5 | 14.9 | 16.6 |
| Peak RSS (MB) | 153.2 | 153.1 | 158.4 | 139.4 |

- **Within the gate:** at most 5.3 ms p95 at 1M points, against 8 ms. Phones are still to be measured.
- **Raster is cheaper than the prototype.** The chart draws one `Path` per series, which rasters in about 1.3 ms against 2.9 ms for the prototype's `drawRawPoints` polygon, and joins thick or translucent lines properly. The UI thread pays for that path and for the axes: building the path, laying out ticks and labels.
- **First paint** includes the first text layout. An earlier build read every point for bounds even with both axis ranges given and took 73 ms; it now reads bounds only for an axis that follows the data, and once per data object.

## Series types (Dec 22, 2026)

The same chart with one series of each type over the 1M bench points (`mac-1m-series-*`): `lumaviz_bar` and `lumaviz_area` take the data's lowest y as their baseline, and `lumaviz_scatter` (2 px markers) reads the data marked `sortedByX: false`, so every frame scans all 1M points.

| p95 frame, ms | line | bar | area | scatter |
| --- | --- | --- | --- | --- |
| pan | 2.2 | 1.6 | 2.3 | 4.0 |
| zoom | 3.5 | 3.3 | 3.3 | 4.8 |
| full\_redraw | 5.1 | 4.7 | 5.1 | 5.5 |
| First paint (ms) | 26.1 | 24.6 | 68.0 | 26.7 |

- **All four are inside the 8 ms gate on the Mac.** Unsorted scatter costs the most on the UI thread, since it reads every point each frame. Sorted scatter data reads only the visible range.
- **Bars first stalled.** The first version drew bars as one filled path of rectangles, and where projection left up to four overlapping rectangles per pixel column, the raster thread stalled: the zoom scenario delivered 83 of 120 frames in 20 s and full redraw delivered none. Bars are now line segments with butt caps in one `drawRawPoints` call, merged to one per pixel column, and every frame arrives.
- **Area first paint** was 68 ms in its one run, against about 25 ms for the others. That is inside the 150 ms gate but not yet explained; a repeat run and a phone run should tell whether it is a one-off like the first `columns` run.

## Axes (Dec 22, 2026)

`lumaviz_time` is the line chart with an `LvDateTimeAxis`, reading the bench's x values as milliseconds since the epoch (`mac-1m-series-lumaviz_time.jsonl`). Each pan or zoom frame computes calendar ticks, formats their labels and thins any that overlap. p95 frame: pan 2.3 ms, zoom 3.5 ms, full redraw 4.8 ms, first paint 21.0 ms. That is the same as the numeric axis (2.2, 3.5 and 5.1 ms).


## Zoom and pan (Dec 23, 2026)

`lumaviz_zoom` moves the line chart through an `LvChartController`, as zoom and pan gestures do: the widget is built once and each frame only sets the controller's x range, while `lumaviz` rebuilds the chart with new axis limits (`mac-1m-zoom-*`, run side by side).

| p95 frame, ms | lumaviz (rebuild) | lumaviz\_zoom (controller) |
| --- | --- | --- |
| pan | 2.4 | 2.3 |
| zoom | 3.4 | 3.3 |
| full\_redraw | 4.9 | 4.8 |
| First paint (ms) | 23.5 | 25.9 |

- **The controller costs nothing extra.** Both paths re-lay out the same render object; the controller only skips the widget rebuild.
- **First paint** is about 2 ms higher because the x-axis follows the data, so the first layout reads every point once for the axis's full range, which zooming out returns to. Later frames reuse those bounds.

## Trackball and tooltip (Dec 23, 2026)

A new `hover` scenario sends one mouse hover event per frame through `GestureBinding`, sweeping across the middle of the window, so each frame includes hit testing, the lookup, and the layer above the chart (`mac-1m-hover-*`). `lumaviz_zoom` now has a trackball over its 1M sorted points, and `lumaviz_scatter` a tooltip over its 1M unsorted points. `lumaviz` has neither, as a baseline.

| p95, ms | lumaviz (none) | lumaviz\_zoom (trackball) | lumaviz\_scatter (tooltip) |
| --- | --- | --- | --- |
| hover, UI / raster | 0.4 / 1.9 | 1.3 / 1.6 | 3.1 / 0.9 |
| pan | 2.4 | 2.4 | 4.2 |
| zoom | 3.5 | 3.2 | 4.8 |
| full\_redraw | 4.8 | 4.9 | 5.9 |

- **The series is not repainted on hover.** The trackball's raster time matches the baseline's; its UI cost is the binary search in each series, plus rebuilding the box.
- **Unsorted data is scanned** on every move, about 3 ms at 1M points. Sorted data reads only the points near the pointer.
- **Code elsewhere in the app changed the scatter loop's speed.** With a tooltip anywhere in the program, the AOT compiler built the scatter projector's per-point `xAt` and `yAt` calls less tightly: full redraw went from 5.3 to 6.3 ms, even for a chart without a tooltip (checked by moving the tooltip to another candidate). The projector and the tooltip's scan now read `LvXYColumns`' typed lists directly, bringing full redraw back to 5.9 ms. A first attempt that put the loop body in a closure boxed its counter and took full redraw to 10.7 ms; the loops are written out instead.
