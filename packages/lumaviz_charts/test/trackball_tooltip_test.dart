import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// 101 points: x from 0 to 100, y = x.
final LvXYIndexed _rising = LvXYIndexed(
  length: 101,
  x: (int i) => i.toDouble(),
  y: (int i) => i.toDouble(),
);

/// 101 points: x from 0 to 100, y = 100 - x.
final LvXYIndexed _falling = LvXYIndexed(
  length: 101,
  x: (int i) => i.toDouble(),
  y: (int i) => 100 - i.toDouble(),
);

const LvTrackballBehavior _trackball = LvTrackballBehavior();
const LvTooltipBehavior _tooltip = LvTooltipBehavior();

// Like an app's page, the background takes taps, so taps outside the chart
// reach the tap region surface.
Widget _host(Widget chart) => TapRegionSurface(
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Listener(
      behavior: HitTestBehavior.opaque,
      child: Center(child: SizedBox(width: 400, height: 300, child: chart)),
    ),
  ),
);

/// A flat line at y = 50.
final LvXYIndexed _flat = LvXYIndexed(
  length: 101,
  x: (int i) => i.toDouble(),
  y: (int i) => 50,
);

Widget _chart({
  List<LvCartesianSeries>? series,
  LvTrackballBehavior? trackball,
  LvTooltipBehavior? tooltip,
  LvChartController? controller,
  LvAxis xAxis = const LvNumericAxis(),
  LvValueAxis yAxis = const LvNumericAxis(),
  LvPanBehavior? pan,
}) => _host(
  LvCartesianChart(
    trackballBehavior: trackball,
    tooltipBehavior: tooltip,
    controller: controller,
    panBehavior: pan,
    xAxis: xAxis,
    yAxis: yAxis,
    series:
        series ??
        <LvCartesianSeries>[
          LvLineSeries(data: _rising, name: 'Up'),
          LvLineSeries(data: _falling, name: 'Down'),
        ],
  ),
);

RenderLvCartesianChart _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvCartesianChart>().single;

LvChartHit? _hit(WidgetTester tester) => _render(tester).hit?.value;

/// Where data point (x, y) is drawn, in global coordinates.
Offset _at(WidgetTester tester, double x, double y) {
  final RenderLvCartesianChart chart = _render(tester);
  return chart.localToGlobal(Offset(chart.mapX(x), chart.mapY(y)));
}

Future<TestGesture> _mouseAt(WidgetTester tester, Offset position) async {
  final TestGesture mouse = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await mouse.moveTo(position);
  await tester.pump();
  return mouse;
}

void main() {
  group('trackball', () {
    testWidgets('follows the mouse and lists every series at its x', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_chart(trackball: _trackball));
      final TestGesture mouse = await _mouseAt(tester, _at(tester, 30.2, 50));
      LvChartHit hit = _hit(tester)!;
      expect(hit.lineX, closeTo(_render(tester).mapX(30), 1e-9));
      expect(hit.xText, '30');
      expect(
        <String>[for (final LvHitPoint p in hit.points) p.label],
        <String>['Up', 'Down'],
      );
      expect(hit.points.map((LvHitPoint p) => p.y), <double>[30, 70]);
      expect(hit.points.first.index, 30);
      expect(hit.points.first.color, LvChartThemeData.okabeIto[0]);
      expect(hit.plotRect, _render(tester).plotRect);
      expect(find.text('Up: 30'), findsOneWidget);
      expect(find.text('Down: 70'), findsOneWidget);

      await mouse.moveTo(_at(tester, 61.9, 10));
      await tester.pump();
      hit = _hit(tester)!;
      expect(hit.points.first.index, 62);

      // Leaving the plot hides it, and so does leaving the chart.
      await mouse.moveTo(_render(tester).localToGlobal(const Offset(1, 1)));
      await tester.pump();
      expect(_hit(tester), isNull);
      await mouse.moveTo(_at(tester, 50, 50));
      await tester.pump();
      expect(_hit(tester), isNotNull);
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(_hit(tester), isNull);
      expect(find.text('Up: 50'), findsNothing);
    });

    testWidgets('moving the pointer repaints the layer, not the series', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_chart(trackball: _trackball));
      final TestGesture mouse = await _mouseAt(tester, _at(tester, 20, 50));
      await mouse.moveTo(_at(tester, 40, 50));
      expect(_hit(tester)!.points.first.index, 40);
      expect(_render(tester).debugNeedsPaint, isFalse);
      expect(_render(tester).debugNeedsLayout, isFalse);
      await tester.pump();
    });

    testWidgets('draws its line and a marker on each point', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_chart(trackball: _trackball));
      await _mouseAt(tester, _at(tester, 50, 20));
      final Finder layer = find.descendant(
        of: find.byType(LvCartesianChart),
        matching: find.byType(CustomPaint),
      );
      final Rect plot = _render(tester).plotRect;
      final double x = _render(tester).mapX(50);
      expect(
        tester.renderObject(layer),
        paints
          ..line(p1: Offset(x, plot.top), p2: Offset(x, plot.bottom))
          ..circle(radius: 5)
          ..circle(radius: 3.5, color: LvChartThemeData.okabeIto[0])
          ..circle(radius: 5)
          ..circle(radius: 3.5, color: LvChartThemeData.okabeIto[1]),
      );
    });

    testWidgets('can leave out its line and markers', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _chart(
          trackball: const LvTrackballBehavior(
            showLine: false,
            showMarkers: false,
          ),
        ),
      );
      await _mouseAt(tester, _at(tester, 50, 20));
      final Finder layer = find.descendant(
        of: find.byType(LvCartesianChart),
        matching: find.byType(CustomPaint),
      );
      expect(tester.renderObject(layer), isNot(paints..line()));
      expect(tester.renderObject(layer), isNot(paints..circle()));
      expect(find.text('Up: 50'), findsOneWidget);
    });

    testWidgets('a long press shows it on touch, and lifting hides it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_chart(trackball: _trackball));
      final TestGesture finger = await tester.startGesture(_at(tester, 25, 50));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      expect(_hit(tester)!.points.first.index, 25);
      await finger.moveTo(_at(tester, 75, 50));
      await tester.pump();
      expect(_hit(tester)!.points.first.index, 75);
      await finger.up();
      await tester.pump();
      expect(_hit(tester), isNull);
    });

    testWidgets('a long press shows it even with panning on', (
      WidgetTester tester,
    ) async {
      final LvChartController controller = LvChartController(xRange: (20, 60));
      await tester.pumpWidget(
        _chart(
          trackball: _trackball,
          controller: controller,
          pan: const LvPanBehavior(),
        ),
      );
      final TestGesture finger = await tester.startGesture(_at(tester, 30, 50));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await finger.moveTo(_at(tester, 50, 50));
      await tester.pump();
      expect(_hit(tester)!.points.first.index, 50);
      expect(controller.xRange, (20.0, 60.0), reason: 'no pan');
      await finger.up();
      controller.dispose();
    });

    testWidgets('looks again under the pointer after a zoom', (
      WidgetTester tester,
    ) async {
      final LvChartController controller = LvChartController();
      await tester.pumpWidget(
        _chart(trackball: _trackball, controller: controller),
      );
      final Offset middle = _render(tester)
          .localToGlobal(_render(tester).plotRect.center);
      await _mouseAt(tester, middle);
      expect(_hit(tester)!.points.first.index, 50);
      controller.xRange = (0, 20);
      await tester.pump();
      await tester.pump();
      expect(_hit(tester)!.points.first.index, 10);
      expect(find.text('Up: 10'), findsOneWidget);
      controller.dispose();
    });

    testWidgets('skips points with no place on the plot', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _chart(
          trackball: _trackball,
          yAxis: const LvLogAxis(),
          series: <LvCartesianSeries>[
            LvLineSeries(data: _rising, name: 'Up'),
            LvLineSeries(
              data: LvXYIndexed(
                length: 101,
                x: (int i) => i.toDouble(),
                y: (int i) => i == 50 ? double.nan : 0,
              ),
            ),
          ],
        ),
      );
      await _mouseAt(tester, _at(tester, 50, 10));
      expect(_hit(tester)!.points, hasLength(1));
    });

    testWidgets('uses its builder', (WidgetTester tester) async {
      await tester.pumpWidget(
        _chart(
          trackball: LvTrackballBehavior(
            builder: (BuildContext context, LvChartHit hit) =>
                Text('at ${hit.xText}, ${hit.points.length} series'),
          ),
        ),
      );
      await _mouseAt(tester, _at(tester, 40, 50));
      expect(find.text('at 40, 2 series'), findsOneWidget);
    });

    testWidgets('removing it while shown hides it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_chart(trackball: _trackball));
      await _mouseAt(tester, _at(tester, 40, 50));
      expect(_hit(tester), isNotNull);
      await tester.pumpWidget(_chart(tooltip: _tooltip));
      await tester.pump();
      expect(_hit(tester), isNull);
      expect(_render(tester).trackballBehavior, isNull);
    });
  });

  group('tooltip', () {
    testWidgets('a tap shows the nearest point, and a tap away hides it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_chart(tooltip: _tooltip));
      await tester.tapAt(_at(tester, 20, 20) + const Offset(2, 0));
      await tester.pump();
      LvChartHit hit = _hit(tester)!;
      expect(hit.lineX, isNull);
      expect(hit.points.single.label, 'Up');
      expect(hit.points.single.index, 20);
      expect(
        hit.anchor,
        Offset(_render(tester).mapX(20), _render(tester).mapY(20)),
      );
      expect(find.text('Up: 20'), findsOneWidget);

      await tester.tapAt(_at(tester, 70, 30));
      await tester.pump();
      hit = _hit(tester)!;
      expect(hit.points.single.label, 'Down');

      // Far from both lines.
      await tester.tapAt(_at(tester, 10, 50));
      await tester.pump();
      expect(_hit(tester), isNull);
    });

    testWidgets('a tap outside the chart hides it', (
      WidgetTester tester,
    ) async {
      final LvChartController controller = LvChartController();
      await tester.pumpWidget(
        _chart(tooltip: _tooltip, controller: controller),
      );
      expect(_render(tester).tooltipBehavior, _tooltip);
      await tester.tapAt(_at(tester, 20, 20));
      await tester.pump();
      expect(_hit(tester), isNotNull);
      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      expect(_hit(tester), isNull);
      expect(find.text('Up: 20'), findsNothing);
      // A later layout doesn't bring it back.
      controller.xRange = (10, 90);
      await tester.pump();
      await tester.pump();
      expect(_hit(tester), isNull);
      controller.dispose();
    });

    testWidgets('follows the mouse within its hit radius', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _chart(
          tooltip: const LvTooltipBehavior(hitRadius: 10),
          series: <LvCartesianSeries>[LvLineSeries(data: _flat)],
        ),
      );
      final TestGesture mouse = await _mouseAt(
        tester,
        _at(tester, 40, 50) + const Offset(0, 8),
      );
      expect(_hit(tester)!.points.single.index, 40);
      await mouse.moveTo(_at(tester, 40, 50) + const Offset(0, 14));
      await tester.pump();
      expect(_hit(tester), isNull);
    });

    testWidgets('a bar counts from its edges', (WidgetTester tester) async {
      await tester.pumpWidget(
        _chart(
          tooltip: const LvTooltipBehavior(hitRadius: 0),
          xAxis: const LvCategoryAxis(labels: <String>['a', 'b', 'c']),
          series: <LvCartesianSeries>[
            LvBarSeries(
              data: LvXYIndexed(
                length: 3,
                x: (int i) => i.toDouble(),
                y: (int i) => (i + 1) * 10,
              ),
              name: 'Sales',
            ),
          ],
        ),
      );
      // Inside the middle bar, off its centre line and below its top.
      await tester.tapAt(_at(tester, 1.2, 8));
      await tester.pump();
      final LvHitPoint point = _hit(tester)!.points.single;
      expect(point.index, 1);
      expect(point.xText, 'b');
      expect(find.text('Sales: 20'), findsOneWidget);
      // Just above the bar, with a radius.
      await tester.pumpWidget(
        _chart(
          tooltip: const LvTooltipBehavior(hitRadius: 10),
          xAxis: const LvCategoryAxis(labels: <String>['a', 'b', 'c']),
          series: <LvCartesianSeries>[
            LvBarSeries(
              data: LvXYIndexed(
                length: 3,
                x: (int i) => i.toDouble(),
                y: (int i) => (i + 1) * 10,
              ),
            ),
          ],
        ),
      );
      await tester.tapAt(_at(tester, 1, 20) - const Offset(0, 6));
      await tester.pump();
      expect(_hit(tester)!.points.single.index, 1);
      // Between bars.
      await tester.tapAt(_at(tester, 1.5, 5));
      await tester.pump();
      expect(_hit(tester), isNull);
    });

    testWidgets('stays on its point while the chart zooms, until it leaves', (
      WidgetTester tester,
    ) async {
      final LvChartController controller = LvChartController();
      await tester.pumpWidget(
        _chart(tooltip: _tooltip, controller: controller),
      );
      await tester.tapAt(_at(tester, 60, 60));
      await tester.pump();
      final Offset before = _hit(tester)!.anchor;
      controller.xRange = (40, 80);
      await tester.pump();
      await tester.pump();
      final LvChartHit hit = _hit(tester)!;
      expect(hit.points.single.index, 60);
      expect(hit.anchor, isNot(before));
      expect(hit.anchor.dx, closeTo(_render(tester).mapX(60), 1e-9));
      controller.xRange = (0, 20);
      await tester.pump();
      await tester.pump();
      expect(_hit(tester), isNull);
      controller.dispose();
    });

    testWidgets('hides when its series goes away', (WidgetTester tester) async {
      await tester.pumpWidget(_chart(tooltip: _tooltip));
      await tester.tapAt(_at(tester, 70, 30));
      await tester.pump();
      expect(_hit(tester)!.points.single.seriesIndex, 1);
      await tester.pumpWidget(
        _chart(
          tooltip: _tooltip,
          series: <LvCartesianSeries>[LvLineSeries(data: _rising)],
        ),
      );
      await tester.pump();
      expect(_hit(tester), isNull);
    });

    testWidgets('finds points in unsorted scatter data', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _chart(
          tooltip: _tooltip,
          series: <LvCartesianSeries>[
            LvScatterSeries(
              data: LvXYColumns(
                x: Float64List.fromList(<double>[80, 10, 50]),
                y: Float64List.fromList(<double>[20, 90, 50]),
                sortedByX: false,
              ),
            ),
          ],
        ),
      );
      await tester.tapAt(_at(tester, 10, 90));
      await tester.pump();
      final LvHitPoint point = _hit(tester)!.points.single;
      expect(point.index, 1);
      expect(point.label, 'Series 1');
    });

    testWidgets('formats time precisely', (WidgetTester tester) async {
      final double at = DateTime(
        2026,
        3,
        3,
        14,
        30,
      ).millisecondsSinceEpoch.toDouble();
      await tester.pumpWidget(
        _chart(
          tooltip: _tooltip,
          xAxis: const LvDateTimeAxis(),
          series: <LvCartesianSeries>[
            LvLineSeries(
              data: LvXYIndexed(
                length: 3,
                x: (int i) => at + (i - 1) * 3600000,
                y: (int i) => i.toDouble(),
              ),
            ),
          ],
        ),
      );
      await tester.tapAt(_at(tester, at, 1));
      await tester.pump();
      expect(_hit(tester)!.xText, 'Mar 3, 2026 14:30');
    });

    testWidgets('uses its builder, and the default box follows the theme', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _chart(
          tooltip: LvTooltipBehavior(
            builder: (BuildContext context, LvChartHit hit) =>
                Text('${hit.points.single.label} ${hit.points.single.yText}'),
          ),
        ),
      );
      await tester.tapAt(_at(tester, 20, 20));
      await tester.pump();
      expect(find.text('Up 20'), findsOneWidget);

      const Color background = Color(0xFF123456);
      await tester.pumpWidget(
        LvTheme(
          data: const LvThemeData(
            chart: LvChartThemeData(tooltipColor: background),
          ),
          child: _chart(tooltip: _tooltip),
        ),
      );
      await tester.tapAt(_at(tester, 20, 20));
      await tester.pump();
      final DecoratedBox box = tester.widget<DecoratedBox>(
        find
            .ancestor(of: find.text('20'), matching: find.byType(DecoratedBox))
            .first,
      );
      expect((box.decoration as BoxDecoration).color, background);
    });

    testWidgets('screen readers hear a tooltip, not a trackball', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_chart(trackball: _trackball, tooltip: _tooltip));
      await tester.tapAt(_at(tester, 20, 20));
      await tester.pump();
      expect(
        tester.getSemantics(find.byType(LvChartTooltip)),
        isSemantics(isLiveRegion: true),
      );
      await _mouseAt(tester, _at(tester, 40, 50));
      expect(_hit(tester)!.lineX, isNotNull, reason: 'hover is the trackball');
      expect(
        tester.getSemantics(find.byType(LvChartTooltip)),
        isSemantics(isLiveRegion: false),
      );
      handle.dispose();
    });
  });

  testWidgets('the box stays inside the chart', (WidgetTester tester) async {
    await tester.pumpWidget(_chart(trackball: _trackball));
    final RenderLvCartesianChart chart = _render(tester);
    final Rect bounds = chart.localToGlobal(Offset.zero) & chart.size;
    for (final (double x, double y) in <(double, double)>[
      (1, 99),
      (99, 99),
      (99, 1),
      (1, 1),
    ]) {
      final TestGesture mouse = await _mouseAt(tester, _at(tester, x, y));
      final Rect box = tester.getRect(find.byType(LvChartTooltip));
      expect(bounds.contains(box.topLeft), isTrue, reason: '($x, $y)');
      expect(bounds.inflate(0.01).contains(box.bottomRight), isTrue);
      await mouse.removePointer();
    }
  });

  test('behaviours and hits have value equality', () {
    expect(const LvTrackballBehavior(), const LvTrackballBehavior());
    expect(
      const LvTrackballBehavior().hashCode,
      const LvTrackballBehavior().hashCode,
    );
    expect(
      const LvTrackballBehavior(),
      isNot(const LvTrackballBehavior(showLine: false)),
    );
    expect(const LvTooltipBehavior(), const LvTooltipBehavior());
    expect(
      const LvTooltipBehavior().hashCode,
      const LvTooltipBehavior().hashCode,
    );
    expect(
      const LvTooltipBehavior(),
      isNot(const LvTooltipBehavior(hitRadius: 8)),
    );
    final LvLineSeries series = LvLineSeries(data: _rising);
    LvHitPoint point(double y) => LvHitPoint(
      seriesIndex: 0,
      series: series,
      index: 1,
      x: 1,
      y: y,
      xText: '1',
      yText: '$y',
      position: Offset(1, y),
      color: const Color(0xFF000000),
    );
    LvChartHit hit(double y) => LvChartHit(
      points: <LvHitPoint>[point(y)],
      xText: '1',
      anchor: Offset.zero,
      plotRect: Rect.zero,
    );
    expect(point(2), point(2));
    expect(point(2).hashCode, point(2).hashCode);
    expect(point(2), isNot(point(3)));
    expect(hit(2), hit(2));
    expect(hit(2).hashCode, hit(2).hashCode);
    expect(hit(2), isNot(hit(3)));
    expect(math.max(1, 2), 2);
  });
}
