# lumaviz_charts

Cartesian charts for large datasets, built on Flutter's widgets layer. A line series over a million points pans and zooms in about 2 ms a frame on a Mac and 5 to 7 ms on a Pixel 7 Pro, and the chart keeps no object per point.

Part of [Lumaviz](https://github.com/lumaviz/lumaviz-flutter): free under BSD-3-Clause, with no licence key, and built on Flutter's widgets layer.

```sh
flutter pub add lumaviz_charts lumaviz_core
```

**[Documentation](https://lumaviz.github.io/lumaviz-flutter/charts/)** · **[Live gallery](https://lumaviz.github.io/lumaviz-flutter/demo/)** · **[Playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart)** · **[Example](https://pub.dev/packages/lumaviz_charts/example)**

[![Zooming into a line chart of one million points](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/clips/zoom-pan.gif)](https://lumaviz.github.io/lumaviz-flutter/charts/zoom-and-pan/)

| [Line, area and step](https://lumaviz.github.io/lumaviz-flutter/charts/series/) | [Bar](https://lumaviz.github.io/lumaviz-flutter/charts/series/#bar) | [Scatter](https://lumaviz.github.io/lumaviz-flutter/charts/series/#scatter) |
| :---: | :---: | :---: |
| [![Line, area and step series with a trackball](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/images/line-area-step.png)](https://lumaviz.github.io/lumaviz-flutter/charts/series/) | [![Bars on a category axis with a tooltip](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/images/bar.png)](https://lumaviz.github.io/lumaviz-flutter/charts/series/#bar) | [![20,000 scatter points in any order](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/images/scatter.png)](https://lumaviz.github.io/lumaviz-flutter/charts/series/#scatter) |
| [**Real-time**](https://lumaviz.github.io/lumaviz-flutter/charts/real-time/) | [**Sparklines**](https://lumaviz.github.io/lumaviz-flutter/charts/sparklines/) | [**Custom renderers**](https://lumaviz.github.io/lumaviz-flutter/charts/custom-renderers/) |
| [![Three sensors streaming 1,000 points a second](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/images/live.png)](https://lumaviz.github.io/lumaviz-flutter/charts/real-time/) | [![Line, area and bar sparklines in KPI rows](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/images/sparklines.png)](https://lumaviz.github.io/lumaviz-flutter/charts/sparklines/) | [![A gradient line and lollipops drawn by custom renderers](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/images/custom-renderers.png)](https://lumaviz.github.io/lumaviz-flutter/charts/custom-renderers/) |
| [**Date-time axis**](https://lumaviz.github.io/lumaviz-flutter/charts/axes/#date-time-axis) | [**Log axis**](https://lumaviz.github.io/lumaviz-flutter/charts/axes/#log-axis) | [**Dark theme**](https://lumaviz.github.io/lumaviz-flutter/theming/#dark-mode) |
| [![A date-time axis over a year of daily readings](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/images/time-axis.png)](https://lumaviz.github.io/lumaviz-flutter/charts/axes/#date-time-axis) | [![A logarithmic y axis](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/images/log-axis.png)](https://lumaviz.github.io/lumaviz-flutter/charts/axes/#log-axis) | [![A chart in a dark theme](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/images/line-area-step-dark.png)](https://lumaviz.github.io/lumaviz-flutter/theming/#dark-mode) |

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
- `LvSeriesController(capacity: n).data`: the newest points of a live stream (see [Streaming](#streaming)).

x must not decrease from point to point, except for scatter series. Only the visible points are read, and each pixel column keeps its first, lowest, highest and last points, so drawing cost follows the chart's width. For large `LvXYColumns`, a summary of each block of 32 points (its lowest and highest y, about 1 MB at 1M points) lets a pixel column read whole blocks rather than every point, with the same result.

A chart keeps what it learns about the points (their bounds, and that summary) while the data object and its `revision` stay the same. After changing values in your lists, pass a new `LvXYColumns` over them, which copies nothing.

## Series

| Series | Draws | Notes |
| --- | --- | --- |
| `LvLineSeries` | A line through the points | |
| `LvStepLineSeries` | Horizontal and vertical steps | `mode`: after, before or middle |
| `LvAreaSeries` | The area down to a baseline, with an optional line on top | The axis includes the baseline |
| `LvBarSeries` | A bar from a baseline to each point | `widthFactor` of the smallest x gap; the axis pads half a gap at each end |
| `LvScatterSeries` | A marker at each point | Points in any order (`sortedByX: false`); at most one marker per pixel |
| `LvCustomSeries` | Whatever its renderer draws | See [Custom drawing](#custom-drawing); points in any order |

Series can be mixed in one chart, and take the theme's palette in order unless given a `color`. On a Mac, each type pans and zooms over 1M points in under 6 ms a frame.

## Missing values

A y that is `double.nan` or infinite is a missing value:

```dart
LvLineSeries(
  data: LvXYMapped<Reading>(
    readings,
    x: (Reading r) => r.seconds,
    y: (Reading r) => r.celsius ?? double.nan, // the sensor was offline
  ),
)
```

- Lines, step lines, areas and sparklines break there and start again at the next value. A point with a gap on both sides is a dot.
- Bars and scatter points are left out.
- The axes fit the values that are there.
- The trackball leaves the series out there. The tooltip, and the arrow keys that step through the points, skip it.

A gap narrower than a pixel may not show. To join the points on either side instead, leave the missing ones out of the data. On a log y-axis, zero and negative values aren't missing: the line drops out of the bottom of the plot.

A custom renderer that joins points has to break its line itself: `project()` gives a missing value a y that isn't finite, and one such coordinate can make a whole `Path` vanish.


## Custom drawing

Any series can be drawn your own way by giving it an `LvSeriesRenderer`, and `LvCustomSeries` is a series that only its renderer draws:

```dart
class LollipopRenderer extends LvSeriesRenderer {
  const LollipopRenderer();

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) {
    final Paint stem = Paint()
      ..color = context.color
      ..strokeWidth = 1;
    final Paint head = Paint()..color = context.color;
    final double base = context.mapY(0);
    final LvXYData data = context.data;
    for (int i = context.visibleStart; i < context.visibleEnd; i++) {
      final Offset top = Offset(context.mapX(data.xAt(i)), context.mapY(data.yAt(i)));
      canvas
        ..drawLine(Offset(top.dx, base), top, stem)
        ..drawCircle(top, 3, head);
    }
  }
}

LvCartesianChart(
  series: <LvCartesianSeries>[
    LvCustomSeries(name: 'Orders', data: orders, renderer: const LollipopRenderer()),
    // A built-in series drawn another way, such as with dashes:
    LvLineSeries(name: 'Trend', data: trend, renderer: const DashedRenderer()),
  ],
)
```

`paint` gets the canvas, clipped to the plot, and an `LvSeriesPaintContext`:

| Member | Gives |
| --- | --- |
| `series`, `seriesIndex`, `data` | The series, its options, and its points read in place |
| `color`, `theme`, `textDirection`, `textScaler` | The resolved colour and theme tokens, and what labels need |
| `plotRect`, `xRange`, `yRange`, `window` | The plot and the visible ranges, after zooming, panning and following |
| `mapX`, `mapY` | A data value's pixel position, through log10 on a log axis |
| `visibleStart`, `visibleEnd` | The visible points' indices, found by binary search, with one point beyond each edge |
| `project()` | The visible points as screen (x, y) pairs, reduced per pixel column as the built-in line does (min-max, or LTTB) |
| `smallestXGap` | The smallest gap between x values, in pixels, for a bar or candle width |
| `paintDefault(canvas)` | The series type's own drawing, to draw on top of it |

- **Large data.** `paint` runs on every frame the chart paints. Read only the points from `visibleStart` to `visibleEnd`, or draw what `project()` returns, which holds at most about four points per pixel column. Then a renderer over a million points costs about what the built-in line does. In loops over many points, read `LvXYColumns`' typed lists directly.
- **Equality.** A renderer is part of its series' equality. Give it a `const` constructor and, if it has fields, `==` and `hashCode`, so a rebuilt chart with an equal series doesn't paint again. Otherwise renderers compare by identity.
- **What stays the series'.** The axes fit the points as for the series type (with a bar's padding and an area's baseline). The trackball and tooltip find the points where the data puts them. The legend shows the swatch that `paintSwatch` paints, or the type's: a filled square for `LvCustomSeries`. To draw beyond the points, such as error bars, give the axes a `min` and `max` with room.
- `LvCustomSeries` takes points in any order. All of them then count as visible, and `project()`, which needs sorted data, throws.
- Series without a renderer draw exactly as before.

## Downsampling

Where a line has more points than the plot has pixel columns, each column keeps its first, lowest, highest and last points. The line then looks exactly as if every point were drawn. Line and area series can use LTTB (Largest-Triangle-Three-Buckets) instead:

```dart
LvLineSeries(data: data, downsampling: LvDownsampling.lttb)
```

LTTB keeps about one point per pixel column, picked to keep the line's shape. The line is smoother through noise and lone peaks stay, but a narrow spike next to others can be lost, and the points picked can shift as the view moves. Both read only the visible points. `LvLttb.select(data, count)` in `lumaviz_core` returns the indices LTTB keeps, for use outside a chart.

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

An axis fits the data unless it is given `min` and `max`. Numeric and log axes widen to round ticks; a time axis fills the data's span exactly unless `nice: true`. Time ticks fall on calendar boundaries in local time (or UTC with `utc: true`), and labels show the shortest text that places them: "2026", "Apr", "Apr 9", "14:30". `formatter:` takes any `LvFormatter`, such as `LvDateTimeFormatter('d MMM')`. Labels that would overlap are thinned to every second, third … label; category names are shortened with an ellipsis first. `title:` on any axis says what it measures, such as `LvNumericAxis(title: 'Revenue (€m)')`.

On a log axis, values at or below zero have no place: on x those points are skipped, and on y they are drawn below the plot.

Colours, line width and label style come from the nearest `LvTheme`.

## Zoom and pan

Zooming and panning are off until a chart is given behaviours:

```dart
final LvChartController controller = LvChartController();

LvCartesianChart(
  controller: controller,
  zoomBehavior: const LvZoomBehavior(), // pinch, trackpad and mouse wheel
  panBehavior: const LvPanBehavior(), // drag, two-finger trackpad, sideways wheel
  series: series,
)
```

| Input | Does |
| --- | --- |
| Pinch, or trackpad pinch | Zooms around the fingers |
| Mouse wheel | Zooms around the pointer |
| Drag, two fingers on a trackpad, sideways wheel | Pans a zoomed chart |
| Screen reader increase and decrease | Zooms in and out around the middle |
| Screen reader scroll | Pans by half the plot |

Both act on the x-axis unless given `axes: LvAxes.y` or `LvAxes.both`. Zooming stops at `maxZoom` and never goes further out than the axes' own ranges, and panning stops at their edges. With an x-only pan, a vertical drag still scrolls a list the chart is in.

The controller holds the visible ranges, in data values (milliseconds on a time axis, indices on a category axis). Set `controller.xRange = (100, 200)` to show part of the data, `controller.reset()` to show it all, listen to it to follow the user, or give two charts the same controller to keep them in step. A chart without a controller keeps its own. Moving the view through the controller rebuilds nothing, and costs the same as a pan.

By default the y-axis keeps the whole data's range while x zooms. To fit it to the points in view instead, give the y-axis `fitVisible: true`:

```dart
LvCartesianChart(
  yAxis: const LvNumericAxis(fitVisible: true),
  zoomBehavior: const LvZoomBehavior(),
  panBehavior: const LvPanBehavior(),
  series: series,
)
```

It also fits a chart following live data to its newest points. A y range on the controller, from zooming or panning y, wins over it. Sorted data is searched rather than read whole, so it stays cheap at a million points; data in any order (`sortedByX: false`) keeps its whole range.

## Trackball and tooltip

```dart
LvCartesianChart(
  trackballBehavior: const LvTrackballBehavior(),
  tooltipBehavior: const LvTooltipBehavior(),
  series: series,
)
```

| Behaviour | Shows | Mouse | Touch |
| --- | --- | --- | --- |
| `LvTrackballBehavior` | A vertical line through the nearest x, a marker on each series, and every series' value there | Hover | Long press, then move; lifting hides it |
| `LvTooltipBehavior` | The point nearest the pointer, within `hitRadius` (24 px; bars count from their edges) | Hover | Tap; a tap away or outside the chart hides it |

With both, hovering shows the trackball and tapping the tooltip. Values are formatted for their axis, more precisely than its labels: "45.7" where the labels say "40" and "50", and the full date and time on a time axis. A shown tooltip stays on its point as the chart zooms and pans, and screen readers announce it.

`builder:` replaces the box. It gets an `LvChartHit` with the points (`LvHitPoint`: series, index, values, formatted text, position, colour) and where to point. Return `LvChartTooltip(hit: hit)` to reuse the default inside your own widgets. Colours and text come from `LvChartThemeData`'s `tooltipColor`, `tooltipTextStyle` and `trackballLineColor`.

The line, markers and box are drawn on a layer above the chart, so moving the pointer never repaints the series. Finding the points is a binary search on sorted data. Data marked `sortedByX: false` is scanned in full on every move: about 3 ms at 1M points on a Mac.

## Keyboard

A chart with a zoom, pan, trackball or tooltip behaviour takes focus with Tab and shows a focus ring (the theme's `axisLineColor`) while it has keyboard focus.

| Key | Does |
| --- | --- |
| + or = | Zooms in around the centre, on the axes `LvZoomBehavior` allows |
| - | Zooms out |
| Arrow keys | Pan by a tenth of the plot, on the axes `LvPanBehavior` allows |
| Left, Right (with a trackball or tooltip) | Step through the points, shown as a pointer would show them; screen readers hear each one |
| Shift + Left, Right | Pan while a trackball or tooltip steps |
| Escape | Hides the trackball or tooltip |
| Home or 0 | Shows everything again, like `controller.reset()`, and resumes following |

The first step picks the point nearest the centre in the first shown series, or starts from the point already shown, and steps stop at the plot's edges. Keys the chart can't act on go on to the widgets above it, and a chart with none of these behaviours isn't focusable. Screen readers hear the chart as focusable, and can focus it.

The plot is never mirrored: in right-to-left locales too, x grows to the right, and Right and Up show larger values. Tick labels and the legend follow the text direction.

## Legend

```dart
LvCartesianChart(
  legend: const LvLegend(), // below the chart; top, left and right also work
  series: series,
)
```

The legend shows each series' name (or "Series n") beside a swatch drawn like the series: a line, a filled area, a bar or a marker. Tapping an item, or pressing Enter or Space on a focused one, hides its series and shows it again. A hidden series is not drawn, leaves the axes' ranges so they refit to the rest, and has no trackball or tooltip. Screen readers read each item as a toggle button. Turn toggling off with `toggleSeries: false`.

Which series are hidden is kept in the chart's `LvChartController`, so an app can do the same: `controller.toggleSeries(1)`, `controller.setSeriesHidden(1, hidden: true)`, `controller.showAllSeries()`, or `LvChartController(hiddenSeries: [1])` to start with one hidden.

`itemBuilder:` replaces each item. It gets an `LvLegendItem` (series, colour, label, whether it is hidden); the legend still adds tapping, focus and screen reader support around it, and `LvLegendTile(item: item)` is the default. The text follows `LvChartThemeData.legendTextStyle`.

## Sparklines

```dart
SizedBox(
  width: 120,
  height: 28,
  child: LvSparkline.values(
    prices, // a List<double> or Float64List; x is the index
    markers: const LvSparklineMarkers(last: true, high: true, low: true),
  ),
)
```

`LvSparkline` is a small chart with no axes, labels or grid, for table cells, KPI tiles and inline text. `LvSparkline(data: ...)` takes any `LvXYData`. `LvSparkline.values(list)` takes y values and uses the index as x, and reads the list in place.

| Option | Does |
| --- | --- |
| `kind` | `LvSparklineKind.line` (the default), `area` or `bar` |
| `color`, `lineWidth` | Replace the theme's first palette colour and its line width |
| `fillColor` | An area's fill; by default the colour at 25% opacity |
| `baseline` | Where an area fills to and bars grow from: 0 by default, or null for the bottom edge |
| `yRange` | A fixed range, so the rows of a table share one scale |
| `markers` | Dots on the first, last, high and low points; on bars, the marked bar takes the marker's colour |
| `referenceLine` | A horizontal line at a value, `LvSparklineReferenceLine(100)`, or at the average, `LvSparklineReferenceLine.average()` |
| `semanticLabel` | What screen readers say. By default a summary such as "Sparkline, 30 points, low 12, high 48, last 41"; an empty string hides it |

The y range fits the data, the baseline and the reference line unless `yRange` is given. A sparkline fills its constraints, and takes 100 by 24 along an unbounded axis, such as the height in a `ListView`. Inside text, give it a width with a `SizedBox`, or it takes the paragraph's.

It reads every point once per data object, for the range and the markers. After that it draws like the line series: each pixel column keeps its first, lowest, highest and last points, so drawing cost follows the sparkline's width, not the point count. It makes no widget or object per point and adds no repaint boundary, so hundreds fit in a scrolling list. To show changed values, pass a new data object or list. A sparkline over an `LvSeriesController`'s data redraws by itself as points arrive.

## Streaming

![Three sensors streaming 1,000 points a second each](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/clips/live-stream.gif)

Live data goes into an `LvSeriesController`, which keeps the newest points in a ring buffer of fixed capacity:

```dart
final LvSeriesController live = LvSeriesController(capacity: 10000);

LvCartesianChart(
  followBehavior: const LvFollowBehavior(span: 10), // the newest 10 x units
  series: <LvCartesianSeries>[LvLineSeries(data: live.data)],
)

// From a timer, a stream or a socket:
live.append(t, value);
live.appendAll(times, values); // a batch, such as two Float64Lists
```

- Once the buffer is full, each new point drops the oldest. Memory stays at 16 bytes per point of capacity, and no object is made per point.
- x must not decrease from point to point. Debug builds check each append.
- The chart redraws once per frame, however many points arrive in it. The controller tells its listeners at the start of the next frame, never during build or layout.
- The axes refit to the points held. The y range is kept up to date as points arrive, without reading every point. So are the smallest gap between x values, which sets bar widths, and the smallest positive y, where a log y-axis starts: each frame reads only the new points, plus every point again on the rare frame when the smallest value leaves the buffer. Evenly spaced bars never need that.
- `live.data` is an `LvXYRingBuffer`: an `LvXYData` like the others, so every series type, the trackball and the tooltip read it. A shown tooltip stays on its point until that point is dropped.
- `live.clear()` removes every point. Dispose of the controller when done.

`LvFollowBehavior(span: ...)` keeps the newest points in view. The x-axis shows the last `span` of the data, in x values (milliseconds on a time axis). Until the data covers a span, it starts at the left edge and grows to the right. The y-axis fits every point held, not just the visible ones.

Following is how the chart picks its x range while the controller's `xRange` is null. A zoom or pan stops it and leaves the view where the gesture put it; zooming all the way out shows every point held. Panning back to the newest points (the view's right edge within a pixel of them, by drag, wheel, arrow key or screen reader scroll) follows again, at the behaviour's span even if the view was zoomed. A zoom that ends at the newest points keeps its span and doesn't follow. `controller.reset()` follows again too, so a "Live" button can call it.

## Status

0.1.0 has the v1 chart scope: line, step, area, bar and scatter series with numeric, log, time and category axes, custom drawing with series renderers, zoom and pan, the trackball and tooltip, keyboard control, the legend, live streaming, LTTB downsampling and sparklines. The numbers are from a Mac and a Pixel 7 Pro ([results](https://github.com/lumaviz/lumaviz-flutter/blob/main/apps/bench/results/summary.md)). The plan's mid-range and low-end reference phones follow in a later release; they will be slower.
