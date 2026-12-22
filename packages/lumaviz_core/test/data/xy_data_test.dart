import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

class _Sample {
  const _Sample(this.t, this.v);
  final double t;
  final double v;
}

/// A random walk with noise; x is the index.
(Float64List, Float64List) _walk(int n, {int seed = 3}) {
  final math.Random random = math.Random(seed);
  final Float64List xs = Float64List(n);
  final Float64List ys = Float64List(n);
  double y = 0;
  for (int i = 0; i < n; i++) {
    y += random.nextDouble() - 0.5;
    xs[i] = i.toDouble();
    ys[i] = y + (random.nextDouble() - 0.5) * 3;
  }
  return (xs, ys);
}

void main() {
  final (Float64List xs, Float64List ys) = _walk(50000);
  final List<_Sample> samples = <_Sample>[
    for (int i = 0; i < xs.length; i++) _Sample(xs[i], ys[i]),
  ];
  final List<LvXYData> forms = <LvXYData>[
    LvXYColumns(x: xs, y: ys),
    LvXYMapped<_Sample>(samples, x: (_Sample s) => s.t, y: (_Sample s) => s.v),
    LvXYIndexed(length: xs.length, x: (int i) => xs[i], y: (int i) => ys[i]),
  ];
  final LvXYBounds bounds = forms.first.bounds()!;

  LvXYWindow window(double start, double end) => LvXYWindow(
    xStart: start,
    xEnd: end,
    yStart: bounds.minY,
    yEnd: bounds.maxY,
    left: 40,
    top: 10,
    width: 600,
    height: 300,
  );

  List<double> project(LvXYData data, LvXYWindow w) {
    final Float32List out = Float32List(w.capacity);
    final int n = data.project(w, out);
    return out.sublist(0, n * 2);
  }

  test('fixed forms never report changes', () {
    for (final LvXYData data in forms) {
      expect(data.revision, 0);
      expect(data.changes, isNull);
    }
  });

  group('bounds', () {
    test('agree across the three forms', () {
      for (final LvXYData data in forms) {
        expect(data.bounds(), bounds);
      }
      expect(bounds.minX, 0);
      expect(bounds.maxX, xs.length - 1);
    });

    test('are null for no points, and combine with union', () {
      expect(
        LvXYColumns(x: Float64List(0), y: Float64List(0)).bounds(),
        isNull,
      );
      expect(
        const LvXYBounds(0, 1, -1, 1).union(const LvXYBounds(-2, 0.5, 0, 3)),
        const LvXYBounds(-2, 1, -1, 3),
      );
      expect(
        const LvXYBounds(0, 1, 2, 3).toString(),
        contains('${0.0}..${1.0}'),
      );
      expect(
        const LvXYBounds(0, 1, 2, 3).hashCode,
        const LvXYBounds(0, 1, 2, 3).hashCode,
      );
    });
  });

  group('project', () {
    test('gives identical output for all three forms', () {
      final math.Random random = math.Random(9);
      for (int run = 0; run < 50; run++) {
        final double a = random.nextDouble() * xs.length;
        final double b = random.nextDouble() * xs.length;
        if (a == b) continue;
        final LvXYWindow w = window(math.min(a, b), math.max(a, b));
        final List<double> expected = project(forms[0], w);
        expect(project(forms[1], w), expected);
        expect(project(forms[2], w), expected);
      }
    });

    test('keeps every point when there are few per pixel column', () {
      final List<double> out = project(forms[0], window(100, 400));
      // Points 100..400 plus point 99 before the window.
      expect(out.length ~/ 2, 302);
      expect(out[0], lessThan(40), reason: 'starts left of the window');
      expect(out[2], 40, reason: 'x = 100 sits on the left edge');
      expect(out[out.length - 2], 640, reason: 'x = 400 on the right edge');
    });

    test('maps yStart to the bottom edge and yEnd to the top', () {
      final LvXYColumns flat = LvXYColumns(
        x: Float64List.fromList(<double>[0, 1]),
        y: Float64List.fromList(<double>[0, 10]),
      );
      final List<double> out = project(
        flat,
        const LvXYWindow(
          xStart: 0,
          xEnd: 1,
          yStart: 0,
          yEnd: 10,
          left: 5,
          top: 20,
          width: 100,
          height: 50,
        ),
      );
      expect(out, <double>[5, 70, 105, 20]);
    });

    test('keeps the true min and max of every pixel column', () {
      final LvXYWindow w = window(0, xs.length - 1.0);
      final List<double> out = project(forms[0], w);
      expect(out.length ~/ 2, lessThanOrEqualTo(4 * (600 + 3)));
      final double sx = w.width / (w.xEnd - w.xStart);
      final double sy = w.height / (w.yEnd - w.yStart);
      final Map<int, (double, double)> expected = <int, (double, double)>{};
      for (int i = 0; i < xs.length; i++) {
        final int c = ((xs[i] - w.xStart) * sx).floor();
        final double y = w.top + w.height - (ys[i] - w.yStart) * sy;
        final (double, double)? e = expected[c];
        expected[c] = e == null
            ? (y, y)
            : (math.min(e.$1, y), math.max(e.$2, y));
      }
      final Map<int, List<double>> actual = <int, List<double>>{};
      for (int i = 0; i < out.length; i += 2) {
        (actual[(out[i] - w.left).round()] ??= <double>[]).add(out[i + 1]);
      }
      expected.forEach((int c, (double, double) e) {
        final List<double> got = actual[c]!;
        expect(got.reduce(math.min), closeTo(e.$1, 1e-3), reason: '$c');
        expect(got.reduce(math.max), closeTo(e.$2, 1e-3), reason: '$c');
      });
    });

    test('never writes past the window capacity', () {
      final math.Random random = math.Random(11);
      for (int run = 0; run < 300; run++) {
        final double a = (random.nextDouble() * 1.2 - 0.1) * xs.length;
        final double b = (random.nextDouble() * 1.2 - 0.1) * xs.length;
        if (a == b) continue;
        for (final LvXYData data in forms) {
          project(data, window(math.min(a, b), math.max(a, b)));
        }
      }
    });

    test('writes at most one point for a window past the data', () {
      expect(
        project(forms[0], window(1e9, 2e9)).length ~/ 2,
        lessThanOrEqualTo(1),
      );
      expect(
        project(forms[0], window(-2e9, -1e9)).length ~/ 2,
        lessThanOrEqualTo(1),
      );
    });
  });

  test('rejects data whose x decreases, in debug builds', () {
    expect(
      () => LvXYColumns(
        x: Float64List.fromList(<double>[0, 2, 1]),
        y: Float64List(3),
      ),
      throwsArgumentError,
    );
    expect(
      () => LvXYMapped<double>(
        <double>[3, 1],
        x: (double v) => v,
        y: (double v) => v,
      ),
      throwsArgumentError,
    );
    expect(
      () =>
          LvXYIndexed(length: 3, x: (int i) => -i.toDouble(), y: (int i) => 0),
      throwsArgumentError,
    );
  });

  group('unsorted data', () {
    final Float64List ux = Float64List.fromList(<double>[5, -2, 9, 0]);
    final Float64List uy = Float64List.fromList(<double>[1, 4, -3, 2]);
    final List<LvXYData> unsorted = <LvXYData>[
      LvXYColumns(x: ux, y: uy, sortedByX: false),
      LvXYMapped<int>(
        <int>[0, 1, 2, 3],
        x: (int i) => ux[i],
        y: (int i) => uy[i],
        sortedByX: false,
      ),
      LvXYIndexed(
        length: 4,
        x: (int i) => ux[i],
        y: (int i) => uy[i],
        sortedByX: false,
      ),
    ];

    test('is accepted and scans x for its bounds', () {
      for (final LvXYData data in unsorted) {
        expect(data.sortedByX, isFalse);
        expect(data.bounds(), const LvXYBounds(-2, 9, -3, 4));
      }
    });

    test('cannot be projected as a line', () {
      for (final LvXYData data in unsorted) {
        expect(() => project(data, window(0, 1)), throwsStateError);
        expect(() => data.lowerBoundX(0), throwsA(isA<AssertionError>()));
      }
    });
  });

  test('lowerBoundX finds the first point at or after a value', () {
    for (final LvXYData data in forms) {
      expect(data.sortedByX, isTrue);
      expect(data.lowerBoundX(-1), 0);
      expect(data.lowerBoundX(10), 10);
      expect(data.lowerBoundX(10.5), 11);
      expect(data.lowerBoundX(1e9), data.length);
    }
  });

  test('reads points by index', () {
    for (final LvXYData data in forms) {
      expect(data.length, xs.length);
      expect(data.xAt(7), xs[7]);
      expect(data.yAt(7), ys[7]);
    }
  });

  test('LvXYWindow has value equality', () {
    expect(window(0, 10), window(0, 10));
    expect(window(0, 10).hashCode, window(0, 10).hashCode);
    expect(window(0, 10), isNot(window(0, 11)));
    expect(window(0, 10).capacity, (600 + 4) * 8);
  });
}
