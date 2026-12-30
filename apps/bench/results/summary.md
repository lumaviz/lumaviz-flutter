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

## Pixel 7 Pro (Dec 23, 2026)

The first phone runs: a Google Pixel 7 Pro, a 2022 flagship (Tensor G2), on Android 17 (build CP3A.261005.002.A1). Its screen is 1080 × 2340 at 420 dpi (about 411 × 891 logical pixels) and runs at 120 Hz, so the frame budget here is **8.3 ms**. This is not one of the plan's mid-range or low-end reference phones; those runs are still owed, and they will be slower.

- **Setup:** profile-mode APKs from `main` at 8d3c507, one per candidate and point count, installed and launched with `adb`. One fresh process each. Screen kept on, on mains power, thermal status 0 (no throttling) before and after every run. Each scenario capped at 20 s.
- **Two runs of each lumaviz candidate:** `pixel7pro-<size>-<candidate>.jsonl` and `pixel7pro-<size>-repeat-<candidate>.jsonl`. Each scenario is only about one second of frames at 120 Hz, so CPU frequency changes show up: the two runs differ by up to 3.4 ms at p95 at 1M points. The tables show **the worse of the two runs**.
- **Baselines** (`columns`, `mapped`, `fl_chart`, and `naive` at 100k only) ran once. `naive` was left out at 1M: it needed 4 GB on the Mac.
- **Viewport:** the bench's `meta` line reports 0 × 0 at 1.0x on Android, because it is written before the first frame. The real size is the one above.

Frame time p95 at 1M points, ms, the larger of UI and raster thread, then (UI / raster). **Bold** is over 8.3 ms.

| Candidate | pan | zoom | full\_redraw | hover | other | First paint 1M (ms) | First paint 100k (ms) | Peak RSS 1M (MB) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `lumaviz` | **9.3** (9.3 / 3.3) | **9.0** (9.0 / 3.2) | **12.2** (12.2 / 3.2) | 3.6 (1.1 / 3.6) | — | 36.1 | 45.0 | 279 |
| `lumaviz_zoom` | **9.6** (9.6 / 3.6) | **8.8** (8.8 / 3.3) | **13.8** (13.8 / 3.2) | 4.6 (3.7 / 4.6) | — | 75.8 | 33.0 | 281 |
| `lumaviz_bar` | 7.6 (7.6 / 5.3) | **9.5** (9.5 / 5.2) | **15.4** (15.4 / 6.4) | 6.3 (1.0 / 6.3) | — | 91.1 | 48.5 | 281 |
| `lumaviz_area` | **8.6** (8.6 / 4.1) | **8.9** (8.9 / 4.1) | **16.5** (16.5 / 6.5) | 5.4 (1.2 / 5.4) | — | 84.4 | 45.2 | 283 |
| `lumaviz_time` | 8.1 (8.1 / 3.2) | **9.4** (9.4 / 3.4) | **14.9** (14.9 / 3.1) | 3.6 (1.1 / 3.6) | — | 35.5 | 32.8 | 279 |
| `lumaviz_scatter` | **11.9** (11.9 / 3.6) | **11.4** (11.4 / 3.5) | **16.2** (16.2 / 4.6) | **18.7** (18.7 / 5.2) | — | 85.1 | 45.2 | 317 |
| `lumaviz_stream` | — | — | — | 5.7 (1.3 / 5.7) | stream: 5.5 (5.3 / 5.4) | 51.4 | 46.2 | 298 |
| `lumaviz_sparkline` | 8.2 (8.2 / 3.0) | **17.8** (17.8 / 3.1) | **36.5** (36.5 / 3.1) | 3.4 (1.3 / 3.4) | — | 121.1 | 26.7 | 271 |
| `lumaviz_sparklines` | — | — | — | 7.8 (0.8 / 7.8) | scroll: **12.0** (7.8 / 12.0)<br>refresh: **12.7** (11.2 / 10.9) | 112.7 | 84.4 | 311 |

At 100k points, frame time p95, ms:

| Candidate | pan | zoom | full\_redraw | hover | other |
| --- | --- | --- | --- | --- | --- |
| `lumaviz` | 5.0 | 7.5 | **11.9** | 3.8 | — |
| `lumaviz_zoom` | 4.8 | 7.5 | **10.7** | 4.6 | — |
| `lumaviz_bar` | 5.9 | **9.7** | **12.2** | 5.5 | — |
| `lumaviz_area` | 6.8 | 8.2 | **11.5** | 5.5 | — |
| `lumaviz_time` | 4.9 | **9.3** | **15.2** | 3.6 | — |
| `lumaviz_scatter` | **10.2** | 7.2 | **13.3** | **9.3** | — |
| `lumaviz_stream` | — | — | — | 6.8 | stream: 5.7 |
| `lumaviz_sparkline` | 4.4 | 8.2 | **25.7** | 3.4 | — |
| `lumaviz_sparklines` | — | — | — | 6.8 | scroll: **8.6**, refresh: **9.9** |

Baselines, one run each:

| Candidate | pan | zoom | full\_redraw | hover | First paint (ms) | Peak RSS (MB) |
| --- | --- | --- | --- | --- | --- | --- |
| `columns` 1M | **8.5** (8.5 / 6.9) | **8.8** (7.9 / 8.4) | 8.2 (8.2 / 7.9) | 8.2 (0.7 / 8.2) | 40.2 | 278 |
| `mapped` 1M | **9.3** (7.4 / 9.3) | **8.7** (7.1 / 8.5) | **9.7** (9.7 / 8.1) | 6.4 (0.8 / 6.4) | 68.7 | 327 |
| `fl_chart` 1M | **340.6** (303.6 / 340.6), capped | **372.0** (363.9 / 362.3), capped | **358.7** (335.1 / 358.7), capped | **375.2** (0.7 / 375.2), capped | 710.9 | 1231 |
| `columns` 100k | 7.9 (2.2 / 7.9) | 8.3 (7.7 / 8.1) | **11.7** (11.7 / 11.0) | 7.0 (0.7 / 7.0) | 17.7 | 263 |
| `mapped` 100k | 6.6 (2.3 / 6.6) | 7.5 (5.0 / 7.4) | **12.8** (11.2 / 10.5) | 7.0 (0.8 / 7.0) | 21.7 | 269 |
| `fl_chart` 100k | **48.4** (41.4 / 47.2) | **51.8** (41.5 / 51.8) | **49.1** (41.1 / 49.1) | **44.8** (0.7 / 44.8) | 229.2 | 424 |
| `naive` 100k | **11.4** (11.2 / 10.8) | **11.3** (8.8 / 11.1) | **13.5** (13.5 / 12.0) | **8.8** (0.7 / 8.8) | 51.1 | 717 |

`fl_chart` at 1M hit the 20 s cap in every scenario, delivering 56 to 60 of 120 frames.

### What it shows

1. **First paint is inside the gate everywhere.** At 100k points the slowest is 84 ms (`lumaviz_sparklines`, 500 rows), against 150 ms. At 1M the slowest is 121 ms (one `LvSparkline` over 1M values). `lumaviz_zoom`'s 75.8 ms at 1M is its repeat run; the first run took 34.1 ms.
2. **Over 8.3 ms at 1M points:**
   - **`full_redraw` (all 1M points visible every frame) is over for every chart:** 12.2 to 16.5 ms, almost all on the UI thread. Raster stays at 3 to 6.5 ms. The Mac took about 5 ms, so the phone's UI thread is about 2.5 to 3 times slower. Point 2 of "What it shows" above expected this: a per-pixel summary that is kept between frames, rather than rebuilt from every point each frame, is the likely fix.
   - **`zoom` is just over for every chart:** 8.8 to 11.4 ms, also on the UI thread. Pan is at or just over (7.6 to 11.9 ms); between the two runs it moves by up to 3 ms (`lumaviz_zoom`: 9.6 and 6.5 ms).
   - **Unsorted scatter is over in every scenario:** 11.4 to 18.7 ms, because each frame scans all 1M points, and so does each hover.
   - **`lumaviz_sparkline` over 1M values:** zoom 17.8 ms and full redraw 36.5 ms. The bench passes a new view of the values each frame, so the sparkline reads every visible value again; it reads its points once per data object by design, and it isn't meant for a million values.
   - **`lumaviz_sparklines`:** scrolling the 500-row list takes 12.0 ms, mostly raster. Refreshing every row takes 12.7 ms.
3. **Inside the budget at 1M points:** the live stream (5.5 ms with 5 series of 200k points, and 5.7 ms for hover over them), hover on sorted data (3.4 to 7.8 ms), and pan for bars, the time axis and the sparkline (7.6 to 8.2 ms).
4. **Against the baselines:**
   - **`fl_chart` is 25 to 40 times slower** at 1M points: 341 to 375 ms frames, 711 ms first paint, 1.2 GB peak RSS.
   - **The `columns` prototype** (no axes or labels) stays near 8.5 ms at 1M in every scenario. Its frames are raster-bound (6.9 to 8.4 ms raster), while the chart rasters in about 3 ms and spends its time on the UI thread.
   - **At 100k points**, the chart's full redraw (10.7 to 15.2 ms) is close to the prototypes' (11.7 and 12.8 ms) and `naive`'s (13.5 ms).

## Min-max block summary (Dec 23, 2026)

Min-max decimation read every visible point each frame. For large sorted `LvXYColumns` the chart now keeps a summary per data object and revision: for each block of 32 points (and of 1024), the first lowest and highest y and where they are, plus the block's first x. A pixel column reads its edge points one by one and whole blocks from the summary. The projected points are the same (a randomized test compares them over random data, ranges, widths and NaN gaps). The summary takes about 1 MB at 1M points.

Phone runs: the Pixel 7 Pro above, in portrait (411 × 891), profile APKs of `main` at 9651c8b and of this change, run one after the other in alternating order. The bench takes a new `STEPS` define: at 600 steps each scenario lasts about 5 s at 120 Hz, against about 1 s at the default 120, which is short enough for clock changes to move p95 by 3 ms. Screen kept on and rotation locked to portrait for the runs; both settings were put back. Thermal status 0 throughout. The runs are in `pixel7pro-summary/` (`main-*` and `summary-*`).

Frame p95 on the phone, ms, the range over the runs. **Bold** is over 8 ms.

| Candidate | Build | Runs | pan | zoom | full\_redraw | First paint |
| --- | --- | --- | --- | --- | --- | --- |
| **1M, 600 steps** | | | | | | |
| `lumaviz` | main | 3 | 5.5 to 6.4 | 5.7 to 6.0 | 6.9 to 7.3 | 65 to 86 |
| `lumaviz` | summary | 3 | 5.2 to 5.3 | 5.2 to 5.3 | 5.6 to 5.9 | 58 to 62 |
| `lumaviz_zoom` | main | 3 | 5.9 to 6.4 | 5.8 to 5.9 | 6.6 to 6.8 | 49 to 103 |
| `lumaviz_zoom` | summary | 3 | 5.1 | 5.1 to 5.4 | 5.3 to 5.9 | 56 to 66 |
| `lumaviz_bar` | main | 1 | 6.6 | 5.9 | 6.6 | 51 |
| `lumaviz_bar` | summary | 1 | 5.4 | 5.5 | 5.5 | 98 |
| `lumaviz_area` | main | 1 | 5.2 | 6.0 | 7.0 | 62 |
| `lumaviz_area` | summary | 1 | 5.3 | 5.7 | 5.8 | 45 |
| `lumaviz_time` | main | 1 | 5.4 | 5.6 | 6.8 | 68 |
| `lumaviz_time` | summary | 1 | 5.0 | 5.3 | 5.5 | 57 |
| **1M, 120 steps** | | | | | | |
| `lumaviz` | main | 2 | 6.8 to **8.8** | **8.8** | **10.3 to 12.0** | 63 to 79 |
| `lumaviz` | summary | 2 | 5.3 to 5.5 | 6.6 to 7.3 | 6.6 to 7.3 | 46 to 57 |
| `lumaviz_zoom` | main | 2 | 7.1 to **9.6** | 7.2 to **9.7** | **14.2** | 86 to 88 |
| `lumaviz_zoom` | summary | 2 | 5.1 to 5.5 | 6.0 to 6.4 | 6.7 to 7.8 | 46 to 75 |
| **100k, 120 steps** | | | | | | |
| `lumaviz` | main | 1 | 5.3 | **9.6** | **10.9** | 36 |
| `lumaviz` | summary | 1 | 5.2 | 5.5 | 6.2 | 54 |
| `lumaviz_zoom` | main | 1 | 4.7 | **8.6** | **10.1** | 38 |
| `lumaviz_zoom` | summary | 1 | 4.7 | 6.0 | 5.1 | 41 |

The projection alone on the phone, 1M points over 360 pixel columns, µs. Back to back, the caches stay warm and the clocks go up. Once a frame (600 frames, nothing else running) is closer to a chart: between frames the caches go cold and the clocks drop.

| Window | Reading every point | Indices only (first version) | This change |
| --- | --- | --- | --- |
| all points, back to back, p50 | 4,840 | 172 | 290 |
| all points, once a frame, p50 / p95 | 6,000 / 6,200 | 3,900 / 7,300 | 2,100 / 2,800 |
| 10% window, back to back, p50 | 610 | 231 | 270 |
| 10% window, once a frame, p50 / p95 | 3,350 / 5,650 | 1,600 / 2,650 | 1,100 / 1,400 |

Mac (M4 Pro), frame p95, ms, the median of 4 interleaved rounds:

| Candidate | pan | zoom | full\_redraw | hover | First paint |
| --- | --- | --- | --- | --- | --- |
| `lumaviz` 1M | 2.48 → 2.08 | 3.08 → 1.97 | 4.46 → 2.07 | 1.66 → 1.58 | 23.6 → 22.6 |
| `lumaviz_zoom` 1M | 2.46 → 2.11 | 3.36 → 1.79 | 4.73 → 2.16 | 1.68 → 1.69 | 26.2 → 25.2 |
| `lumaviz_area` 1M | 2.54 → 2.29 | 3.12 → 2.03 | 4.87 → 2.18 | 1.87 → 1.80 | 22.3 → 23.4 |
| `lumaviz_bar` 1M | 2.18 → 2.38 | 2.99 → 2.92 | 4.15 → 2.25 | 3.17 → 3.17 | 26.4 → 27.4 |
| `lumaviz_time` 1M | 2.74 → 2.01 | 3.04 → 1.89 | 4.71 → 2.23 | 1.64 → 1.57 | 23.2 → 22.9 |
| `lumaviz` 100k | 1.79 → 1.80 | 1.65 → 1.58 | 2.76 → 2.04 | 1.64 → 1.64 | 18.3 → 16.3 |

### What it shows

1. **The 1M pan and zoom gate passes on the Pixel 7 Pro**, at both scenario lengths. At the default 120 steps `main` repeats the earlier result: pan up to 9.6 ms, zoom up to 9.7 ms. With the summary, pan is 5.1 to 5.5 ms and zoom 6.0 to 7.3 ms. At 600 steps, pan and zoom are 5.1 to 5.4 ms against 5.5 to 6.4 ms.
2. **Full redraw of all 1M points is inside the phone's budget too:** 6.6 to 7.8 ms at 120 steps, against 10.3 to 14.2 ms for `main`, and 5.3 to 5.9 ms at 600 steps, against 6.6 to 7.3 ms. On the Mac it halves, to about 2.1 ms.
3. **Short scenarios exaggerate the phone's frame times.** At 600 steps `main` already stays under 8 ms (5.5 to 7.3). A 120-step scenario lasts about a second, so frames from before the clocks rise probably weigh more in its p95 (the bench reports percentiles, not single frames). 600 steps gives a steadier p95.
4. **Why the summary keeps the ys and first xs:** a first version kept only the indices of each block's lowest and highest points (260 KB). It was 28 times faster back to back. Once a frame, though, every index sent a read into the 8 MB y column with cold caches, and so did the search for each column's end in x. Its p95 (7.3 ms) was worse than reading every point (6.2 ms), and on the phone it made full redraw slower: 8.3 to 10.4 ms, against 6.3 to 7.2. With the ys beside the indices and the first xs in their own list, a column reads short runs of memory, and the projection is 2 to 4 times faster once a frame.
5. **First paint stays in line.** The summary is built during the first paint, in about 4 ms for 1M points on the phone (timed in a warm loop). First paint ranged 46 to 98 ms at 1M, against 49 to 103 ms for `main`. It was 41 to 54 ms at 100k, against a 150 ms gate; one run each, and first paint varies by 2 times between runs.
6. **Bars on the Mac:** pan is 0.2 ms slower (2.18 to 2.38 ms, +9%). The UI thread is unchanged; the extra time is in raster, and the geometry is the same. Bar zoom is raster-bound, so it gains little there.
7. **In landscape (891 × 411):** the phone turned during one batch of runs, which had 2.2 times as many pixel columns. Pan and zoom stayed under 8 ms at 600 steps, 3.1 to 6.2 ms with the summary and 5.3 to 5.9 ms without, so there was no clear difference at p95. The area runs in that batch were raster-bound on both builds, at about 10 ms, so they don't compare. Those runs aren't in the tables.
8. **The scatter tooltip has not regressed since 7c836e7.** Hover UI p95 at 1M on the Mac, interleaved: 4.38 ms at 7c836e7 (4 runs), 4.20 ms on `main` (3 runs). The 3.1 ms in "Trackball and tooltip" came from an earlier session. On the phone, the tooltip still scans all 1M unsorted points on every move.
9. **Android viewport:** the bench's `meta` line now waits for the view's size, so it shows 411 × 891 at 2.625x, not 0 × 0.

## Grid (Dec 24, 2026)

The first run of `lumaviz_grid`, on the Mac only: `tool/run_bench.sh macos mac-1m-grid lumaviz_grid`, then `dart run tool/compare.dart mac-1m-grid`. `LvDataGrid.indexed` shows 1M rows × 20 columns (an id, pinned; a name; 18 numbers), every cell computed from the series and the row index, so nothing is stored per row or cell.

Scenarios, 120 frames each: `scroll` jumps through all the rows, top to bottom, so every frame shows only rows that are new, harder than any fling; `fling` moves 160 px a frame (9,600 px/s at 60 Hz); `scroll_x` goes across every column and back. The sorts tap nothing: they call `LvGridController.sortBy` from inside a frame while a frame is asked for on every vsync, and record the wall time until the frame that shows the new first row, and the longest gap between frames.

| Scenario | Gate | Mac (M4 Pro) |
| --- | --- | --- |
| 1M rows × 20 columns, fling | p95 under 8 ms | 2.7 ms |
| 1M rows, jump through every row | (no gate) | 8.2 ms p95, all of it UI thread |
| 1M rows, across every column | (no gate) | 5.2 ms p95 |
| Sort 100,000 rows, numbers | under 100 ms, off the UI isolate | 33 ms; longest gap one vsync (8.3 ms) |
| Sort 100,000 rows, text | under 100 ms, off the UI isolate | 80 ms; longest gap one vsync |
| Sort 1M rows, numbers | (no gate) | 83 ms; longest gap 25 ms |
| Sort 1M rows, text | (no gate) | 738 ms; longest gap 42 ms |
| First paint | (no gate) | 16–34 ms over three runs |

### Content-sized rows (Dec 26, 2026)

`lumaviz_grid_content` is the same grid with `LvGridRowSizing.content`: the name column is narrower and wraps to two lines where a name doesn't fit, and every column sizes rows, as they do by default, so all 20 cells of a row are built and measured even while scrolled sideways out of view. Same run, next to fixed rows:

| Scenario | Gate | Fixed rows | Content-sized rows |
| --- | --- | --- | --- |
| Fling, p95 | under 8 ms | 2.5 ms | 3.8 ms |
| Jump through every row, p95 | (no gate) | 8.4 ms | 15.9 ms |
| Across every column, p95 | (no gate) | 4.5 ms | 3.3 ms |
| Sort 100,000 rows, numbers / text | under 100 ms | 33 / 88 ms | 38 / 92 ms |
| RSS added by the end | (no gate) | 62 MB | 70 MB |

A fling keeps measuring only the few rows that come into view each frame, so it stays well inside the budget. A jump lands every frame on rows never laid out, and measures 20 cells for each: twice the cost of fixed rows, which only build the columns in view. Columns that never wrap can set `sizesRow: false` to skip that. Re-running the fixed grid after the change to its viewport showed no slowdown (fling 2.5 against 2.7 ms, jump 8.4 against 8.2 ms).

### What it shows

- Numbers sort with a radix sort on their 64-bit keys in a background isolate. It replaced a comparison sort, which took 65 ms at 100,000 rows and 304 ms at 1M (with a 50 ms gap at 1M, from reading the values in one go; they are now read in chunks of 32,768 between frames).
- Text sorts by comparison, without case. Up to 5,000 rows it runs on the UI isolate, so a small grid shows its order on the next frame. Above that it runs in a background isolate. An AOT microbenchmark on the same Mac found the copy to the isolate cheap: 0.3 ms of UI time for 50,000 strings and 5 ms for 1M, against 16 ms to sort 50,000 on the UI isolate (RFC-0001, open question 3).
- At 1M rows the UI thread still stalls once, for 25–42 ms, while the keys are built and sent. That's outside the gate, and worth a look before 0.1.0.
- Text at 100,000 rows (80 ms) leaves little room for a phone. The reference phones are measured before `lumaviz_grid` 0.1.0.

## Grid v1 finish (Dec 30, 2026)

### Frame-paced reads, Mac

Three alternating rounds of main (`6f60fd9`) and the branch that paces sort, filter, search and group by frames and adds right to left, from two worktrees, on AC: `mac-1m-v1fin-main-N` and `mac-1m-v1fin-N`. Medians, fixed rows; content-sized rows show the same pattern:

| 1M rows | Longest gap between frames, main → branch | Wall time, main → branch |
| --- | --- | --- |
| Sort, numbers | 25 → 8.3 ms | 88 → 88 ms |
| Sort, text | 58 → 8.3 ms | 746 → 755 ms |
| Filter, text | 50 → 8.3 ms | 146 → 171 ms |
| Search | 33 → 8.3 ms | 171 → 188 ms |
| Group, text | 27 → 16.7 ms | 993 → 984 ms |
| Group, few values | 8.3 → 8.3 ms | 47 → 56 ms |

- Reads that ran slice after slice with zero-delay yields, and held frames back, now leave every frame its time. Filter text and search take 17% and 10% longer for it: the same work spread over about 30 frames instead of 20. A grouping by a column of few values, and a 100,000-row number filter, take one frame more, as their read no longer fits in one slice.
- Group text still misses one vsync (16.7 ms) in every round.
- Scrolling, flings, resizing, paging and hover are unchanged. `scroll_x`'s p95 reads higher in two branch rounds (4.7 against 3.2–3.7 ms) with p50 lower and p99 equal: the bimodal tail seen before, where the 115th of 121 frames falls in the slow cluster.
- The CSV export, which kept the same pacer, read about 11% slower in every round, with identical frames and about 70 more slices for 1M rows. An A/B of its loop alone (`mac-1m-csvx-N`, its old local clock, against `mac-1m-csvb-N`, a `_Slices` object) gave 5150 against 5779 ms and 5662 against 6476 ms: the export looks at the clock on every row, and the object cost it. The export keeps its own clock in locals, as before.
- `scroll_rtl`, new and last in the run, goes across every column and back right to left: 3.5–4.7 ms p95 for fixed rows and 3.3 ms for content-sized rows, as left to right.

### Pixel 7 Pro

Three runs of the same branch, `pixel7pro-1m-v1fin-N`, built before the CSV export's clock went back to locals: 411 × 891 portrait at 2.625x, 120 Hz, Impeller on Vulkan, on AC, at 26–29 °C. Medians:

| Scenario | Gate | Fixed rows | Content-sized rows |
| --- | --- | --- | --- |
| Fling, p95 | under 8 ms | **11.1 ms** (9.1–11.4; p50 5.2) | **22.2 ms** |
| Jump through every row, p95 | (no gate) | 34.4 ms | 94.8 ms |
| Across every column, p95 | (no gate) | 17.2 ms | 10.4 ms |
| The same, right to left, p95 | (no gate) | 15.4 ms | 8.7 ms |
| Sort 100,000 rows, numbers | under 100 ms, off the UI isolate | **156 ms**; longest gap 33 ms | **214 ms**; 67 ms |
| Sort 100,000 rows, text | under 100 ms, off the UI isolate | **465 ms**; 33 ms | **466 ms**; 83 ms |
| Sort 1M rows, numbers / text | (no gate) | 513 ms / 2.3 s; gaps 67 / 75 ms | 549 ms / 2.4 s; 75 / 75 ms |
| Group 1M rows, text | (no gate) | 3.1 s; gap 150 ms | 3.1 s; 150 ms |
| CSV, 1M rows | (no gate) | 12.3 s; gap 8.6 ms | 12.5 s; 8.5 ms |
| First paint | (no gate) | 105 ms | 236 ms |

### What it shows

- **The grid misses two release gates on the phone:** a fling's p95 is 11.1 ms against 8 ms (9 of 121 frames over 8 ms), and sorting 100,000 rows takes 156 ms for numbers and 465 ms for text against 100 ms. `lumaviz_grid` 0.1.0 doesn't pass its gates on these numbers.
- Slices stay short on the phone (the CSV export's longest gap is 8.6 ms), but the steps that aren't sliced, such as handing the keys to the background isolate and taking the order back, take 4 to 10 times longer than on the Mac: gaps of 33 to 150 ms.
- Content-sized rows cost twice what fixed rows do in a fling, and a jump lands on rows never measured, at 95 ms p95.

## Grid on the phone (Dec 30, 2026)

Work on the Pixel 7 Pro's misses above, in four commits: the bench's warm-up, text cells drawn by two render objects, text sorts in runs across isolates, and a new order laid out in view first.

### The bench's warm-up

`FrameRecorder.record` now keeps the UI thread busy for 300 ms, without asking for a frame, after the 600 ms of quiet that `settle()` waits. A phone lowers its clocks soon after it goes idle and takes a few hundred milliseconds to raise them, so a scenario's first frames measured the idle clock. A real fling starts with a touch, which raises the clocks. Both sides of the paired runs below use the new bench, main's grid code with this branch's `apps/bench/lib` (`main.dart` and `src/timing.dart`). With the new bench and no change to the grid, main's Pixel numbers moved from the v1 finish runs above to these: fling p95 11.1 → 7.0 ms (frames over 8 ms: 9–10 of 121 → 3), 100,000-row sorts 156 → 91 ms for numbers and 465 → 317 ms for text. The branch's flings have 0–1 frames over 8 ms.

### Pixel 7 Pro, paired

Three alternating rounds of main (`529a0d2`, with the new bench) and the branch, `pixel7pro-1m-phoneperf-main-N` and `pixel7pro-1m-phoneperf-N`: 411 × 891 portrait at 2.625x, 120 Hz, Impeller on Vulkan, on AC, thermal status 0 before every run. Medians, main → branch:

| Scenario | Gate | Fixed rows | Content-sized rows |
| --- | --- | --- | --- |
| Fling, p95 | under 8 ms | 7.0 → **6.2 ms** (p99 13.1 → 7.7) | 19.5 → **9.5 ms** |
| Jump through every row, p95 | (no gate) | 33.6 → 15.1 ms | 90.1 → 58.4 ms |
| Across every column, p95 | (no gate) | 12.8 → 12.1 ms | 6.3 → 6.2 ms |
| The same, right to left, p95 | (no gate) | 14.7 → 12.6 ms | 6.2 → 5.9 ms |
| Page turn, p95 | (no gate) | 13.5 → 10.5 ms | 45.6 → 34.3 ms |
| Sort 100,000 rows, numbers | under 100 ms, off the UI isolate | 91 → **44 ms** | 95 → **74 ms** |
| Sort 100,000 rows, text | under 100 ms, off the UI isolate | 317 → **142 ms** | 288 → **183 ms** |
| Sort 1M rows, numbers / text | (no gate) | 345 → 281 ms / 2.14 → 0.76 s | 433 → 439 ms / 2.30 → 0.80 s |
| Group 1M rows, text | (no gate) | 2.94 → 1.54 s | 3.03 → 1.61 s |
| Filter text / search, 100,000 rows | (no gate) | 84 → 66 ms / 114 → 94 ms | 133 → 109 ms / 169 → 132 ms |
| CSV, 1M rows | (no gate) | 11.9 → 12.0 s | 12.1 → 12.1 s |
| First paint | (no gate) | 23 → 24 ms | 86 → 54 ms |

The longest gap between frames, per run, where the branch's median is higher:

| Scenario, fixed rows | Main | Branch |
| --- | --- | --- |
| Sort 100,000 rows, numbers | 8.4, 8.4, 8.4 ms | 8.4, 16.7, 25.0 ms |
| Sort 100,000 rows, text | 16.7, 8.4, 8.4 ms | 25.0, 16.7, 16.6 ms |
| Group 100,000 rows, text | 8.4, 16.7, 8.4 ms | 8.4, 16.7, 16.6 ms |
| Filter 1M rows, text | 16.7, 16.7, 41.7 ms | 41.7, 16.8, 33.3 ms |
| Search 1M rows | 16.6, 16.7, 25.0 ms | 25.0, 16.7, 50.0 ms |

### Mac, paired

The same three alternating rounds on the Mac, `mac-1m-phoneperf-main-N` and `mac-1m-phoneperf-N`, every run on AC. `mediaanalysisd` used about two cores throughout (load 3.2–4.4 in round 1 and main's second run). Two Android emulators, not part of this work, started before the branch's second run, so they overlapped it and both runs of round 3 (load 4.4–5.4). Medians, main → branch:

| Scenario | Fixed rows | Content-sized rows |
| --- | --- | --- |
| Fling, p95 | 2.2 → 2.1 ms | 3.0 → 3.0 ms |
| Jump through every row, p95 | 8.2 → 6.1 ms | 15.9 → 11.9 ms |
| Across every column, p95 | 2.1 → 2.3 ms | 1.1 → 1.4 ms |
| The same, right to left, p95 | 2.5 → 1.7 ms | 1.0 → 1.4 ms |
| Sort 100,000 rows, numbers / text | 14 → 11 ms / 63 → 28 ms | 26 → 16 ms / 76 → 31 ms |
| Sort 1M rows, numbers / text | 63 → 45 ms / 830 → 244 ms; longest gaps 8.3 → 8.3 / 16.7 → 8.3 ms | 88 → 53 ms / 874 → 244 ms |
| Group 1M rows, text | 1045 → 484 ms | 1370 → 513 ms |
| CSV, 1M rows | 5.64 → 5.90 s | 6.09 → 5.71 s |

The warm-up lowers the Mac's numbers too: main's fling p95 was 2.7 ms in the v1 finish runs. No longest gap grew on the Mac. Flagged over 10%, all frames under 2 ms: with content-sized rows, sideways scrolling (1.0–1.1 → 1.4–1.8 ms p95) and hover (0.6 → 1.2 ms p95); fixed rows' `scroll_x` p95 rose 10% (2.1 → 2.3 ms). Main's own rounds differ by up to 2.5x in raster time here. The branch's build p95 with content-sized rows sideways is 0.1–0.9 ms higher in rounds 2 and 3, the rounds the emulators overlapped. The Pixel shows none of it: content-sized rows sideways 6.3 → 6.2 ms, right to left 6.2 → 5.9 ms, with groups 6.1 → 6.0 ms, hover 5.3 → 5.2 ms.

### What it shows

- **On the Pixel, two of the four phone numbers meet their gates:** a fling over fixed rows has a p95 of 6.2 ms, and 100,000 numbers sort in 44 ms (74 ms with content-sized rows). **Two are known misses:** the 100,000-row text sort takes 142 ms (183 ms with content-sized rows) with all sorting off the UI isolate, and a fling over content-sized rows has a p95 of 9.5 ms.
- Where the text sort's time goes, in a marked run of 155 ms: 47 ms reading the values on the UI thread, which sends the first three runs to their isolates as they are read; 50 ms more until the runs are sorted; 21 ms for the merge in one more isolate; and 30 ms for the frame that shows the result, 26 ms of it layout. The same merge takes 9–12 ms on the UI thread. A merge on the UI thread, in one piece, brought the sort to 77–111 ms, but it holds the UI thread for longer than a 120 Hz frame, and the gate asks for the sort off the UI isolate, so it stays there.
- The lean cells take a fling's p99 from 13.1 to 7.7 ms and halve a jump's p95. With fixed rows, the longest frame during a 100,000-row sort, filter, search or grouping drops from 21–88 ms to 11–19 ms, the frame that shows the new order laying out only the cells in view. With content-sized rows it drops less (a 100,000-row text sort 79–120 → 46–73 ms), and not for a 1M number sort (68–122 → 95–126 ms).
- **Frames during a 100,000-row sort:** for numbers the branch misses one or two vsyncs in 2 of 3 runs, where main missed none; for text, one or two in every run, where main missed one in 1 of 3. These sorts run right after the scrolling scenarios, in the same process. In a marked timeline (three runs of each, in a process of their own) no 100,000-row sort missed a vsync, and 2 of 3 groupings did. The frames that started late there overlap garbage collection on the UI thread: an old-generation collection of 3–7 ms while runs were in their isolates, or a 6.7 ms scavenge during the read. Isolates started by `compute` share the UI isolate's heap, so collecting their garbage can stop the UI thread too.
- The 1M filter and search gaps are scavenges of 7–20 ms on the UI thread during the read, which keeps every string for the background match. That code is unchanged, and main's runs vary as widely (16.7–41.7 ms against the branch's 16.7–50 ms).
