import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

LvXYColumns _xy(List<double> xs, List<double> ys) =>
    LvXYColumns(x: Float64List.fromList(xs), y: Float64List.fromList(ys));

/// LTTB as Steinarsson's paper describes it, over plain lists, with integer
/// bucket bounds.
List<int> _reference(List<double> xs, List<double> ys, int count) {
  final int n = xs.length;
  if (n <= count) return <int>[for (int i = 0; i < n; i++) i];
  final int buckets = count - 2;
  int bound(int b) => b > buckets ? n : 1 + b * (n - 2) ~/ buckets;
  final List<int> kept = <int>[0];
  int a = 0;
  for (int b = 0; b < buckets; b++) {
    double avgX = 0;
    double avgY = 0;
    for (int j = bound(b + 1); j < bound(b + 2); j++) {
      avgX += xs[j];
      avgY += ys[j];
    }
    avgX /= bound(b + 2) - bound(b + 1);
    avgY /= bound(b + 2) - bound(b + 1);
    double best = -1;
    int bestIndex = bound(b);
    for (int j = bound(b); j < bound(b + 1); j++) {
      final double area =
          ((xs[a] - avgX) * (ys[j] - ys[a]) - (xs[a] - xs[j]) * (avgY - ys[a]))
              .abs() /
          2;
      if (area > best) {
        best = area;
        bestIndex = j;
      }
    }
    kept.add(bestIndex);
    a = bestIndex;
  }
  return kept..add(n - 1);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('picks the points of a hand-checked example', () {
    // Two buckets, {1, 2} and {3, 4, 5}, between the first and last points.
    // Bucket 1, from (0, 0) towards the next bucket's average (4, 13/3):
    // twice the triangle is |-4y + 13x/3|, 11.7 for point 1 and 4.7 for
    // point 2. Bucket 2, from (1, 4) towards (6, 5): |-5(y - 4) - (1 - x)|
    // is 12, 17 and 9 for points 3, 4 and 5.
    final LvXYColumns data = _xy(
      <double>[0, 1, 2, 3, 4, 5, 6],
      <double>[0, 4, 1, 2, 8, 3, 5],
    );
    expect(LvLttb.select(data, 4), <int>[0, 1, 4, 6]);
  });

  test('keeps the first and last points and lone extremes', () {
    final Float64List xs = Float64List(100);
    final Float64List ys = Float64List(100);
    for (int i = 0; i < 100; i++) {
      xs[i] = i.toDouble();
    }
    ys[30] = 10;
    ys[71] = -10;
    final Int32List kept = LvLttb.select(LvXYColumns(x: xs, y: ys), 10);
    expect(kept.length, 10);
    expect(kept.first, 0);
    expect(kept.last, 99);
    expect(kept, contains(30));
    expect(kept, contains(71));
    for (int i = 1; i < kept.length; i++) {
      expect(kept[i], greaterThan(kept[i - 1]), reason: 'ascending, unique');
    }
  });

  test('agrees with the paper on random data, in every form', () {
    final math.Random random = math.Random(9);
    const int n = 2000;
    final Float64List xs = Float64List(n);
    final Float64List ys = Float64List(n);
    double y = 0;
    for (int i = 0; i < n; i++) {
      xs[i] = i * 0.5 + random.nextInt(2);
      if (i > 0 && xs[i] < xs[i - 1]) xs[i] = xs[i - 1];
      y += random.nextDouble() - 0.5;
      ys[i] = y + (random.nextDouble() - 0.5) * 3;
    }
    // A ring buffer holding the same points, wrapped part way through: the
    // second batch overwrites the 777 oldest slots.
    final LvSeriesController live = LvSeriesController(capacity: n);
    addTearDown(live.dispose);
    live
      ..appendAll(
        List<double>.filled(777, -1e9, growable: false),
        List<double>.filled(777, 0, growable: false),
      )
      ..appendAll(xs.sublist(0, 1000), ys.sublist(0, 1000))
      ..appendAll(xs.sublist(1000), ys.sublist(1000));
    expect(live.data.dropped, 777);
    expect(live.data.xAt(0), xs[0]);
    expect(live.data.xAt(n - 1), xs[n - 1]);

    final List<LvXYData> forms = <LvXYData>[
      LvXYColumns(x: xs, y: ys),
      LvXYIndexed(length: n, x: (int i) => xs[i], y: (int i) => ys[i]),
      live.data,
    ];
    for (final int count in <int>[3, 4, 50, 333, 1999]) {
      final List<int> expected = _reference(xs, ys, count);
      for (final LvXYData data in forms) {
        expect(
          LvLttb.select(data, count),
          expected,
          reason: '${data.runtimeType}, $count points',
        );
      }
    }

    // A range inside the data: the same as LTTB over those points alone.
    final List<int> part = _reference(
      xs.sublist(500, 1500),
      ys.sublist(500, 1500),
      100,
    );
    for (final LvXYData data in forms) {
      expect(LvLttb.select(data, 100, start: 500, end: 1500), <int>[
        for (final int i in part) i + 500,
      ]);
    }
  });

  test('returns every index when the range has few points', () {
    final LvXYColumns data = _xy(<double>[0, 1, 2, 3], <double>[1, 2, 3, 4]);
    expect(LvLttb.select(data, 4), <int>[0, 1, 2, 3]);
    expect(LvLttb.select(data, 3, start: 1), <int>[1, 2, 3]);
    expect(LvLttb.select(data, 10, start: 1, end: 3), <int>[1, 2]);
    expect(LvLttb.select(data, 3, start: 2, end: 2), isEmpty);
  });

  test('writes into a reused list', () {
    final LvXYColumns data = _xy(
      <double>[for (int i = 0; i < 50; i++) i.toDouble()],
      <double>[for (int i = 0; i < 50; i++) (i % 5).toDouble()],
    );
    final Int32List out = Int32List(20);
    expect(LvLttb.selectInto(data, 20, out), 20);
    expect(out, LvLttb.select(data, 20));
    expect(LvLttb.selectInto(data, 20, out, start: 40), 10);
    expect(out.sublist(0, 10), <int>[for (int i = 40; i < 50; i++) i]);
  });

  test('checks its arguments', () {
    final LvXYColumns data = _xy(<double>[0, 1, 2, 3], <double>[1, 2, 3, 4]);
    expect(() => LvLttb.select(data, 2), throwsArgumentError);
    expect(() => LvLttb.select(data, 3, start: 3, end: 2), throwsRangeError);
    expect(() => LvLttb.select(data, 3, end: 5), throwsRangeError);
    expect(() => LvLttb.selectInto(data, 3, Int32List(2)), throwsArgumentError);
  });

  group('missing values', () {
    // 1,000 flat points with one peak, picked down to about 10 a bucket.
    List<double> flat() => List<double>.filled(1000, 1)..[505] = 50;
    final List<double> xs = <double>[for (int i = 0; i < 1000; i++) i + 0.0];

    test('beside a peak do not hide it', () {
      for (final double hole in <double>[
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        // In the peak's bucket, the one before and the one after.
        for (final int at in <int>[495, 503, 507, 515]) {
          final List<double> ys = flat()..[at] = hole;
          for (final LvXYData data in <LvXYData>[
            _xy(xs, ys),
            LvXYIndexed(length: 1000, x: (int i) => xs[i], y: (int i) => ys[i]),
          ]) {
            final Int32List kept = LvLttb.select(data, 102);
            expect(kept, contains(505), reason: '$hole at $at');
            if (hole.isNaN) {
              expect(kept, isNot(contains(at)), reason: 'a one-point gap');
            }
          }
        }
      }
    });

    test('that fill buckets are kept, and the points around them picked', () {
      final List<double> ys = flat()
        ..fillRange(200, 300, double.nan)
        ..[150] = 40
        ..[350] = -40;
      final Int32List kept = LvLttb.select(_xy(xs, ys), 102);
      expect(kept, hasLength(102));
      expect(kept, containsAll(<int>[150, 350, 505]));
      final int missing = kept.where((int i) => ys[i].isNaN).length;
      expect(missing, inInclusiveRange(9, 11));
    });

    test('and nothing else still give indices in order', () {
      final Int32List kept = LvLttb.select(
        _xy(xs, List<double>.filled(1000, double.nan)),
        50,
      );
      expect(kept, hasLength(50));
      for (int k = 1; k < 50; k++) {
        expect(kept[k], greaterThan(kept[k - 1]));
      }
    });
  });
}
