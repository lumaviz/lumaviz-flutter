---
title: Flutter line chart
description: Draw a Flutter line chart with one or many series, over your own objects or a million points, with a legend, a trackball, zoom and dashed or gradient lines. Code to copy and every option.
image: images/line-area-step.png
---

# Line chart

A line through your points, in order of x. Use it for trends, and to compare a few of them.

[[sample charts/line:chart]]

Each `LvLineSeries` is one line. The chart gives each its own palette colour, fits the axes to all of them, and lists them in the [legend](legend.md).

## Your own data

Point the series at a list you already have. The chart reads it in place:

```dart
LvLineSeries(
  name: 'Revenue',
  data: LvXYMapped<Sale>(
    sales,
    x: (sale) => sale.day.millisecondsSinceEpoch.toDouble(),
    y: (sale) => sale.total,
  ),
)
```

With times as x, give the chart an [`LvDateTimeAxis`](axes.md#date-time-axis). [More forms of data](index.md#data).

## A million points

Draw as many points as you have. Each pixel column keeps its first, lowest, highest and last point, so the line looks as if every one were drawn.

[[sample charts/zoom_pan:chart]]

`downsampling: LvDownsampling.lttb` draws a smoother line from fewer points, and can lose a narrow spike. See [Large datasets](large-datasets.md#lttb-downsampling).

## Dashed lines

A [renderer](custom-renderers.md) draws the line another way. This one dashes a forecast:

[[sample charts/dashed_line:renderer]]

## Options

[[options LvLineSeries]]
