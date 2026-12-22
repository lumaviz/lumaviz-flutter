import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

void main() {
  test('formats with fixed decimals, prefix and suffix', () {
    expect(const LvNumberFormatter().format(12.6), '13');
    expect(const LvNumberFormatter(decimals: 2).format(3.14159), '3.14');
    expect(
      const LvNumberFormatter(
        decimals: 1,
        prefix: r'$',
        suffix: 'k',
      ).format(2.25),
      r'$2.3k',
    );
  });

  test('shows small negatives as zero, not -0', () {
    expect(const LvNumberFormatter().format(-0.2), '0');
    expect(const LvNumberFormatter(decimals: 2).format(-0.001), '0.00');
    expect(const LvNumberFormatter().format(-0.0), '0');
    expect(const LvNumberFormatter().format(-1), '-1');
  });

  test('formats non-finite values', () {
    expect(const LvNumberFormatter().format(double.nan), 'NaN');
    expect(const LvNumberFormatter().format(double.infinity), '∞');
    expect(const LvNumberFormatter().format(double.negativeInfinity), '-∞');
  });

  test('chooses just enough decimals for a tick step', () {
    expect(LvNumberFormatter.decimalsFor(20), 0);
    expect(LvNumberFormatter.decimalsFor(1), 0);
    expect(LvNumberFormatter.decimalsFor(0.5), 1);
    expect(LvNumberFormatter.decimalsFor(0.1), 1);
    expect(LvNumberFormatter.decimalsFor(0.25), 2);
    expect(LvNumberFormatter.decimalsFor(2e-10), 10);
    expect(LvNumberFormatter.decimalsFor(1e-15), 12);
    expect(LvNumberFormatter.decimalsFor(0), 0);
    expect(LvNumberFormatter.decimalsFor(double.nan), 0);
    expect(LvNumberFormatter.forStep(0.2).format(0.6), '0.6');
    expect(LvNumberFormatter.forStep(5, suffix: ' ms').format(15), '15 ms');
  });

  test('has value equality', () {
    expect(
      const LvNumberFormatter(decimals: 1),
      LvNumberFormatter.forStep(0.5),
    );
    expect(
      const LvNumberFormatter(decimals: 1).hashCode,
      LvNumberFormatter.forStep(0.5).hashCode,
    );
    expect(
      const LvNumberFormatter(decimals: 1),
      isNot(const LvNumberFormatter(decimals: 1, suffix: '%')),
    );
  });
}
