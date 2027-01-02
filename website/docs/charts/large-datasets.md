---
title: Flutter charts with a million points
description: How Lumaviz draws Flutter charts over a million data points at 120 Hz. Typed columns read in place, per-pixel min-max decimation, a block summary, LTTB downsampling, and the rules that keep it fast.
image: images/line-million.png
---

# Large datasets

![A line of one million points with a trackball](../assets/images/line-million.png)

A Lumaviz line chart over 1,000,000 points pans and zooms in 5 to 7 ms a frame on a Pixel 7 Pro, inside a 120 Hz frame, and in about 2 ms on a Mac. This page explains how, and how to keep your charts in that range.

## Keep your data where it is

```dart
final Float64List xs = Float64List(1000000);
final Float64List ys = Float64List(1000000);
// ... fill them ...

LvLineSeries(data: LvXYColumns(x: xs, y: ys), width: 1)
```

The chart reads your lists in place. It makes no object per point and copies nothing, so a million points cost 16 MB, in lists your app already owns. `LvXYMapped<T>` reads your own objects through mappers, also without copying; typed columns are the fastest form.

## Drawing cost follows the width, not the data

- **Only visible points are read.** The visible range is found by binary search, so x must not decrease (scatter series excepted).
- **Min-max decimation.** Each pixel column keeps its first, lowest, highest and last points. The line looks exactly as if every point were drawn, with at most about four points per pixel column.
- **A block summary.** For large `LvXYColumns`, the chart keeps the lowest and highest y of each block of 32 points (and of 1,024), about 1 MB at a million points, built once per data object. A pixel column reads whole blocks rather than every point, with the same result.
- **Layers.** The trackball, tooltip and focus ring draw on a layer above the series, so moving the pointer never repaints a million points.

## LTTB downsampling

```dart
LvLineSeries(data: data, downsampling: LvDownsampling.lttb)
```

LTTB (Largest-Triangle-Three-Buckets) keeps about one point per pixel column, picked to keep the line's shape. The line is smoother through noise and lone peaks stay, but a narrow spike next to others can be lost, and the points picked can shift as the view moves. `LvLttb.select(data, count)` in `lumaviz_core` returns the indices LTTB keeps, for use outside a chart.

## Rules that keep it fast

1. **Pass a new data object after changing values in place.** The chart keeps facts about the data, such as its bounds and the block summary, for as long as the data object stays the same. `LvXYColumns(x: xs, y: ys)` over the same lists copies nothing.
2. **Sort by x where you can.** Unsorted scatter data is scanned in full whenever the pointer moves.
3. **Stream with `LvSeriesController`**, not by rebuilding lists: see [Real-time data](real-time.md).
4. **In custom renderers, draw what `project()` returns**, or read only the points between `visibleStart` and `visibleEnd`: see [Custom renderers](custom-renderers.md).
