import 'dart:math' as math;

import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis.dart';

// Resolves the public axis types into one shape the render object lays out
// and paints: a range, ticks and labels. Positions along a log axis are
// log10 of the values ("axis space"); along the others they are the values.

/// What the data says about one axis: its span, and its smallest positive
/// value, which a log axis starts from. Null where there is no data.
final class AxisData {
  /// Creates axis data.
  const AxisData({this.min, this.max, this.positiveMin});

  /// No data.
  static const AxisData none = AxisData();

  /// The smallest value.
  final double? min;

  /// The largest value.
  final double? max;

  /// The smallest value above zero, when a log axis needs it.
  final double? positiveMin;
}

/// An axis resolved for one layout.
final class AxisLayout {
  /// Creates a resolved axis.
  AxisLayout({
    required this.log,
    required this.start,
    required this.end,
    required this.ticks,
    required this.labels,
    this.format = _plain,
    String Function(double value)? describe,
  }) : assert(labels.length == ticks.length, 'one label slot per tick'),
       describe = describe ?? format,
       from = log ? log10(start) : start,
       to = log ? log10(end) : end;

  /// A linear axis from 0 to 1 with no ticks, before the first layout.
  static final AxisLayout empty = AxisLayout(
    log: false,
    start: 0,
    end: 1,
    ticks: const <double>[],
    labels: const <String?>[],
  );

  /// Whether positions are log10 of the values.
  final bool log;

  /// The value at the start of the axis.
  final double start;

  /// The value at the end of the axis.
  final double end;

  /// The tick values.
  final List<double> ticks;

  /// The label of each tick, or null for a tick with a grid line only.
  final List<String?> labels;

  /// Formats any value along the axis as its labels do.
  final String Function(double value) format;

  /// Formats one value precisely enough to tell it from its neighbours,
  /// for tooltips: finer than [format] unless the axis has a formatter.
  final String Function(double value) describe;

  static String _plain(double value) => '$value';

  /// [start] and [end] in axis space.
  final double from;

  /// [end] in axis space.
  final double to;

  /// A value's position in axis space.
  double toAxis(double value) => log ? log10(value) : value;

  /// The value at a position in axis space.
  double fromAxis(double position) =>
      log ? math.pow(10, position).toDouble() : position;

  /// How far along the axis a value lies: 0 at the start, 1 at the end.
  double fraction(double value) => (toAxis(value) - from) / (to - from);
}

/// The base-10 logarithm, with negative infinity for values that have none.
double log10(double value) =>
    value > 0 ? math.log(value) / math.ln10 : double.negativeInfinity;

/// 10^p, exact for negative powers too (1 / 100, not 0.01 rounded).
double pow10(int p) =>
    p >= 0 ? math.pow(10, p).toDouble() : 1 / math.pow(10, -p).toDouble();

bool _isPowerOfTen(double value) {
  if (!(value > 0) || !value.isFinite) return false;
  final int p = log10(value).round();
  return (pow10(p) - value).abs() <= value * 1e-9;
}

/// Most ticks an axis makes, however many values it spans. Category axes
/// with more categories tick every second, third … category.
const int maxTicks = 1000;

/// Resolves [axis] for data spanning [data]. With a [window], the axis
/// shows exactly that range, in data values, with ticks for it.
AxisLayout resolveAxis(
  LvAxis axis,
  AxisData data, {
  (double, double)? window,
}) => switch (axis) {
  LvNumericAxis() => _numeric(axis, data, window),
  LvLogAxis() => _log(axis, data, window),
  LvDateTimeAxis() => _dateTime(axis, data, window),
  LvCategoryAxis() => _category(axis, data, window),
};

List<String?> _labelsFor<T>(
  LvAxis axis,
  List<T> ticks,
  String? Function(T tick) label,
) => <String?>[for (final T t in ticks) axis.showLabels ? label(t) : null];

AxisLayout _numeric(
  LvNumericAxis axis,
  AxisData data,
  (double, double)? window,
) {
  final (double start, double end) =
      window ?? axis.resolveRange(data.min, data.max);
  final List<double> ticks = axis.tickCount == 0
      ? const <double>[]
      : LvTicks.linear(start, end, count: axis.tickCount);
  final LvFormatter<double> formatter =
      axis.formatter ??
      LvNumberFormatter.forStep(
        LvTicks.step(start, end, count: math.max(1, axis.tickCount)),
      );
  return AxisLayout(
    log: false,
    start: start,
    end: end,
    ticks: ticks,
    labels: _labelsFor(axis, ticks, formatter.format),
    format: formatter.format,
    describe:
        axis.formatter?.format ??
        _trimmed(
          LvNumberFormatter.forStep(
            LvTicks.step(start, end, count: math.max(1, axis.tickCount)) / 100,
          ),
        ),
  );
}

AxisLayout _log(LvLogAxis axis, AxisData data, (double, double)? window) {
  final double? dataMax = data.max != null && data.max! > 0 ? data.max : null;
  double start = axis.min ?? data.positiveMin ?? (axis.max ?? 10) / 10;
  double end = axis.max ?? dataMax ?? start * 10;
  if (!(end > start)) {
    if (axis.max == null) {
      end = start * 10;
    } else if (axis.min == null) {
      start = end / 10;
    } else {
      end = start * 10;
    }
  }
  if (window != null) {
    (start, end) = window;
  } else if (axis.nice) {
    final (double niceStart, double niceEnd) = LvLogScale(domain: (start, end))
        .nice()
        .domain;
    if (axis.min == null) start = niceStart;
    if (axis.max == null) end = niceEnd;
  }
  final List<double> ticks = axis.tickCount == 0
      ? const <double>[]
      : LvLogScale(domain: (start, end)).ticks(count: axis.tickCount);
  // With multiples of each power among the ticks, label only the powers.
  final bool minor = ticks.any((double t) => !_isPowerOfTen(t));
  final String Function(double) format = axis.formatter?.format ?? _logLabel;
  return AxisLayout(
    log: true,
    start: start,
    end: end,
    ticks: ticks,
    labels: _labelsFor(
      axis,
      ticks,
      (double t) => minor && !_isPowerOfTen(t) ? null : format(t),
    ),
    format: format,
  );
}

String _logLabel(double value) {
  if (value >= 1e-4 && value < 1e6) {
    return LvNumberFormatter(decimals: LvNumberFormatter.decimalsFor(value))
        .format(value);
  }
  if (_isPowerOfTen(value)) return '1e${log10(value).round()}';
  return value.toStringAsExponential(1);
}

/// [formatter] without trailing zeros after the decimal point: two decimals
/// finer than the ticks shows 45.7 as "45.7" and 20 as "20".
String Function(double value) _trimmed(LvNumberFormatter formatter) =>
    (double value) {
      final String text = formatter.format(value);
      if (!text.contains('.')) return text;
      return text.replaceFirst(RegExp(r'\.?0+$'), '');
    };

/// A time with its date, to the precision it carries, for tooltips.
const LvFormatter<DateTime> _fullTime = _FullTimeFormatter();

final class _FullTimeFormatter implements LvFormatter<DateTime> {
  const _FullTimeFormatter();

  static const LvDateTimeFormatter _millis = LvDateTimeFormatter(
    'MMM d, yyyy HH:mm:ss.SSS',
  );
  static const LvDateTimeFormatter _seconds = LvDateTimeFormatter(
    'MMM d, yyyy HH:mm:ss',
  );
  static const LvDateTimeFormatter _minutes = LvDateTimeFormatter(
    'MMM d, yyyy HH:mm',
  );
  static const LvDateTimeFormatter _days = LvDateTimeFormatter('MMM d, yyyy');

  @override
  String format(DateTime value) =>
      (value.millisecond != 0
              ? _millis
              : value.second != 0
              ? _seconds
              : value.minute != 0 || value.hour != 0
              ? _minutes
              : _days)
          .format(value);
}

AxisLayout _dateTime(
  LvDateTimeAxis axis,
  AxisData data,
  (double, double)? window,
) {
  const double day = 24 * 60 * 60 * 1000.0;
  DateTime at(double ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms.round(), isUtc: axis.utc);
  double ms(DateTime t) => t.millisecondsSinceEpoch.toDouble();

  final double? givenStart = axis.min == null ? null : ms(axis.min!);
  final double? givenEnd = axis.max == null ? null : ms(axis.max!);
  double start = givenStart ?? data.min ?? givenEnd ?? 0;
  double end = givenEnd ?? data.max ?? givenStart ?? day;
  if (start == end) {
    if (givenStart == null) start -= day / 2;
    if (givenEnd == null) end += day / 2;
    if (start == end) end = start + day;
  }
  if (window != null) (start, end) = window;
  LvTimeScale scale = LvTimeScale(domain: (at(start), at(end)), utc: axis.utc);
  if (window == null && axis.nice && axis.tickCount > 0) {
    final (DateTime niceStart, DateTime niceEnd) = scale
        .nice(count: axis.tickCount)
        .domain;
    if (givenStart == null) start = ms(niceStart);
    if (givenEnd == null) end = ms(niceEnd);
    scale = LvTimeScale(domain: (at(start), at(end)), utc: axis.utc);
  }
  final List<DateTime> times = axis.tickCount == 0
      ? const <DateTime>[]
      : scale.timeTicks(count: axis.tickCount).values;
  final LvFormatter<DateTime> formatter =
      axis.formatter ?? LvDateTimeFormatter.auto;
  return AxisLayout(
    log: false,
    start: start,
    end: end,
    ticks: <double>[for (final DateTime t in times) ms(t)],
    labels: _labelsFor(axis, times, formatter.format),
    format: (double value) => formatter.format(at(value)),
    describe: (double value) => (axis.formatter ?? _fullTime).format(at(value)),
  );
}

AxisLayout _category(
  LvCategoryAxis axis,
  AxisData data,
  (double, double)? window,
) {
  final int count = axis.labels.isNotEmpty
      ? axis.labels.length
      : (data.max == null ? 0 : math.max(0, data.max!.floor() + 1));
  final (double start, double end) = window ?? (-0.5, math.max(count, 1) - 0.5);
  // The categories whose centres the range shows.
  final int first = math.max(0, start.ceil());
  final int last = math.min(count - 1, end.floor());
  final int shown = math.max(0, last - first + 1);
  final int stride = math.max(1, (shown / maxTicks).ceil());
  final List<int> indices = <int>[
    for (int i = first; i <= last; i += stride) i,
  ];
  String name(int i) => axis.labels.isNotEmpty ? axis.labels[i] : '$i';
  return AxisLayout(
    log: false,
    start: start,
    end: end,
    ticks: <double>[for (final int i in indices) i.toDouble()],
    labels: _labelsFor(axis, indices, name),
    describe: (double value) {
      final int i = value.round();
      return i >= 0 && i < count ? name(i) : '$i';
    },
    format: (double value) {
      final int i = value.round();
      return i >= 0 && i < count ? name(i) : '$i';
    },
  );
}
