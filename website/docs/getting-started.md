---
title: Getting started with Flutter charts, data grid and gauges
description: Add a Flutter line chart, data grid or gauge with Lumaviz in a few minutes. Install the packages, draw your first chart from your own data, add zoom and a trackball, then a data table and a gauge.
---

# Getting started

## Install

Lumaviz needs Flutter 3.47 or later.

```sh
flutter pub add lumaviz_charts lumaviz_core   # charts
flutter pub add lumaviz_grid lumaviz_core     # data grid
flutter pub add lumaviz_gauges                # gauges
```

## Your first chart

A chart reads your data where it already is. Here a list of your own `Sale` objects becomes a line, through two mappers:

```dart
import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

class Sale {
  const Sale(this.day, this.total);
  final double day;
  final double total;
}

class RevenueChart extends StatelessWidget {
  const RevenueChart({super.key, required this.sales});

  final List<Sale> sales;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 240,
    child: LvCartesianChart(
      semanticLabel: 'Revenue per day',
      yAxis: const LvNumericAxis(min: 0),
      series: <LvCartesianSeries>[
        LvLineSeries(
          name: 'Revenue',
          data: LvXYMapped<Sale>(
            sales,
            x: (Sale s) => s.day,
            y: (Sale s) => s.total,
          ),
        ),
      ],
    ),
  );
}
```

The chart fits its axes to the data, picks round ticks and takes its colours from the theme. `semanticLabel` is what screen readers say.

## Data in any shape

| Data | Use it for |
| --- | --- |
| `LvXYColumns(x: xs, y: ys)` | Two `Float64List`s: the fastest form, for large or streaming data |
| `LvXYMapped<T>(list, x: ..., y: ...)` | Your own objects, read through mappers, never copied |
| `LvXYIndexed(length: n, x: ..., y: ...)` | Values computed from an index |
| `LvSeriesController(capacity: n).data` | The newest points of a live stream; see [Real-time data](charts/real-time.md) |

x must not decrease from one point to the next, except in scatter series. After changing values inside your lists, pass a new data object over them: the chart keeps facts about the data, such as its bounds, for as long as the object stays the same.

## Make it interactive

Zoom, pan and the trackball are off until you add them:

```dart
LvCartesianChart(
  zoomBehavior: const LvZoomBehavior(),           // pinch, trackpad, mouse wheel
  panBehavior: const LvPanBehavior(),             // drag
  trackballBehavior: const LvTrackballBehavior(), // hover, or long press on touch
  legend: const LvLegend(),                       // tap an item to hide its series
  series: series,
)
```

With these, the chart also takes keyboard focus: + and - zoom, the arrow keys pan and step through points. See [Zoom and pan](charts/zoom-and-pan.md) and [Trackball and tooltip](charts/trackball-and-tooltip.md).

## Your first data grid

A grid reads your rows in place too. Each column reads its cells through a mapper:

```dart
import 'package:lumaviz_grid/lumaviz_grid.dart';

LvDataGrid<Sale>(
  rows: sales,
  columns: <LvGridColumn<Sale, Object?>>[
    LvGridColumn<Sale, double>(id: 'day', label: 'Day', value: (Sale s) => s.day),
    LvGridColumn<Sale, double>(
      id: 'total',
      label: 'Total',
      value: (Sale s) => s.total,
      formatter: const LvNumberFormatter(decimals: 2),
      alignment: AlignmentDirectional.centerEnd,
    ),
  ],
)
```

A tap on a header sorts by its column, and a million rows scroll as smoothly as ten. See [Data grid](grid/index.md).

## Your first gauge

```dart
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

SizedBox(
  width: 240,
  height: 240,
  child: LvRadialGauge(
    semanticLabel: 'Speed',
    axes: const <LvArcAxis>[
      LvArcAxis(
        max: 200,
        ranges: <LvRangeBand>[
          LvRangeBand(from: 0, to: 120),
          LvRangeBand(from: 120, to: 160),
          LvRangeBand(from: 160, to: 200),
        ],
      ),
    ],
    pointers: <LvPointer>[LvGaugeNeedle(value: speed)],
  ),
)
```

Change `speed` and the needle animates to it. See [Radial gauge](gauges/radial-gauge.md).

## Next

- Browse every component in the [live gallery](gallery.md), and change every option, with the code to copy, in its [playground](gallery.md#playground).
- Match your app's look with [Theming](theming.md), including dark mode and Material or Cupertino themes.
- Working with big data? Read [Large datasets](charts/large-datasets.md) and the [grid's performance](grid/performance.md).
