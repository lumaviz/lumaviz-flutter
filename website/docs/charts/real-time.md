---
title: Flutter real-time charts
description: Stream thousands of points a second into a Flutter real-time chart with Lumaviz. A fixed-size ring buffer, one redraw per frame, and a view that follows the newest data.
image: images/live.png
---

# Real-time data

[[sample charts/live:stream]]

Live data goes into an `LvSeriesController`, which keeps the newest points in a ring buffer of fixed capacity:

```dart
final LvSeriesController live = LvSeriesController(capacity: 10000);

LvCartesianChart(
  followBehavior: const LvFollowBehavior(span: 10), // the newest 10 x units
  series: <LvCartesianSeries>[LvLineSeries(name: 'Sensor', data: live.data)],
)

// From a timer, a stream or a socket:
live.append(t, value);
live.appendAll(times, values); // a batch, such as two Float64Lists
```

Dispose of the controller when you're done with it.

## How it stays fast

- **Fixed memory.** Once the buffer is full, each new point drops the oldest. Memory stays at 16 bytes per point of capacity, and no object is made per point.
- **One redraw per frame.** However many points arrive in a frame, the chart redraws once. Listeners hear about changes at the start of the next frame, never during build or layout.
- **Incremental bounds.** The axes refit to the points held without reading every point: the y range, the smallest gap between x values (bar widths) and the smallest positive y (where a log axis starts) are kept up to date from the new points alone.

On a Pixel 7 Pro, five series at 1,000 points a second each take 5.5 ms a frame at p95. See [Performance](../performance.md).

## Following the newest points

`LvFollowBehavior(span: ...)` shows the last `span` of the data, in x values: milliseconds on a date-time axis. Until the data covers a span, the line grows from the left edge.

- A zoom or pan stops following and leaves the view where the user put it, so they can look back.
- Panning back to the newest points follows again.
- A zoom that ends at the newest points keeps its own span and doesn't follow.
- `controller.reset()` follows again too, so a "Live" button can call it. So does the Home key.

## Rules

- x must not decrease from point to point. Debug builds check each append.
- `live.data` is an `LvXYRingBuffer`, an `LvXYData` like the others, so every series type, the trackball and the tooltip read it.
- `live.clear()` removes every point.
- A [sparkline](sparklines.md) over a controller's data redraws by itself as points arrive.

## Options

[[options LvFollowBehavior]]

The controller, [`LvSeriesController`](https://pub.dev/documentation/lumaviz_core/latest/lumaviz_core/LvSeriesController-class.html), takes its `capacity`: the most points it keeps.
