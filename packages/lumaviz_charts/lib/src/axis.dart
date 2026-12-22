import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// A numeric axis for an [LvCartesianChart].
///
/// By default the axis spans the data and widens to round ticks:
///
/// ```dart
/// const LvNumericAxis(); // fits the data, about 5 ticks
/// const LvNumericAxis(min: 0, max: 100, nice: false); // exactly 0 to 100
/// LvNumericAxis(formatter: LvNumberFormatter(suffix: ' ms'));
/// ```
@immutable
final class LvNumericAxis {
  /// Creates a numeric axis.
  const LvNumericAxis({
    this.min,
    this.max,
    this.nice = true,
    this.tickCount = 5,
    this.formatter,
    this.showLabels = true,
    this.showGridLines = true,
    this.showAxisLine = true,
  }) : assert(tickCount >= 0, 'tickCount must not be negative');

  /// The value at the start of the axis. Taken from the data when null.
  final double? min;

  /// The value at the end of the axis. Taken from the data when null.
  final double? max;

  /// Whether ends taken from the data widen to the nearest ticks. Ends given
  /// as [min] or [max] are never moved.
  final bool nice;

  /// About how many ticks to show; see [LvTicks.linear].
  final int tickCount;

  /// Formats tick labels. When null, labels get just enough decimals for the
  /// tick step.
  final LvFormatter<double>? formatter;

  /// Whether to show tick labels.
  final bool showLabels;

  /// Whether to draw a grid line at each tick across the plot.
  final bool showGridLines;

  /// Whether to draw the axis line along the plot's edge.
  final bool showAxisLine;

  /// The axis range for data spanning [dataMin] to [dataMax].
  ///
  /// An empty span (one value, or no data) widens by 1 on each side, so the
  /// axis still has a length.
  (double, double) resolveRange(double? dataMin, double? dataMax) {
    double start = min ?? dataMin ?? 0;
    double end = max ?? dataMax ?? 1;
    if (start == end) {
      if (min == null) start -= 1;
      if (max == null) end += 1;
      if (start == end) end = start + 1;
    }
    if (!nice) return (start, end);
    final (double niceStart, double niceEnd) = LvTicks.niceDomain(
      start,
      end,
      count: tickCount < 1 ? 5 : tickCount,
    );
    return (min == null ? niceStart : start, max == null ? niceEnd : end);
  }

  @override
  bool operator ==(Object other) =>
      other is LvNumericAxis &&
      other.min == min &&
      other.max == max &&
      other.nice == nice &&
      other.tickCount == tickCount &&
      other.formatter == formatter &&
      other.showLabels == showLabels &&
      other.showGridLines == showGridLines &&
      other.showAxisLine == showAxisLine;

  @override
  int get hashCode => Object.hash(
    min,
    max,
    nice,
    tickCount,
    formatter,
    showLabels,
    showGridLines,
    showAxisLine,
  );
}
