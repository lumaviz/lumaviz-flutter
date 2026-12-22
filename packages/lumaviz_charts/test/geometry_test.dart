import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_charts/src/geometry.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

Float32List _pts(List<double> values) => Float32List.fromList(values);

double _length(Path path) =>
    path.computeMetrics().fold(0, (double sum, PathMetric m) => sum + m.length);

Offset _at(Path path, double distance) =>
    path.computeMetrics().first.getTangentForOffset(distance)!.position;

void main() {
  // (0, 0) -> (10, 10) -> (20, 0)
  final Float32List zigzag = _pts(<double>[0, 0, 10, 10, 20, 0]);

  test('linePath joins the points', () {
    final Path path = linePath(zigzag, 3);
    expect(path.getBounds(), const Rect.fromLTRB(0, 0, 20, 10));
    expect(_length(path), closeTo(28.28, 0.01));
  });

  group('stepPath', () {
    test('steps after each point by default', () {
      final Path path = stepPath(zigzag, 3, LvStepMode.after);
      expect(_length(path), closeTo(40, 1e-6));
      expect(_at(path, 5), const Offset(5, 0));
      expect(_at(path, 15), const Offset(10, 5));
    });

    test('steps at the previous point in before mode', () {
      final Path path = stepPath(zigzag, 3, LvStepMode.before);
      expect(_length(path), closeTo(40, 1e-6));
      expect(_at(path, 5), const Offset(0, 5));
    });

    test('steps halfway in middle mode', () {
      final Path path = stepPath(zigzag, 3, LvStepMode.middle);
      expect(_length(path), closeTo(40, 1e-6));
      expect(_at(path, 5), const Offset(5, 0));
      expect(_at(path, 10), const Offset(5, 5));
      expect(_at(path, 17), const Offset(7, 10));
    });
  });

  test('areaPath closes the line down to the baseline', () {
    final Path path = areaPath(zigzag, 3, 30);
    expect(path.getBounds(), const Rect.fromLTRB(0, 0, 20, 30));
    expect(path.contains(const Offset(10, 20)), isTrue);
    expect(path.contains(const Offset(10, 5)), isFalse, reason: 'above line');
  });

  test('barSegments runs from the baseline to each point', () {
    // Baseline at y = 5: the first bar points down, the second up.
    final Float32List out = Float32List(8);
    expect(barSegments(_pts(<double>[0, 10, 20, 0]), 2, 5, out), 2);
    expect(out, <double>[0, 5, 0, 10, 20, 0, 20, 5]);
  });

  test('barSegments merges points that share a pixel column', () {
    // A reduced column at x = 3 (first, lowest, highest, last), then x = 4.
    final Float32List pts = _pts(<double>[3, 8, 3, 12, 3, 2, 3, 9, 4, 7]);
    final Float32List out = Float32List(20);
    expect(barSegments(pts, 5, 10, out), 2);
    expect(out.sublist(0, 8), <double>[3, 2, 3, 12, 4, 7, 4, 10]);
  });

  test('smallestGap skips repeated x values', () {
    LvXYData data(List<double> xs) =>
        LvXYColumns(x: Float64List.fromList(xs), y: Float64List(xs.length));
    expect(smallestGap(data(<double>[0, 2, 2, 3, 10])), 1);
    expect(smallestGap(data(<double>[4])), isNull);
    expect(smallestGap(data(<double>[])), isNull);
    expect(smallestGap(data(<double>[1, 1])), isNull);
  });

  group('ScatterProjector', () {
    const LvXYWindow window = LvXYWindow(
      xStart: 0,
      xEnd: 100,
      yStart: 0,
      yEnd: 100,
      left: 10,
      top: 20,
      width: 100,
      height: 100,
    );

    LvXYData points(List<double> xs, List<double> ys, {bool sorted = false}) =>
        LvXYColumns(
          x: Float64List.fromList(xs),
          y: Float64List.fromList(ys),
          sortedByX: sorted,
        );

    test('maps points onto the screen, y up', () {
      final Float32List out = ScatterProjector().project(
        points(<double>[0, 100, 50], <double>[0, 100, 25]),
        window,
        0,
      );
      expect(out, <double>[10, 120, 110, 20, 60, 95]);
    });

    test('keeps one point per pixel', () {
      final Float32List out = ScatterProjector().project(
        points(<double>[50, 50.2, 50.4, 70], <double>[50.2, 50.4, 50.6, 50.2]),
        window,
        0,
      );
      expect(out.length ~/ 2, 2);
    });

    test('keeps markers that reach into the window, and skips the rest', () {
      final LvXYData data = points(
        <double>[-2, -5, 50, 103, 50, double.nan],
        <double>[50, 50, -3, 50, 200, 50],
      );
      expect(ScatterProjector().project(data, window, 3).length ~/ 2, 3);
      expect(ScatterProjector().project(data, window, 0), isEmpty);
    });

    test('searches sorted data, including repeated x at the edge', () {
      final LvXYData data = points(
        <double>[-50, 10, 100, 100, 100, 400],
        <double>[50, 50, 10, 20, 30, 50],
        sorted: true,
      );
      expect(ScatterProjector().project(data, window, 0).length ~/ 2, 4);
    });

    test('starts each frame afresh', () {
      final ScatterProjector projector = ScatterProjector();
      final LvXYData data = points(<double>[50], <double>[50]);
      expect(projector.project(data, window, 0).length, 2);
      expect(projector.project(data, window, 0).length, 2);
    });
  });

  group('LttbProjector', () {
    // 10,000 points over a 100-pixel plot.
    const int n = 10000;
    final LvXYColumns data = LvXYColumns(
      x: Float64List.fromList(<double>[for (int i = 0; i < n; i++) i / 10]),
      y: Float64List.fromList(<double>[
        for (int i = 0; i < n; i++) (i * 7919 % 101).toDouble(),
      ]),
    );
    LvXYWindow window(double start, double end) => LvXYWindow(
      xStart: start,
      xEnd: end,
      yStart: 0,
      yEnd: 100,
      left: 10,
      top: 20,
      width: 100,
      height: 50,
    );

    test('keeps a point per pixel column, from beyond each edge', () {
      final LvXYWindow w = window(100, 500);
      final Float32List out = Float32List(w.capacity);
      final int m = LttbProjector().project(data, w, out);
      expect(m, 102);
      // The visible points run from just before x = 100 to just after 500.
      final Int32List kept = LvLttb.select(data, 102, start: 999, end: 5001);
      for (int k = 0; k < m; k++) {
        final int i = kept[k];
        expect(out[2 * k], closeTo(10 + (data.xAt(i) - 100) / 4, 1e-3));
        expect(out[2 * k + 1], closeTo(70 - data.yAt(i) / 2, 1e-3));
      }
    });

    test('draws every point when there are few, and reuses its buffer', () {
      final LttbProjector projector = LttbProjector();
      final LvXYWindow wide = window(0, 1000);
      final Float32List out = Float32List(wide.capacity);
      expect(projector.project(data, wide, out), 102);
      final LvXYWindow narrow = window(10, 15);
      final Float32List expected = Float32List(narrow.capacity);
      final int n = projector.project(data, narrow, out);
      expect(n, data.project(narrow, expected));
      expect(out.sublist(0, 2 * n), expected.sublist(0, 2 * n));
    });
  });
}
