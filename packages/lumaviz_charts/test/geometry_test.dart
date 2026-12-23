import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_charts/src/axis_layout.dart' show log10;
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

  group('RunningSmallest', () {
    // An LvSeriesController schedules a frame for its notification.
    TestWidgetsFlutterBinding.ensureInitialized();

    // What a full read finds: the log x gap through the view a log x-axis
    // reads (the x values above zero, through log10).
    double? logGap(LvXYData data) {
      final List<double> logs = <double>[
        for (int i = 0; i < data.length; i++)
          if (data.xAt(i) > 0) log10(data.xAt(i)),
      ];
      return smallestGap(
        LvXYIndexed(length: logs.length, x: (int i) => logs[i], y: (_) => 0),
      );
    }

    void expectSame(
      Map<SmallestOf, RunningSmallest> running,
      LvXYRingBuffer data,
      String step,
    ) {
      expect(
        running[SmallestOf.xGap]!.valueIn(data),
        smallestGap(data),
        reason: 'x gap after $step',
      );
      expect(
        running[SmallestOf.logXGap]!.valueIn(data),
        logGap(data),
        reason: 'log x gap after $step',
      );
      expect(
        running[SmallestOf.positiveY]!.valueIn(data),
        smallestPositive(data, x: false),
        reason: 'positive y after $step',
      );
    }

    test('matches a full read as points arrive, leave and are cleared', () {
      final math.Random random = math.Random(7);
      for (int round = 0; round < 40; round++) {
        final int capacity = 1 + random.nextInt(40);
        final LvSeriesController live = LvSeriesController(capacity: capacity);
        addTearDown(live.dispose);
        final Map<SmallestOf, RunningSmallest> running =
            <SmallestOf, RunningSmallest>{
              for (final SmallestOf of in SmallestOf.values)
                of: RunningSmallest(of),
            };
        // Starts below zero, so a log axis skips some; gaps and y values
        // repeat, so smallest values occur more than once.
        double x = -3;
        double nextX() => x += <double>[
          0,
          0.5,
          1,
          1,
          2,
          random.nextDouble() * 3,
        ][random.nextInt(6)];
        double nextY() =>
            <double>[-1, 0, 0.25, 1, 1, 4][random.nextInt(6)] +
            (random.nextBool() ? 0 : random.nextDouble());
        expectSame(running, live.data, 'nothing');
        for (int step = 0; step < 200; step++) {
          final int op = random.nextInt(20);
          if (op == 0) {
            live.clear();
          } else if (op < 4) {
            final int k = random.nextInt(capacity * 2 + 1);
            final List<double> xs = <double>[
              for (int i = 0; i < k; i++) nextX(),
            ];
            live.appendAll(xs, <double>[for (int i = 0; i < k; i++) nextY()]);
          } else {
            live.append(nextX(), nextY());
          }
          // Some revisions go unread, as when a chart skips a frame.
          if (random.nextInt(4) > 0) expectSame(running, live.data, 'op $op');
        }
      }
    });

    test('a full read only when the smallest value leaves', () {
      final LvSeriesController live = LvSeriesController(capacity: 1000);
      addTearDown(live.dispose);
      final RunningSmallest positive = RunningSmallest(SmallestOf.positiveY);
      final math.Random random = math.Random(3);
      // A noisy signal around zero, ten points a frame for 1000 frames.
      int i = 0;
      for (int frame = 0; frame < 1000; frame++) {
        final List<double> xs = <double>[];
        final List<double> ys = <double>[];
        for (int k = 0; k < 10; k++, i++) {
          xs.add(i.toDouble());
          ys.add(math.sin(i / 50) + random.nextDouble() - 0.5);
        }
        live.appendAll(xs, ys);
        expect(
          positive.valueIn(live.data),
          smallestPositive(live.data, x: false),
        );
      }
      // A full read every 100 frames or so, rather than every frame.
      expect(positive.debugFullReads, lessThan(50));
    });

    test('evenly spaced points that keep arriving', () {
      final LvSeriesController live = LvSeriesController(capacity: 100);
      addTearDown(live.dispose);
      final RunningSmallest gap = RunningSmallest(SmallestOf.xGap);
      for (int i = 0; i < 1000; i++) {
        live.append(i * 10.0, 1);
        expect(gap.valueIn(live.data), i == 0 ? null : 10);
      }
      // A closer point arrives, and leaves again.
      live.append(9995, 1);
      expect(gap.valueIn(live.data), 5);
      for (int i = 0; i < 99; i++) {
        live.append(10000.0 + i * 10, 1);
      }
      expect(live.data.xAt(0), 9995);
      expect(gap.valueIn(live.data), 5, reason: 'still held');
      expect(gap.debugFullReads, 1, reason: 'only the first read');
      live.append(10990, 1);
      expect(gap.valueIn(live.data), 10);
      expect(gap.debugFullReads, 2, reason: 'the smallest gap left');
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
