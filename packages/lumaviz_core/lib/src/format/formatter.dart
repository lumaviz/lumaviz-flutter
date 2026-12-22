import 'dart:math' as math;

import 'package:meta/meta.dart';

/// Turns a value into the text shown for it, such as an axis label or a
/// tooltip line.
///
/// Lumaviz's own formatters have no dependencies. Locale-aware formatting
/// (grouping, month names) comes from implementing this with a package such
/// as `intl`, so the core never depends on one.
abstract interface class LvFormatter<T> {
  /// The text for [value].
  String format(T value);
}

/// Formats numbers with a fixed number of decimals, plus an optional prefix
/// and suffix.
///
/// ```dart
/// const LvNumberFormatter(decimals: 1, suffix: ' %').format(12.345); // '12.3 %'
/// ```
@immutable
final class LvNumberFormatter implements LvFormatter<double> {
  /// Creates a number formatter.
  const LvNumberFormatter({
    this.decimals = 0,
    this.prefix = '',
    this.suffix = '',
  }) : assert(decimals >= 0 && decimals <= 20, 'decimals runs from 0 to 20');

  /// A formatter with just enough decimals to tell ticks [step] apart: 0 for
  /// a step of 20, 1 for 0.5, 2 for 0.25.
  factory LvNumberFormatter.forStep(
    double step, {
    String prefix = '',
    String suffix = '',
  }) => LvNumberFormatter(
    decimals: decimalsFor(step),
    prefix: prefix,
    suffix: suffix,
  );

  /// The fewest decimals (up to 12) that show [step] exactly.
  static int decimalsFor(double step) {
    if (!step.isFinite || step <= 0) return 0;
    for (int d = 0; d <= 12; d++) {
      final double scaled = step * math.pow(10, d);
      final double whole = scaled.roundToDouble();
      // A step that rounds to 0 needs more decimals, however close it is.
      if (whole != 0 && (scaled - whole).abs() <= 1e-6 * scaled) return d;
    }
    return 12;
  }

  /// Digits after the decimal point.
  final int decimals;

  /// Text before the number, such as a currency sign.
  final String prefix;

  /// Text after the number, such as a unit.
  final String suffix;

  @override
  String format(double value) {
    final String number;
    if (value.isNaN) {
      number = 'NaN';
    } else if (value.isInfinite) {
      number = value > 0 ? '∞' : '-∞';
    } else {
      final String fixed = value.toStringAsFixed(decimals);
      // Small negatives round to "-0" or "-0.00"; show them as zero.
      number = RegExp(r'^-0(\.0*)?$').hasMatch(fixed)
          ? fixed.substring(1)
          : fixed;
    }
    return '$prefix$number$suffix';
  }

  @override
  bool operator ==(Object other) =>
      other is LvNumberFormatter &&
      other.decimals == decimals &&
      other.prefix == prefix &&
      other.suffix == suffix;

  @override
  int get hashCode => Object.hash(decimals, prefix, suffix);
}
