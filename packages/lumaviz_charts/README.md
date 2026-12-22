# lumaviz_charts

Cartesian charts for large datasets, built on Flutter's widgets layer. A line series over a million points pans and zooms in about 3 ms a frame on a Mac, and the chart keeps no object per point.

Part of [Lumaviz](https://github.com/lumaviz/lumaviz-flutter). **Not released yet**: see the [plan](https://github.com/lumaviz/lumaviz-flutter/blob/main/docs/plan.md).

## Usage

```dart
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

SizedBox(
  height: 240,
  child: LvCartesianChart(
    semanticLabel: 'Revenue per day, January',
    yAxis: const LvNumericAxis(min: 0),
    series: <LvCartesianSeries>[
      LvLineSeries(
        name: 'Revenue',
        data: LvXYMapped<Sale>(sales, x: (Sale s) => s.day, y: (Sale s) => s.total),
      ),
    ],
  ),
)
```

Points are read where the app keeps them:

- `LvXYColumns(x: xs, y: ys)`: two `Float64List`s, the fastest form, for large or streaming data.
- `LvXYMapped<T>(list, x: ..., y: ...)`: the app's own objects through mappers.
- `LvXYIndexed(length: n, x: ..., y: ...)`: values computed by index.

x must not decrease from point to point, except for scatter series. Only the visible points are read, and each pixel column keeps its first, lowest, highest and last points, so drawing cost follows the chart's width.

## Series

| Series | Draws | Notes |
| --- | --- | --- |
| `LvLineSeries` | A line through the points | |
| `LvStepLineSeries` | Horizontal and vertical steps | `mode`: after, before or middle |
| `LvAreaSeries` | The area down to a baseline, with an optional line on top | The axis includes the baseline |
| `LvBarSeries` | A bar from a baseline to each point | `widthFactor` of the smallest x gap; the axis pads half a gap at each end |
| `LvScatterSeries` | A marker at each point | Points in any order (`sortedByX: false`); at most one marker per pixel |

Series can be mixed in one chart, and take the theme's palette in order unless given a `color`. On a Mac, each type pans and zooms over 1M points in under 6 ms a frame.

## Axes

| Axis | For | x | y |
| --- | --- | --- | --- |
| `LvNumericAxis` | Numbers, with round ticks | ✓ | ✓ |
| `LvLogAxis` | Numbers over several orders of magnitude, ticks at powers of ten | ✓ | ✓ |
| `LvDateTimeAxis` | Times as milliseconds since the epoch, ticks on calendar boundaries | ✓ | |
| `LvCategoryAxis` | Named categories, x being the category index | ✓ | |

```dart
LvCartesianChart(
  xAxis: const LvDateTimeAxis(),
  yAxis: const LvLogAxis(),
  series: <LvCartesianSeries>[
    LvLineSeries(
      data: LvXYMapped<Reading>(
        readings,
        x: (Reading r) => r.time.millisecondsSinceEpoch.toDouble(),
        y: (Reading r) => r.count,
      ),
    ),
  ],
)
```

An axis fits the data unless it is given `min` and `max`. Numeric and log axes widen to round ticks; a time axis fills the data's span exactly unless `nice: true`. Time ticks fall on calendar boundaries in local time (or UTC with `utc: true`), and labels show the shortest text that places them: "2026", "Apr", "Apr 9", "14:30". `formatter:` takes any `LvFormatter`, such as `LvDateTimeFormatter('d MMM')`. Labels that would overlap are thinned to every second, third … label.

On a log axis, values at or below zero have no place: on x those points are skipped, and on y they are drawn below the plot.

Colours, line width and label style come from the nearest `LvTheme`.

## Status

So far: line, step, area, bar and scatter series with numeric, log, time and category axes. Zoom and pan, trackball, tooltip and legend are planned for 0.1.0.
