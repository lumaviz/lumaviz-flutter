import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

void main() {
  group('LvTicks.linear', () {
    test('gives exact decimals, not accumulated float error', () {
      expect(LvTicks.linear(0, 1), <double>[
        0,
        0.1,
        0.2,
        0.3,
        0.4,
        0.5,
        0.6,
        0.7,
        0.8,
        0.9,
        1,
      ]);
    });

    test('picks steps of 1, 2 or 5 times a power of ten', () {
      expect(LvTicks.linear(0, 100, count: 5), <double>[
        0,
        20,
        40,
        60,
        80,
        100,
      ]);
      expect(LvTicks.linear(-0.25, 1.25, count: 6), <double>[
        -0.2,
        0,
        0.2,
        0.4,
        0.6,
        0.8,
        1,
        1.2,
      ]);
      expect(LvTicks.linear(3, 47, count: 4), <double>[10, 20, 30, 40]);
    });

    test('follows a reversed domain', () {
      expect(LvTicks.linear(1, 0, count: 5), <double>[
        1,
        0.8,
        0.6,
        0.4,
        0.2,
        0,
      ]);
    });

    test('handles very large and very small spans', () {
      expect(LvTicks.linear(0, 1e12, count: 4), <double>[
        0,
        2e11,
        4e11,
        6e11,
        8e11,
        1e12,
      ]);
      expect(LvTicks.linear(0, 1e-9, count: 5), <double>[
        0,
        2e-10,
        4e-10,
        6e-10,
        8e-10,
        1e-9,
      ]);
    });

    test('handles degenerate and invalid input', () {
      expect(LvTicks.linear(3, 3), <double>[3]);
      expect(LvTicks.linear(0, 1, count: 0), isEmpty);
      expect(LvTicks.linear(0, double.nan), isEmpty);
      expect(LvTicks.linear(double.negativeInfinity, 1), isEmpty);
    });

    test('stays inside the domain, on multiples of the step, near count', () {
      final math.Random random = math.Random(42);
      for (int run = 0; run < 2000; run++) {
        final double scale = math.pow(10, random.nextInt(16) - 8).toDouble();
        final double a = (random.nextDouble() - 0.5) * scale;
        final double b = (random.nextDouble() - 0.5) * scale;
        if (a == b) continue;
        final int count = 1 + random.nextInt(20);
        final List<double> ticks = LvTicks.linear(a, b, count: count);
        final double step = LvTicks.step(a, b, count: count);
        final double low = math.min(a, b);
        final double high = math.max(a, b);
        final String at = 'linear($a, $b, count: $count)';
        for (int i = 0; i < ticks.length; i++) {
          expect(ticks[i], inInclusiveRange(low, high), reason: at);
          final double multiple = ticks[i] / step;
          expect(
            (multiple - multiple.round()).abs(),
            lessThan(1e-6),
            reason: at,
          );
          if (i > 0) {
            expect(ticks[i] > ticks[i - 1], b > a, reason: '$at direction');
          }
        }
        // The chosen step is within a factor of about 1.6 of span / count.
        expect(ticks.length, lessThanOrEqualTo(1.6 * count + 2), reason: at);
        expect(ticks.length, greaterThanOrEqualTo(0.6 * count - 1), reason: at);
      }
    });
  });

  group('LvTicks.step', () {
    test('matches the ticks', () {
      expect(LvTicks.step(0, 1), 0.1);
      expect(LvTicks.step(0, 100, count: 5), 20);
      expect(LvTicks.step(100, 0, count: 5), 20);
      expect(LvTicks.step(0, 0), 0);
      expect(LvTicks.step(0, 1, count: 0), 0);
    });
  });

  group('LvTicks.niceDomain', () {
    test('widens outwards to ticks', () {
      expect(LvTicks.niceDomain(0.13, 0.97), (0.1, 1.0));
      expect(LvTicks.niceDomain(1.1, 10.9, count: 5), (0.0, 12.0));
      expect(LvTicks.niceDomain(-7.5, 42, count: 5), (-10.0, 50.0));
    });

    test('keeps the direction', () {
      expect(LvTicks.niceDomain(10.9, 1.1, count: 5), (12.0, 0.0));
    });

    test('leaves degenerate and invalid domains alone', () {
      expect(LvTicks.niceDomain(3, 3), (3.0, 3.0));
      expect(LvTicks.niceDomain(0, 1, count: 0), (0.0, 1.0));
      expect(LvTicks.niceDomain(0, double.infinity), (0.0, double.infinity));
    });

    test('is stable: a nice domain stays the same', () {
      final (double a, double b) = LvTicks.niceDomain(0.13, 0.97);
      expect(LvTicks.niceDomain(a, b), (a, b));
    });
  });
}
