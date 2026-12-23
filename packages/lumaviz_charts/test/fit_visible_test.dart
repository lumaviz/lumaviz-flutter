import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_charts/src/geometry.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

RenderLvCartesianChart _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvCartesianChart>().single;

/// [n] points with y equal to x, from 0.
LvXYColumns _diagonal(int n, {bool sorted = true}) {
  final Float64List xs = Float64List(n);
  final Float64List ys = Float64List(n);
  for (int i = 0; i < n; i++) {
    xs[i] = i.toDouble();
    ys[i] = i.toDouble();
  }
  return LvXYColumns(x: xs, y: ys, sortedByX: sorted);
}

Widget _chart({
  required List<LvCartesianSeries> series,
  LvValueAxis yAxis = const LvNumericAxis(fitVisible: true),
  LvChartController? controller,
  LvFollowBehavior? follow,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(
    child: SizedBox(
      width: 400,
      height: 300,
      child: LvCartesianChart(
        controller: controller,
        followBehavior: follow,
        yAxis: yAxis,
        series: series,
      ),
    ),
  ),
);

void main() {
  testWidgets('y fits the points between the x-axis ends', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController(xRange: (100, 200));
    await tester.pumpWidget(
      _chart(
        controller: controller,
        series: <LvCartesianSeries>[LvLineSeries(data: _diagonal(1000))],
      ),
    );
    final (double start, double end) = _render(tester).yRange;
    // The points 99 to 200 (200 lies on the end), widened to round ticks.
    expect(start, lessThanOrEqualTo(99));
    expect(end, greaterThanOrEqualTo(200));
    expect(start, greaterThan(50));
    expect(end, lessThan(250));

    // Back to the whole data.
    controller.reset();
    await tester.pump();
    expect(_render(tester).yRange.$2, greaterThanOrEqualTo(999));
  });

  testWidgets('without fitVisible, y keeps the whole data', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _chart(
        controller: LvChartController(xRange: (100, 200)),
        yAxis: const LvNumericAxis(),
        series: <LvCartesianSeries>[LvLineSeries(data: _diagonal(1000))],
      ),
    );
    expect(_render(tester).yRange.$2, greaterThanOrEqualTo(999));
  });

  testWidgets('hidden series leave the fit', (WidgetTester tester) async {
    final Float64List xs = Float64List.fromList(<double>[0, 100, 200, 300]);
    final LvXYColumns tall = LvXYColumns(
      x: xs,
      y: Float64List.fromList(<double>[1e6, 1e6, 1e6, 1e6]),
    );
    await tester.pumpWidget(
      _chart(
        controller: LvChartController(
          xRange: (100, 200),
          hiddenSeries: <int>[1],
        ),
        series: <LvCartesianSeries>[
          LvLineSeries(data: _diagonal(1000)),
          LvLineSeries(data: tall),
        ],
      ),
    );
    expect(_render(tester).yRange.$2, lessThan(250));
  });

  testWidgets("a y range on the controller wins", (WidgetTester tester) async {
    await tester.pumpWidget(
      _chart(
        controller: LvChartController(xRange: (100, 200), yRange: (0, 5000)),
        series: <LvCartesianSeries>[LvLineSeries(data: _diagonal(1000))],
      ),
    );
    expect(_render(tester).yRange, (0, 5000));
  });

  testWidgets('min and max still fix their ends', (WidgetTester tester) async {
    await tester.pumpWidget(
      _chart(
        controller: LvChartController(xRange: (100, 200)),
        yAxis: const LvNumericAxis(min: 0, fitVisible: true),
        series: <LvCartesianSeries>[LvLineSeries(data: _diagonal(1000))],
      ),
    );
    final (double start, double end) = _render(tester).yRange;
    expect(start, 0);
    expect(end, lessThan(250));
  });

  testWidgets('bar baselines count', (WidgetTester tester) async {
    await tester.pumpWidget(
      _chart(
        controller: LvChartController(xRange: (100, 200)),
        series: <LvCartesianSeries>[LvBarSeries(data: _diagonal(1000))],
      ),
    );
    final (double start, double end) = _render(tester).yRange;
    expect(start, lessThanOrEqualTo(0));
    expect(end, lessThan(250));
  });

  testWidgets('a log axis fits the positive points in view', (
    WidgetTester tester,
  ) async {
    final Float64List xs = Float64List(400);
    final Float64List ys = Float64List(400);
    for (int i = 0; i < 400; i++) {
      xs[i] = i.toDouble();
      ys[i] = math.pow(10, i / 100).toDouble(); // 1 to 1e4
    }
    ys[150] = 0; // no logarithm: skipped
    await tester.pumpWidget(
      _chart(
        controller: LvChartController(xRange: (100, 200)),
        yAxis: const LvLogAxis(fitVisible: true),
        series: <LvCartesianSeries>[
          LvLineSeries(
            data: LvXYColumns(x: xs, y: ys),
          ),
        ],
      ),
    );
    final (double start, double end) = _render(tester).yRange;
    expect(start, greaterThan(0));
    // Points 99 to 200: about 9.8 to 100, widened to powers of ten.
    expect(start, lessThanOrEqualTo(9.8));
    expect(start, greaterThanOrEqualTo(1));
    expect(end, greaterThanOrEqualTo(100));
    expect(end, lessThanOrEqualTo(1000));
  });

  testWidgets('data in any order keeps its whole y range', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _chart(
        controller: LvChartController(xRange: (100, 200)),
        series: <LvCartesianSeries>[
          LvScatterSeries(data: _diagonal(1000, sorted: false)),
        ],
      ),
    );
    expect(_render(tester).yRange.$2, greaterThanOrEqualTo(999));
  });

  testWidgets('a million points fit through the block summary', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _chart(
        controller: LvChartController(xRange: (400000, 410000)),
        series: <LvCartesianSeries>[LvLineSeries(data: _diagonal(1000000))],
      ),
    );
    final (double start, double end) = _render(tester).yRange;
    expect(start, lessThanOrEqualTo(399999));
    expect(end, greaterThanOrEqualTo(410000));
    expect(start, greaterThan(390000));
    expect(end, lessThan(420000));
  });

  testWidgets('a followed live series fits its newest points', (
    WidgetTester tester,
  ) async {
    final LvSeriesController live = LvSeriesController(capacity: 2000);
    addTearDown(live.dispose);
    for (int i = 0; i < 1000; i++) {
      live.append(i.toDouble(), i.toDouble());
    }
    await tester.pumpWidget(
      _chart(
        follow: const LvFollowBehavior(span: 100),
        series: <LvCartesianSeries>[LvLineSeries(data: live.data)],
      ),
    );
    await tester.pump();
    final (double start, double end) = _render(tester).yRange;
    expect(start, greaterThan(800));
    expect(end, greaterThanOrEqualTo(999));
  });

  test('fitVisible takes part in equality', () {
    expect(const LvNumericAxis(fitVisible: true), isNot(const LvNumericAxis()));
    expect(
      const LvLogAxis(fitVisible: true),
      const LvLogAxis(fitVisible: true),
    );
  });

  test('the summary finds the range of any span of points', () {
    final math.Random random = math.Random(3);
    const int n = 5000;
    final Float64List xs = Float64List(n);
    final Float64List ys = Float64List(n);
    for (int i = 0; i < n; i++) {
      xs[i] = i.toDouble();
      ys[i] = random.nextDouble() * 100 - 50;
    }
    ys[1234] = double.nan;
    final MinMaxSummary summary = MinMaxSummary(xs, ys);
    for (int k = 0; k < 300; k++) {
      final int a = random.nextInt(n + 1);
      final int b = random.nextInt(n + 1);
      final int start = math.min(a, b);
      final int end = math.max(a, b);
      double low = double.infinity;
      double high = double.negativeInfinity;
      for (int i = start; i < end; i++) {
        if (ys[i] < low) low = ys[i];
        if (ys[i] > high) high = ys[i];
      }
      expect(summary.yRange(ys, start, end), (
        low,
        high,
      ), reason: '$start–$end');
    }
  });
}
