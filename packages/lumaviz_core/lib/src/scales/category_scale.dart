import 'dart:math' as math;

import 'package:meta/meta.dart';

/// Divides a range into equal bands, one per category, in domain order: the
/// scale for bar charts and other discrete axes.
///
/// ```dart
/// final LvCategoryScale<String> x = LvCategoryScale<String>(
///   domain: <String>['Q1', 'Q2', 'Q3', 'Q4'],
///   range: (0, 400),
///   paddingInner: 0.2,
///   paddingOuter: 0.1,
/// );
/// x.step; // 100.0
/// x.bandwidth; // 80.0
/// x.map('Q2'); // 110.0, the start of Q2's band
/// ```
///
/// Categories are compared with `==`; a category that appears twice keeps
/// its first band.
@immutable
final class LvCategoryScale<T> {
  /// Creates a category scale.
  ///
  /// [paddingInner] is the share of each step left empty between bands, from
  /// 0 to 1. [paddingOuter] is the space before the first band and after the
  /// last, in steps. [align] places the bands within any leftover space,
  /// from 0 (start) to 1 (end).
  LvCategoryScale({
    required List<T> domain,
    this.range = (0, 1),
    this.paddingInner = 0,
    this.paddingOuter = 0,
    this.align = 0.5,
  }) : assert(
         paddingInner >= 0 && paddingInner <= 1,
         'paddingInner is a share of a step, from 0 to 1',
       ),
       assert(paddingOuter >= 0, 'paddingOuter must not be negative'),
       assert(align >= 0 && align <= 1, 'align runs from 0 to 1'),
       domain = List<T>.unmodifiable(domain),
       _index = <T, int>{} {
    for (int i = 0; i < this.domain.length; i++) {
      _index.putIfAbsent(this.domain[i], () => i);
    }
  }

  /// The categories, in order.
  final List<T> domain;

  /// The positions the bands fill, from start to end. May run backwards.
  final (double, double) range;

  /// The share of each step left empty between bands.
  final double paddingInner;

  /// The space before the first band and after the last, in steps.
  final double paddingOuter;

  /// Where the bands sit within leftover space, from 0 (start) to 1 (end).
  final double align;

  final Map<T, int> _index;

  double get _span => (range.$2 - range.$1).abs();

  /// The distance from the start of one band to the start of the next.
  double get step {
    final int n = domain.length;
    return _span / math.max(1, n - paddingInner + paddingOuter * 2);
  }

  /// The width of each band.
  double get bandwidth => step * (1 - paddingInner);

  /// The start of the first band's position from the low end of the range.
  double get _offset {
    final int n = domain.length;
    return (_span - step * (n - paddingInner)) * align;
  }

  /// The start of [value]'s band (its low edge), or null when [value] is not
  /// in the domain.
  double? map(T value) {
    final int? i = _index[value];
    return i == null ? null : _bandStart(i);
  }

  /// The middle of [value]'s band, or null when [value] is not in the
  /// domain.
  double? center(T value) {
    final double? start = map(value);
    return start == null ? null : start + bandwidth / 2;
  }

  /// The category whose step contains [position], including the inner
  /// padding after its band, or null when [position] is outside every step.
  T? invert(double position) {
    final int n = domain.length;
    if (n == 0 || step == 0) return null;
    final double low = math.min(range.$1, range.$2) + _offset;
    final int slot = ((position - low) / step).floor();
    if (slot < 0 || slot >= n) return null;
    // The last step ends at its band; there is no inner padding after it.
    if (slot == n - 1 && position > low + slot * step + bandwidth) {
      return null;
    }
    final bool reversed = range.$2 < range.$1;
    return domain[reversed ? n - 1 - slot : slot];
  }

  double _bandStart(int i) {
    final bool reversed = range.$2 < range.$1;
    final int slot = reversed ? domain.length - 1 - i : i;
    return math.min(range.$1, range.$2) + _offset + step * slot;
  }

  /// A copy with the given fields replaced.
  LvCategoryScale<T> copyWith({
    List<T>? domain,
    (double, double)? range,
    double? paddingInner,
    double? paddingOuter,
    double? align,
  }) => LvCategoryScale<T>(
    domain: domain ?? this.domain,
    range: range ?? this.range,
    paddingInner: paddingInner ?? this.paddingInner,
    paddingOuter: paddingOuter ?? this.paddingOuter,
    align: align ?? this.align,
  );

  @override
  bool operator ==(Object other) =>
      other is LvCategoryScale<T> &&
      _listEquals(other.domain, domain) &&
      other.range == range &&
      other.paddingInner == paddingInner &&
      other.paddingOuter == paddingOuter &&
      other.align == align;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(domain),
    range,
    paddingInner,
    paddingOuter,
    align,
  );

  @override
  String toString() =>
      'LvCategoryScale(${domain.length} categories, range: $range)';
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
