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

An axis fits the data and widens to round ticks unless it is given `min` and `max`. Labels get just enough decimals for the tick step, or use `formatter:` with any `LvFormatter<double>`. Colours, line width and label style come from the nearest `LvTheme`.

## Status

So far: line, step, area, bar and scatter series with numeric axes. Date, category and log axes, zoom and pan, trackball, tooltip and legend are planned for 0.1.0.
