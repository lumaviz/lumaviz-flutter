import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// An axis of an [LvCartesianChart]: how values map along it, where its
/// ticks go and how they are labelled.
///
/// [LvNumericAxis] and [LvLogAxis] can be either axis; [LvDateTimeAxis] and
/// [LvCategoryAxis] are for the x-axis. All of them share the options here.
@immutable
sealed class LvAxis {
  const LvAxis({
    this.title,
    this.showLabels = true,
    this.showGridLines = true,
    this.showAxisLine = true,
  });

  /// What the axis measures, such as "Revenue (€)": under the labels of an
  /// x-axis, and beside those of a y-axis, reading upwards. One line, in the
  /// theme's label style, that ends in an ellipsis where the plot is too
  /// short for it. Null or empty shows none and takes no room.
  final String? title;

  /// Whether to show tick labels. Labels that would overlap are thinned to
  /// every second, third … label; an [LvCategoryAxis] shortens them first.
  final bool showLabels;

  /// Whether to draw a grid line at each tick across the plot.
  final bool showGridLines;

  /// Whether to draw the axis line along the plot's edge.
  final bool showAxisLine;

  bool _sameOptions(LvAxis other) =>
      other.title == title &&
      other.showLabels == showLabels &&
      other.showGridLines == showGridLines &&
      other.showAxisLine == showAxisLine;

  int get _optionsHash =>
      Object.hash(title, showLabels, showGridLines, showAxisLine);
}

/// An axis of continuous numbers, which either axis of a chart can use:
/// [LvNumericAxis] or [LvLogAxis].
sealed class LvValueAxis extends LvAxis {
  const LvValueAxis({
    this.fitVisible = false,
    super.title,
    super.showLabels,
    super.showGridLines,
    super.showAxisLine,
  });

  /// Whether this axis, as a chart's y-axis, fits the points in view rather
  /// than all of the data. Zooming or panning x, or following live data,
  /// then rescales y to the shown series' points between the x-axis ends,
  /// and the point just past each end, so a line leaving the plot stays
  /// inside it. Bar and area baselines count, as they do for the whole
  /// data. On the x-axis it does nothing.
  ///
  /// A y range on the chart's controller, from zooming or panning y, wins
  /// over it, and `min` and `max` still fix their ends. Sorted data is
  /// searched rather than read whole: large [LvXYColumns] go through a
  /// block summary, so a million points cost about a hundred reads a frame.
  /// Data in any order (`sortedByX: false`) keeps its whole y range.
  final bool fitVisible;
}

/// A linear numeric axis.
///
/// ![A y-axis with short dollar amounts](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-axis_format.webp)
///
/// By default the axis spans the data and widens to round ticks:
///
/// ```dart
/// const LvNumericAxis(); // fits the data, about 5 ticks
/// const LvNumericAxis(min: 0, max: 100, nice: false); // exactly 0 to 100
/// LvNumericAxis(formatter: LvNumberFormatter(suffix: ' ms'));
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/charts/axes/).
///
/// {@category Axes}
final class LvNumericAxis extends LvValueAxis {
  /// Creates a numeric axis.
  const LvNumericAxis({
    this.min,
    this.max,
    this.nice = true,
    this.tickCount = 5,
    this.formatter,
    super.fitVisible,
    super.title,
    super.showLabels,
    super.showGridLines,
    super.showAxisLine,
  }) : assert(tickCount >= 0, 'tickCount must not be negative');

  /// The value at the start of the axis. Taken from the data when null.
  final double? min;

  /// The value at the end of the axis. Taken from the data when null. Below
  /// [min], it turns a y-axis upside down; an x-axis can't run backwards.
  final double? max;

  /// Whether ends taken from the data widen to the nearest ticks. Ends given
  /// as [min] or [max] are never moved.
  final bool nice;

  /// About how many ticks to show; see [LvTicks.linear].
  final int tickCount;

  /// Formats tick labels. When null, labels get just enough decimals for the
  /// tick step.
  final LvFormatter<double>? formatter;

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
      _sameOptions(other) &&
      other.min == min &&
      other.max == max &&
      other.nice == nice &&
      other.tickCount == tickCount &&
      other.formatter == formatter &&
      other.fitVisible == fitVisible;

  @override
  int get hashCode => Object.hash(
    _optionsHash,
    min,
    max,
    nice,
    tickCount,
    formatter,
    fitVisible,
  );
}

/// A base-10 logarithmic axis, giving each power of ten the same space: for
/// data that spans several orders of magnitude.
///
/// ![Steady growth as a straight line on a log axis](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-axis_log.webp)
///
/// Ticks fall on powers of ten. When the axis spans only a few, it also
/// draws grid lines at 2, 3 … 9 times each power, and labels the powers.
/// Zero and negative values have no logarithm: on the x-axis those points
/// are skipped, and on the y-axis they are drawn below the plot, so a line
/// through one drops out of the bottom.
///
/// ```dart
/// const LvLogAxis(); // fits the positive data, widened to powers of ten
/// const LvLogAxis(min: 1, max: 1e6);
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/charts/axes/#log-axis).
///
/// {@category Axes}
final class LvLogAxis extends LvValueAxis {
  /// Creates a log axis. [min] and [max], when given, must be positive.
  const LvLogAxis({
    this.min,
    this.max,
    this.nice = true,
    this.tickCount = 5,
    this.formatter,
    super.fitVisible,
    super.title,
    super.showLabels,
    super.showGridLines,
    super.showAxisLine,
  }) : assert(min == null || min > 0, 'min must be positive'),
       assert(max == null || max > 0, 'max must be positive'),
       assert(tickCount >= 0, 'tickCount must not be negative');

  /// The value at the start of the axis. Taken from the smallest positive
  /// value in the data when null.
  final double? min;

  /// The value at the end of the axis. Taken from the data when null. Below
  /// [min], it turns a y-axis upside down; an x-axis can't run backwards.
  final double? max;

  /// Whether ends taken from the data widen to powers of ten.
  final bool nice;

  /// About how many powers of ten to label.
  final int tickCount;

  /// Formats tick labels. When null, labels are plain numbers (0.01, 1000)
  /// up to a million, and powers of ten (1e6, 1e-5) beyond.
  final LvFormatter<double>? formatter;

  @override
  bool operator ==(Object other) =>
      other is LvLogAxis &&
      _sameOptions(other) &&
      other.min == min &&
      other.max == max &&
      other.nice == nice &&
      other.tickCount == tickCount &&
      other.formatter == formatter &&
      other.fitVisible == fitVisible;

  @override
  int get hashCode => Object.hash(
    _optionsHash,
    min,
    max,
    nice,
    tickCount,
    formatter,
    fitVisible,
  );
}

/// A time axis, for an x-axis whose values are milliseconds since the epoch,
/// such as `x: (Sale s) => s.time.millisecondsSinceEpoch.toDouble()`.
///
/// ![A year of readings on a date-time axis](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-axis_time.webp)
///
/// Ticks fall on calendar boundaries (on the hour, the first of a month and
/// so on) in local time, or in UTC with [utc]. They stay on those boundaries
/// across daylight-saving changes. Labels show the shortest text that places
/// each tick: "2026", "Mar", "Mar 9", "14:30".
///
/// ```dart
/// const LvDateTimeAxis(); // exactly the data's span
/// LvDateTimeAxis(min: DateTime(2026), max: DateTime(2027));
/// const LvDateTimeAxis(formatter: LvDateTimeFormatter('d/M'));
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/charts/axes/#date-time-axis).
///
/// {@category Axes}
final class LvDateTimeAxis extends LvAxis {
  /// Creates a time axis.
  const LvDateTimeAxis({
    this.min,
    this.max,
    this.nice = false,
    this.tickCount = 5,
    this.utc = false,
    this.formatter,
    super.title,
    super.showLabels,
    super.showGridLines,
    super.showAxisLine,
  }) : assert(tickCount >= 0, 'tickCount must not be negative');

  /// The time at the start of the axis. Taken from the data when null.
  final DateTime? min;

  /// The time at the end of the axis. Taken from the data when null.
  final DateTime? max;

  /// Whether ends taken from the data widen to the nearest ticks. Off by
  /// default, since a time series usually fills its axis.
  final bool nice;

  /// About how many ticks to show.
  final int tickCount;

  /// Whether ticks fall on UTC boundaries and labels show UTC time.
  final bool utc;

  /// Formats tick labels. When null, [LvDateTimeFormatter.auto].
  final LvFormatter<DateTime>? formatter;

  @override
  bool operator ==(Object other) =>
      other is LvDateTimeAxis &&
      _sameOptions(other) &&
      other.min == min &&
      other.max == max &&
      other.nice == nice &&
      other.tickCount == tickCount &&
      other.utc == utc &&
      other.formatter == formatter;

  @override
  int get hashCode =>
      Object.hash(_optionsHash, min, max, nice, tickCount, utc, formatter);
}

/// An axis of named categories, for an x-axis whose values are category
/// indices: 0 for the first label, 1 for the next.
///
/// ![Months on a category axis](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-bar.webp)
///
/// Each category gets a band of equal width, with its label in the middle,
/// so a bar series fills 70% of each band by default.
///
/// Names too long for their bands end in an ellipsis. Bands too narrow for
/// that show every second, third … name.
///
/// ```dart
/// LvCartesianChart(
///   xAxis: const LvCategoryAxis(labels: <String>['Q1', 'Q2', 'Q3', 'Q4']),
///   series: <LvCartesianSeries>[
///     LvBarSeries(
///       data: LvXYIndexed(length: 4, x: (int i) => i.toDouble(), y: (int i) => sales[i]),
///     ),
///   ],
/// )
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/charts/axes/#category-axis).
///
/// {@category Axes}
final class LvCategoryAxis extends LvAxis {
  /// Creates a category axis.
  const LvCategoryAxis({
    this.labels = const <String>[],
    super.title,
    super.showLabels,
    super.showGridLines = false,
    super.showAxisLine,
  });

  /// The category names, in index order. When empty, the categories run
  /// from 0 to the largest x in the data, labelled by number.
  final List<String> labels;

  @override
  bool operator ==(Object other) =>
      other is LvCategoryAxis &&
      _sameOptions(other) &&
      listEquals(other.labels, labels);

  @override
  int get hashCode => Object.hash(_optionsHash, Object.hashAll(labels));
}
