import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// A UTC scale over [start] to [end].
LvTimeScale _utc(DateTime start, DateTime end, {double width = 1}) =>
    LvTimeScale(domain: (start, end), range: (0, width), utc: true);

void main() {
  group('map and invert', () {
    final LvTimeScale day = _utc(
      DateTime.utc(2026, 1, 1),
      DateTime.utc(2026, 1, 2),
      width: 24,
    );

    test('are proportional to elapsed time', () {
      expect(day.map(DateTime.utc(2026, 1, 1, 12)), 12);
      expect(day.invert(6), DateTime.utc(2026, 1, 1, 6));
      expect(day.invert(6).isUtc, isTrue);
    });

    test('clamp when asked', () {
      final LvTimeScale clamped = day.copyWith(clamp: true);
      expect(clamped.map(DateTime.utc(2026, 1, 3)), 24);
      expect(clamped.invert(-5), DateTime.utc(2026, 1, 1));
    });

    test('handle a degenerate domain and range', () {
      final DateTime t = DateTime.utc(2026);
      expect(_utc(t, t, width: 10).map(t), 5);
      final LvTimeScale point = LvTimeScale(
        domain: (t, t.add(const Duration(hours: 2))),
        range: (3, 3),
        utc: true,
      );
      expect(point.invert(3), DateTime.utc(2026, 1, 1, 1));
    });
  });

  group('intervalFor', () {
    LvTimeInterval pick(Duration span, int count) => _utc(
      DateTime.utc(2026),
      DateTime.utc(2026).add(span),
    ).intervalFor(count: count);

    test('chooses the interval nearest span / count', () {
      expect(
        pick(const Duration(milliseconds: 50), 10),
        const LvTimeInterval(LvTimeUnit.millisecond, 5),
      );
      expect(
        pick(const Duration(seconds: 10), 10),
        const LvTimeInterval(LvTimeUnit.second),
      );
      expect(
        pick(const Duration(hours: 1), 4),
        const LvTimeInterval(LvTimeUnit.minute, 15),
      );
      expect(
        pick(const Duration(days: 1), 8),
        const LvTimeInterval(LvTimeUnit.hour, 3),
      );
      expect(
        pick(const Duration(days: 7), 7),
        const LvTimeInterval(LvTimeUnit.day),
      );
      expect(
        pick(const Duration(days: 365), 12),
        const LvTimeInterval(LvTimeUnit.month),
      );
      expect(
        pick(const Duration(microseconds: 10), 10),
        const LvTimeInterval(LvTimeUnit.millisecond),
      );
    });

    test('rounds by ratio: 40 minutes is nearer 30 than 60', () {
      expect(
        pick(const Duration(minutes: 400), 10),
        const LvTimeInterval(LvTimeUnit.minute, 30),
      );
    });

    test('uses nice year steps beyond a year', () {
      final LvTimeScale centuries = _utc(
        DateTime.utc(1900),
        DateTime.utc(2100),
      );
      expect(
        centuries.intervalFor(),
        const LvTimeInterval(LvTimeUnit.year, 20),
      );
    });
  });

  group('ticks', () {
    test('fall on the first of each month', () {
      final LvTimeTicks ticks = _utc(
        DateTime.utc(2026),
        DateTime.utc(2026, 12, 31),
      ).timeTicks(count: 12);
      expect(ticks.interval, const LvTimeInterval(LvTimeUnit.month));
      expect(ticks.values, <DateTime>[
        for (int m = 1; m <= 12; m++) DateTime.utc(2026, m),
      ]);
    });

    test('fall on quarters', () {
      final List<DateTime> ticks = _utc(
        DateTime.utc(2026, 2, 15),
        DateTime.utc(2027, 2, 15),
      ).ticks(count: 4);
      expect(ticks, <DateTime>[
        DateTime.utc(2026, 4),
        DateTime.utc(2026, 7),
        DateTime.utc(2026, 10),
        DateTime.utc(2027),
      ]);
    });

    test('fall every 3 hours, including both ends', () {
      final List<DateTime> ticks = _utc(
        DateTime.utc(2026, 3, 29),
        DateTime.utc(2026, 3, 30),
      ).ticks(count: 8);
      expect(ticks, <DateTime>[
        for (int h = 0; h <= 24; h += 3) DateTime.utc(2026, 3, 29, h),
      ]);
    });

    test('restart day steps at each month', () {
      final List<DateTime> ticks = _utc(
        DateTime.utc(2026, 1, 27),
        DateTime.utc(2026, 2, 6),
      ).ticks(count: 5);
      expect(ticks, <DateTime>[
        DateTime.utc(2026, 1, 27),
        DateTime.utc(2026, 1, 29),
        DateTime.utc(2026, 1, 31),
        DateTime.utc(2026, 2, 1),
        DateTime.utc(2026, 2, 3),
        DateTime.utc(2026, 2, 5),
      ]);
    });

    test('put weeks on the chosen first day', () {
      final LvTimeScale scale = _utc(DateTime.utc(2026), DateTime.utc(2026, 3));
      final List<DateTime> mondays = scale.ticks(count: 8);
      expect(mondays.first, DateTime.utc(2026, 1, 5));
      expect(
        mondays.every((DateTime t) => t.weekday == DateTime.monday),
        isTrue,
      );
      final List<DateTime> sundays = scale
          .copyWith(weekStart: DateTime.sunday)
          .ticks(count: 8);
      expect(sundays.first, DateTime.utc(2026, 1, 4));
      expect(
        sundays.every((DateTime t) => t.weekday == DateTime.sunday),
        isTrue,
      );
    });

    test('use year steps over centuries', () {
      final List<DateTime> ticks = _utc(
        DateTime.utc(1900),
        DateTime.utc(2100),
      ).ticks();
      expect(ticks, <DateTime>[
        for (int y = 1900; y <= 2100; y += 20) DateTime.utc(y),
      ]);
    });

    test('fall on milliseconds', () {
      final DateTime epoch = DateTime.fromMillisecondsSinceEpoch(
        0,
        isUtc: true,
      );
      final List<DateTime> ticks = _utc(
        epoch,
        epoch.add(const Duration(milliseconds: 50)),
      ).ticks();
      expect(ticks, <DateTime>[
        for (int ms = 0; ms <= 50; ms += 5)
          epoch.add(Duration(milliseconds: ms)),
      ]);
    });

    test('follow a reversed domain', () {
      final List<DateTime> ticks = _utc(
        DateTime.utc(2026, 12, 31),
        DateTime.utc(2026),
      ).ticks(count: 12);
      expect(ticks.first, DateTime.utc(2026, 12));
      expect(ticks.last, DateTime.utc(2026));
    });

    test('return nothing for count 0', () {
      expect(
        _utc(DateTime.utc(2026), DateTime.utc(2027)).ticks(count: 0),
        isEmpty,
      );
    });

    test('fall on local boundaries by default', () {
      final List<DateTime> ticks = LvTimeScale(
        domain: (DateTime(2026, 6), DateTime(2026, 6, 2)),
      ).ticks(count: 8);
      expect(ticks, hasLength(9));
      for (final DateTime t in ticks) {
        expect(t.isUtc, isFalse);
        expect(t.hour % 3, 0);
        expect(t.minute, 0);
      }
    });

    test('always move forward over a local year of hours', () {
      // Covers any daylight-saving changes in the machine's time zone.
      final List<DateTime> ticks = LvTimeScale(
        domain: (DateTime(2026), DateTime(2027)),
      ).ticks(count: 9000);
      expect(ticks.length, inInclusiveRange(8700, 8800));
      for (int i = 1; i < ticks.length; i++) {
        expect(ticks[i].isAfter(ticks[i - 1]), isTrue, reason: '${ticks[i]}');
        expect(ticks[i].minute, 0);
      }
    });

    test('stop at maxTicks', () {
      final DateTime t = DateTime.utc(2026);
      final List<DateTime> ticks = _utc(
        t,
        t.add(const Duration(seconds: 20)),
      ).ticks(count: 1000000);
      expect(ticks, hasLength(LvTimeScale.maxTicks));
    });
  });

  group('nice', () {
    test('widens the domain to the surrounding ticks', () {
      final LvTimeScale scale = _utc(
        DateTime.utc(2026, 1, 10),
        DateTime.utc(2026, 12, 20),
      ).nice(count: 12);
      expect(scale.domain, (DateTime.utc(2026), DateTime.utc(2027)));
    });

    test('keeps a domain that already sits on ticks', () {
      final LvTimeScale scale = _utc(DateTime.utc(2026), DateTime.utc(2027));
      expect(scale.nice(count: 12).domain, scale.domain);
    });

    test('keeps the direction', () {
      final LvTimeScale scale = _utc(
        DateTime.utc(2026, 12, 20),
        DateTime.utc(2026, 1, 10),
      ).nice(count: 12);
      expect(scale.domain, (DateTime.utc(2027), DateTime.utc(2026)));
    });
  });

  group('LvTimeInterval', () {
    test('floors before 1970 towards the past', () {
      expect(
        const LvTimeInterval(
          LvTimeUnit.second,
          5,
        ).floor(DateTime.utc(1969, 12, 31, 23, 59, 58), utc: true),
        DateTime.utc(1969, 12, 31, 23, 59, 55),
      );
    });

    test('floors to each unit', () {
      final DateTime t = DateTime.utc(2026, 8, 19, 17, 47, 33, 250);
      DateTime floor(LvTimeUnit unit, int step) =>
          LvTimeInterval(unit, step).floor(t, utc: true);
      expect(
        floor(LvTimeUnit.millisecond, 100),
        DateTime.utc(2026, 8, 19, 17, 47, 33, 200),
      );
      expect(floor(LvTimeUnit.minute, 15), DateTime.utc(2026, 8, 19, 17, 45));
      expect(floor(LvTimeUnit.hour, 6), DateTime.utc(2026, 8, 19, 12));
      expect(floor(LvTimeUnit.day, 2), DateTime.utc(2026, 8, 19));
      expect(floor(LvTimeUnit.week, 1), DateTime.utc(2026, 8, 17));
      expect(floor(LvTimeUnit.month, 3), DateTime.utc(2026, 7));
      expect(floor(LvTimeUnit.year, 10), DateTime.utc(2020));
    });

    test('steps weeks, months and years on the calendar', () {
      expect(
        const LvTimeInterval(LvTimeUnit.week)
            .next(DateTime.utc(2026, 8, 17), utc: true),
        DateTime.utc(2026, 8, 24),
      );
      expect(
        const LvTimeInterval(LvTimeUnit.month)
            .next(DateTime.utc(2026, 1), utc: true),
        DateTime.utc(2026, 2),
      );
      expect(
        const LvTimeInterval(
          LvTimeUnit.year,
          5,
        ).next(DateTime.utc(2025), utc: true),
        DateTime.utc(2030),
      );
    });

    test('has value equality and a readable toString', () {
      expect(
        const LvTimeInterval(LvTimeUnit.hour, 3),
        const LvTimeInterval(LvTimeUnit.hour, 3),
      );
      expect(
        const LvTimeInterval(LvTimeUnit.hour, 3).hashCode,
        const LvTimeInterval(LvTimeUnit.hour, 3).hashCode,
      );
      expect(
        const LvTimeInterval(LvTimeUnit.hour, 3),
        isNot(const LvTimeInterval(LvTimeUnit.hour, 6)),
      );
      expect(
        const LvTimeInterval(LvTimeUnit.month, 3).toString(),
        'LvTimeInterval(month, 3)',
      );
      expect(
        const LvTimeInterval(LvTimeUnit.year, 2).approximate,
        const Duration(days: 730),
      );
    });
  });

  test('LvTimeScale has value equality, copyWith and a readable toString', () {
    final LvTimeScale scale = _utc(DateTime.utc(2026), DateTime.utc(2027));
    expect(scale, _utc(DateTime.utc(2026), DateTime.utc(2027)));
    expect(scale.hashCode, scale.copyWith().hashCode);
    expect(scale, isNot(scale.copyWith(utc: false)));
    expect(scale.copyWith(range: (1, 2)).range, (1.0, 2.0));
    expect(scale.toString(), contains('utc'));
    expect(scale.copyWith(clamp: true).toString(), contains('clamp'));
  });
}
