import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// The live-stream budget from `docs/plan.md`: 5 series at 1,000 points a
/// second each, with no dropped frames at 60 Hz.
const int kStreamSeries = 5;
const double kStreamRate = 1000;

/// Seconds of data the chart shows while it follows the stream.
const double kStreamSpan = 10;

/// Live series fed as a sensor stream would be: each frame appends the
/// points due since the last frame, as one batch per series, through
/// [LvSeriesController.appendAll]. x is the time in seconds; y is a seeded
/// random walk with noise, one per series.
class StreamFeed {
  StreamFeed({
    required this.capacity,
    this.seriesCount = kStreamSeries,
    this.rate = kStreamRate,
    int seed = 7,
  }) : _random = math.Random(seed),
       _walks = Float64List(seriesCount),
       controllers = List<LvSeriesController>.generate(
         seriesCount,
         (_) => LvSeriesController(capacity: capacity),
         growable: false,
       );

  /// Points each series keeps.
  final int capacity;

  /// How many series.
  final int seriesCount;

  /// Points per second, per series.
  final double rate;

  /// One controller per series.
  final List<LvSeriesController> controllers;

  final math.Random _random;
  final Float64List _walks;
  Float64List _xs = Float64List(0);
  Float64List _ys = Float64List(0);

  /// Points sent to each series since the stream started, at time 0.
  int get sent => _sent;
  int _sent = 0;

  /// Fills every series to capacity with the points just before time 0, so
  /// the stream starts with full buffers: every new point drops one.
  void prefill() => _send(-capacity, capacity);

  /// Appends the points due by [elapsed] since time 0, and returns how many
  /// each series got.
  int advance(Duration elapsed) {
    final int due = (elapsed.inMicroseconds * rate / 1e6).floor();
    final int count = due - _sent;
    if (count <= 0) return 0;
    _send(_sent, count);
    _sent = due;
    return count;
  }

  /// Sends points first … first + count - 1 to every series.
  void _send(int first, int count) {
    if (_xs.length < count) {
      _xs = Float64List(count);
      _ys = Float64List(count);
    }
    for (int j = 0; j < count; j++) {
      _xs[j] = (first + j) / rate;
    }
    final Float64List xs = Float64List.sublistView(_xs, 0, count);
    final Float64List ys = Float64List.sublistView(_ys, 0, count);
    for (int s = 0; s < seriesCount; s++) {
      double walk = _walks[s];
      for (int j = 0; j < count; j++) {
        walk += _random.nextDouble() - 0.5;
        _ys[j] = walk + (_random.nextDouble() - 0.5) * 4 + s * 20;
      }
      _walks[s] = walk;
      controllers[s].appendAll(xs, ys);
    }
  }

  void dispose() {
    for (final LvSeriesController c in controllers) {
      c.dispose();
    }
  }
}

/// A live chart of [feed]'s series, following the newest [kStreamSpan]
/// seconds. The widget is built once; new points repaint it.
class StreamChart extends StatelessWidget {
  const StreamChart({super.key, required this.feed});

  final StreamFeed feed;

  @override
  Widget build(BuildContext context) => LvCartesianChart(
    followBehavior: const LvFollowBehavior(span: kStreamSpan),
    series: <LvCartesianSeries>[
      for (final LvSeriesController c in feed.controllers)
        LvLineSeries(data: c.data, width: 1),
    ],
  );
}
