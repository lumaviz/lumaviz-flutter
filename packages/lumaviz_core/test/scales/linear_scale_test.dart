import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

void main() {
  const LvLinearScale scale = LvLinearScale(domain: (0, 100), range: (0, 500));

  test('maps and inverts in proportion', () {
    expect(scale.map(25), 125);
    expect(scale.invert(125), 25);
    expect(scale.map(-10), -50, reason: 'not clamped by default');
    expect(scale.invert(600), 120);
  });

  test('clamps when asked', () {
    final LvLinearScale clamped = scale.copyWith(clamp: true);
    expect(clamped.map(150), 500);
    expect(clamped.map(-10), 0);
    expect(clamped.invert(600), 100);
    expect(clamped.invert(-1), 0);
  });

  test('supports a reversed range, as for a y-axis', () {
    const LvLinearScale y = LvLinearScale(domain: (0, 10), range: (300, 0));
    expect(y.map(0), 300);
    expect(y.map(10), 0);
    expect(y.invert(150), 5);
  });

  test('maps a degenerate domain to the middle of the range', () {
    const LvLinearScale flat = LvLinearScale(domain: (5, 5), range: (0, 100));
    expect(flat.map(5), 50);
    expect(flat.map(99), 50);
    const LvLinearScale point = LvLinearScale(domain: (0, 10), range: (7, 7));
    expect(point.invert(7), 5);
  });

  test('ticks and nice', () {
    expect(scale.ticks(count: 5), <double>[0, 20, 40, 60, 80, 100]);
    const LvLinearScale ragged = LvLinearScale(domain: (1.1, 10.9));
    expect(ragged.nice(count: 5).domain, (0.0, 12.0));
    expect(ragged.nice(count: 5).range, ragged.range);
  });

  test('has value equality, copyWith and a readable toString', () {
    expect(scale, const LvLinearScale(domain: (0, 100), range: (0, 500)));
    expect(scale.hashCode, scale.copyWith().hashCode);
    expect(scale, isNot(scale.copyWith(clamp: true)));
    expect(scale.copyWith(range: (0, 1)).range, (0.0, 1.0));
    expect(scale.copyWith(domain: (2, 3)).domain, (2.0, 3.0));
    expect(scale.toString(), contains('${(0.0, 100.0)}'));
    expect(scale.copyWith(clamp: true).toString(), contains('clamp'));
    expect(const LvLinearScale().domain, (0.0, 1.0));
  });
}
