import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// The points a ring buffer should hold, kept the plain way.
class _Model {
  _Model(this.capacity);

  final int capacity;
  final List<double> xs = <double>[];
  final List<double> ys = <double>[];
  int dropped = 0;

  void add(double x, double y) {
    xs.add(x);
    ys.add(y);
    _trim();
  }

  void addAll(List<double> x, List<double> y) {
    xs.addAll(x);
    ys.addAll(y);
    _trim();
  }

  void clear() {
    dropped += xs.length;
    xs.clear();
    ys.clear();
  }

  void _trim() {
    final int over = xs.length - capacity;
    if (over <= 0) return;
    xs.removeRange(0, over);
    ys.removeRange(0, over);
    dropped += over;
  }

  LvXYColumns get columns =>
      LvXYColumns(x: Float64List.fromList(xs), y: Float64List.fromList(ys));
}

void _expectSame(LvXYRingBuffer ring, _Model model) {
  expect(ring.length, model.xs.length);
  expect(ring.dropped, model.dropped);
  for (int i = 0; i < ring.length; i++) {
    expect(ring.xAt(i), model.xs[i]);
    expect(ring.yAt(i), model.ys[i]);
  }
  expect(ring.bounds(), model.columns.bounds());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('starts empty', () {
    final LvSeriesController live = LvSeriesController(capacity: 8);
    addTearDown(live.dispose);
    final LvXYRingBuffer ring = live.data;
    expect(ring.capacity, 8);
    expect(ring.length, 0);
    expect(ring.revision, 0);
    expect(ring.dropped, 0);
    expect(ring.sortedByX, isTrue);
    expect(ring.changes, same(live));
    expect(ring.bounds(), isNull);
    expect(ring.lowerBoundX(3), 0);
    final LvXYWindow window = _window(0, 10);
    expect(ring.project(window, Float32List(window.capacity)), 0);
  });

  test('keeps the newest points, oldest first', () {
    final LvSeriesController live = LvSeriesController(capacity: 4);
    addTearDown(live.dispose);
    for (int i = 0; i < 6; i++) {
      live.append(i.toDouble(), 10.0 + i);
    }
    final LvXYRingBuffer ring = live.data;
    expect(ring.length, 4);
    expect(
      <double>[for (int i = 0; i < 4; i++) ring.xAt(i)],
      <double>[2, 3, 4, 5],
    );
    expect(ring.yAt(0), 12);
    expect(ring.dropped, 2);
    expect(ring.bounds(), const LvXYBounds(2, 5, 12, 15));
    expect(() => ring.xAt(4), throwsRangeError);
    expect(() => ring.yAt(-1), throwsRangeError);
  });

  test('a batch wraps, and a long batch leaves only its newest points', () {
    final LvSeriesController live = LvSeriesController(capacity: 5);
    addTearDown(live.dispose);
    live.appendAll(<double>[0, 1, 2], <double>[5, 6, 7]);
    live.appendAll(
      Float64List.fromList(<double>[3, 4, 5, 6]),
      Float64List.fromList(<double>[1, 9, 2, 3]),
    );
    final LvXYRingBuffer ring = live.data;
    expect(
      <double>[for (int i = 0; i < 5; i++) ring.xAt(i)],
      <double>[2, 3, 4, 5, 6],
    );
    expect(ring.dropped, 2);
    expect(ring.bounds(), const LvXYBounds(2, 6, 1, 9));

    live.appendAll(
      <double>[for (int i = 10; i < 18; i++) i.toDouble()],
      <double>[for (int i = 10; i < 18; i++) -i.toDouble()],
    );
    expect(
      <double>[for (int i = 0; i < 5; i++) ring.xAt(i)],
      <double>[13, 14, 15, 16, 17],
    );
    expect(ring.dropped, 2 + 5 + 3);
    expect(ring.bounds(), const LvXYBounds(13, 17, -17, -13));
  });

  test('clear removes every point and counts them as dropped', () {
    final LvSeriesController live = LvSeriesController(capacity: 3);
    addTearDown(live.dispose);
    live.appendAll(<double>[0, 1], <double>[0, 1]);
    live.clear();
    final LvXYRingBuffer ring = live.data;
    expect(ring.length, 0);
    expect(ring.dropped, 2);
    expect(ring.bounds(), isNull);
    live.append(-5, 4);
    expect(ring.xAt(0), -5, reason: 'a cleared buffer takes any x again');
    expect(ring.bounds(), const LvXYBounds(-5, -5, 4, 4));
  });

  test('revision goes up with every change, and only then', () {
    final LvSeriesController live = LvSeriesController(capacity: 3);
    addTearDown(live.dispose);
    final LvXYRingBuffer ring = live.data;
    live.append(0, 0);
    expect(ring.revision, 1);
    live.appendAll(<double>[1, 2], <double>[1, 2]);
    expect(ring.revision, 2);
    live.appendAll(<double>[], <double>[]);
    expect(ring.revision, 2);
    live.clear();
    expect(ring.revision, 3);
    live.clear();
    expect(ring.revision, 3);
  });

  test('x must not decrease, checked in debug builds', () {
    final LvSeriesController live = LvSeriesController(capacity: 10);
    addTearDown(live.dispose);
    live.append(1.5, 0);
    expect(
      () => live.append(0.5, 0),
      throwsA(
        isA<ArgumentError>().having(
          (ArgumentError e) => e.message,
          'message',
          contains('x decreases'),
        ),
      ),
    );
    expect(
      () => live.appendAll(<double>[0.5], <double>[0]),
      throwsArgumentError,
    );
    expect(
      () => live.appendAll(<double>[2, 3, 2.5], <double>[0, 0, 0]),
      throwsA(
        isA<ArgumentError>().having(
          (ArgumentError e) => e.message,
          'message',
          contains('point 2 of the batch'),
        ),
      ),
    );
    live.append(1.5, 1); // equal x is fine
    expect(live.data.length, 2);
  });

  test('random appends, batches and clears agree with a plain list', () {
    final math.Random random = math.Random(11);
    for (final int capacity in <int>[1, 2, 3, 5, 63, 64, 100, 129, 1000]) {
      final LvSeriesController live = LvSeriesController(capacity: capacity);
      final _Model model = _Model(capacity);
      double x = 0;
      double y = 0;
      double next() {
        x += random.nextInt(3).toDouble(); // repeats some x
        y += random.nextDouble() - 0.5;
        return x;
      }

      for (int step = 0; step < 300; step++) {
        final int op = random.nextInt(20);
        if (op == 0) {
          live.clear();
          model.clear();
        } else if (op < 6) {
          final int k = random.nextInt(capacity * 2 + 2);
          final Float64List bx = Float64List(k);
          final Float64List by = Float64List(k);
          for (int i = 0; i < k; i++) {
            bx[i] = next();
            by[i] = y;
          }
          live.appendAll(bx, by);
          model.addAll(bx, by);
        } else {
          final double px = next();
          live.append(px, y);
          model.add(px, y);
        }
        expect(
          live.data.bounds(),
          model.columns.bounds(),
          reason: 'capacity $capacity, step $step',
        );
      }
      _expectSame(live.data, model);
      final LvXYColumns columns = model.columns;
      for (int k = 0; k < 50; k++) {
        final double v = random.nextDouble() * (x + 2) - 1;
        expect(live.data.lowerBoundX(v), columns.lowerBoundX(v));
      }
      live.dispose();
    }
  });

  test('bounds skip NaN, as the other forms do', () {
    final LvSeriesController live = LvSeriesController(capacity: 200);
    addTearDown(live.dispose);
    for (int i = 0; i < 300; i++) {
      live.append(i.toDouble(), i == 250 ? double.nan : (i % 7).toDouble());
    }
    expect(live.data.bounds(), const LvXYBounds(100, 299, 0, 6));
  });

  group('project', () {
    final math.Random random = math.Random(5);

    for (final (String name, int capacity, int appended)
        in <(String, int, int)>[
          ('not yet full', 5000, 3000),
          ('full, not wrapped', 5000, 5000),
          ('wrapped', 5000, 12345),
        ]) {
      test('matches typed columns over the same points: $name', () {
        final LvSeriesController live = LvSeriesController(capacity: capacity);
        addTearDown(live.dispose);
        final _Model model = _Model(capacity);
        double y = 0;
        for (int i = 0; i < appended; i++) {
          y += random.nextDouble() - 0.5;
          live.append(i.toDouble(), y);
          model.add(i.toDouble(), y);
        }
        final LvXYColumns columns = model.columns;
        final double first = columns.x.first;
        final double last = columns.x.last;
        final double span = last - first;
        for (final (double, double) range in <(double, double)>[
          (first, last), // dense: min-max columns
          (first - 10, first + span / 3), // dense, reaching past the start
          (first + span * 0.4, first + span * 0.45), // dense, the middle
          (last - 40, last + 10), // sparse, past the end
          (first + 100, first + 300), // sparse
          // Around index 2655, where the wrapped buffer's storage wraps.
          (first + 2600, first + 2750), // sparse
          (first + 2000, first + 3500), // dense
          (last + 5, last + 50), // nothing visible
        ]) {
          final LvXYWindow window = _window(range.$1, range.$2);
          final Float32List a = Float32List(window.capacity);
          final Float32List b = Float32List(window.capacity);
          final int n = live.data.project(window, a);
          expect(n, columns.project(window, b), reason: '$range');
          expect(a.sublist(0, 2 * n), b.sublist(0, 2 * n), reason: '$range');
        }
      });
    }
  });
}

LvXYWindow _window(double start, double end) => LvXYWindow(
  xStart: start,
  xEnd: end,
  yStart: -50,
  yEnd: 50,
  left: 10,
  top: 5,
  width: 300,
  height: 200,
);
