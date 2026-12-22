import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

const Color _red = Color(0xFFE53935);

LvXYColumns _xy(List<double> xs, List<double> ys, {bool sorted = true}) =>
    LvXYColumns(
      x: Float64List.fromList(xs),
      y: Float64List.fromList(ys),
      sortedByX: sorted,
    );

final LvXYColumns _five = _xy(<double>[0, 1, 2, 3, 4], <double>[5, 8, 6, 9, 7]);

Widget _host(Widget chart) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(child: SizedBox(width: 400, height: 300, child: chart)),
);

Widget _chart(List<LvCartesianSeries> series) =>
    _host(LvCartesianChart(series: series));

RenderLvCartesianChart _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvCartesianChart>().single;

/// The segments and paint of the chart's bars: one line segment per bar.
(Float32List, Paint) _bars(RenderLvCartesianChart chart) {
  late Float32List segments;
  late Paint paint;
  expect(
    chart,
    paints..something((Symbol method, List<dynamic> args) {
      if (method != #drawRawPoints || args[0] != PointMode.lines) return false;
      segments = args[1] as Float32List;
      paint = args[2] as Paint;
      return true;
    }),
  );
  return (segments, paint);
}

void main() {
  testWidgets('area series fills down to its baseline, then strokes', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _chart(<LvCartesianSeries>[LvAreaSeries(data: _five, color: _red)]),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(chart.yRange.$1, 0, reason: 'the axis includes the baseline');
    expect(
      chart,
      paints
        ..path(color: _red.withValues(alpha: 0.25), style: PaintingStyle.fill)
        ..path(color: _red, style: PaintingStyle.stroke),
    );
  });

  testWidgets('area series can fill only, with its own fill colour', (
    WidgetTester tester,
  ) async {
    const Color fill = Color(0x5500FF00);
    await tester.pumpWidget(
      _chart(<LvCartesianSeries>[
        LvAreaSeries(data: _five, fillColor: fill, lineWidth: 0, baseline: 10),
      ]),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(chart.yRange.$2, 10, reason: 'a baseline above the data');
    expect(chart, paints..path(color: fill));
    expect(chart, isNot(paints..path(style: PaintingStyle.stroke)));
  });

  testWidgets('bar series pads the x-axis and includes the baseline', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _chart(<LvCartesianSeries>[LvBarSeries(data: _five, color: _red)]),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(chart.xRange.$1, lessThanOrEqualTo(-0.5));
    expect(chart.xRange.$2, greaterThanOrEqualTo(4.5));
    expect(chart.yRange.$1, 0);
    final (Float32List bars, Paint paint) = _bars(chart);
    expect(bars.length ~/ 4, 5);
    // The bar at x = 3 runs from the baseline (y = 0) up to y = 9, and is
    // 0.7 of the 1-unit gap wide.
    expect(bars[12], closeTo(chart.mapX(3), 1e-3));
    expect(bars[13], closeTo(chart.mapY(9), 1e-3));
    expect(bars[15], closeTo(chart.mapY(0), 1e-3));
    expect(
      paint.strokeWidth,
      closeTo(0.7 * (chart.mapX(1) - chart.mapX(0)), 1e-3),
    );
    expect(paint.strokeCap, StrokeCap.butt);
    expect(paint.color.toARGB32(), _red.toARGB32());
  });

  testWidgets('a single bar still gets a width and room', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _chart(<LvCartesianSeries>[
        LvBarSeries(data: _xy(<double>[3], <double>[2]), baseline: 1),
      ]),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(chart.xRange.$1, lessThanOrEqualTo(2.5));
    expect(chart.xRange.$2, greaterThanOrEqualTo(3.5));
    final (Float32List bars, Paint paint) = _bars(chart);
    expect(bars.length ~/ 4, 1);
    expect(paint.strokeWidth, greaterThan(10));
  });

  testWidgets('bars with fixed axes still find their width', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          xAxis: const LvNumericAxis(min: -1, max: 5),
          yAxis: const LvNumericAxis(min: 0, max: 10),
          series: <LvCartesianSeries>[LvBarSeries(data: _five, color: _red)],
        ),
      ),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(
      _bars(chart).$2.strokeWidth,
      closeTo(0.7 * (chart.mapX(1) - chart.mapX(0)), 1e-3),
    );
  });

  testWidgets('step series draws a stroked path', (WidgetTester tester) async {
    await tester.pumpWidget(
      _chart(<LvCartesianSeries>[
        LvStepLineSeries(data: _five, color: _red, width: 3),
      ]),
    );
    expect(
      _render(tester),
      paints..path(color: _red, strokeWidth: 3, style: PaintingStyle.stroke),
    );
  });

  testWidgets('scatter series draws one marker per point, in any order', (
    WidgetTester tester,
  ) async {
    late Float32List drawn;
    late Paint paint;
    await tester.pumpWidget(
      _chart(<LvCartesianSeries>[
        LvScatterSeries(
          data: _xy(<double>[3, 0, 4, 1], <double>[2, 7, 5, 1], sorted: false),
          color: _red,
          size: 8,
        ),
      ]),
    );
    expect(
      _render(tester),
      paints..something((Symbol method, List<dynamic> args) {
        if (method != #drawRawPoints) return false;
        drawn = args[1] as Float32List;
        paint = args[2] as Paint;
        return true;
      }),
    );
    expect(drawn.length ~/ 2, 4);
    expect(paint.color.toARGB32(), _red.toARGB32());
    expect(paint.strokeWidth, 8);
    expect(paint.strokeCap, StrokeCap.round);
  });

  testWidgets('square markers use square caps', (WidgetTester tester) async {
    late Paint paint;
    await tester.pumpWidget(
      _chart(<LvCartesianSeries>[
        LvScatterSeries(data: _five, shape: LvMarkerShape.square),
      ]),
    );
    expect(
      _render(tester),
      paints..something((Symbol method, List<dynamic> args) {
        if (method != #drawRawPoints) return false;
        paint = args[2] as Paint;
        return true;
      }),
    );
    expect(paint.strokeCap, StrokeCap.square);
  });

  testWidgets('a line series refuses unsorted data', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _chart(<LvCartesianSeries>[
        LvLineSeries(data: _xy(<double>[3, 0], <double>[1, 2], sorted: false)),
      ]),
    );
    final Object? error = tester.takeException();
    expect(error, isA<FlutterError>());
    expect('$error', contains('LvLineSeries needs data sorted by x'));
  });

  testWidgets('mixed series share the palette in order', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _chart(<LvCartesianSeries>[
        LvBarSeries(data: _five),
        LvLineSeries(data: _five),
      ]),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(
      _bars(chart).$2.color.toARGB32(),
      LvChartThemeData.okabeIto[0].toARGB32(),
    );
    expect(chart, paints..path(color: LvChartThemeData.okabeIto[1]));
  });

  testWidgets('a hundred thousand bars draw one bar per pixel column', (
    WidgetTester tester,
  ) async {
    const int n = 100000;
    await tester.pumpWidget(
      _chart(<LvCartesianSeries>[
        LvBarSeries(
          data: LvXYIndexed(
            length: n,
            x: (int i) => i.toDouble(),
            y: (int i) => math.sin(i / 1000) * 10,
          ),
        ),
      ]),
    );
    final RenderLvCartesianChart chart = _render(tester);
    final (Float32List bars, Paint paint) = _bars(chart);
    expect(bars.length ~/ 4, lessThanOrEqualTo(chart.plotRect.width + 3));
    expect(paint.strokeWidth, 1);
  });

  test('the default description names the kind of chart', () {
    String describe(List<LvCartesianSeries> series) =>
        LvCartesianChart(series: series).describe();
    expect(
      describe(<LvCartesianSeries>[LvBarSeries(data: _five)]),
      'Bar chart',
    );
    expect(
      describe(<LvCartesianSeries>[LvAreaSeries(data: _five, name: 'Load')]),
      'Area chart: Load',
    );
    expect(
      describe(<LvCartesianSeries>[LvStepLineSeries(data: _five)]),
      'Step chart',
    );
    expect(
      describe(<LvCartesianSeries>[LvScatterSeries(data: _five)]),
      'Scatter chart',
    );
    expect(
      describe(<LvCartesianSeries>[
        LvBarSeries(data: _five, name: 'Sales'),
        LvLineSeries(data: _five, name: 'Target'),
      ]),
      'Chart, 2 series: Sales, Target',
    );
    expect(describe(const <LvCartesianSeries>[]), 'Chart, 0 series');
  });

  test('series have value equality over the same data', () {
    final List<(LvCartesianSeries, LvCartesianSeries, LvCartesianSeries)>
    cases = <(LvCartesianSeries, LvCartesianSeries, LvCartesianSeries)>[
      (
        LvStepLineSeries(data: _five),
        LvStepLineSeries(data: _five),
        LvStepLineSeries(data: _five, mode: LvStepMode.before),
      ),
      (
        LvAreaSeries(data: _five),
        LvAreaSeries(data: _five),
        LvAreaSeries(data: _five, baseline: 1),
      ),
      (
        LvBarSeries(data: _five),
        LvBarSeries(data: _five),
        LvBarSeries(data: _five, widthFactor: 1),
      ),
      (
        LvScatterSeries(data: _five),
        LvScatterSeries(data: _five),
        LvScatterSeries(data: _five, size: 3),
      ),
    ];
    for (final (
          LvCartesianSeries a,
          LvCartesianSeries same,
          LvCartesianSeries other,
        )
        in cases) {
      expect(a, same);
      expect(a.hashCode, same.hashCode);
      expect(a, isNot(other));
    }
    expect(LvLineSeries(data: _five), isNot(LvStepLineSeries(data: _five)));
  });
}
