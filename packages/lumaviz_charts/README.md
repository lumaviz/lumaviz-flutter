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

x must not decrease from point to point. Only the visible points are read, and each pixel column keeps its first, lowest, highest and last points, so drawing cost follows the chart's width.

An axis fits the data and widens to round ticks unless it is given `min` and `max`. Labels get just enough decimals for the tick step, or use `formatter:` with any `LvFormatter<double>`. Colours, line width and label style come from the nearest `LvTheme`.

## Status

So far: line series with numeric axes. Area, bar, scatter and step series, date and category axes, zoom and pan, trackball, tooltip and legend are planned for 0.1.0.
