import 'package:meta/meta.dart';

import 'scale.dart';
import 'ticks.dart';

/// Maps numbers onto positions in proportion: the scale for most value axes.
///
/// ```dart
/// const LvLinearScale y = LvLinearScale(domain: (0, 120), range: (300, 0));
/// y.map(60); // 150.0
/// y.ticks(count: 6); // [0, 20, 40, 60, 80, 100, 120]
/// ```
@immutable
final class LvLinearScale implements LvContinuousScale<double> {
  /// Creates a linear scale.
  const LvLinearScale({
    this.domain = (0, 1),
    this.range = (0, 1),
    this.clamp = false,
  });

  @override
  final (double, double) domain;

  @override
  final (double, double) range;

  /// Whether [map] and [invert] keep their results inside [range] and
  /// [domain]. Off by default, so values outside the domain map outside the
  /// range.
  final bool clamp;

  @override
  double map(double value) {
    final (double d0, double d1) = domain;
    final (double r0, double r1) = range;
    if (d0 == d1) return (r0 + r1) / 2;
    double t = (value - d0) / (d1 - d0);
    if (clamp) t = t.clamp(0.0, 1.0);
    return r0 + t * (r1 - r0);
  }

  @override
  double invert(double position) {
    final (double d0, double d1) = domain;
    final (double r0, double r1) = range;
    if (r0 == r1) return (d0 + d1) / 2;
    double t = (position - r0) / (r1 - r0);
    if (clamp) t = t.clamp(0.0, 1.0);
    return d0 + t * (d1 - d0);
  }

  @override
  List<double> ticks({int count = 10}) =>
      LvTicks.linear(domain.$1, domain.$2, count: count);

  /// This scale with its domain widened to the nearest ticks, so an axis
  /// starts and ends on one. See [LvTicks.niceDomain].
  LvLinearScale nice({int count = 10}) =>
      copyWith(domain: LvTicks.niceDomain(domain.$1, domain.$2, count: count));

  /// A copy with the given fields replaced.
  LvLinearScale copyWith({
    (double, double)? domain,
    (double, double)? range,
    bool? clamp,
  }) => LvLinearScale(
    domain: domain ?? this.domain,
    range: range ?? this.range,
    clamp: clamp ?? this.clamp,
  );

  @override
  bool operator ==(Object other) =>
      other is LvLinearScale &&
      other.domain == domain &&
      other.range == range &&
      other.clamp == clamp;

  @override
  int get hashCode => Object.hash(domain, range, clamp);

  @override
  String toString() =>
      'LvLinearScale(domain: $domain, range: $range'
      '${clamp ? ', clamp' : ''})';
}
