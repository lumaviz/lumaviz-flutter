import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:grid_spike/candidate_b/row_extents.dart';

void main() {
  group('FixedRowExtents', () {
    final FixedRowExtents rows = FixedRowExtents(1000000, 36);

    test('offsets and lookups', () {
      expect(rows.total, 36000000);
      expect(rows.offsetOf(900000), 32400000);
      expect(rows.rowAt(0), 0);
      expect(rows.rowAt(35.9), 0);
      expect(rows.rowAt(36), 1);
      expect(rows.rowAt(-10), 0);
      expect(rows.rowAt(1e12), 999999);
    });
  });

  group('MeasuredRowExtents', () {
    test('matches a naive prefix sum through random updates', () {
      const int count = 2000;
      final MeasuredRowExtents rows = MeasuredRowExtents(count, 54);
      final List<double> naive = List<double>.filled(count, 54);
      final math.Random random = math.Random(7);

      double prefix(int row) =>
          naive.take(row).fold(0.0, (double a, double b) => a + b);

      for (int step = 0; step < 500; step++) {
        final int row = random.nextInt(count);
        final double extent = 36 + random.nextInt(4) * 18.0;
        final double before = naive[row];
        naive[row] = extent;
        expect(rows.setExtent(row, extent), closeTo(extent - before, 1e-9));
      }

      expect(rows.total, closeTo(prefix(count), 1e-6));
      for (int row = 0; row < count; row += 37) {
        final double top = prefix(row);
        expect(
          rows.offsetOf(row),
          closeTo(top, 1e-6),
          reason: 'offsetOf($row)',
        );
        expect(rows.rowAt(top), row, reason: 'rowAt(top of $row)');
        expect(
          rows.rowAt(top + naive[row] / 2),
          row,
          reason: 'rowAt(middle of $row)',
        );
        expect(
          rows.rowAt(top + naive[row] - 0.001),
          row,
          reason: 'rowAt(bottom of $row)',
        );
      }
      expect(rows.rowAt(-1), 0);
      expect(rows.rowAt(rows.total + 100), count - 1);
    });

    test('1M rows build fast and look up in O(log n)', () {
      final Stopwatch watch = Stopwatch()..start();
      final MeasuredRowExtents rows = MeasuredRowExtents(1000000, 54);
      expect(watch.elapsedMilliseconds, lessThan(1000));
      expect(rows.rowAt(54.0 * 900000 + 1), 900000);
      rows.setExtent(10, 90);
      expect(rows.offsetOf(900000), 54.0 * 900000 + 36);
    });
  });
}
