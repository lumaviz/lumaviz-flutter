---
title: Flutter sparklines
description: Small Flutter sparkline charts for tables, KPI tiles and inline text with Lumaviz. Line, area and bar sparklines with high, low and last markers and reference lines.
image: sparklines.png
---

# Sparklines

!!! tip "Try it live"
    Change every option of the sparkline and copy the code in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/sparkline).

![Three KPI rows with a line, an area and a bar sparkline](../assets/images/sparklines.png)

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

| Option | Does |
| --- | --- |
| `kind` | `LvSparklineKind.line` (the default), `area` or `bar` |
| `color`, `lineWidth` | Replace the theme's first palette colour and its line width |
| `fillColor` | An area's fill; by default the colour at 25% opacity |
| `baseline` | Where an area fills to and bars grow from: 0 by default, or null for the bottom edge |
| `yRange` | A fixed range, so the rows of a table share one scale |
| `markers` | Dots on the first, last, high and low points |
| `referenceLine` | A line at a value, `LvSparklineReferenceLine(100)`, or at the average, `LvSparklineReferenceLine.average()` |
| `semanticLabel` | What screen readers say; by default a summary such as "Sparkline, 30 points, low 12, high 48, last 41" |

## Missing values

A value that is `double.nan` or infinite leaves a gap in a line or area, and no bar. The summary for screen readers covers the values that are there. See [Missing values](series.md#missing-values).

## In lists and tables

A sparkline makes no widget or object per point and adds no repaint boundary, so hundreds fit in a scrolling list. It fills its constraints, and takes 100 by 24 along an unbounded axis, such as the height in a `ListView`. Inside text, give it a width with a `SizedBox`.

To show changed values, pass a new list. A sparkline over an `LvSeriesController`'s data redraws by itself as points arrive.
