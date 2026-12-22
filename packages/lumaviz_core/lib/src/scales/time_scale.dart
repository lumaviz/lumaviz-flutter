import 'dart:math' as math;

import 'package:meta/meta.dart';

import 'scale.dart';
import 'ticks.dart';

/// Calendar units for time ticks.
enum LvTimeUnit {
  /// Milliseconds.
  millisecond,

  /// Seconds.
  second,

  /// Minutes.
  minute,

  /// Hours.
  hour,

  /// Calendar days.
  day,

  /// Weeks, starting on [LvTimeScale.weekStart].
  week,

  /// Calendar months.
  month,

  /// Calendar years.
  year,
}

/// A tick interval such as "every 15 minutes" or "every 3 months".
///
/// Ticks fall on calendar boundaries: 15-minute ticks on :00, :15, :30 and
/// :45; 3-month ticks on the first of January, April, July and October.
@immutable
final class LvTimeInterval {
  /// Creates an interval of [step] [unit]s.
  const LvTimeInterval(this.unit, [this.step = 1])
    : assert(step > 0, 'step must be positive');

  /// The calendar unit.
  final LvTimeUnit unit;

  /// How many units apart the ticks are.
  final int step;

  /// The typical length of the interval: a month counts as 30 days and a
  /// year as 365. Used to choose an interval, not to place ticks.
  Duration get approximate => switch (unit) {
    LvTimeUnit.millisecond => Duration(milliseconds: step),
    LvTimeUnit.second => Duration(seconds: step),
    LvTimeUnit.minute => Duration(minutes: step),
    LvTimeUnit.hour => Duration(hours: step),
    LvTimeUnit.day => Duration(days: step),
    LvTimeUnit.week => Duration(days: 7 * step),
    LvTimeUnit.month => Duration(days: 30 * step),
    LvTimeUnit.year => Duration(days: 365 * step),
  };

  /// The latest tick at or before [time]: in UTC when [utc] is true,
  /// otherwise in local time. Weeks start on [weekStart] (a
  /// `DateTime.monday`-style constant).
  DateTime floor(DateTime time, {bool utc = false, int weekStart = 1}) {
    final DateTime t = utc ? time.toUtc() : time.toLocal();
    DateTime make(int y, [int m = 1, int d = 1, int h = 0, int min = 0]) =>
        utc ? DateTime.utc(y, m, d, h, min) : DateTime(y, m, d, h, min);

    switch (unit) {
      case LvTimeUnit.millisecond:
      case LvTimeUnit.second:
        final int stepUs = approximate.inMicroseconds;
        final int us = t.microsecondsSinceEpoch;
        // Floor towards negative infinity, also before 1970.
        final int floored = us - (us % stepUs);
        return DateTime.fromMicrosecondsSinceEpoch(floored, isUtc: utc);
      case LvTimeUnit.minute:
        return make(t.year, t.month, t.day, t.hour, t.minute - t.minute % step);
      case LvTimeUnit.hour:
        return make(t.year, t.month, t.day, t.hour - t.hour % step);
      case LvTimeUnit.day:
        return make(t.year, t.month, t.day - (t.day - 1) % step);
      case LvTimeUnit.week:
        return make(t.year, t.month, t.day - (t.weekday - weekStart) % 7);
      case LvTimeUnit.month:
        return make(t.year, t.month - (t.month - 1) % step);
      case LvTimeUnit.year:
        return make(t.year - t.year % step);
    }
  }

  /// The tick after [tick], which must be a tick of this interval.
  ///
  /// Always later than [tick]. Around daylight-saving changes in local time,
  /// sub-day ticks can be unevenly spaced for one interval, and a repeated
  /// local hour gets one tick, not two.
  DateTime next(DateTime tick, {bool utc = false, int weekStart = 1}) {
    final DateTime t = utc ? tick.toUtc() : tick.toLocal();
    DateTime floored(DateTime time) =>
        floor(time, utc: utc, weekStart: weekStart);
    DateTime make(int y, [int m = 1, int d = 1]) =>
        utc ? DateTime.utc(y, m, d) : DateTime(y, m, d);

    switch (unit) {
      case LvTimeUnit.millisecond:
      case LvTimeUnit.second:
      case LvTimeUnit.minute:
      case LvTimeUnit.hour:
        // Step in absolute time, then put the result back on a calendar
        // boundary. A clock change can make that land on or before [tick],
        // or on a local time that does not exist; then look one step
        // further.
        for (int k = 1; k <= 3; k++) {
          final DateTime candidate = floored(t.add(approximate * k));
          if (candidate.isAfter(t) && _onBoundary(candidate, floored)) {
            return candidate;
          }
        }
        return t.add(approximate);
      case LvTimeUnit.day:
        // Flooring restarts the steps on the 1st after a month end.
        final DateTime candidate = floored(make(t.year, t.month, t.day + step));
        return candidate.isAfter(t) ? candidate : t.add(approximate);
      case LvTimeUnit.week:
      case LvTimeUnit.month:
      case LvTimeUnit.year:
        final DateTime candidate = switch (unit) {
          LvTimeUnit.week => make(t.year, t.month, t.day + 7 * step),
          LvTimeUnit.month => make(t.year, t.month + step),
          _ => make(t.year + step),
        };
        return candidate.isAfter(t) ? candidate : t.add(approximate);
    }
  }

  /// Whether [time] reads as one of this interval's ticks on the clock. A
  /// local time that does not exist (skipped by a clock change) can floor to
  /// itself without being on a boundary, such as 02:30 for 02:00.
  bool _onBoundary(DateTime time, DateTime Function(DateTime) floored) {
    final bool wholeMinute =
        time.second == 0 && time.millisecond == 0 && time.microsecond == 0;
    return switch (unit) {
      LvTimeUnit.minute => wholeMinute && time.minute % step == 0,
      LvTimeUnit.hour =>
        wholeMinute && time.minute == 0 && time.hour % step == 0,
      _ => floored(time) == time,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is LvTimeInterval && other.unit == unit && other.step == step;

  @override
  int get hashCode => Object.hash(unit, step);

  @override
  String toString() => 'LvTimeInterval(${unit.name}, $step)';
}

/// Ticks of an [LvTimeScale], with the interval they were placed at. A label
/// formatter can use [interval] to choose its format, such as "14:30" for
/// minutes or "Mar 2026" for months.
@immutable
final class LvTimeTicks {
  /// Creates a set of ticks.
  const LvTimeTicks(this.values, this.interval);

  /// The tick times, in the direction of the scale's domain.
  final List<DateTime> values;

  /// The interval the ticks fall on.
  final LvTimeInterval interval;
}

/// Maps date-times onto positions in proportion, with ticks on calendar
/// boundaries.
///
/// Ticks are placed in local time unless [utc] is true. Results of [invert]
/// and ticks are local or UTC `DateTime`s to match.
@immutable
final class LvTimeScale implements LvContinuousScale<DateTime> {
  /// Creates a time scale.
  const LvTimeScale({
    required this.domain,
    this.range = (0, 1),
    this.utc = false,
    this.clamp = false,
    this.weekStart = DateTime.monday,
  }) : assert(
         weekStart >= DateTime.monday && weekStart <= DateTime.sunday,
         'weekStart is a DateTime.monday-style constant',
       );

  /// Intervals to choose from, shortest first. Longer spans use years in
  /// steps of 1, 2 or 5 times a power of ten.
  static const List<LvTimeInterval> intervals = <LvTimeInterval>[
    LvTimeInterval(LvTimeUnit.millisecond),
    LvTimeInterval(LvTimeUnit.millisecond, 2),
    LvTimeInterval(LvTimeUnit.millisecond, 5),
    LvTimeInterval(LvTimeUnit.millisecond, 10),
    LvTimeInterval(LvTimeUnit.millisecond, 20),
    LvTimeInterval(LvTimeUnit.millisecond, 50),
    LvTimeInterval(LvTimeUnit.millisecond, 100),
    LvTimeInterval(LvTimeUnit.millisecond, 200),
    LvTimeInterval(LvTimeUnit.millisecond, 500),
    LvTimeInterval(LvTimeUnit.second),
    LvTimeInterval(LvTimeUnit.second, 5),
    LvTimeInterval(LvTimeUnit.second, 15),
    LvTimeInterval(LvTimeUnit.second, 30),
    LvTimeInterval(LvTimeUnit.minute),
    LvTimeInterval(LvTimeUnit.minute, 5),
    LvTimeInterval(LvTimeUnit.minute, 15),
    LvTimeInterval(LvTimeUnit.minute, 30),
    LvTimeInterval(LvTimeUnit.hour),
    LvTimeInterval(LvTimeUnit.hour, 3),
    LvTimeInterval(LvTimeUnit.hour, 6),
    LvTimeInterval(LvTimeUnit.hour, 12),
    LvTimeInterval(LvTimeUnit.day),
    LvTimeInterval(LvTimeUnit.day, 2),
    LvTimeInterval(LvTimeUnit.week),
    LvTimeInterval(LvTimeUnit.month),
    LvTimeInterval(LvTimeUnit.month, 3),
    LvTimeInterval(LvTimeUnit.year),
  ];

  /// More ticks than this are never generated, whatever the count.
  static const int maxTicks = 10000;

  @override
  final (DateTime, DateTime) domain;

  @override
  final (double, double) range;

  /// Whether ticks fall on UTC boundaries instead of local ones.
  final bool utc;

  /// Whether [map] and [invert] keep their results inside [range] and
  /// [domain].
  final bool clamp;

  /// The first day of a week for weekly ticks, as a `DateTime.monday`-style
  /// constant. Monday by default; it varies by locale.
  final int weekStart;

  @override
  double map(DateTime value) {
    final int d0 = domain.$1.microsecondsSinceEpoch;
    final int d1 = domain.$2.microsecondsSinceEpoch;
    final (double r0, double r1) = range;
    if (d0 == d1) return (r0 + r1) / 2;
    double t = (value.microsecondsSinceEpoch - d0) / (d1 - d0);
    if (clamp) t = t.clamp(0.0, 1.0);
    return r0 + t * (r1 - r0);
  }

  @override
  DateTime invert(double position) {
    final int d0 = domain.$1.microsecondsSinceEpoch;
    final int d1 = domain.$2.microsecondsSinceEpoch;
    final (double r0, double r1) = range;
    double t = r0 == r1 ? 0.5 : (position - r0) / (r1 - r0);
    if (clamp) t = t.clamp(0.0, 1.0);
    return DateTime.fromMicrosecondsSinceEpoch(
      (d0 + t * (d1 - d0)).round(),
      isUtc: utc,
    );
  }

  @override
  List<DateTime> ticks({int count = 10}) => timeTicks(count: count).values;

  /// About [count] ticks on calendar boundaries, with the interval chosen
  /// for them.
  LvTimeTicks timeTicks({int count = 10}) {
    final (DateTime low, DateTime high) = _ordered;
    final LvTimeInterval interval = intervalFor(count: count);
    if (count < 1) return LvTimeTicks(const <DateTime>[], interval);
    final List<DateTime> values = <DateTime>[];
    DateTime t = interval.floor(low, utc: utc, weekStart: weekStart);
    if (t.isBefore(low)) t = interval.next(t, utc: utc, weekStart: weekStart);
    while (!t.isAfter(high) && values.length < maxTicks) {
      values.add(t);
      t = interval.next(t, utc: utc, weekStart: weekStart);
    }
    return LvTimeTicks(_reversed ? values.reversed.toList() : values, interval);
  }

  /// The interval that gives closest to [count] ticks over the domain.
  LvTimeInterval intervalFor({int count = 10}) {
    final (DateTime low, DateTime high) = _ordered;
    final int span = high.microsecondsSinceEpoch - low.microsecondsSinceEpoch;
    final double target = span / math.max(1, count);
    int i = 0;
    while (i < intervals.length &&
        intervals[i].approximate.inMicroseconds < target) {
      i++;
    }
    if (i == 0) return intervals.first;
    if (i == intervals.length) {
      final double years = span / const Duration(days: 365).inMicroseconds;
      final int step = LvTicks.step(
        0,
        years,
        count: math.max(1, count),
      ).round();
      return LvTimeInterval(LvTimeUnit.year, math.max(1, step));
    }
    // Pick the neighbour closer by ratio, so 40 minutes rounds to 30, not 60.
    final double below = intervals[i - 1].approximate.inMicroseconds.toDouble();
    final double above = intervals[i].approximate.inMicroseconds.toDouble();
    return target / below < above / target ? intervals[i - 1] : intervals[i];
  }

  /// This scale with its domain widened to the ticks around it.
  LvTimeScale nice({int count = 10}) {
    final LvTimeInterval interval = intervalFor(count: count);
    final (DateTime low, DateTime high) = _ordered;
    final DateTime start = interval.floor(low, utc: utc, weekStart: weekStart);
    DateTime end = interval.floor(high, utc: utc, weekStart: weekStart);
    if (end.isBefore(high)) {
      end = interval.next(end, utc: utc, weekStart: weekStart);
    }
    return copyWith(domain: _reversed ? (end, start) : (start, end));
  }

  bool get _reversed => domain.$2.isBefore(domain.$1);

  (DateTime, DateTime) get _ordered =>
      _reversed ? (domain.$2, domain.$1) : domain;

  /// A copy with the given fields replaced.
  LvTimeScale copyWith({
    (DateTime, DateTime)? domain,
    (double, double)? range,
    bool? utc,
    bool? clamp,
    int? weekStart,
  }) => LvTimeScale(
    domain: domain ?? this.domain,
    range: range ?? this.range,
    utc: utc ?? this.utc,
    clamp: clamp ?? this.clamp,
    weekStart: weekStart ?? this.weekStart,
  );

  @override
  bool operator ==(Object other) =>
      other is LvTimeScale &&
      other.domain == domain &&
      other.range == range &&
      other.utc == utc &&
      other.clamp == clamp &&
      other.weekStart == weekStart;

  @override
  int get hashCode => Object.hash(domain, range, utc, clamp, weekStart);

  @override
  String toString() =>
      'LvTimeScale(domain: $domain, range: $range'
      '${utc ? ', utc' : ''}${clamp ? ', clamp' : ''})';
}
