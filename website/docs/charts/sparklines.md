---
title: Flutter sparklines
description: Small Flutter sparkline charts for tables, KPI tiles and inline text with Lumaviz. Line, area and bar sparklines with high, low and last markers and reference lines.
image: images/sparklines.png
---

# Sparklines

!!! tip "Try every option"
    Change the sparkline with controls and copy the code it writes, in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/sparkline).

[[sample charts/sparkline:sparklines]]

## One sparkline

```dart
SizedBox(
  width: 120,
  height: 28,
  child: LvSparkline.values(
    prices, // a List<double> or Float64List; x is the index
    markers: const LvSparklineMarkers(last: true, high: true, low: true),
  ),
)
```

`LvSparkline` is a small chart with no axes, labels or grid, for table cells, KPI tiles and inline text. `LvSparkline.values(list)` takes y values and uses the index as x, reading the list in place. `LvSparkline(data: ...)` takes any `LvXYData`.

## Missing values

A value that is `double.nan` or infinite leaves a gap in a line or area, and no bar. The summary for screen readers covers the values that are there. See [Missing values](series.md#missing-values).

## In lists and tables

A sparkline makes no widget or object per point and adds no repaint boundary, so hundreds fit in a scrolling list. Give the rows of a table the same `yRange`, so they share one scale. It fills its constraints, and takes 100 by 24 along an unbounded axis, such as the height in a `ListView`. Inside text, give it a width with a `SizedBox`.

To show changed values, pass a new list. A sparkline over an `LvSeriesController`'s data redraws by itself as points arrive.

In a [data grid](../grid/data-and-columns.md#widgets-in-cells), put one in a cell with `cellBuilder`.

## Options

[[options LvSparkline]]

### LvSparklineMarkers

[[options LvSparklineMarkers]]
