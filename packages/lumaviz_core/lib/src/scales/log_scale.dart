import 'dart:math' as math;

import 'package:meta/meta.dart';

import 'scale.dart';
import 'ticks.dart';

/// Maps numbers onto positions by their logarithm, so each power of [base]
/// gets the same space: for data that spans several orders of magnitude.
///
/// The domain must be strictly positive or strictly negative; zero has no
/// logarithm. Values on the other side of zero map to `NaN`.
///
/// ```dart
/// const LvLogScale x = LvLogScale(domain: (1, 1000), range: (0, 300));
/// x.map(10); // 100.0, to within floating-point rounding
/// x.nice(); // unchanged: 1 and 1000 are already powers of 10
/// ```
@immutable
final class LvLogScale implements LvContinuousScale<double> {
  /// Creates a log scale.
  const LvLogScale({
    this.domain = (1, 10),
    this.range = (0, 1),
    this.base = 10,
    this.clamp = false,
  }) : assert(base > 0 && base != 1, 'base must be positive and not 1');

  @override
  final (double, double) domain;

  @override
  final (double, double) range;

  /// The logarithm base. 10 by default; 2 suits sizes in bytes.
  final double base;

  /// Whether [map] and [invert] keep their results inside [range] and
  /// [domain].
  final bool clamp;

  bool get _negative => domain.$1 < 0;

  /// Logarithm in [base], mirrored for a negative domain so it increases
  /// with the value.
  double _log(double value) => _negative
      ? -math.log(-value) / math.log(base)
      : math.log(value) / math.log(base);

  double _exp(double log) => _negative
      ? -math.pow(base, -log).toDouble()
      : math.pow(base, log).toDouble();

  @override
  double map(double value) {
    final double l0 = _log(domain.$1);
    final double l1 = _log(domain.$2);
    final (double r0, double r1) = range;
    if (l0 == l1) return (r0 + r1) / 2;
    double t = (_log(value) - l0) / (l1 - l0);
    if (clamp) t = t.clamp(0.0, 1.0);
    return r0 + t * (r1 - r0);
  }

  @override
  double invert(double position) {
    final double l0 = _log(domain.$1);
    final double l1 = _log(domain.$2);
    final (double r0, double r1) = range;
    if (r0 == r1) return _exp((l0 + l1) / 2);
    double t = (position - r0) / (r1 - r0);
    if (clamp) t = t.clamp(0.0, 1.0);
    return _exp(l0 + t * (l1 - l0));
  }

  /// Ticks at powers of [base]. When the domain spans fewer powers than
  /// [count], each power's multiples are included too: 1, 2, 3 … 9, 10, 20 …
  /// for base 10.
  @override
  List<double> ticks({int count = 10}) {
    final (double start, double end) = domain;
    if (count < 1 || !start.isFinite || !end.isFinite) return <double>[];
    // Work on magnitudes from low to high, then restore sign and direction.
    final double a = start.abs();
    final double b = end.abs();
    final double low = math.min(a, b);
    final double high = math.max(a, b);
    final int first = _floorPower(low);
    final int last = _ceilPower(high);

    final List<double> magnitudes = <double>[];
    if (last - first < count && base == base.roundToDouble()) {
      final int multiples = base.toInt();
      for (int p = first; p <= last; p++) {
        for (int k = 1; k < multiples; k++) {
          final double t = _power(p, k.toDouble());
          if (t >= low && t <= high) magnitudes.add(t);
        }
      }
    } else {
      final List<double> exponents = LvTicks.linear(
        first.toDouble(),
        last.toDouble(),
        count: math.max(1, math.min(last - first, count)),
      );
      for (final double e in exponents) {
        final double t = _power(e.round(), 1);
        if (t >= low && t <= high) magnitudes.add(t);
      }
    }

    // Magnitudes ascend. Negative values descend, so flip them first.
    List<double> values = _negative
        ? <double>[for (final double m in magnitudes.reversed) -m]
        : magnitudes;
    if (end < start) values = values.reversed.toList();
    return values;
  }

  /// This scale with its domain widened to powers of [base].
  LvLogScale nice() {
    final (double start, double end) = domain;
    double widen(double value, {required bool up}) {
      final double m = value.abs();
      final int p = up ? _ceilPower(m) : _floorPower(m);
      return value < 0 ? -_power(p, 1) : _power(p, 1);
    }

    // Widen the end with the larger magnitude up and the other down.
    final bool startIsLow = start.abs() <= end.abs();
    return copyWith(
      domain: (widen(start, up: !startIsLow), widen(end, up: startIsLow)),
    );
  }

  /// `multiple * base^p`, computed so that negative powers stay exact
  /// (`2 / 100`, not `2 * 0.01`).
  double _power(int p, double multiple) => p >= 0
      ? multiple * math.pow(base, p).toDouble()
      : multiple / math.pow(base, -p).toDouble();

  /// The largest p with base^p <= value, robust to rounding in log().
  int _floorPower(double value) {
    final double raw = math.log(value) / math.log(base);
    final int nearest = raw.round();
    if (_isPower(value, nearest)) return nearest;
    return raw.floor();
  }

  /// The smallest p with base^p >= value, robust to rounding in log().
  int _ceilPower(double value) {
    final double raw = math.log(value) / math.log(base);
    final int nearest = raw.round();
    if (_isPower(value, nearest)) return nearest;
    return raw.ceil();
  }

  bool _isPower(double value, int p) =>
      (_power(p, 1) - value).abs() <= value * 1e-12;

  /// A copy with the given fields replaced.
  LvLogScale copyWith({
    (double, double)? domain,
    (double, double)? range,
    double? base,
    bool? clamp,
  }) => LvLogScale(
    domain: domain ?? this.domain,
    range: range ?? this.range,
    base: base ?? this.base,
    clamp: clamp ?? this.clamp,
  );

  @override
  bool operator ==(Object other) =>
      other is LvLogScale &&
      other.domain == domain &&
      other.range == range &&
      other.base == base &&
      other.clamp == clamp;

  @override
  int get hashCode => Object.hash(domain, range, base, clamp);

  @override
  String toString() =>
      'LvLogScale(domain: $domain, range: $range, '
      'base: $base${clamp ? ', clamp' : ''})';
}
