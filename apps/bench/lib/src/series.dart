import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// One synthetic line series. x is the point index (ascending, evenly
/// spaced); y is a seeded random walk with noise, so every pixel column of a
/// zoomed-out chart holds a real spread of values.
class BenchSeries {
  BenchSeries._(this.xs, this.ys, this.minY, this.maxY);

  factory BenchSeries.generate(int count, {int seed = 7}) {
    final math.Random random = math.Random(seed);
    final Float64List xs = Float64List(count);
    final Float64List ys = Float64List(count);
    double walk = 0;
    double low = double.infinity;
    double high = double.negativeInfinity;
    for (int i = 0; i < count; i++) {
      walk += random.nextDouble() - 0.5;
      final double y = walk + (random.nextDouble() - 0.5) * 4;
      xs[i] = i.toDouble();
      ys[i] = y;
      low = math.min(low, y);
      high = math.max(high, y);
    }
    return BenchSeries._(xs, ys, low, high);
  }

  final Float64List xs;
  final Float64List ys;

  /// The y-axis is fixed to the data's full range for every candidate, so no
  /// candidate pays for autoscaling.
  final double minY;
  final double maxY;

  int get length => xs.length;
  double get minX => xs.first;
  double get maxX => xs.last;
  XRange get fullRange => XRange(minX, maxX);
}

/// An app's own model object, read through mappers by the mapped candidate.
class Sample {
  const Sample(this.time, this.value);

  final double time;
  final double value;
}

List<Sample> toSamples(BenchSeries series) => List<Sample>.generate(
  series.length,
  (int i) => Sample(series.xs[i], series.ys[i]),
  growable: false,
);

/// The visible x-range of a chart.
@immutable
class XRange {
  const XRange(this.start, this.end);

  final double start;
  final double end;

  double get span => end - start;

  @override
  bool operator ==(Object other) =>
      other is XRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'XRange($start, $end)';
}
