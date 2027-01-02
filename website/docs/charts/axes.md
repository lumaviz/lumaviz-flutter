---
title: "Flutter chart axes: numeric, log, date-time and category"
description: Numeric, logarithmic, date-time and category axes for Flutter charts with Lumaviz. Round ticks, calendar ticks, label formats and fixed ranges.
image: images/time-axis.png
---

# Axes

!!! tip "Try every option"
    Change the axes with controls and copy the code it writes, in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart).

| Axis | For | x | y |
| --- | --- | --- | --- |
| `LvNumericAxis` | Numbers, with round ticks | ✓ | ✓ |
| `LvLogAxis` | Values over several orders of magnitude, ticks at powers of ten | ✓ | ✓ |
| `LvDateTimeAxis` | Times as milliseconds since the epoch, ticks on calendar boundaries | ✓ | |
| `LvCategoryAxis` | Named categories, x being the category's index | ✓ | |

Without an axis, x and y are numeric.

## Date-time axis

[[sample charts/axis_time:chart]]

x is the time in milliseconds since the epoch: `time.millisecondsSinceEpoch.toDouble()`.

Ticks fall on calendar boundaries in local time, or UTC with `utc: true`. Labels show the shortest text that places them: "2026", "Apr", "Apr 9", "14:30". As you zoom in, the ticks move from years to months, days and hours.

## Log axis

For values over several orders of magnitude. Steady growth makes a straight line.

[[sample charts/axis_log:chart]]

Ticks fall on powers of ten. Values at or below zero have no place on a log axis: on x those points are skipped, and on y they're drawn below the plot.

## Category axis

```dart
LvCartesianChart(
  xAxis: const LvCategoryAxis(labels: <String>['Q1', 'Q2', 'Q3', 'Q4']),
  series: <LvCartesianSeries>[LvBarSeries(data: quarters)],
)
```

Each category is one band; a point's x is its category's index.

## Ranges and ticks { #ranges-and-ticks }

An axis fits the data unless given `min` and `max`. Numeric and log axes widen to round ticks; a date-time axis fills the data's span exactly unless `nice: true`. Labels that would overlap are thinned to every second, third, and so on.

To fix one end, give only that one: `LvNumericAxis(min: 0)` starts at zero and still fits the top.

## Fit the points in view

By default the y-axis keeps the whole data's range while you zoom x. With `fitVisible: true`, it follows the points in view:

[[sample charts/axis_fit_visible:chart]]

See [Zoom and pan](zoom-and-pan.md#fit-y-to-the-points-in-view) for how it behaves.

## Label formats

`formatter:` takes any `LvFormatter` from `lumaviz_core`. Two are ready:

```dart
LvNumericAxis(formatter: LvNumberFormatter(decimals: 1, suffix: ' %'))
LvDateTimeAxis(formatter: LvDateTimeFormatter('d MMM'))
```

For anything else, such as short amounts or text from the `intl` package, write your own:

[[sample charts/axis_format:formatter]]

The trackball and tooltip use the same format, with more decimals where they help.

## Hide parts of an axis

`showLabels`, `showGridLines` and `showAxisLine` each turn a part off. Colours, line widths and the label style come from the [theme](../theming.md).

## Options

### LvNumericAxis

[[options LvNumericAxis]]

### LvLogAxis

[[options LvLogAxis]]

### LvDateTimeAxis

[[options LvDateTimeAxis]]

### LvCategoryAxis

[[options LvCategoryAxis]]
