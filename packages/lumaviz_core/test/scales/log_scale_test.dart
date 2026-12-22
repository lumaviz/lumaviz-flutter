import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

void main() {
  const LvLogScale scale = LvLogScale(domain: (1, 1000), range: (0, 300));

  test('gives each power of the base the same space', () {
    expect(scale.map(1), 0);
    expect(scale.map(10), closeTo(100, 1e-9));
    expect(scale.map(100), closeTo(200, 1e-9));
    expect(scale.invert(100), closeTo(10, 1e-9));
    expect(scale.invert(300), closeTo(1000, 1e-9));
  });

  test('supports other bases', () {
    const LvLogScale bytes = LvLogScale(
      domain: (1, 1024),
      range: (0, 10),
      base: 2,
    );
    expect(bytes.map(32), closeTo(5, 1e-9));
    expect(bytes.ticks(count: 20), contains(512.0));
  });

  test('supports a negative domain', () {
    const LvLogScale negative = LvLogScale(
      domain: (-1000, -1),
      range: (0, 300),
    );
    expect(negative.map(-1000), closeTo(0, 1e-9));
    expect(negative.map(-10), closeTo(200, 1e-9));
    expect(negative.invert(200), closeTo(-10, 1e-9));
  });

  test('maps values across zero to NaN', () {
    expect(scale.map(-5).isNaN, isTrue);
    expect(scale.map(0).isInfinite, isTrue);
  });

  test('clamps when asked', () {
    final LvLogScale clamped = scale.copyWith(clamp: true);
    expect(clamped.map(1e6), 300);
    expect(clamped.invert(-50), closeTo(1, 1e-12));
  });

  test('handles degenerate domain and range', () {
    const LvLogScale flat = LvLogScale(domain: (10, 10), range: (0, 100));
    expect(flat.map(10), 50);
    const LvLogScale point = LvLogScale(domain: (1, 100), range: (5, 5));
    expect(point.invert(5), closeTo(10, 1e-9));
  });

  group('ticks', () {
    test('include every multiple when few powers are spanned', () {
      final List<double> ticks = scale.ticks();
      expect(ticks, hasLength(28));
      expect(ticks.take(10), <double>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
      expect(ticks.last, 1000);
    });

    test('are exact below 1', () {
      const LvLogScale small = LvLogScale(domain: (0.01, 1));
      final List<double> ticks = small.ticks();
      expect(ticks, hasLength(19));
      expect(ticks.take(3), <double>[0.01, 0.02, 0.03]);
      expect(ticks, contains(0.3));
    });

    test('use powers only over many orders of magnitude', () {
      const LvLogScale wide = LvLogScale(domain: (1, 1e20));
      expect(wide.ticks(), <double>[
        for (int p = 0; p <= 20; p += 2) math.pow(10.0, p).toDouble(),
      ]);
    });

    test('stay inside the domain', () {
      const LvLogScale ragged = LvLogScale(domain: (2.5, 3e20));
      final List<double> ticks = ragged.ticks();
      expect(ticks.first, greaterThanOrEqualTo(2.5));
      expect(ticks.last, lessThanOrEqualTo(3e20));
      const LvLogScale tight = LvLogScale(domain: (2.5, 750));
      expect(tight.ticks().first, 3);
      expect(tight.ticks().last, 700);
    });

    test('follow the direction and sign of the domain', () {
      const LvLogScale reversed = LvLogScale(domain: (1000, 1));
      expect(reversed.ticks().first, 1000);
      expect(reversed.ticks().last, 1);
      const LvLogScale negative = LvLogScale(domain: (-1000, -1));
      expect(negative.ticks().first, -1000);
      expect(negative.ticks()[1], -900);
      expect(negative.ticks().last, -1);
    });

    test('work for a non-integer base', () {
      const LvLogScale natural = LvLogScale(domain: (1, 1e5), base: math.e);
      final List<double> ticks = natural.ticks(count: 5);
      expect(ticks.first, closeTo(1, 1e-12));
      for (final double t in ticks) {
        final double p = math.log(t);
        expect((p - p.round()).abs(), lessThan(1e-9));
      }
    });

    test('return nothing for count 0', () {
      expect(scale.ticks(count: 0), isEmpty);
    });
  });

  group('nice', () {
    test('widens to powers of the base', () {
      expect(const LvLogScale(domain: (2, 900)).nice().domain, (1.0, 1000.0));
      expect(const LvLogScale(domain: (900, 2)).nice().domain, (1000.0, 1.0));
      expect(const LvLogScale(domain: (-900, -2)).nice().domain, (
        -1000.0,
        -1.0,
      ));
      expect(const LvLogScale(domain: (0.03, 0.7)).nice().domain, (0.01, 1.0));
    });

    test('leaves exact powers alone despite rounding in log()', () {
      expect(const LvLogScale(domain: (1000, 1e6)).nice().domain, (
        1000.0,
        1e6,
      ));
      expect(const LvLogScale(domain: (1e-3, 1e15)).nice().domain, (
        1e-3,
        1e15,
      ));
    });
  });

  test('has value equality, copyWith and a readable toString', () {
    expect(scale, const LvLogScale(domain: (1, 1000), range: (0, 300)));
    expect(scale.hashCode, scale.copyWith().hashCode);
    expect(scale, isNot(scale.copyWith(base: 2)));
    expect(scale.copyWith(range: (1, 2)).range, (1.0, 2.0));
    expect(scale.copyWith(domain: (2, 3)).domain, (2.0, 3.0));
    expect(scale.toString(), contains('base: ${10.0}'));
    expect(scale.copyWith(clamp: true).toString(), contains('clamp'));
    expect(const LvLogScale().domain, (1.0, 10.0));
  });
}
