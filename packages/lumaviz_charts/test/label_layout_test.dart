import 'dart:ui' show Paragraph;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

// Where axis labels are drawn: never outside the chart, and never over each
// other.

RenderLvCartesianChart _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvCartesianChart>().single;

/// The box of each label the chart paints: the x labels, then the y labels.
List<Rect> _labels(WidgetTester tester) {
  final TestRecordingCanvas canvas = TestRecordingCanvas();
  _render(tester).paint(TestRecordingPaintingContext(canvas), Offset.zero);
  return <Rect>[
    for (final RecordedInvocation i in canvas.invocations)
      if (i.invocation.memberName == #drawParagraph)
        switch (i.invocation.positionalArguments) {
          [final Paragraph p, final Offset at] =>
            at & Size(p.longestLine, p.height),
          _ => throw StateError('drawParagraph takes a paragraph and offset'),
        },
  ];
}

Future<List<Rect>> _pump(
  WidgetTester tester, {
  LvAxis xAxis = const LvNumericAxis(),
  LvValueAxis yAxis = const LvNumericAxis(),
  Size size = const Size(300, 150),
  int points = 5,
  LvChartController? controller,
}) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox.fromSize(
          size: size,
          child: LvCartesianChart(
            xAxis: xAxis,
            yAxis: yAxis,
            controller: controller,
            series: <LvCartesianSeries>[
              LvLineSeries(
                data: LvXYIndexed(
                  length: points,
                  x: (int i) => i.toDouble(),
                  y: (int i) => 1000.0 * i,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  expect(tester.takeException(), isNull);
  return _labels(tester);
}

void _expectInside(List<Rect> labels, Size size, String reason) {
  expect(labels, isNotEmpty, reason: reason);
  for (final Rect r in labels) {
    expect(r.left, greaterThanOrEqualTo(-0.01), reason: '$reason: $r');
    expect(r.top, greaterThanOrEqualTo(-0.01), reason: '$reason: $r');
    expect(r.right, lessThanOrEqualTo(size.width + 0.01), reason: '$reason $r');
    expect(
      r.bottom,
      lessThanOrEqualTo(size.height + 0.01),
      reason: '$reason: $r',
    );
  }
  for (int i = 0; i < labels.length; i++) {
    for (int j = 0; j < i; j++) {
      expect(
        labels[i].deflate(0.01).overlaps(labels[j].deflate(0.01)),
        isFalse,
        reason: '$reason: ${labels[i]} over ${labels[j]}',
      );
    }
  }
}

void main() {
  const LvNumericAxis bareY = LvNumericAxis(showLabels: false);
  const LvNumericAxis bareX = LvNumericAxis(showLabels: false);
  final LvNumericAxis wide = LvNumericAxis(
    formatter: LvNumberFormatter(suffix: ' km/h', decimals: 2),
  );
  LvCategoryAxis categories(String label) =>
      LvCategoryAxis(labels: List<String>.filled(5, label));

  for (final Size size in const <Size>[Size(300, 150), Size(90, 60)]) {
    testWidgets('labels stay inside a chart of $size', (
      WidgetTester tester,
    ) async {
      final Map<String, (LvAxis, LvValueAxis)> cases =
          <String, (LvAxis, LvValueAxis)>{
            'no y labels': (const LvNumericAxis(), bareY),
            'no y labels, wide x labels': (wide, bareY),
            'no x labels': (bareX, const LvNumericAxis()),
            'long categories': (categories('North-west region'), bareY),
            'log': (const LvLogAxis(), bareY),
            'reversed y': (
              const LvNumericAxis(),
              const LvNumericAxis(min: 4000, max: 0),
            ),
          };
      for (final MapEntry<String, (LvAxis, LvValueAxis)> c in cases.entries) {
        final List<Rect> labels = await _pump(
          tester,
          xAxis: c.value.$1,
          yAxis: c.value.$2,
          size: size,
        );
        _expectInside(labels, size, c.key);
      }
    });
  }

  testWidgets('a label wider than the chart ends in an ellipsis', (
    WidgetTester tester,
  ) async {
    final List<Rect> labels = await _pump(
      tester,
      xAxis: categories('The north-western sales region, with islands'),
      yAxis: bareY,
    );
    expect(labels, hasLength(1));
    _expectInside(labels, const Size(300, 150), 'one label');

    // It comes back whole when there is room.
    final double full = (await _pump(
      tester,
      xAxis: categories('The north-western sales region, with islands'),
      yAxis: bareY,
      size: const Size(780, 150),
    )).first.width;
    expect(full, greaterThan(300));
  });

  testWidgets('labels stay inside, and the plot still, while panning', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController(xRange: (0, 40));
    addTearDown(controller.dispose);
    Rect? plot;
    for (double x = 0; x < 20; x += 0.7) {
      controller.xRange = (x, x + 40);
      final List<Rect> labels = await _pump(
        tester,
        yAxis: bareY,
        points: 100,
        controller: controller,
      );
      _expectInside(labels, const Size(300, 150), 'from $x');
      final Rect now = _render(tester).plotRect;
      expect(now.left, 0);
      expect(now.right, closeTo((plot ??= now).right, 0.01));
    }
  });

  testWidgets('labels away from the edges stay centred on their ticks', (
    WidgetTester tester,
  ) async {
    final List<Rect> labels = await _pump(tester, yAxis: bareY);
    final RenderLvCartesianChart chart = _render(tester);
    expect(labels, hasLength(5));
    expect(labels.first.left, 0, reason: 'moved in from the edge');
    for (int i = 1; i < 5; i++) {
      expect(labels[i].center.dx, closeTo(chart.mapX(i.toDouble()), 0.01));
    }
  });
}
