# Lumaviz Charts

[![Lumaviz: charts, a data grid and gauges for Flutter](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/banner.webp)](https://lumaviz.github.io/lumaviz-flutter/)

Flutter charts that stay fast with a million points: line, area, step, bar and scatter series, sparklines, and chart types of your own.

[![pub package](https://img.shields.io/pub/v/lumaviz_charts.svg)](https://pub.dev/packages/lumaviz_charts)
[![CI](https://github.com/lumaviz/lumaviz-flutter/actions/workflows/ci.yml/badge.svg)](https://github.com/lumaviz/lumaviz-flutter/actions/workflows/ci.yml)
[![Licence: BSD-3-Clause](https://img.shields.io/badge/licence-BSD--3--Clause-blue.svg)](https://github.com/lumaviz/lumaviz-flutter/blob/main/LICENSE)

**[Live demo](https://lumaviz.github.io/lumaviz-flutter/demo/#/charts/line)** · **[Documentation](https://lumaviz.github.io/lumaviz-flutter/charts/)** · **[Catalogue](https://lumaviz.github.io/lumaviz-flutter/catalogue/)** · **[Playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart)**

## Contents

- [Chart types](#chart-types)
- [Features](#features)
- [Get started](#get-started)
- [Add zoom, a trackball and a legend](#add-zoom-a-trackball-and-a-legend)
- [Show live data](#show-live-data)
- [Useful links](#useful-links)
- [Help and feedback](#help-and-feedback)
- [Licence](#licence)

## Chart types

| [Line](https://lumaviz.github.io/lumaviz-flutter/charts/line/) | [Area](https://lumaviz.github.io/lumaviz-flutter/charts/area/) | [Step line](https://lumaviz.github.io/lumaviz-flutter/charts/step/) |
| :---: | :---: | :---: |
| [![Three lines on a category axis with a legend and a trackball](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-line.webp)](https://lumaviz.github.io/lumaviz-flutter/charts/line/) | [![Two areas over a day](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-area.webp)](https://lumaviz.github.io/lumaviz-flutter/charts/area/) | [![A price that holds until it changes](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-step.webp)](https://lumaviz.github.io/lumaviz-flutter/charts/step/) |
| [Bar](https://lumaviz.github.io/lumaviz-flutter/charts/bar/) | [Scatter](https://lumaviz.github.io/lumaviz-flutter/charts/scatter/) | [Combination](https://lumaviz.github.io/lumaviz-flutter/charts/combination/) |
| [![Sales by month as bars, with a tooltip](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-bar.webp)](https://lumaviz.github.io/lumaviz-flutter/charts/bar/) | [![Two groups of points](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-scatter.webp)](https://lumaviz.github.io/lumaviz-flutter/charts/scatter/) | [![Bars with their average and a target line](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-combination.webp)](https://lumaviz.github.io/lumaviz-flutter/charts/combination/) |
| [Sparklines](https://lumaviz.github.io/lumaviz-flutter/charts/sparklines/) | [Candlestick, drawn by you](https://lumaviz.github.io/lumaviz-flutter/charts/custom-renderers/) | [Gradient area, drawn by you](https://lumaviz.github.io/lumaviz-flutter/charts/custom-renderers/) |
| [![Three small charts beside their numbers](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-sparkline.webp)](https://lumaviz.github.io/lumaviz-flutter/charts/sparklines/) | [![Candles drawn by a short renderer](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-candlestick.webp)](https://lumaviz.github.io/lumaviz-flutter/charts/custom-renderers/) | [![An area that fades out](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-gradient_area.webp)](https://lumaviz.github.io/lumaviz-flutter/charts/custom-renderers/) |

Pie charts, and grouped or stacked bars, aren't there yet. See [what's there and what isn't](https://lumaviz.github.io/lumaviz-flutter/features/).

## Features

- **[Axes](https://lumaviz.github.io/lumaviz-flutter/charts/axes/):** numeric, logarithmic, date-time and category, with titles and label formats of your own.
- **[Zoom and pan](https://lumaviz.github.io/lumaviz-flutter/charts/zoom-and-pan/):** pinch, mouse wheel, trackpad, drag and keyboard. Charts can move together.
- **[Trackball and tooltip](https://lumaviz.github.io/lumaviz-flutter/charts/trackball-and-tooltip/):** read every series at once, in your own widget if you like.
- **[Legend](https://lumaviz.github.io/lumaviz-flutter/charts/legend/):** tap an item to hide its series.
- **[Live data](https://lumaviz.github.io/lumaviz-flutter/charts/real-time/):** thousands of points a second, one redraw a frame.
- **[Large data](https://lumaviz.github.io/lumaviz-flutter/charts/large-datasets/):** a line over 1,000,000 points pans and zooms in about 2 ms a frame on a Mac and 5 to 7 ms on a Pixel 7 Pro ([how it's measured](https://lumaviz.github.io/lumaviz-flutter/performance/)).
- **[Theming](https://lumaviz.github.io/lumaviz-flutter/theming/):** one theme for every chart, dark mode, and adapters for Material and Cupertino.
- **[Accessibility](https://lumaviz.github.io/lumaviz-flutter/accessibility/):** keyboard control, screen readers, touch targets and text scaling.
- **Every platform:** Android, iOS, web, Windows, macOS and Linux.

## Get started

**1. Add the packages.** They need Flutter 3.47 or later.

```sh
flutter pub add lumaviz_charts lumaviz_core
```

**2. Import them.**

```dart
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
```

**3. Point a series at your data.** Two functions read x and y from your own objects, in place. Keep the data object outside `build`.

```dart
final revenue = LvXYMapped<Sale>(
  sales, // your List<Sale>
  x: (sale) => sale.day.millisecondsSinceEpoch.toDouble(),
  y: (sale) => sale.total,
);
```

**4. Draw it.**

```dart
SizedBox(
  height: 240,
  child: LvCartesianChart(
    semanticLabel: 'Revenue per day',
    xAxis: const LvDateTimeAxis(),
    yAxis: const LvNumericAxis(min: 0),
    series: [LvLineSeries(name: 'Revenue', data: revenue)],
  ),
)
```

For a million points, use two `Float64List`s in an `LvXYColumns`. [All the forms of data](https://lumaviz.github.io/lumaviz-flutter/charts/#data).

## Add zoom, a trackball and a legend

Each is off until you add it:

```dart
LvCartesianChart(
  zoomBehavior: const LvZoomBehavior(),
  panBehavior: const LvPanBehavior(),
  trackballBehavior: const LvTrackballBehavior(),
  legend: const LvLegend(),
  series: series,
)
```

[![Zooming into a line chart of one million points](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/clips/zoom-pan.gif)](https://lumaviz.github.io/lumaviz-flutter/charts/zoom-and-pan/)

## Show live data

```dart
final sensor = LvSeriesController(capacity: 10000);

LvCartesianChart(
  followBehavior: const LvFollowBehavior(span: 10), // the newest 10 seconds
  series: [LvLineSeries(name: 'Sensor', data: sensor.data)],
)

// From a socket, a stream or a timer:
sensor.append(seconds, value);
```

[![Three sensors streaming 1,000 points a second each](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/clips/live-stream.gif)](https://lumaviz.github.io/lumaviz-flutter/charts/real-time/)

## Useful links

| | |
| --- | --- |
| [Live demo](https://lumaviz.github.io/lumaviz-flutter/demo/) | Every sample, running, with its code |
| [Documentation](https://lumaviz.github.io/lumaviz-flutter/charts/) | A page for each chart type and feature, with every option |
| [Playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart) | Change any option, copy the code |
| [API reference](https://pub.dev/documentation/lumaviz_charts/latest/) | Every class |
| [lumaviz_grid](https://pub.dev/packages/lumaviz_grid) | A data grid for a million rows |
| [lumaviz_gauges](https://pub.dev/packages/lumaviz_gauges) | Radial and linear gauges |

## Help and feedback

- Ask a question in [Discussions](https://github.com/lumaviz/lumaviz-flutter/discussions).
- Report a bug or ask for a feature in [Issues](https://github.com/lumaviz/lumaviz-flutter/issues).
- Send a fix: start with [CONTRIBUTING](https://github.com/lumaviz/lumaviz-flutter/blob/main/CONTRIBUTING.md).

## Licence

[BSD-3-Clause](https://github.com/lumaviz/lumaviz-flutter/blob/main/LICENSE), the licence Flutter itself uses. Free for any use, with no licence key and no limit on company size or revenue.
