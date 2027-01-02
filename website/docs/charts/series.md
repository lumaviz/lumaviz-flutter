---
title: Flutter line, area, bar, scatter and step charts
description: Draw Flutter line charts, area charts, bar charts, scatter plots and step lines with Lumaviz, mixed in one chart, over data from typed lists or your own objects.
image: line-area-step.png
---

# Line, area, bar, scatter and step charts

!!! tip "Try it live"
    Change every option of each series type and copy the code in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart).

A chart takes a list of series. Each series reads its points from an `LvXYData` (see [Getting started](../getting-started.md#data-in-any-shape)) and takes the theme's next palette colour unless given a `color`.

| Series | Draws | Notes |
| --- | --- | --- |
| `LvLineSeries` | A line through the points | `width`, `downsampling` |
| `LvStepLineSeries` | Horizontal and vertical steps | `mode`: after, before or middle |
| `LvAreaSeries` | The area down to a baseline, with an optional line on top | The axis includes the baseline |
| `LvBarSeries` | A bar from a baseline to each point | `widthFactor` of the smallest x gap |
| `LvScatterSeries` | A marker at each point | Points in any order |
| `LvCustomSeries` | Whatever its renderer draws | See [Custom renderers](custom-renderers.md) |

## Line, area and step

![A line, an area and a step series in one chart, with a trackball](../assets/images/line-area-step.png)

```dart
LvCartesianChart(
  legend: const LvLegend(),
  trackballBehavior: const LvTrackballBehavior(),
  series: <LvCartesianSeries>[
    LvAreaSeries(name: 'Capacity', data: capacity, baseline: 0),
    LvLineSeries(name: 'Demand', data: demand, width: 2),
    LvStepLineSeries(name: 'Target', data: targets, width: 2),
  ],
)
```

Series draw in order, so later ones sit on top. An area fills down to its `baseline` and the y-axis always includes it.

## Bar

![Monthly sales as bars on a category axis, with a tooltip on July](../assets/images/bar.png)

```dart
const List<String> months = <String>['Jan', 'Feb', 'Mar', /* ... */];

LvCartesianChart(
  xAxis: const LvCategoryAxis(labels: months),
  tooltipBehavior: const LvTooltipBehavior(),
  series: <LvCartesianSeries>[
    LvBarSeries(
      name: 'Sales',
      data: LvXYIndexed(
        length: unitsSold.length,
        x: (int i) => i.toDouble(), // the category's index
        y: (int i) => unitsSold[i],
      ),
    ),
  ],
)
```

A bar is `widthFactor` of the smallest gap between x values wide, and the x-axis pads half a gap at each end so the outer bars fit. Bars grow from `baseline`, 0 by default.

## Scatter

![20,000 points in two clusters, with a tooltip on one point](../assets/images/scatter.png)

```dart
LvCartesianChart(
  tooltipBehavior: const LvTooltipBehavior(),
  series: <LvCartesianSeries>[
    LvScatterSeries(
      name: 'Samples',
      data: LvXYColumns(x: xs, y: ys, sortedByX: false),
      size: 4,
    ),
  ],
)
```

Scatter data can be in any order: mark it `sortedByX: false`. The chart draws at most one marker per pixel, so 20,000 or 1,000,000 points cost about the same to draw. Finding the point under the pointer scans unsorted data in full, about 3 ms at a million points on a Mac; sort by x where you can.

## Missing values

A y that is `double.nan` or infinite is a missing value:

```dart
LvLineSeries(
  data: LvXYMapped<Reading>(
    readings,
    x: (Reading r) => r.seconds,
    y: (Reading r) => r.celsius ?? double.nan, // the sensor was offline
  ),
)
```

- Lines, step lines, areas and sparklines break there and start again at the next value. A point with a gap on both sides is a dot.
- Bars and scatter points are left out.
- The axes fit the values that are there.
- The trackball leaves the series out there. The tooltip, and the arrow keys that step through the points, skip it.

A gap narrower than a pixel may not show. To join the points on either side instead, leave the missing ones out of the data. On a log y-axis, zero and negative values aren't missing: the line drops out of the bottom of the plot.

A [custom renderer](custom-renderers.md#missing-values) that joins points has to break its line itself.


## Mixing series

Any series can share a chart. They share the axes, which fit all the visible series together, and the trackball lists every series' value at the pointer's x.
