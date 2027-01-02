# lumaviz_core

[![Lumaviz: charts, a data grid and gauges for Flutter](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/banner.webp)](https://lumaviz.github.io/lumaviz-flutter/)

Shared engine for Lumaviz: scales, data sources, theme tokens and behaviours used by the chart, grid and gauge packages.

Part of [Lumaviz](https://github.com/lumaviz/lumaviz-flutter): free under BSD-3-Clause, with no licence key, and built on Flutter's widgets layer.

```sh
flutter pub add lumaviz_core
```

**[Documentation](https://lumaviz.github.io/lumaviz-flutter/)** · **[Live demo](https://lumaviz.github.io/lumaviz-flutter/demo/)** · **[Playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart)** · **[Example](https://pub.dev/packages/lumaviz_core/example)**

## Scales

Scales map data onto positions (usually pixels along an axis) and back, and choose round tick values. They are pure Dart, so they work without a widget tree and in isolates.

| Scale | For | Ticks |
| --- | --- | --- |
| `LvLinearScale` | Most value axes | 1, 2 or 5 × 10ⁿ apart, as exact decimals |
| `LvLogScale` | Data over several orders of magnitude | Powers of the base, plus their multiples over short spans |
| `LvTimeScale` | Dates and times | Calendar boundaries, from milliseconds to centuries, in local time or UTC |
| `LvCategoryScale<T>` | Bars and other discrete axes | One band per category |

```dart
const LvLinearScale y = LvLinearScale(domain: (0, 120), range: (300, 0));
y.map(60); // 150.0
y.ticks(count: 6); // [0, 20, 40, 60, 80, 100, 120]

final LvTimeTicks ticks = LvTimeScale(
  domain: (DateTime(2026), DateTime(2027)),
).timeTicks(count: 12);
ticks.values; // 1 Jan 2026, 1 Feb … 1 Jan 2027, local time
ticks.interval; // LvTimeInterval(month, 1): pick a label format from it
```

`LvTicks` exposes the tick algorithm on its own, for example `LvTicks.niceDomain(0.13, 0.97)` gives `(0.1, 1.0)`.

## X/y data

Chart series read points where the app already keeps them, and nothing is copied or wrapped per point:

```dart
LvXYColumns(x: times, y: values); // two Float64Lists: fastest
LvXYMapped<Sale>(sales, x: (Sale s) => s.day.millisecondsSinceEpoch.toDouble(), y: (Sale s) => s.total);
LvXYIndexed(length: 1000, x: (int i) => i.toDouble(), y: (int i) => math.sin(i / 50));
```

`project` maps the visible points onto the screen and reduces each pixel column to its first, lowest, highest and last points, so a million points cost about as much to draw as the chart is wide. x must not decrease from point to point, which lets `project` and `lowerBoundX` binary-search the visible range. Scatter data in any order passes `sortedByX: false`.

### Live data

`LvSeriesController` keeps the newest points of a stream in an `LvXYRingBuffer`, a ring buffer of fixed capacity over two `Float64List`s:

```dart
final LvSeriesController live = LvSeriesController(capacity: 10000);
live.append(t, value);
live.appendAll(times, values); // a batch, such as two Float64Lists
live.data; // the points, oldest first: give it to a chart series
```

Once the buffer is full, each new point drops the oldest. Listeners hear about changes once per frame, never during build or layout, so the controller needs a Flutter binding. Every change raises `data.revision`: readers that cache facts about the points, such as their bounds, keep them while it stays the same. The buffer keeps its own bounds up to date in about `2 * sqrt(capacity)` steps.

### Downsampling

`LvLttb.select(data, count)` picks `count` points with Largest-Triangle-Three-Buckets (Steinarsson, 2013) and returns their indices as an `Int32List`. It always keeps the first and last points, and from each bucket the point that best keeps the line's shape. `selectInto` writes into a list you reuse. Typed columns and ring buffers are read straight from their lists.

## Formatting and theme

`LvFormatter<T>` turns values into label text. `LvNumberFormatter.forStep(0.5)` shows one decimal, and `LvDateTimeFormatter('d MMM yyyy, HH:mm')` formats times; its month and weekday names can be replaced. Locale-aware formatting plugs in by implementing `LvFormatter` with a package such as `intl`.

`LvTheme` provides `LvThemeData` to the components below it; `LvChartThemeData` holds the chart tokens (palette, axis and grid colours, label style, line width). Every theme class has `copyWith`, `lerp` and value equality.

## Help and licence

Ask in [Discussions](https://github.com/lumaviz/lumaviz-flutter/discussions), or report a bug in [Issues](https://github.com/lumaviz/lumaviz-flutter/issues). [BSD-3-Clause](https://github.com/lumaviz/lumaviz-flutter/blob/main/LICENSE), free for any use.
