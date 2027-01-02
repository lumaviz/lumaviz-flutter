---
title: "Flutter chart axes: numeric, log, date-time and category"
description: Numeric, logarithmic, date-time and category axes for Flutter charts with Lumaviz. Round ticks, calendar ticks, label formats and fixed ranges.
image: time-axis.png
---

# Axes

!!! tip "Try it live"
    Change every option of the axes and copy the code in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart).

| Axis | For | x | y |
| --- | --- | --- | --- |
| `LvNumericAxis` | Numbers, with round ticks | ✓ | ✓ |
| `LvLogAxis` | Values over several orders of magnitude, ticks at powers of ten | ✓ | ✓ |
| `LvDateTimeAxis` | Times as milliseconds since the epoch, ticks on calendar boundaries | ✓ | |
| `LvCategoryAxis` | Named categories, x being the category's index | ✓ | |

Without an axis, x and y are numeric.

## Date-time axis

![A year of daily readings on a date-time axis, with month ticks](../assets/images/time-axis.png)

```dart
LvCartesianChart(
  xAxis: const LvDateTimeAxis(),
  series: <LvCartesianSeries>[
    LvLineSeries(
      name: 'Temperature',
      data: LvXYMapped<Reading>(
        readings,
        x: (Reading r) => r.day.millisecondsSinceEpoch.toDouble(),
        y: (Reading r) => r.value,
      ),
    ),
  ],
)
```

Ticks fall on calendar boundaries in local time, or UTC with `utc: true`. Labels show the shortest text that places them: "2026", "Apr", "Apr 9", "14:30". As you zoom in, the ticks move from years to months, days and hours.

## Log axis

![Values that double every two steps make a straight line on a log axis](../assets/images/log-axis.png)

```dart
LvCartesianChart(
  yAxis: const LvLogAxis(),
  series: <LvCartesianSeries>[LvLineSeries(name: 'Users', data: growth)],
)
```

Ticks fall on powers of ten. Values at or below zero have no place on a log axis: on x those points are skipped, and on y they're drawn below the plot.

## Category axis

```dart
LvCartesianChart(
  xAxis: const LvCategoryAxis(labels: <String>['Q1', 'Q2', 'Q3', 'Q4']),
  series: <LvCartesianSeries>[LvBarSeries(data: quarters)],
)
```

Each category is one band; a point's x is its category's index.

## Axis titles

`title:` says what an axis measures. Every axis takes one:

```dart
LvCartesianChart(
  xAxis: const LvCategoryAxis(title: 'Quarter', labels: <String>['Q1', 'Q2', 'Q3', 'Q4']),
  yAxis: const LvNumericAxis(title: 'Revenue (€m)'),
  series: <LvCartesianSeries>[LvBarSeries(data: quarters)],
)
```

It sits under the labels of the x-axis, and beside those of the y-axis, reading upwards. It is one line in the theme's label style, and ends in an ellipsis where the plot is too short for it. Screen readers read it with the chart.

## Ranges and ticks

An axis fits the data unless given `min` and `max`. On a y-axis, a `min` above the `max` turns it upside down, such as for depth or rank. An x-axis always runs from its smaller value to its larger one. Numeric and log axes widen to round ticks; a date-time axis fills the data's span exactly unless `nice: true`. Labels that would overlap are thinned to every second, third, and so on.

## Where labels go

A label is centred on its tick. At the edge of the chart it moves in just enough to stay inside, and an x label wider than the whole chart ends in an ellipsis. Labels that would overlap are thinned to every second, third … label, so keep category names short, or show fewer categories.

## Where labels go

A label is centred on its tick. At the edge of the chart it moves in just enough to stay inside, and an x label wider than the whole chart ends in an ellipsis. Labels that would overlap are thinned to every second, third … label.

Names on a category axis are shortened first: one too long for its band ends in an ellipsis, and only bands too narrow for about eight letters are thinned. Zooming in brings the whole names back, and the tooltip always shows them.

## Label formats

`formatter:` takes any `LvFormatter` from `lumaviz_core`:

```dart
LvNumericAxis(formatter: LvNumberFormatter(suffix: ' %'))
LvDateTimeAxis(formatter: LvDateTimeFormatter('d MMM'))
```

For locale-aware text, implement `LvFormatter` with a package such as `intl`. Colours, line widths and the label style come from the theme.
