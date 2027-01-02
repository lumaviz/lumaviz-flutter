import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

// An x-axis always runs from its smaller value to its larger one: the points
// in view are found by searching sorted x values.

const Color _red = Color(0xFFFF0000);

Future<void> _pump(
  WidgetTester tester, {
  LvAxis xAxis = const LvNumericAxis(),
  LvChartController? controller,
}) => tester.pumpWidget(
  Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: RepaintBoundary(
        child: SizedBox(
          width: 300,
          height: 200,
          child: LvCartesianChart(
            xAxis: xAxis,
            controller: controller,
            zoomBehavior: const LvZoomBehavior(),
            series: <LvCartesianSeries>[
              LvLineSeries(
                color: _red,
                width: 3,
                data: LvXYIndexed(
                  length: 41,
                  x: (int i) => i.toDouble(),
                  y: (int i) => i.toDouble(),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);

RenderLvCartesianChart _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvCartesianChart>().single;

/// How many pixels the red line covers.
Future<int> _redPixels(WidgetTester tester) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(
        find
            .ancestor(
              of: find.byType(LvCartesianChart),
              matching: find.byType(RepaintBoundary),
            )
            .first,
      );
  final ByteData data = (await tester.runAsync<ByteData?>(() async {
    final ui.Image image = await boundary.toImage();
    final ByteData? bytes = await image.toByteData();
    image.dispose();
    return bytes;
  }))!;
  int red = 0;
  for (int i = 0; i < data.lengthInBytes; i += 4) {
    if (data.getUint8(i) > 200 && data.getUint8(i + 1) < 60) red++;
  }
  return red;
}

void main() {
  testWidgets('a min above the max is an error that says what to do', (
    WidgetTester tester,
  ) async {
    for (final (LvAxis axis, String ends) in <(LvAxis, String)>[
      (const LvNumericAxis(min: 40, max: 0), 'from 40 to 0'),
      (const LvLogAxis(min: 100, max: 1), 'from 100 to 1'),
      (
        LvDateTimeAxis(min: DateTime.utc(2027), max: DateTime.utc(2026)),
        'from 2027-01-01 00:00:00.000Z to 2026-01-01 00:00:00.000Z',
      ),
    ]) {
      await _pump(tester, xAxis: axis);
      final Object? error = tester.takeException();
      expect(error, isA<FlutterError>());
      expect('$error', contains('min above its max'));
      // The web prints 40, not 40.0.
      expect(
        '$error'.replaceAll('.0 ', ' ').replaceAll('.0.', '.'),
        contains(ends),
      );
      expect('$error', contains('swap them'));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a range on the controller can be in either order', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController(xRange: (10, 30));
    addTearDown(controller.dispose);
    await _pump(tester, controller: controller);
    final int forwards = await _redPixels(tester);
    expect(forwards, greaterThan(300));

    controller.xRange = (30, 10);
    await tester.pump();
    expect(_render(tester).xRange, (10, 30));
    expect(await _redPixels(tester), forwards);
  });

  testWidgets('data beyond the one end given keeps the direction', (
    WidgetTester tester,
  ) async {
    for (final LvAxis axis in const <LvAxis>[
      LvNumericAxis(min: 100),
      LvNumericAxis(max: -100),
      LvLogAxis(min: 1000),
    ]) {
      await _pump(tester, xAxis: axis);
      expect(tester.takeException(), isNull);
      final (double from, double to) = _render(tester).xRange;
      expect(from, lessThan(to), reason: '$axis');
    }
  });

  testWidgets('a y-axis still runs either way', (WidgetTester tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LvCartesianChart(
          yAxis: const LvNumericAxis(min: 40, max: 0),
          series: <LvCartesianSeries>[
            LvLineSeries(
              data: LvXYColumns(
                x: Float64List.fromList(<double>[0, 1]),
                y: Float64List.fromList(<double>[0, 40]),
              ),
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(_render(tester).mapY(0), lessThan(_render(tester).mapY(40)));
  });
}
