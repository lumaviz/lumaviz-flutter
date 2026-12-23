import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_charts/src/axis_layout.dart' show log10;
import 'package:lumaviz_core/lumaviz_core.dart';

Widget _host(Widget chart) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(child: SizedBox(width: 400, height: 300, child: chart)),
);

RenderLvCartesianChart _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvCartesianChart>().single;

/// A controller holding points x = from … to - 1, with y from [y].
LvSeriesController _live(
  int capacity, {
  int from = 0,
  int to = 0,
  double Function(int i)? y,
}) {
  final LvSeriesController live = LvSeriesController(capacity: capacity);
  _append(live, from, to, y: y);
  return live;
}

void _append(
  LvSeriesController live,
  int from,
  int to, {
  double Function(int i)? y,
}) {
  for (int i = from; i < to; i++) {
    live.append(i.toDouble(), y?.call(i) ?? math.sin(i / 7));
  }
}

/// Counts the chart's paints while [body] runs.
Future<int> _paintsDuring(Future<void> Function() body) async {
  int paints = 0;
  debugOnProfilePaint = (RenderObject o) {
    if (o is RenderLvCartesianChart) paints++;
  };
  try {
    await body();
  } finally {
    debugOnProfilePaint = null;
  }
  return paints;
}

Future<void> _wheel(WidgetTester tester, Offset at, Offset delta) async {
  final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(mouse.hover(at));
  await tester.sendEventToBinding(mouse.scroll(delta));
  await tester.pump();
}

Offset _plotCenter(WidgetTester tester) {
  final RenderLvCartesianChart chart = _render(tester);
  return chart.localToGlobal(chart.plotRect.center);
}

void _expectRange((double, double)? actual, (double, double) expected) {
  expect(actual, isNotNull);
  expect(actual!.$1, closeTo(expected.$1, 1e-6));
  expect(actual.$2, closeTo(expected.$2, 1e-6));
}

void main() {
  group('live data', () {
    testWidgets('draws new points once per frame, however many arrive', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(1000, to: 10);
      addTearDown(live.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            series: <LvCartesianSeries>[LvLineSeries(data: live.data)],
          ),
        ),
      );
      final RenderLvCartesianChart chart = _render(tester);
      expect(chart.xRange.$2, lessThan(20));

      final int count = await _paintsDuring(() async {
        _append(live, 10, 110);
        live.appendAll(<double>[110, 111], <double>[0, 0]);
        await tester.pump();
        await tester.pump();
      });
      expect(count, 1);
      expect(chart.xRange.$2, greaterThanOrEqualTo(111));
      expect(chart, paints..path(style: PaintingStyle.stroke));
    });

    testWidgets('refits as old points drop, without reading every point', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(
        100,
        to: 100,
        y: (int i) => i.toDouble(),
      );
      addTearDown(live.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            series: <LvCartesianSeries>[LvLineSeries(data: live.data)],
          ),
        ),
      );
      final RenderLvCartesianChart chart = _render(tester);
      expect(chart.yRange.$1, lessThanOrEqualTo(0));

      _append(live, 100, 300, y: (int i) => i.toDouble());
      await tester.pump();
      expect(live.data.bounds(), const LvXYBounds(200, 299, 200, 299));
      expect(chart.yRange.$1, greaterThan(150));
      expect(chart.yRange.$2, greaterThanOrEqualTo(299));
      expect(chart.xRange.$1, greaterThan(150));

      live.clear();
      await tester.pump();
      expect(chart, isNot(paints..path(style: PaintingStyle.stroke)));
    });

    testWidgets('bar widths and log axes follow changing data', (
      WidgetTester tester,
    ) async {
      final LvSeriesController bars = _live(50, to: 5, y: (int i) => i + 1.0);
      addTearDown(bars.dispose);
      Widget chart({LvAxis xAxis = const LvNumericAxis()}) => _host(
        LvCartesianChart(
          xAxis: xAxis,
          yAxis: const LvLogAxis(),
          series: <LvCartesianSeries>[
            LvBarSeries(data: bars.data, baseline: 1),
          ],
        ),
      );
      await tester.pumpWidget(chart());
      final RenderLvCartesianChart render = _render(tester);
      expect(render.yRange.$2, 10);
      final double narrow = render.xRange.$2 - render.xRange.$1;

      // Bars twenty apart: the axis pads half a gap at each end.
      bars
        ..clear()
        ..appendAll(<double>[0, 20, 40], <double>[2, 300, 5]);
      await tester.pump();
      expect(render.xRange.$1, lessThanOrEqualTo(-10));
      expect(render.xRange.$2 - render.xRange.$1, greaterThan(narrow));
      expect(render.yRange.$2, 1000, reason: 'the log axis refits to 300');

      // A log x-axis reads the data through a view, which must follow too.
      await tester.pumpWidget(chart(xAxis: const LvLogAxis()));
      bars.appendAll(<double>[60, 80], <double>[7, 9]);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(render.xRange.$2, 100);
    });

    testWidgets('bar gaps follow points arriving and leaving', (
      WidgetTester tester,
    ) async {
      final LvSeriesController bars = LvSeriesController(capacity: 5);
      addTearDown(bars.dispose);
      bars.appendAll(<double>[1, 2, 4, 6, 8], <double>[1, 2, 3, 4, 5]);
      final _GapProbe probe = _GapProbe();
      Widget chart({LvAxis xAxis = const LvNumericAxis()}) => _host(
        LvCartesianChart(
          xAxis: xAxis,
          series: <LvCartesianSeries>[
            LvBarSeries(data: bars.data, renderer: probe),
          ],
        ),
      );
      await tester.pumpWidget(chart());
      expect(probe.gap, closeTo(1, 1e-9));

      // The closest pair leaves.
      bars.append(10, 6);
      await tester.pump();
      expect(probe.gap, closeTo(2, 1e-9));
      // A closer one arrives, and others after it.
      bars.append(10.5, 7);
      await tester.pump();
      expect(probe.gap, closeTo(0.5, 1e-9));
      bars.appendAll(<double>[12, 14], <double>[8, 9]);
      await tester.pump();
      expect(probe.gap, closeTo(0.5, 1e-9));

      // A log x-axis reads the gaps between log10 of x.
      await tester.pumpWidget(chart(xAxis: const LvLogAxis()));
      expect(probe.gap, closeTo(log10(10.5 / 10), 1e-9));
      bars.appendAll(<double>[16, 18, 20], <double>[1, 2, 3]);
      await tester.pump();
      expect(probe.gap, closeTo(log10(20 / 18), 1e-9));
    });

    testWidgets('a log y-axis follows the smallest positive y as it leaves', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = LvSeriesController(capacity: 3);
      addTearDown(live.dispose);
      live.appendAll(<double>[0, 1, 2], <double>[-1, 0.05, 5]);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            yAxis: const LvLogAxis(),
            series: <LvCartesianSeries>[LvLineSeries(data: live.data)],
          ),
        ),
      );
      final RenderLvCartesianChart render = _render(tester);
      // The axis starts at the power of ten below the smallest positive y.
      expect(render.yRange, (0.01, 10));

      live.append(3, 0);
      await tester.pump();
      expect(render.yRange.$1, 0.01, reason: '0.05 is still held');
      live.append(4, -2);
      await tester.pump();
      expect(render.yRange.$1, 1, reason: '0.05 left; 5 is the smallest');
      live.append(5, 0.5);
      await tester.pump();
      expect(render.yRange.$1, 0.1);
      // Every y above zero: the smallest is the least.
      live.appendAll(<double>[6, 7, 8], <double>[30, 0.2, 40]);
      await tester.pump();
      expect(render.yRange, (0.1, 100));
    });

    testWidgets('hidden series leave fitting, painting and hit tests', (
      WidgetTester tester,
    ) async {
      final LvSeriesController shown = _live(100, to: 50, y: (_) => 1);
      final LvSeriesController hidden = _live(100, to: 50, y: (_) => 1000);
      addTearDown(shown.dispose);
      addTearDown(hidden.dispose);
      final LvChartController controller = LvChartController(
        hiddenSeries: <int>[1],
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            controller: controller,
            followBehavior: const LvFollowBehavior(span: 20),
            trackballBehavior: const LvTrackballBehavior(),
            series: <LvCartesianSeries>[
              LvLineSeries(data: shown.data, name: 'Shown'),
              LvLineSeries(data: hidden.data, name: 'Hidden'),
            ],
          ),
        ),
      );
      _append(hidden, 50, 200, y: (_) => 1000);
      _append(shown, 50, 60, y: (_) => 1);
      await tester.pump();
      final RenderLvCartesianChart chart = _render(tester);
      expect(chart.yRange.$2, lessThan(10));
      expect(chart.xRange, (39, 59), reason: 'it follows the shown series');
      expect(chart, paints..path());
      expect(
        chart,
        isNot(
          paints
            ..path()
            ..path(),
        ),
      );

      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(_plotCenter(tester));
      await tester.pump();
      expect(
        <String>[for (final LvHitPoint p in chart.hit!.value!.points) p.label],
        <String>['Shown'],
      );
    });

    testWidgets('listens to the data it shows, and only while shown', (
      WidgetTester tester,
    ) async {
      final LvSeriesController a = _live(100, to: 10);
      final LvSeriesController b = _live(100, to: 10);
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      Widget chart(LvSeriesController live) => _host(
        LvCartesianChart(
          series: <LvCartesianSeries>[LvLineSeries(data: live.data)],
        ),
      );
      await tester.pumpWidget(chart(a));
      await tester.pumpWidget(chart(b));
      expect(
        await _paintsDuring(() async {
          _append(a, 10, 20);
          await tester.pump();
        }),
        0,
      );
      expect(
        await _paintsDuring(() async {
          _append(b, 10, 20);
          await tester.pump();
        }),
        1,
      );
      await tester.pumpWidget(const SizedBox());
      _append(b, 20, 30);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('a tooltip stays on its point as old points drop', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(
        10,
        to: 10,
        y: (int i) => i.toDouble(),
      );
      addTearDown(live.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            xAxis: const LvNumericAxis(min: 0, max: 30),
            yAxis: const LvNumericAxis(min: 0, max: 30),
            tooltipBehavior: const LvTooltipBehavior(),
            series: <LvCartesianSeries>[LvLineSeries(data: live.data)],
          ),
        ),
      );
      final RenderLvCartesianChart chart = _render(tester);
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(
        chart.localToGlobal(Offset(chart.mapX(5), chart.mapY(5))),
      );
      await tester.pump();
      LvHitPoint point() => chart.hit!.value!.points.single;
      expect((point().x, point().index), (5, 5));

      _append(live, 10, 13, y: (int i) => i.toDouble());
      await tester.pump(); // lays out
      await tester.pump(); // the tooltip looks again
      expect((point().x, point().index), (5, 2));

      _append(live, 13, 16, y: (int i) => i.toDouble());
      await tester.pump();
      await tester.pump();
      expect(chart.hit!.value, isNull, reason: 'its point was dropped');
    });
  });

  group('LvFollowBehavior', () {
    Widget chart(
      LvSeriesController live, {
      LvChartController? controller,
      LvFollowBehavior? follow = const LvFollowBehavior(span: 10),
      LvZoomBehavior? zoom,
      LvPanBehavior? pan,
    }) => _host(
      LvCartesianChart(
        controller: controller,
        followBehavior: follow,
        zoomBehavior: zoom,
        panBehavior: pan,
        series: <LvCartesianSeries>[LvLineSeries(data: live.data)],
      ),
    );

    testWidgets('shows the last span, and moves as points arrive', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(1000, to: 4);
      addTearDown(live.dispose);
      await tester.pumpWidget(chart(live));
      final RenderLvCartesianChart render = _render(tester);
      expect(render.xRange, (0, 10), reason: 'starts at the left edge');

      _append(live, 4, 101);
      await tester.pump();
      expect(render.xRange, (90, 100));
      _append(live, 101, 111);
      await tester.pump();
      expect(render.xRange, (100, 110));
    });

    testWidgets('a pan stops it, and a reset follows again', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(1000, to: 101);
      final LvChartController controller = LvChartController();
      addTearDown(live.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        chart(
          live,
          controller: controller,
          zoom: const LvZoomBehavior(),
          pan: const LvPanBehavior(),
        ),
      );
      final RenderLvCartesianChart render = _render(tester);
      await tester.dragFrom(_plotCenter(tester), const Offset(100, 0));
      await tester.pump();
      final (double, double)? pinned = controller.xRange;
      expect(pinned, isNotNull);
      expect(pinned!.$2, lessThan(100), reason: 'looking at older points');
      expect(pinned.$2 - pinned.$1, closeTo(10, 1e-9));

      _append(live, 101, 121);
      await tester.pump();
      expect(controller.xRange, pinned);
      expect(render.xRange, pinned);

      controller.reset();
      await tester.pump();
      expect(render.xRange, (110, 120));
    });

    testWidgets('zooming out reaches every point held, and stays there', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(1000, to: 101);
      final LvChartController controller = LvChartController();
      addTearDown(live.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        chart(live, controller: controller, zoom: const LvZoomBehavior()),
      );
      for (int i = 0; i < 5; i++) {
        await _wheel(tester, _plotCenter(tester), const Offset(0, 400));
      }
      _expectRange(controller.xRange, (0, 100));
      _append(live, 101, 151);
      await tester.pump();
      _expectRange(_render(tester).xRange, (0, 100));
    });

    testWidgets('a y-only zoom leaves x following', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(1000, to: 101);
      final LvChartController controller = LvChartController();
      addTearDown(live.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        chart(
          live,
          controller: controller,
          zoom: const LvZoomBehavior(axes: LvAxes.y),
        ),
      );
      await _wheel(tester, _plotCenter(tester), const Offset(0, -200));
      expect(controller.xRange, isNull);
      expect(controller.yRange, isNotNull);
      _append(live, 101, 106);
      await tester.pump();
      expect(_render(tester).xRange, (95, 105));
    });

    testWidgets('screen readers can scroll back from the newest points', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final LvSeriesController live = _live(1000, to: 101);
      final LvChartController controller = LvChartController();
      addTearDown(live.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        chart(live, controller: controller, pan: const LvPanBehavior()),
      );
      final SemanticsNode node = _render(tester).debugSemantics!;
      expect(
        node.getSemanticsData().hasAction(SemanticsAction.scrollRight),
        isTrue,
      );
      node.owner!.performAction(node.id, SemanticsAction.scrollRight);
      await tester.pump();
      _expectRange(controller.xRange, (85, 95));
      // And scroll forward to them again, which follows again.
      node.owner!.performAction(node.id, SemanticsAction.scrollLeft);
      await tester.pump();
      expect(controller.xRange, isNull);
      _append(live, 101, 103);
      await tester.pump();
      expect(_render(tester).xRange, (92, 102));
      semantics.dispose();
    });

    // A sideways wheel pans by exactly its delta: a positive dx shows newer
    // points.
    Future<void> sideways(WidgetTester tester, double dx) =>
        _wheel(tester, _plotCenter(tester), Offset(dx, 0));

    testWidgets('a pan back to the newest points follows again', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(1000, to: 101);
      final LvChartController controller = LvChartController();
      addTearDown(live.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        chart(live, controller: controller, pan: const LvPanBehavior()),
      );
      final RenderLvCartesianChart render = _render(tester);
      await tester.dragFrom(_plotCenter(tester), const Offset(100, 0));
      await tester.pump();
      expect(controller.xRange, isNotNull);
      _append(live, 101, 121);
      await tester.pump();
      expect(controller.xRange!.$2, lessThan(100));

      // A drag well past the newest points stops at them, and follows.
      await tester.dragFrom(_plotCenter(tester), const Offset(-1000, 0));
      await tester.pump();
      expect(controller.xRange, isNull);
      expect(render.xRange, (110, 120));
      _append(live, 121, 126);
      await tester.pump();
      expect(render.xRange, (115, 125));
    });

    testWidgets('it follows again within a pixel of the newest points', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(1000, to: 121);
      final LvChartController controller = LvChartController()
        ..xRange = (100, 110);
      addTearDown(live.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        chart(live, controller: controller, pan: const LvPanBehavior()),
      );
      final double width = _render(tester).plotRect.width;
      final double pixel = 10 / width;

      // Two pixels short: still where the pan put it.
      await sideways(tester, width - 2);
      _expectRange(controller.xRange, (120 - 10 - 2 * pixel, 120 - 2 * pixel));
      _append(live, 121, 122);
      await tester.pump();
      expect(controller.xRange!.$2, closeTo(120 - 2 * pixel, 1e-6));

      // The newest point is now 121: half a pixel short of it follows.
      await sideways(tester, 1 / pixel + 1.5);
      expect(controller.xRange, isNull);
      expect(_render(tester).xRange, (111, 121));
    });

    testWidgets('a slow pan away from the newest points stops following', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(1000, to: 101);
      final LvChartController controller = LvChartController();
      addTearDown(live.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        chart(live, controller: controller, pan: const LvPanBehavior()),
      );
      final double pixel = 10 / _render(tester).plotRect.width;
      for (int i = 0; i < 4; i++) {
        await sideways(tester, -0.5);
      }
      // Two pixels back, give or take: the plot narrows a little as the
      // tick labels change.
      final (double, double) range = controller.xRange!;
      expect(range.$2, closeTo(100 - 2 * pixel, 0.2 * pixel));
      expect(range.$2 - range.$1, closeTo(10, 1e-9));
    });

    testWidgets('a pan towards the newest points while following keeps it', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(1000, to: 101);
      final LvChartController controller = LvChartController();
      addTearDown(live.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        chart(live, controller: controller, pan: const LvPanBehavior()),
      );
      await sideways(tester, 50);
      expect(controller.xRange, isNull);
      _append(live, 101, 106);
      await tester.pump();
      expect(_render(tester).xRange, (95, 105));
    });

    testWidgets('a zoom at the newest points keeps its span; a pan follows', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(1000, to: 101);
      final LvChartController controller = LvChartController();
      addTearDown(live.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        chart(
          live,
          controller: controller,
          zoom: const LvZoomBehavior(),
          pan: const LvPanBehavior(),
        ),
      );
      final RenderLvCartesianChart render = _render(tester);
      // Zoom in twofold around the plot's right edge: the view still ends
      // at the newest point, but doesn't follow.
      final Offset right = render.localToGlobal(
        render.plotRect.centerRight - const Offset(0.01, 0),
      );
      await _wheel(tester, right, const Offset(0, -200));
      final (double, double) zoomed = controller.xRange!;
      expect(zoomed.$2, closeTo(100, 1e-3));
      expect(zoomed.$2 - zoomed.$1, closeTo(5, 1e-9));
      _append(live, 101, 103);
      await tester.pump();
      expect(render.xRange, zoomed);

      // A pan to the newest points follows again, at the behaviour's span.
      await sideways(tester, 1000);
      expect(controller.xRange, isNull);
      expect(render.xRange, (92, 102));
    });

    testWidgets('without a follow behaviour, a pan to the end stays put', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(1000, to: 101);
      final LvChartController controller = LvChartController()
        ..xRange = (50, 60);
      addTearDown(live.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        chart(
          live,
          controller: controller,
          follow: null,
          pan: const LvPanBehavior(),
        ),
      );
      await sideways(tester, 10000);
      _expectRange(controller.xRange, (90, 100));
    });

    testWidgets('changes with the widget, and has value equality', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(1000, to: 101);
      addTearDown(live.dispose);
      await tester.pumpWidget(chart(live));
      await tester.pumpWidget(
        chart(live, follow: const LvFollowBehavior(span: 20)),
      );
      final RenderLvCartesianChart render = _render(tester);
      expect(render.followBehavior, const LvFollowBehavior(span: 20));
      expect(render.xRange, (80, 100));
      await tester.pumpWidget(chart(live, follow: null));
      expect(render.xRange, (0, 100));

      final double five = math.sqrt(25);
      expect(LvFollowBehavior(span: five), const LvFollowBehavior(span: 5));
      expect(
        LvFollowBehavior(span: five).hashCode,
        const LvFollowBehavior(span: 5).hashCode,
      );
      expect(
        const LvFollowBehavior(span: 5),
        isNot(const LvFollowBehavior(span: 6)),
      );
    });
  });

  group('tick labels', () {
    testWidgets('are laid out again when their style changes', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(100, to: 50);
      addTearDown(live.dispose);
      Widget chart(double fontSize) => LvTheme(
        data: LvThemeData(
          chart: LvChartThemeData(labelStyle: TextStyle(fontSize: fontSize)),
        ),
        child: _host(
          LvCartesianChart(
            series: <LvCartesianSeries>[LvLineSeries(data: live.data)],
          ),
        ),
      );
      await tester.pumpWidget(chart(10));
      final RenderLvCartesianChart render = _render(tester);
      final Rect small = render.plotRect;
      await tester.pumpWidget(chart(20));
      expect(render.plotRect.left, greaterThan(small.left));
      expect(render.plotRect.bottom, lessThan(small.bottom));
    });

    testWidgets('with repeated texts, still show every label', (
      WidgetTester tester,
    ) async {
      final LvChartController controller = LvChartController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            controller: controller,
            xAxis: const LvCategoryAxis(labels: <String>['a', 'b', 'a', 'b']),
            series: <LvCartesianSeries>[
              LvBarSeries(
                data: LvXYColumns(
                  x: Float64List.fromList(<double>[0, 1, 2, 3]),
                  y: Float64List.fromList(<double>[1, 2, 3, 4]),
                ),
              ),
            ],
          ),
        ),
      );
      final RenderLvCartesianChart render = _render(tester);
      expect(render.xLabelTexts, <String>['a', 'b', 'a', 'b']);
      controller.xRange = (0.5, 3.5);
      await tester.pump();
      expect(render.xLabelTexts, <String>['b', 'a', 'b']);
      controller.reset();
      await tester.pump();
      expect(render.xLabelTexts, <String>['a', 'b', 'a', 'b']);
    });
  });

  group('LTTB downsampling', () {
    final math.Random random = math.Random(4);
    const int n = 100000;
    final Float64List xs = Float64List(n);
    final Float64List ys = Float64List(n);
    double walk = 0;
    for (int i = 0; i < n; i++) {
      walk += random.nextDouble() - 0.5;
      xs[i] = i.toDouble();
      ys[i] = walk + (random.nextDouble() - 0.5) * 4;
    }
    final LvXYColumns dense = LvXYColumns(x: xs, y: ys);

    testWidgets('line and area series draw through LTTB when asked', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            series: <LvCartesianSeries>[
              LvAreaSeries(data: dense, downsampling: LvDownsampling.lttb),
              LvLineSeries(data: dense, downsampling: LvDownsampling.lttb),
            ],
          ),
        ),
      );
      expect(
        _render(tester),
        paints
          ..path(style: PaintingStyle.fill)
          ..path(style: PaintingStyle.stroke)
          ..path(style: PaintingStyle.stroke),
      );
    });

    testWidgets('works on a log axis and on live data', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = _live(
        5000,
        to: 20000,
        y: (int i) => 1 + (i % 97).toDouble(),
      );
      addTearDown(live.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            yAxis: const LvLogAxis(),
            followBehavior: const LvFollowBehavior(span: 3000),
            series: <LvCartesianSeries>[
              LvLineSeries(data: live.data, downsampling: LvDownsampling.lttb),
            ],
          ),
        ),
      );
      _append(live, 20000, 20500, y: (int i) => 1 + (i % 97).toDouble());
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(_render(tester), paints..path(style: PaintingStyle.stroke));
    });

    test('series options have value equality', () {
      expect(
        LvLineSeries(data: dense, downsampling: LvDownsampling.lttb),
        LvLineSeries(data: dense, downsampling: LvDownsampling.lttb),
      );
      expect(
        LvLineSeries(data: dense, downsampling: LvDownsampling.lttb),
        isNot(LvLineSeries(data: dense)),
      );
      expect(
        LvAreaSeries(data: dense, downsampling: LvDownsampling.lttb).hashCode,
        LvAreaSeries(data: dense, downsampling: LvDownsampling.lttb).hashCode,
      );
      expect(
        LvAreaSeries(data: dense, downsampling: LvDownsampling.lttb),
        isNot(LvAreaSeries(data: dense)),
      );
    });
  });
}

/// Paints bars as usual, and notes the smallest x gap the chart gives its
/// renderer, in x units: data values on a linear axis, powers of ten on a
/// log one.
final class _GapProbe extends LvSeriesRenderer {
  double? gap;

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) {
    final double unit = context.logX
        ? context.mapX(10) - context.mapX(1)
        : context.mapX(1) - context.mapX(0);
    gap = context.smallestXGap / unit;
    context.paintDefault(canvas);
  }
}
