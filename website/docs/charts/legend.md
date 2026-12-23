---
title: Flutter chart legend
description: Add a legend to a Flutter chart with Lumaviz. Tap an item to hide or show its series, from touch, mouse, keyboard or a screen reader, or control it from code.
---

# Legend

!!! tip "Try it live"
    Change every option of the legend and copy the code in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart).

```dart
LvCartesianChart(
  legend: const LvLegend(), // below the chart by default
  series: series,
)
```

![A legend below a chart with a line, an area and a step series](../assets/images/line-area-step.png)

The legend shows each series' name (or "Series n") beside a swatch drawn like the series: a line, a filled area, a bar or a marker. `position:` puts it above, below, left or right of the chart.

## Hiding series

Tapping an item, or pressing Enter or Space on a focused one, hides its series and shows it again. A hidden series isn't drawn, leaves the axes so they refit to the rest, and has no trackball or tooltip. Screen readers read each item as a toggle button. Items that toggle are at least the platform's touch target: 48 logical pixels on Android, 44 on iOS, 24 on desktop. Turn toggling off with `toggleSeries: false`.

Which series are hidden is kept in the chart's `LvChartController`, so your app can change it too:

```dart
controller.toggleSeries(1);
controller.setSeriesHidden(1, hidden: true);
controller.showAllSeries();
LvChartController(hiddenSeries: <int>[1]); // start with one hidden
```

## Your own items

`itemBuilder:` replaces each item. It gets an `LvLegendItem` (series, colour, label, whether it's hidden); the legend still adds tapping, focus and screen reader support around it. `LvLegendTile(item: item)` is the default item.
