import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/src/lookup.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// x = 0, 10, 20 … 90, counting how many x values are read.
class _Counted {
  int reads = 0;

  late final LvXYIndexed data = LvXYIndexed(
    length: 10,
    x: (int i) {
      reads++;
      return i * 10.0;
    },
    y: (int i) => i.toDouble(),
  );
}

double _distanceTo(double target, double x) => (x - target).abs();

void main() {
  group('nearestByX', () {
    final LvXYData data = _Counted().data;

    test('picks the nearer neighbour of the target', () {
      double d(double x) => _distanceTo(34, x);
      expect(nearestByX(data, 34, 0, 90, distance: d), 3);
      double e(double x) => _distanceTo(36, x);
      expect(nearestByX(data, 36, 0, 90, distance: e), 4);
    });

    test('keeps to the visible range', () {
      double d(double x) => _distanceTo(-50, x);
      expect(nearestByX(data, -50, 20, 60, distance: d), 2);
      double e(double x) => _distanceTo(500, x);
      expect(nearestByX(data, 500, 20, 60, distance: e), 6);
      expect(nearestByX(data, 34, 41, 49, distance: d), -1);
      expect(nearestByX(data, 34, 60, 20, distance: d), -1);
    });

    test('scans unsorted data', () {
      final LvXYColumns unsorted = LvXYColumns(
        x: Float64List.fromList(<double>[50, 10, 30, 90]),
        y: Float64List.fromList(<double>[0, 0, 0, 0]),
        sortedByX: false,
      );
      double d(double x) => _distanceTo(28, x);
      expect(nearestByX(unsorted, 28, 0, 100, distance: d), 2);
      expect(nearestByX(unsorted, 28, 40, 100, distance: d), 0);
      expect(nearestByX(unsorted, 28, 95, 100, distance: d), -1);
    });

    test('finds nothing in empty data', () {
      final LvXYColumns empty = LvXYColumns(
        x: Float64List.fromList(<double>[]),
        y: Float64List.fromList(<double>[]),
      );
      expect(nearestByX(empty, 0, 0, 1, distance: (double x) => x), -1);
    });
  });

  group('nearestPoint', () {
    test('measures only the points in range of sorted data', () {
      final List<int> measured = <int>[];
      final (int i, double d) = nearestPoint(
        _Counted().data,
        25,
        55,
        distance: (int i) {
          measured.add(i);
          return (i - 4.2).abs();
        },
      );
      expect(i, 4);
      expect(d, closeTo(0.2, 1e-9));
      expect(measured, <int>[3, 4, 5]);
    });

    test('keeps the first of equally near points', () {
      final (int i, _) = nearestPoint(
        _Counted().data,
        0,
        90,
        distance: (int i) => i == 3 || i == 5 ? 1 : 9,
      );
      expect(i, 3);
    });

    test('scans unsorted data inside the range', () {
      final LvXYColumns unsorted = LvXYColumns(
        x: Float64List.fromList(<double>[50, 10, 30, 90]),
        y: Float64List.fromList(<double>[0, 0, 0, 0]),
        sortedByX: false,
      );
      final (int i, _) = nearestPoint(
        unsorted,
        20,
        60,
        distance: (int i) => i.toDouble(),
      );
      expect(i, 0, reason: 'index 1 is out of range');
    });

    test('finds nothing when every distance is infinite or the range is '
        'empty', () {
      final LvXYData data = _Counted().data;
      expect(nearestPoint(data, 0, 90, distance: (int i) => double.infinity), (
        -1,
        double.infinity,
      ));
      expect(nearestPoint(data, 50, 40, distance: (int i) => 0), (
        -1,
        double.infinity,
      ));
    });
  });
}
