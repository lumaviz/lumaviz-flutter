import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_bench/src/decimate.dart';
import 'package:lumaviz_bench/src/series.dart';

const Size _size = Size(800, 400);

double _time(Sample s) => s.time;
double _value(Sample s) => s.value;

/// Runs both decimators over [range] and checks they agree; returns the
/// points.
List<Offset> _decimate(BenchSeries s, List<Sample> samples, XRange range) {
  final Float32List a = Float32List(decimatedCapacity(_size));
  final Float32List b = Float32List(decimatedCapacity(_size));
  final int n = decimateColumns(s.xs, s.ys, range, s.minY, s.maxY, _size, a);
  final int m = decimateMapped<Sample>(
    samples,
    _time,
    _value,
    range,
    s.minY,
    s.maxY,
    _size,
    b,
  );
  expect(m, n, reason: 'columns and mapped agree on the count');
  expect(b.sublist(0, m * 2), a.sublist(0, n * 2));
  return <Offset>[for (int i = 0; i < n; i++) Offset(a[2 * i], a[2 * i + 1])];
}

double _screenY(BenchSeries s, double y) =>
    _size.height - (y - s.minY) * _size.height / (s.maxY - s.minY);

void main() {
  final BenchSeries series = BenchSeries.generate(100000);
  final List<Sample> samples = toSamples(series);

  test('keeps every point when there are few per pixel column', () {
    // 501 points in range (1000 to 1500), plus point 999 before it. The
    // range ends on point 1500, so that point already reaches the edge.
    List<Offset> points = _decimate(series, samples, const XRange(1000, 1500));
    expect(points, hasLength(502));
    expect(points.first.dx, lessThan(0));
    expect(points.last.dx, _size.width);
    expect(points[1].dy, closeTo(_screenY(series, series.ys[1000]), 1e-3));

    // Ending between points adds the first point past the end.
    points = _decimate(series, samples, const XRange(1000, 1500.5));
    expect(points, hasLength(503));
    expect(points.last.dx, greaterThan(_size.width));
  });

  test('keeps the true min and max of every pixel column', () {
    for (final XRange range in <XRange>[
      series.fullRange,
      const XRange(12345.5, 67890.25),
      const XRange(0, 5000),
    ]) {
      final List<Offset> points = _decimate(series, samples, range);
      expect(points.length, lessThanOrEqualTo(4 * (_size.width + 3)));

      // Brute force: screen-y extremes of the points in each column.
      final Map<int, (double, double)> expected = <int, (double, double)>{};
      final double sx = _size.width / range.span;
      for (int i = 0; i < series.length; i++) {
        final double x = series.xs[i];
        if (x < range.start || x > range.end) continue;
        final int c = ((x - range.start) * sx).floor();
        final double y = _screenY(series, series.ys[i]);
        final (double, double)? e = expected[c];
        expected[c] = e == null
            ? (y, y)
            : (math.min(e.$1, y), math.max(e.$2, y));
      }
      final Map<int, List<double>> actual = <int, List<double>>{};
      for (final Offset p in points) {
        (actual[p.dx.toInt()] ??= <double>[]).add(p.dy);
      }
      expected.forEach((int c, (double, double) e) {
        final List<double> ys = actual[c]!;
        expect(ys.reduce(math.min), closeTo(e.$1, 1e-3), reason: '$c');
        expect(ys.reduce(math.max), closeTo(e.$2, 1e-3), reason: '$c');
      });
    }
  });

  test('never writes past its capacity', () {
    final math.Random random = math.Random(1);
    for (int i = 0; i < 200; i++) {
      final double a = random.nextDouble() * series.maxX;
      final double b = random.nextDouble() * series.maxX;
      if (a == b) continue;
      _decimate(series, samples, XRange(math.min(a, b), math.max(a, b)));
    }
  });
}
