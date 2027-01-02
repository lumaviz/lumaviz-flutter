---
title: Getting started with Flutter charts, data grid and gauges
description: Add a Flutter line chart, data grid or gauge with Lumaviz in a few minutes. Install the packages, draw your first chart from your own data, add zoom and a trackball, then a data table and a gauge.
image: samples/banner.png
---

# Getting started

Lumaviz needs Flutter 3.47 or later. Take only the packages you need.

=== "Charts"

    ```sh
    flutter pub add lumaviz_charts lumaviz_core
    ```

=== "Data grid"

    ```sh
    flutter pub add lumaviz_grid lumaviz_core
    ```

=== "Gauges"

    ```sh
    flutter pub add lumaviz_gauges
    ```

## Your first chart

**1. Import the packages.**

```dart
import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
```

**2. Point a series at your data.** Two functions read x and y from your own objects. Nothing is copied.

```dart
class Sale {
  const Sale(this.day, this.total);

  final DateTime day;
  final double total;
}

final sales = [
  Sale(DateTime(2027, 1, 4), 120),
  Sale(DateTime(2027, 1, 5), 180),
  Sale(DateTime(2027, 1, 6), 150),
];

final revenue = LvXYMapped<Sale>(
  sales,
  x: (sale) => sale.day.millisecondsSinceEpoch.toDouble(),
  y: (sale) => sale.total,
);
```

**3. Put it in a chart.** Give the chart a height, and axes that suit the values.

```dart
class RevenueChart extends StatefulWidget {
  const RevenueChart({super.key, required this.sales});

  final List<Sale> sales;

  @override
  State<RevenueChart> createState() => _RevenueChartState();
}

class _RevenueChartState extends State<RevenueChart> {
  // Kept outside build, so a rebuild doesn't look like new data.
  late final _revenue = LvXYMapped<Sale>(
    widget.sales,
    x: (sale) => sale.day.millisecondsSinceEpoch.toDouble(),
    y: (sale) => sale.total,
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 240,
    child: LvCartesianChart(
      semanticLabel: 'Revenue per day', // what screen readers say
      xAxis: const LvDateTimeAxis(),
      yAxis: const LvNumericAxis(min: 0),
      series: [LvLineSeries(name: 'Revenue', data: _revenue)],
    ),
  );
}
```

The chart fits its axes to the data, picks round ticks and takes its colours from the theme.

**4. Make it interactive.** Each behaviour is off until you add it.

```dart
LvCartesianChart(
  zoomBehavior: const LvZoomBehavior(),           // pinch, trackpad, mouse wheel
  panBehavior: const LvPanBehavior(),             // drag
  trackballBehavior: const LvTrackballBehavior(), // hover, or long press on touch
  legend: const LvLegend(),                       // tap an item to hide its series
  series: series,
)
```

Next: [chart types](charts/series.md), [axes](charts/axes.md), [forms of data](charts/index.md#data).

## Your first data grid

**1. Import the packages.**

```dart
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';
```

**2. Give the grid your rows, and a column for each value.**

[[sample grid/basic:grid]]

A tap on a header sorts by it, and a million rows scroll as smoothly as ten.

Next: [sort, filter and search](grid/sort-filter-search.md), [editing](grid/editing.md), [pages](grid/pages-and-csv.md).

## Your first gauge

**1. Import the package.**

```dart
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
```

**2. Give the gauge an axis and a pointer.**

```dart
SizedBox(
  width: 240,
  height: 240,
  child: LvRadialGauge(
    semanticLabel: 'Speed',
    axes: const [
      LvArcAxis(
        max: 200,
        ranges: [
          LvRangeBand(from: 0, to: 120),
          LvRangeBand(from: 120, to: 160),
          LvRangeBand(from: 160, to: 200),
        ],
      ),
    ],
    pointers: [LvGaugeNeedle(value: speed)],
  ),
)
```

Change `speed`, and the needle animates to it.

Next: [radial gauges](gauges/radial-gauge.md), [linear gauges](gauges/linear-gauge.md), [dragging](gauges/pointers.md#dragging).

## Then

- Find a picture close to what you need in the [catalogue](catalogue.md), and copy its code.
- Turn every option with controls in the [playground](gallery.md#playground).
- Match your app's look, dark mode included, with [theming](theming.md).
