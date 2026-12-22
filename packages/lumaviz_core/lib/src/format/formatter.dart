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

/// Formats dates and times with a pattern, without a locale package.
///
/// ```dart
/// LvDateTimeFormatter('d MMM yyyy, HH:mm').format(t); // '5 Jan 2026, 14:30'
/// LvDateTimeFormatter("EEE 'week' d").format(t); // 'Mon week 5'
/// ```
///
/// Pattern letters: `yyyy` and `yy` (year), `MMMM`, `MMM`, `MM` and `M`
/// (month), `dd` and `d` (day), `EEEE` and `EEE` (weekday), `HH` and `H`
/// (hour, 0 to 23), `mm` (minute), `ss` (second) and `SSS` (millisecond).
/// Text in single quotes is copied as it is, and `''` is a quote. Any other
/// character is copied too.
///
/// Names are English unless [months], [shortMonths], [weekdays] and
/// [shortWeekdays] say otherwise. For full locale support, implement
/// [LvFormatter] with a package such as `intl`.
@immutable
final class LvDateTimeFormatter implements LvFormatter<DateTime> {
  /// Creates a formatter for [pattern].
  const LvDateTimeFormatter(
    this.pattern, {
    this.months = englishMonths,
    this.shortMonths = englishShortMonths,
    this.weekdays = englishWeekdays,
    this.shortWeekdays = englishShortWeekdays,
  });

  /// Picks the shortest label that places a tick: the year on 1 January,
  /// the month name on the first of a month, the day ("Jan 5") at midnight,
  /// then the time ("14:30", "14:30:15", "14:30:15.250"). It suits axis
  /// ticks, which fall on calendar boundaries.
  static const LvFormatter<DateTime> auto = _AutoDateTimeFormatter();

  /// January to December.
  static const List<String> englishMonths = <String>[
    'January', 'February', 'March', 'April', 'May', 'June', 'July', //
    'August', 'September', 'October', 'November', 'December',
  ];

  /// Jan to Dec.
  static const List<String> englishShortMonths = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// Monday to Sunday.
  static const List<String> englishWeekdays = <String>[
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', //
    'Sunday',
  ];

  /// Mon to Sun.
  static const List<String> englishShortWeekdays = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  /// The pattern, such as `'d MMM yyyy'`.
  final String pattern;

  /// Month names for `MMMM`, January first.
  final List<String> months;

  /// Month names for `MMM`, January first.
  final List<String> shortMonths;

  /// Weekday names for `EEEE`, Monday first.
  final List<String> weekdays;

  /// Weekday names for `EEE`, Monday first.
  final List<String> shortWeekdays;

  @override
  String format(DateTime value) {
    final StringBuffer out = StringBuffer();
    int i = 0;
    while (i < pattern.length) {
      final String c = pattern[i];
      if (c == "'") {
        // Quoted text; '' inside or outside quotes is a quote.
        int j = i + 1;
        if (j < pattern.length && pattern[j] == "'") {
          out.write("'");
          i = j + 1;
          continue;
        }
        while (j < pattern.length) {
          if (pattern[j] == "'") {
            if (j + 1 < pattern.length && pattern[j + 1] == "'") {
              out.write("'");
              j += 2;
              continue;
            }
            break;
          }
          out.write(pattern[j]);
          j++;
        }
        i = j + 1;
        continue;
      }
      int run = 1;
      while (i + run < pattern.length && pattern[i + run] == c) {
        run++;
      }
      out.write(_field(value, c, run) ?? pattern.substring(i, i + run));
      i += run;
    }
    return out.toString();
  }

  String? _field(DateTime t, String letter, int run) => switch (letter) {
    'y' when run == 2 => _pad(t.year % 100, 2),
    'y' => _pad(t.year, run),
    'M' when run >= 4 => months[t.month - 1],
    'M' when run == 3 => shortMonths[t.month - 1],
    'M' => _pad(t.month, run),
    'd' => _pad(t.day, run),
    'E' when run >= 4 => weekdays[t.weekday - 1],
    'E' => shortWeekdays[t.weekday - 1],
    'H' => _pad(t.hour, run),
    'm' => _pad(t.minute, run),
    's' => _pad(t.second, run),
    'S' => _pad(t.millisecond, 3).substring(0, math.min(run, 3)),
    _ => null,
  };

  static String _pad(int value, int width) =>
      value.toString().padLeft(width, '0');

  @override
  bool operator ==(Object other) =>
      other is LvDateTimeFormatter &&
      other.pattern == pattern &&
      _same(other.months, months) &&
      _same(other.shortMonths, shortMonths) &&
      _same(other.weekdays, weekdays) &&
      _same(other.shortWeekdays, shortWeekdays);

  @override
  int get hashCode => Object.hash(
    pattern,
    Object.hashAll(months),
    Object.hashAll(shortMonths),
    Object.hashAll(weekdays),
    Object.hashAll(shortWeekdays),
  );

  static bool _same(List<String> a, List<String> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

final class _AutoDateTimeFormatter implements LvFormatter<DateTime> {
  const _AutoDateTimeFormatter();

  static const LvDateTimeFormatter _millis = LvDateTimeFormatter(
    'HH:mm:ss.SSS',
  );
  static const LvDateTimeFormatter _seconds = LvDateTimeFormatter('HH:mm:ss');
  static const LvDateTimeFormatter _minutes = LvDateTimeFormatter('HH:mm');
  static const LvDateTimeFormatter _day = LvDateTimeFormatter('MMM d');
  static const LvDateTimeFormatter _month = LvDateTimeFormatter('MMM');
  static const LvDateTimeFormatter _year = LvDateTimeFormatter('yyyy');

  @override
  String format(DateTime t) {
    final LvDateTimeFormatter f;
    if (t.millisecond != 0) {
      f = _millis;
    } else if (t.second != 0) {
      f = _seconds;
    } else if (t.minute != 0 || t.hour != 0) {
      f = _minutes;
    } else if (t.day != 1) {
      f = _day;
    } else if (t.month != 1) {
      f = _month;
    } else {
      f = _year;
    }
    return f.format(t);
  }
}
