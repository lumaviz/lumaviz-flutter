import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

const Color _red = Color(0xFFE53935);

/// 101 points: x from 0 to 100, y = sin(x / 10).
final LvXYIndexed _wave = LvXYIndexed(
  length: 101,
  x: (int i) => i.toDouble(),
  y: (int i) => math.sin(i / 10),
);

Widget _host(Widget chart, {double width = 400, double height = 300}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(width: width, height: height, child: chart),
      ),
    );

RenderLvCartesianChart _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvCartesianChart>().single;

void main() {
  testWidgets('fits the axes to the data, with round ticks and labels', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          series: <LvCartesianSeries>[LvLineSeries(data: _wave)],
        ),
      ),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(chart.size, const Size(400, 300));
    expect(chart.xRange, (0.0, 100.0));
    expect(chart.yRange, (-1.0, 1.0));
    expect(chart.xLabelTexts, <String>['0', '20', '40', '60', '80', '100']);
    expect(chart.yLabelTexts, <String>['-1.0', '-0.5', '0.0', '0.5', '1.0']);
  });

  testWidgets('places the plot inside the tick labels', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          series: <LvCartesianSeries>[LvLineSeries(data: _wave)],
        ),
      ),
    );
    final RenderLvCartesianChart chart = _render(tester);
    final Rect plot = chart.plotRect;
    expect(plot.left, greaterThan(0));
    expect(plot.top, greaterThan(0));
    expect(plot.right, lessThan(400));
    expect(plot.bottom, lessThan(300));
    expect(chart.mapX(0), plot.left);
    expect(chart.mapX(100), plot.right);
    expect(chart.mapY(-1), plot.bottom);
    expect(chart.mapY(1), plot.top);
  });

  testWidgets('paints grid, axes, labels and one path per series', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          series: <LvCartesianSeries>[
            LvLineSeries(data: _wave, color: _red, width: 3),
            LvLineSeries(data: _wave),
          ],
        ),
      ),
    );
    final RenderLvCartesianChart chart = _render(tester);
    // The matcher checks draw calls in order, so list every line: 5
    // horizontal and 6 vertical grid lines, then the 2 axis lines.
    final PaintPattern pattern = paints;
    for (int i = 0; i < 11; i++) {
      pattern.line(color: const LvChartThemeData().gridLineColor);
    }
    for (int i = 0; i < 2; i++) {
      pattern.line(color: const LvChartThemeData().axisLineColor);
    }
    expect(
      chart,
      pattern
        ..paragraph()
        ..clipRect(rect: chart.plotRect)
        ..path(color: _red, strokeWidth: 3, style: PaintingStyle.stroke)
        ..path(color: LvChartThemeData.okabeIto[1], strokeWidth: 2),
    );
  });

  testWidgets('takes colours and sizes from the nearest LvTheme', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvTheme(
          data: const LvThemeData(
            chart: LvChartThemeData(palette: <Color>[_red], lineWidth: 5),
          ),
          child: LvCartesianChart(
            series: <LvCartesianSeries>[LvLineSeries(data: _wave)],
          ),
        ),
      ),
    );
    expect(_render(tester), paints..path(color: _red, strokeWidth: 5));
  });

  testWidgets('draws a million points as one decimated path', (
    WidgetTester tester,
  ) async {
    const int n = 1000000;
    final Float64List xs = Float64List(n);
    final Float64List ys = Float64List(n);
    for (int i = 0; i < n; i++) {
      xs[i] = i.toDouble();
      ys[i] = math.sin(i / 5000) + (i % 7) / 10;
    }
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          series: <LvCartesianSeries>[
            LvLineSeries(
              data: LvXYColumns(x: xs, y: ys),
            ),
          ],
        ),
      ),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(chart.xRange, (0.0, 1000000.0));
    expect(chart, paints..path());
  });

  testWidgets('reads every point for bounds once, and only when needed', (
    WidgetTester tester,
  ) async {
    int reads = 0;
    final LvXYIndexed counted = LvXYIndexed(
      length: 10000,
      x: (int i) => i.toDouble(),
      y: (int i) {
        reads++;
        return i.toDouble();
      },
    );
    Widget chart(LvNumericAxis yAxis, double xMax) => _host(
      LvCartesianChart(
        xAxis: LvNumericAxis(min: 0, max: xMax),
        yAxis: yAxis,
        series: <LvCartesianSeries>[LvLineSeries(data: counted)],
      ),
    );

    // Both axes given: only the ~10 visible points are read.
    await tester.pumpWidget(chart(const LvNumericAxis(min: 0, max: 10), 10));
    expect(reads, lessThan(100));

    // The y-axis follows the data: one full read for the bounds.
    reads = 0;
    await tester.pumpWidget(chart(const LvNumericAxis(), 10));
    expect(reads, greaterThanOrEqualTo(10000));

    // Panning the same data reuses them.
    reads = 0;
    await tester.pumpWidget(chart(const LvNumericAxis(), 20));
    expect(reads, lessThan(100));
  });

  testWidgets('describes itself to screen readers', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          series: <LvCartesianSeries>[
            LvLineSeries(data: _wave, name: 'Revenue'),
            LvLineSeries(data: _wave, name: 'Costs'),
          ],
        ),
      ),
    );
    expect(
      find.bySemanticsLabel('Line chart, 2 series: Revenue, Costs'),
      findsOneWidget,
    );
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          semanticLabel: 'Revenue for January',
          series: <LvCartesianSeries>[LvLineSeries(data: _wave)],
        ),
      ),
    );
    expect(find.bySemanticsLabel('Revenue for January'), findsOneWidget);
    expect(
      LvCartesianChart(series: <LvCartesianSeries>[LvLineSeries(data: _wave)])
          .describe(),
      'Line chart',
    );
    handle.dispose();
  });

  testWidgets('grows its labels with the text size setting', (
    WidgetTester tester,
  ) async {
    Widget scaled(double factor) => MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(factor)),
      child: _host(
        LvCartesianChart(
          series: <LvCartesianSeries>[LvLineSeries(data: _wave)],
        ),
      ),
    );
    await tester.pumpWidget(scaled(1));
    final double normal = _render(tester).plotRect.left;
    await tester.pumpWidget(scaled(2));
    expect(_render(tester).plotRect.left, greaterThan(normal));
  });

  testWidgets('takes the default height when unbounded', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(
          children: <Widget>[
            LvCartesianChart(
              series: <LvCartesianSeries>[LvLineSeries(data: _wave)],
            ),
          ],
        ),
      ),
    );
    expect(
      _render(tester).size.height,
      RenderLvCartesianChart.defaultSize.height,
    );
    expect(
      _render(tester).getDryLayout(const BoxConstraints(maxWidth: 200)),
      Size(200, RenderLvCartesianChart.defaultSize.height),
    );
  });

  testWidgets('follows axis options', (WidgetTester tester) async {
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          xAxis: const LvNumericAxis(
            showLabels: false,
            showGridLines: false,
            showAxisLine: false,
          ),
          yAxis: const LvNumericAxis(
            min: 0,
            max: 2,
            formatter: LvNumberFormatter(decimals: 1, suffix: ' V'),
            tickCount: 2,
          ),
          series: <LvCartesianSeries>[LvLineSeries(data: _wave)],
        ),
      ),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(chart.xLabelTexts, isEmpty);
    expect(chart.plotRect.bottom, 300, reason: 'no x labels below the plot');
    expect(chart.yRange, (0.0, 2.0));
    expect(chart.yLabelTexts, <String>['0.0 V', '1.0 V', '2.0 V']);

    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          xAxis: const LvNumericAxis(tickCount: 0),
          yAxis: const LvNumericAxis(showLabels: false),
          series: <LvCartesianSeries>[LvLineSeries(data: _wave)],
        ),
      ),
    );
    expect(_render(tester).xTicks, isEmpty);
    expect(_render(tester).plotRect.left, 0, reason: 'no y labels');
  });

  testWidgets('updates when its configuration changes', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          series: <LvCartesianSeries>[LvLineSeries(data: _wave)],
        ),
      ),
    );
    final LvXYIndexed taller = LvXYIndexed(
      length: 11,
      x: (int i) => i.toDouble(),
      y: (int i) => i * 10.0,
    );
    await tester.pumpWidget(
      _host(
        LvTheme(
          data: const LvThemeData(chart: LvChartThemeData(labelGap: 12)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: LvCartesianChart(
              xAxis: const LvNumericAxis(max: 20),
              yAxis: const LvNumericAxis(nice: false),
              series: <LvCartesianSeries>[LvLineSeries(data: taller)],
            ),
          ),
        ),
      ),
    );
    final RenderLvCartesianChart chart = _render(tester);
    expect(chart.xRange, (0.0, 20.0));
    expect(chart.yRange, (0.0, 100.0));
    expect(chart.theme.labelGap, 12);
    expect(chart.textDirection, TextDirection.rtl);
    expect(chart.yTicks.last, 100);
  });

  testWidgets('draws axes with no series or no points', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(const LvCartesianChart(series: <LvCartesianSeries>[])),
    );
    expect(_render(tester).xRange, (0.0, 1.0));
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          series: <LvCartesianSeries>[
            LvLineSeries(
              data: LvXYColumns(x: Float64List(0), y: Float64List(0)),
            ),
          ],
        ),
      ),
    );
    expect(_render(tester), paints..line());
    expect(_render(tester), isNot(paints..path()));
  });

  testWidgets('skips the series in a plot with no area', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          series: <LvCartesianSeries>[LvLineSeries(data: _wave)],
        ),
        width: 10,
        height: 10,
      ),
    );
    expect(_render(tester), isNot(paints..path()));
  });
}
