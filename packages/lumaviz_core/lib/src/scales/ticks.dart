import 'dart:math' as math;

/// "Nice" tick values for numbers: steps of 1, 2 or 5 times a power of ten.
///
/// Tick values are computed as whole multiples of the step, so they come out
/// as the decimals you would write: `0.3`, not `0.30000000000000004`.
abstract final class LvTicks {
  /// The distance between ticks that [linear] would return for the same
  /// arguments, or 0 when there would be none.
  static double step(double start, double end, {int count = 10}) {
    final double increment = _increment(
      math.min(start, end),
      math.max(start, end),
      count,
    );
    if (increment == 0) return 0;
    return increment > 0 ? increment : 1 / -increment;
  }

  /// About [count] round values from [start] to [end], inclusive, in the
  /// same direction as `start` to `end`.
  ///
  /// Returns `[start]` when both ends are equal, and an empty list when
  /// [count] is less than 1 or an end is not finite.
  static List<double> linear(double start, double end, {int count = 10}) {
    if (count < 1 || !start.isFinite || !end.isFinite) return <double>[];
    if (start == end) return <double>[start];
    final bool reversed = end < start;
    final double low = reversed ? end : start;
    final double high = reversed ? start : end;
    final double increment = _increment(low, high, count);
    if (increment == 0 || !increment.isFinite) return <double>[];

    final List<double> values;
    if (increment > 0) {
      int first = (low / increment).round();
      int last = (high / increment).round();
      if (first * increment < low) first++;
      if (last * increment > high) last--;
      values = <double>[for (int i = first; i <= last; i++) i * increment];
    } else {
      // A step below 1 is held as its inverse (10 for 0.1), and ticks are
      // computed as i / inverse, which is exact where i * 0.1 is not.
      final double inverse = -increment;
      int first = (low * inverse).round();
      int last = (high * inverse).round();
      if (first / inverse < low) first++;
      if (last / inverse > high) last--;
      values = <double>[for (int i = first; i <= last; i++) i / inverse];
    }
    return reversed ? values.reversed.toList() : values;
  }

  /// [start] and [end] widened outwards to multiples of the tick step, so an
  /// axis begins and ends on a tick. Keeps the direction of `start` to `end`.
  static (double, double) niceDomain(
    double start,
    double end, {
    int count = 10,
  }) {
    if (count < 1 || !start.isFinite || !end.isFinite || start == end) {
      return (start, end);
    }
    final bool reversed = end < start;
    double low = reversed ? end : start;
    double high = reversed ? start : end;
    double previous = double.nan;
    // Widening can change the step; it settles within a few rounds.
    for (int round = 0; round < 10; round++) {
      final double increment = _increment(low, high, count);
      if (increment == previous || increment == 0) break;
      if (increment > 0) {
        low = (low / increment).floorToDouble() * increment;
        high = (high / increment).ceilToDouble() * increment;
      } else {
        low = (low * -increment).floorToDouble() / -increment;
        high = (high * -increment).ceilToDouble() / -increment;
      }
      previous = increment;
    }
    return reversed ? (high, low) : (low, high);
  }

  /// The step for about [count] ticks over `[low, high]`: positive for a step
  /// of 1 or more, and negative for the inverse of a smaller step, so that
  /// both are whole numbers.
  static double _increment(double low, double high, int count) {
    if (count < 1) return 0;
    final double raw = (high - low) / count;
    if (raw <= 0 || !raw.isFinite) return 0;
    final int power = (math.log(raw) / math.ln10).floor();
    final double error = raw / math.pow(10, power);
    final int factor = error >= math.sqrt(50)
        ? 10
        : error >= math.sqrt(10)
        ? 5
        : error >= math.sqrt2
        ? 2
        : 1;
    return power >= 0
        ? factor * math.pow(10, power).toDouble()
        : -math.pow(10, -power) / factor;
  }
}
