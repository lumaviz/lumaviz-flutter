import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

void main() {
  dateTimeTests();

  test('formats with fixed decimals, prefix and suffix', () {
    expect(const LvNumberFormatter().format(12.6), '13');
    expect(const LvNumberFormatter(decimals: 2).format(3.14159), '3.14');
    expect(
      const LvNumberFormatter(
        decimals: 1,
        prefix: r'$',
        suffix: 'k',
      ).format(2.25),
      r'$2.3k',
    );
  });

  test('shows small negatives as zero, not -0', () {
    expect(const LvNumberFormatter().format(-0.2), '0');
    expect(const LvNumberFormatter(decimals: 2).format(-0.001), '0.00');
    expect(const LvNumberFormatter().format(-0.0), '0');
    expect(const LvNumberFormatter().format(-1), '-1');
  });

  test('formats non-finite values', () {
    expect(const LvNumberFormatter().format(double.nan), 'NaN');
    expect(const LvNumberFormatter().format(double.infinity), '∞');
    expect(const LvNumberFormatter().format(double.negativeInfinity), '-∞');
  });

  test('chooses just enough decimals for a tick step', () {
    expect(LvNumberFormatter.decimalsFor(20), 0);
    expect(LvNumberFormatter.decimalsFor(1), 0);
    expect(LvNumberFormatter.decimalsFor(0.5), 1);
    expect(LvNumberFormatter.decimalsFor(0.1), 1);
    expect(LvNumberFormatter.decimalsFor(0.25), 2);
    expect(LvNumberFormatter.decimalsFor(2e-10), 10);
    expect(LvNumberFormatter.decimalsFor(1e-15), 12);
    expect(LvNumberFormatter.decimalsFor(0), 0);
    expect(LvNumberFormatter.decimalsFor(double.nan), 0);
    expect(LvNumberFormatter.forStep(0.2).format(0.6), '0.6');
    expect(LvNumberFormatter.forStep(5, suffix: ' ms').format(15), '15 ms');
  });

  test('has value equality', () {
    expect(
      const LvNumberFormatter(decimals: 1),
      LvNumberFormatter.forStep(0.5),
    );
    expect(
      const LvNumberFormatter(decimals: 1).hashCode,
      LvNumberFormatter.forStep(0.5).hashCode,
    );
    expect(
      const LvNumberFormatter(decimals: 1),
      isNot(const LvNumberFormatter(decimals: 1, suffix: '%')),
    );
  });
}

void dateTimeTests() {
  // Monday 5 January 2026, 14:07:09.045 (local time).
  final DateTime t = DateTime(2026, 1, 5, 14, 7, 9, 45);

  group('LvDateTimeFormatter', () {
    test('formats every pattern letter', () {
      expect(
        const LvDateTimeFormatter('yyyy yy MMMM MMM MM M dd d').format(t),
        '2026 26 January Jan 01 1 05 5',
      );
      expect(
        const LvDateTimeFormatter('EEEE EEE HH H mm ss SSS S').format(t),
        'Monday Mon 14 14 07 09 045 0',
      );
    });

    test('copies quoted text, quotes and other characters', () {
      expect(
        const LvDateTimeFormatter("'week' d, h'h' ''yy").format(t),
        "week 5, hh '26",
      );
      expect(
        const LvDateTimeFormatter("'it''s' HH:mm").format(t),
        "it's 14:07",
      );
      expect(const LvDateTimeFormatter("d 'open").format(t), '5 open');
    });

    test('uses the names it is given', () {
      const LvDateTimeFormatter french = LvDateTimeFormatter(
        'EEE d MMM',
        shortMonths: <String>[
          'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', //
          'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
        ],
        shortWeekdays: <String>[
          'lun.',
          'mar.',
          'mer.',
          'jeu.',
          'ven.',
          'sam.',
          'dim.',
        ],
      );
      expect(french.format(t), 'lun. 5 janv.');
    });

    test('has value equality', () {
      expect(
        const LvDateTimeFormatter('d MMM'),
        const LvDateTimeFormatter('d MMM'),
      );
      expect(
        const LvDateTimeFormatter('d MMM').hashCode,
        const LvDateTimeFormatter('d MMM').hashCode,
      );
      expect(
        const LvDateTimeFormatter('d MMM'),
        isNot(const LvDateTimeFormatter('d MMMM')),
      );
      expect(
        const LvDateTimeFormatter('d MMM'),
        isNot(
          const LvDateTimeFormatter(
            'd MMM',
            months: <String>[
              'x',
              'x',
              'x',
              'x',
              'x',
              'x',
              'x',
              'x',
              'x',
              'x',
              'x',
              'x',
            ],
          ),
        ),
      );
    });

    test('auto picks the shortest label that places a tick', () {
      String auto(DateTime d) => LvDateTimeFormatter.auto.format(d);
      expect(auto(DateTime(2026)), '2026');
      expect(auto(DateTime(2026, 3)), 'Mar');
      expect(auto(DateTime(2026, 3, 9)), 'Mar 9');
      expect(auto(DateTime(2026, 3, 9, 6)), '06:00');
      expect(auto(DateTime(2026, 3, 9, 0, 15)), '00:15');
      expect(auto(DateTime(2026, 3, 9, 6, 15, 30)), '06:15:30');
      expect(auto(DateTime(2026, 3, 9, 6, 15, 30, 250)), '06:15:30.250');
    });
  });
}
