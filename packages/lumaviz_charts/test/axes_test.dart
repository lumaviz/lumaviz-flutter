import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_charts/src/axis_layout.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

LvXYColumns _xy(List<double> xs, List<double> ys, {bool sorted = true}) =>
    LvXYColumns(
      x: Float64List.fromList(xs),
      y: Float64List.fromList(ys),
      sortedByX: sorted,
    );

double _ms(DateTime t) => t.millisecondsSinceEpoch.toDouble();

Widget _host(Widget chart, {double width = 400, double height = 300}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(width: width, height: height, child: chart),
      ),
    );

RenderLvCartesianChart _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvCartesianChart>().single;

/// The bounds of every path the chart draws.
List<Rect> _pathBounds(RenderLvCartesianChart chart) {
  final List<Rect> bounds = <Rect>[];
  expect(
    chart,
    paints..everything((Symbol method, List<dynamic> args) {
      if (method == #drawPath) bounds.add((args[0] as Path).getBounds());
      return true;
    }),
  );
  return bounds;
}

void main() {
  group('log axis layout', () {
    test('widens to powers of ten and labels only the powers', () {
      final AxisLayout axis = resolveAxis(
        const LvLogAxis(),
        const AxisData(min: -2, max: 970, positiveMin: 3),
      );
      expect((axis.start, axis.end), (1.0, 1000.0));
      expect(axis.ticks, hasLength(28), reason: '1, 2 … 9, 10, 20 … 1000');
      expect(axis.labels.whereType<String>(), <String>[
        '1',
        '10',
        '100',
        '1000',
      ]);
      expect(axis.fraction(10), closeTo(1 / 3, 1e-12));
    });

    test('labels many decades with powers only', () {
      final AxisLayout axis = resolveAxis(
        const LvLogAxis(),
        const AxisData(min: 1e-3, max: 1e9, positiveMin: 1e-3),
      );
      expect(axis.labels, everyElement(isNotNull));
      expect(axis.labels.first, '0.01', reason: 'every second power');
      expect(axis.labels.last, '1e8');
      expect(
        resolveAxis(
          const LvLogAxis(tickCount: 12),
          const AxisData(max: 1e-5, positiveMin: 1e-8),
        ).labels,
        contains('1e-5'),
      );
    });

    test('keeps given ends and gives an empty span some length', () {
      expect(
        resolveAxis(
          const LvLogAxis(min: 2, max: 500),
          const AxisData(max: 1e6, positiveMin: 1),
        ).start,
        2,
      );
      final AxisLayout one = resolveAxis(
        const LvLogAxis(),
        const AxisData(min: 50, max: 50, positiveMin: 50),
      );
      expect((one.start, one.end), (10.0, 1000.0));
      expect(resolveAxis(const LvLogAxis(nice: false), AxisData.none).end, 10);
      final AxisLayout capped = resolveAxis(
        const LvLogAxis(max: 100, nice: false),
        const AxisData(positiveMin: 500),
      );
      expect((capped.start, capped.end), (10.0, 100.0));
      final AxisLayout fixedBad = resolveAxis(
        const LvLogAxis(min: 100, max: 10),
        AxisData.none,
      );
      expect((fixedBad.start, fixedBad.end), (100.0, 1000.0));
      expect(
        resolveAxis(const LvLogAxis(tickCount: 0), AxisData.none).ticks,
        isEmpty,
      );
    });

    test('formats with a given formatter', () {
      final AxisLayout axis = resolveAxis(
        const LvLogAxis(formatter: LvNumberFormatter(suffix: ' Hz')),
        const AxisData(max: 1000, positiveMin: 1),
      );
      expect(axis.labels.whereType<String>().first, '1 Hz');
    });
  });

  group('date-time axis layout', () {
    test('ticks on calendar boundaries with short labels', () {
      final AxisLayout axis = resolveAxis(
        const LvDateTimeAxis(),
        AxisData(min: _ms(DateTime(2026)), max: _ms(DateTime(2027))),
      );
      expect(axis.labels, <String>['2026', 'Apr', 'Jul', 'Oct', '2027']);
      expect(axis.ticks[1], _ms(DateTime(2026, 4)));
    });

    test('widens a single moment, and keeps given ends when nice', () {
      final double noon = _ms(DateTime(2026, 3, 9, 12));
      final AxisLayout one = resolveAxis(
        const LvDateTimeAxis(),
        AxisData(min: noon, max: noon),
      );
      expect(one.end - one.start, 24 * 3600 * 1000);
      final AxisLayout nice = resolveAxis(
        LvDateTimeAxis(nice: true, min: DateTime(2026, 3, 9, 7, 13)),
        AxisData(max: _ms(DateTime(2026, 3, 9, 16, 47))),
      );
      expect(nice.start, _ms(DateTime(2026, 3, 9, 7, 13)));
      expect(nice.end, _ms(DateTime(2026, 3, 9, 18)));
      final AxisLayout fixed = resolveAxis(
        LvDateTimeAxis(min: DateTime(2026), max: DateTime(2026)),
        AxisData.none,
      );
      expect(fixed.end - fixed.start, 24 * 3600 * 1000);
      expect(resolveAxis(const LvDateTimeAxis(), AxisData.none).start, 0);
    });

    test('labels in UTC, or with a given formatter', () {
      final AxisData day = AxisData(
        min: _ms(DateTime.utc(2026, 5, 1)),
        max: _ms(DateTime.utc(2026, 5, 2)),
      );
      expect(
        resolveAxis(const LvDateTimeAxis(utc: true), day).labels.first,
        'May',
      );
      expect(
        resolveAxis(
          const LvDateTimeAxis(
            utc: true,
            formatter: LvDateTimeFormatter('d/M'),
          ),
          day,
        ).labels.first,
        '1/5',
      );
      expect(
        resolveAxis(const LvDateTimeAxis(tickCount: 0), day).ticks,
        isEmpty,
      );
    });
  });

  group('category axis layout', () {
    test('gives each label a band', () {
      final AxisLayout axis = resolveAxis(
        const LvCategoryAxis(labels: <String>['Q1', 'Q2', 'Q3', 'Q4']),
        AxisData.none,
      );
      expect((axis.start, axis.end), (-0.5, 3.5));
      expect(axis.ticks, <double>[0, 1, 2, 3]);
      expect(axis.labels, <String>['Q1', 'Q2', 'Q3', 'Q4']);
    });

    test('numbers categories from the data when unlabelled', () {
      final AxisLayout axis = resolveAxis(
        const LvCategoryAxis(),
        const AxisData(min: 0, max: 4.2),
      );
      expect(axis.labels, <String>['0', '1', '2', '3', '4']);
      expect(resolveAxis(const LvCategoryAxis(), AxisData.none).end, 0.5);
    });

    test('ticks at most a thousand categories', () {
      final AxisLayout axis = resolveAxis(
        const LvCategoryAxis(),
        const AxisData(min: 0, max: 4999),
      );
      expect(axis.ticks.length, lessThanOrEqualTo(maxTicks));
      expect(axis.ticks[1], 5);
    });
  });

  group('windows', () {
    const AxisData data = AxisData(min: 0, max: 100, positiveMin: 1);

    test('a numeric window is shown exactly, with ticks inside it', () {
      final AxisLayout layout = resolveAxis(
        const LvNumericAxis(),
        data,
        window: (12.5, 17.5),
      );
      expect((layout.start, layout.end), (12.5, 17.5));
      expect(layout.ticks, everyElement(inInclusiveRange(12.5, 17.5)));
      expect(layout.labels, contains('15'));
      expect(layout.format(13.25), '13', reason: 'to the tick step');
    });

    test('a log window keeps its ends and maps back from axis space', () {
      final AxisLayout layout = resolveAxis(
        const LvLogAxis(),
        data,
        window: (2, 50),
      );
      expect((layout.start, layout.end), (2.0, 50.0));
      expect(layout.fromAxis(layout.toAxis(20)), closeTo(20, 1e-9));
      expect(layout.ticks, everyElement(inInclusiveRange(2, 50)));
      expect(layout.format(1e7), '1e7');
      expect(() => layout.format(0), returnsNormally);
    });

    test('a time window is not rounded outwards', () {
      final double from = DateTime.utc(
        2026,
        3,
        1,
      ).millisecondsSinceEpoch.toDouble();
      final double to = DateTime.utc(
        2026,
        3,
        2,
      ).millisecondsSinceEpoch.toDouble();
      final AxisLayout layout = resolveAxis(
        const LvDateTimeAxis(nice: true, utc: true),
        data,
        window: (from, to),
      );
      expect((layout.start, layout.end), (from, to));
      expect(layout.format(from), 'Mar');
      expect(layout.format(from + 9 * 3600000), '09:00');
    });

    test('a category window shows the categories it covers', () {
      final AxisLayout layout = resolveAxis(
        const LvCategoryAxis(labels: <String>['a', 'b', 'c', 'd']),
        AxisData.none,
        window: (0.6, 2.4),
      );
      expect(layout.ticks, <double>[1, 2]);
      expect(layout.labels, <String>['b', 'c']);
      expect(layout.format(2.9), 'd');
      expect(layout.format(7), '7', reason: 'past the last category');
    });
  });

  test('hidden labels leave every tick unlabelled', () {
    final AxisLayout axis = resolveAxis(
      const LvNumericAxis(showLabels: false),
      const AxisData(min: 0, max: 10),
    );
    expect(axis.ticks, isNotEmpty);
    expect(axis.labels, everyElement(isNull));
  });

  test('axes have value equality', () {
    final List<(LvAxis, LvAxis, LvAxis)> cases = <(LvAxis, LvAxis, LvAxis)>[
      (
        const LvLogAxis(min: 1),
        const LvLogAxis(min: 1),
        const LvLogAxis(min: 1, nice: false),
      ),
      (
        LvDateTimeAxis(min: DateTime(2026)),
        LvDateTimeAxis(min: DateTime(2026)),
        LvDateTimeAxis(min: DateTime(2026), utc: true),
      ),
      (
        const LvCategoryAxis(labels: <String>['a']),
        const LvCategoryAxis(labels: <String>['a']),
        const LvCategoryAxis(labels: <String>['b']),
      ),
      (
        const LvNumericAxis(),
        const LvNumericAxis(),
        const LvNumericAxis(showAxisLine: false),
      ),
    ];
    for (final (LvAxis a, LvAxis same, LvAxis other) in cases) {
      expect(a, same);
      expect(a.hashCode, same.hashCode);
      expect(a, isNot(other));
    }
  });

  testWidgets('a time axis labels a year of data by quarter', (
    WidgetTester tester,
  ) async {
    final LvXYIndexed daily = LvXYIndexed(
      length: 366,
      x: (int i) => _ms(DateTime(2026, 1, 1 + i)),
      y: (int i) => i.toDouble(),
    );
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          xAxis: const LvDateTimeAxis(),
          series: <LvCartesianSeries>[LvLineSeries(data: daily)],
        ),
      ),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(chart.xLabelTexts, <String>['2026', 'Apr', 'Jul', 'Oct', '2027']);
    expect(chart.mapX(_ms(DateTime(2026))), chart.plotRect.left);
  });

  testWidgets('category bars sit in the middle of their bands', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          xAxis: const LvCategoryAxis(labels: <String>['Q1', 'Q2', 'Q3', 'Q4']),
          series: <LvCartesianSeries>[
            LvBarSeries(data: _xy(<double>[0, 1, 2, 3], <double>[4, 7, 5, 9])),
          ],
        ),
      ),
    );
    final RenderLvCartesianChart chart = _render(tester);
    final double band = chart.plotRect.width / 4;
    expect(chart.mapX(0), closeTo(chart.plotRect.left + band / 2, 1e-9));
    expect(chart.xLabelTexts, <String>['Q1', 'Q2', 'Q3', 'Q4']);
    late Paint paint;
    expect(
      chart,
      paints..something((Symbol method, List<dynamic> args) {
        if (method != #drawRawPoints || args[0] != PointMode.lines) {
          return false;
        }
        paint = args[2] as Paint;
        return true;
      }),
    );
    expect(paint.strokeWidth, closeTo(0.7 * band, 1e-3));
    expect(
      chart,
      isNot(
        paints
          ..line(color: const LvChartThemeData().gridLineColor)
          ..line(color: const LvChartThemeData().gridLineColor)
          ..line(color: const LvChartThemeData().gridLineColor)
          ..line(color: const LvChartThemeData().gridLineColor)
          ..line(color: const LvChartThemeData().gridLineColor)
          ..line(color: const LvChartThemeData().gridLineColor)
          ..line(color: const LvChartThemeData().gridLineColor)
          ..line(color: const LvChartThemeData().gridLineColor)
          ..line(color: const LvChartThemeData().gridLineColor)
          ..line(color: const LvChartThemeData().gridLineColor),
      ),
      reason: 'category axes draw no grid lines by default',
    );
  });

  testWidgets('a log y-axis spaces powers of ten evenly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          yAxis: const LvLogAxis(),
          series: <LvCartesianSeries>[
            LvLineSeries(
              data: _xy(<double>[0, 1, 2, 3], <double>[1, 10, 100, 1000]),
            ),
          ],
        ),
      ),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(chart.yRange, (1.0, 1000.0));
    expect(chart.yLabelTexts, <String>['1', '10', '100', '1000']);
    final double decade = chart.mapY(1) - chart.mapY(10);
    expect(chart.mapY(10) - chart.mapY(100), closeTo(decade, 1e-9));
    expect(chart.mapY(1000), closeTo(chart.plotRect.top, 1e-9));
    final Rect line = _pathBounds(chart).single;
    expect(line.top, closeTo(chart.plotRect.top, 0.01));
    expect(line.bottom, closeTo(chart.plotRect.bottom, 0.01));
  });

  testWidgets('a log y-axis drops values at or below zero out of the plot', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          yAxis: const LvLogAxis(),
          series: <LvCartesianSeries>[
            LvLineSeries(
              data: _xy(<double>[0, 1, 2, 3], <double>[5, 0, -3, 50]),
            ),
            LvAreaSeries(
              data: _xy(<double>[0, 1, 2, 3], <double>[5, 0, 8, 50]),
            ),
            LvBarSeries(data: _xy(<double>[0, 1, 2, 3], <double>[5, 2, 8, 50])),
          ],
        ),
      ),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(chart.yRange, (1.0, 100.0), reason: 'from the positive values');
    for (final Rect bounds in _pathBounds(chart)) {
      expect(bounds.isFinite, isTrue);
      expect(bounds.bottom, greaterThan(chart.plotRect.bottom));
    }
  });

  testWidgets('a log y-axis includes positive baselines only', (
    WidgetTester tester,
  ) async {
    final LvXYColumns data = _xy(<double>[0, 1], <double>[2, 80]);
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          yAxis: const LvLogAxis(),
          series: <LvCartesianSeries>[LvAreaSeries(data: data, baseline: 0.5)],
        ),
      ),
    );
    expect(_render(tester).yRange.$1, 0.1);
  });

  testWidgets('a log x-axis skips points at or below zero', (
    WidgetTester tester,
  ) async {
    late Float32List markers;
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          xAxis: const LvLogAxis(),
          series: <LvCartesianSeries>[
            LvLineSeries(
              data: _xy(<double>[-1, 0, 1, 10, 100], <double>[1, 2, 3, 4, 5]),
            ),
            LvScatterSeries(
              data: _xy(
                <double>[10, -5, 1, 0, 100],
                <double>[1, 2, 3, 4, 5],
                sorted: false,
              ),
            ),
          ],
        ),
      ),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(chart.xRange, (1.0, 100.0));
    final Rect line = _pathBounds(chart).single;
    expect(line.left, closeTo(chart.plotRect.left, 0.01));
    expect(
      chart,
      paints..something((Symbol method, List<dynamic> args) {
        if (method != #drawRawPoints) return false;
        markers = args[1] as Float32List;
        return true;
      }),
    );
    expect(markers.length ~/ 2, 3);
  });

  testWidgets('log axes on both sides draw bars and reuse their view', (
    WidgetTester tester,
  ) async {
    final LvXYColumns data = _xy(<double>[1, 10, 100], <double>[3, 30, 300]);
    Widget chart(double max) => _host(
      LvCartesianChart(
        xAxis: LvLogAxis(max: max),
        yAxis: const LvLogAxis(),
        series: <LvCartesianSeries>[LvBarSeries(data: data)],
      ),
    );
    await tester.pumpWidget(chart(1000));
    await tester.pumpWidget(chart(2000));
    expect(_render(tester).xRange, (1.0, 2000.0));
    expect(
      _render(tester),
      paints..something(
        (Symbol method, List<dynamic> args) => method == #drawRawPoints,
      ),
    );
  });

  testWidgets('crowded labels thin to every k-th label', (
    WidgetTester tester,
  ) async {
    final List<String> names = <String>[
      for (int i = 0; i < 60; i++) 'Category $i',
    ];
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          xAxis: LvCategoryAxis(labels: names),
          yAxis: const LvNumericAxis(tickCount: 30),
          series: <LvCartesianSeries>[
            LvLineSeries(
              data: LvXYIndexed(
                length: 60,
                x: (int i) => i.toDouble(),
                y: (int i) => i.toDouble(),
              ),
            ),
          ],
        ),
        height: 120,
      ),
    );
    final RenderLvCartesianChart chart = _render(tester);
    final List<String> shown = chart.xLabelTexts;
    expect(shown.length, lessThan(60));
    expect(shown.first, 'Category 0');
    final int k = int.parse(shown[1].split(' ').last);
    for (int j = 0; j < shown.length; j++) {
      expect(shown[j], 'Category ${j * k}');
    }
    expect(chart.yLabelTexts.length, lessThan(chart.yTicks.length));
  });

  testWidgets('thousands of labels are thinned before layout', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          xAxis: LvCategoryAxis(
            labels: <String>[for (int i = 0; i < 3000; i++) '$i'],
          ),
          series: const <LvCartesianSeries>[],
        ),
        width: 40,
      ),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(chart.xTicks.length, maxTicks);
    expect(chart.xLabelTexts, <String>['0']);
  });
}
