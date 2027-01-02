---
title: Flutter charts for large datasets
description: Flutter line, area, bar, scatter and step charts that stay fast with a million points. Numeric, log, date-time and category axes, zoom, pan, trackball, legend, real-time data and sparklines.
image: images/line-area-step.png
---

# Charts

`lumaviz_charts` draws charts with an x-axis and a y-axis, for ten points or a million. One widget, `LvCartesianChart`, holds any mix of series.

```sh
flutter pub add lumaviz_charts lumaviz_core
```

[[sample charts/line:chart]]

## Chart types

[[cards charts/line charts/area charts/step charts/bar charts/scatter charts/combination charts/sparkline charts/candlestick]]

Not sure which? See [Choosing a chart type](series.md).

## The parts of a chart

| Part | Given by | Page |
| --- | --- | --- |
| Series | `series:` | [Chart types](series.md) |
| Axes | `xAxis:`, `yAxis:` | [Axes](axes.md) |
| Zoom and pan | `zoomBehavior:`, `panBehavior:` | [Zoom and pan](zoom-and-pan.md) |
| Reading values | `trackballBehavior:`, `tooltipBehavior:` | [Trackball and tooltip](trackball-and-tooltip.md) |
| Legend | `legend:` | [Legend](legend.md) |
| Live data | `followBehavior:` | [Real-time data](real-time.md) |
| The visible range, from code | `controller:` | [Zoom and pan](zoom-and-pan.md#drive-the-view-from-code) |
| Colours and text | `LvTheme` above the chart | [Theming](../theming.md) |

Everything but the series is optional. A chart with none of the behaviours just shows the data.

## Data

A series reads its points from an `LvXYData`, where your app already keeps them:

| Form | Use it for |
| --- | --- |
| `LvXYMapped<T>(list, x: ..., y: ...)` | Your own objects, read through two functions |
| `LvXYColumns(x: xs, y: ys)` | Two `Float64List`s. The fastest form, for large data |
| `LvXYIndexed(length: n, x: ..., y: ...)` | Values by index, such as a list of numbers |
| `LvSeriesController(capacity: n).data` | The newest points of a [live stream](real-time.md) |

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

- x must not decrease from one point to the next, except in scatter and custom series marked `sortedByX: false`.
- Keep the data object outside `build`, so the chart sees that nothing changed when its parent rebuilds.
- After changing values inside your lists, make a new data object over them. It copies nothing, and tells the chart to read them again.

## Size

The chart fills the space it's given. In a column or a list, where the height is unbounded, give it one:

```dart
SizedBox(height: 240, child: LvCartesianChart(series: series))
```

## Options of the chart

[[options LvCartesianChart]]
