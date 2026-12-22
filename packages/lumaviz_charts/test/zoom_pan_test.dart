import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// 101 points: x from 0 to 100.
final LvXYIndexed _line = LvXYIndexed(
  length: 101,
  x: (int i) => i.toDouble(),
  y: (int i) => math.sin(i / 10),
);

const LvZoomBehavior _zoom = LvZoomBehavior();
const LvPanBehavior _pan = LvPanBehavior();

Widget _host(Widget chart) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(child: SizedBox(width: 400, height: 300, child: chart)),
);

Widget _chart({
  LvChartController? controller,
  LvZoomBehavior? zoom = _zoom,
  LvPanBehavior? pan = _pan,
  LvAxis xAxis = const LvNumericAxis(),
  LvValueAxis yAxis = const LvNumericAxis(),
  LvXYData? data,
}) => _host(
  LvCartesianChart(
    controller: controller,
    zoomBehavior: zoom,
    panBehavior: pan,
    xAxis: xAxis,
    yAxis: yAxis,
    series: <LvCartesianSeries>[LvLineSeries(data: data ?? _line)],
  ),
);

RenderLvCartesianChart _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvCartesianChart>().single;

Offset _plotCenter(WidgetTester tester) {
  final RenderLvCartesianChart chart = _render(tester);
  return chart.localToGlobal(chart.plotRect.center);
}

Future<void> _wheel(WidgetTester tester, Offset at, Offset delta) async {
  final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(mouse.hover(at));
  await tester.sendEventToBinding(mouse.scroll(delta));
  await tester.pump();
}

/// The chart's own semantics node.
SemanticsNode _node(WidgetTester tester) => _render(tester).debugSemantics!;

void _act(WidgetTester tester, SemanticsAction action) {
  final SemanticsNode node = _node(tester);
  node.owner!.performAction(node.id, action);
}

void _expectRange((double, double)? actual, (double, double) expected) {
  expect(actual, isNotNull);
  expect(actual!.$1, closeTo(expected.$1, 1e-6));
  expect(actual.$2, closeTo(expected.$2, 1e-6));
}

void main() {
  group('LvChartController', () {
    test('notifies when its ranges change', () {
      final LvChartController controller = LvChartController();
      int calls = 0;
      controller.addListener(() => calls++);
      controller.reset();
      expect(calls, 0, reason: 'nothing to reset');
      controller.xRange = (1, 2);
      controller.xRange = (1, 2);
      controller.yRange = (3, 4);
      expect(calls, 2);
      expect(controller.isZoomed, isTrue);
      controller.setRanges(x: (1, 2), y: (3, 4));
      expect(calls, 2);
      controller.reset();
      expect(calls, 3);
      expect(controller.isZoomed, isFalse);
      expect(controller.xRange, isNull);
      expect(controller.yRange, isNull);
      controller.dispose();
    });

    testWidgets('sets the visible ranges, and reset shows the data again', (
      WidgetTester tester,
    ) async {
      final LvChartController controller = LvChartController(xRange: (20, 40));
      await tester.pumpWidget(_chart(controller: controller));
      final RenderLvCartesianChart chart = _render(tester);
      expect(chart.xRange, (20.0, 40.0));
      expect(chart.xTicks.first, greaterThanOrEqualTo(20));
      expect(chart.xTicks.last, lessThanOrEqualTo(40));
      controller.yRange = (-0.5, 0.5);
      await tester.pump();
      expect(chart.yRange, (-0.5, 0.5));
      controller.reset();
      await tester.pump();
      expect(chart.xRange, (0.0, 100.0));
      expect(chart.yRange, (-1.0, 1.0));
      controller.dispose();
    });
  });

  testWidgets('the mouse wheel zooms around the pointer, out to the data', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(_chart(controller: controller));
    // 200 logical pixels of wheel zoom in twofold, around x = 50.
    await _wheel(tester, _plotCenter(tester), const Offset(0, -200));
    _expectRange(controller.xRange, (25, 75));
    expect(controller.yRange, isNull, reason: 'x only by default');
    expect(_render(tester).xRange.$1, closeTo(25, 1e-6));
    await _wheel(tester, _plotCenter(tester), const Offset(0, 400));
    expect(controller.xRange, isNull, reason: 'all the way out');
    controller.dispose();
  });

  testWidgets('zooming stops at maxZoom', (WidgetTester tester) async {
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(
      _chart(controller: controller, zoom: const LvZoomBehavior(maxZoom: 4)),
    );
    for (int i = 0; i < 5; i++) {
      await _wheel(tester, _plotCenter(tester), const Offset(0, -200));
    }
    final (double, double) range = controller.xRange!;
    expect(range.$2 - range.$1, closeTo(25, 1e-6));
    controller.dispose();
  });

  testWidgets('the wheel does nothing when wheel zoom is off', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(
      _chart(
        controller: controller,
        zoom: const LvZoomBehavior(mouseWheel: false),
        pan: null,
      ),
    );
    await _wheel(tester, _plotCenter(tester), const Offset(0, -200));
    expect(controller.xRange, isNull);
    controller.dispose();
  });

  testWidgets('a sideways wheel pans', (WidgetTester tester) async {
    final LvChartController controller = LvChartController(xRange: (20, 40));
    await tester.pumpWidget(_chart(controller: controller, zoom: null));
    final double width = _render(tester).plotRect.width;
    await _wheel(tester, _plotCenter(tester), Offset(width / 2, 0));
    _expectRange(controller.xRange, (30, 50));
    controller.dispose();
  });

  testWidgets('dragging pans a zoomed chart, and stops at the data', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController(xRange: (20, 40));
    await tester.pumpWidget(_chart(controller: controller));
    await tester.drag(find.byType(LvCartesianChart), const Offset(-100, 0));
    final double width = _render(tester).plotRect.width;
    final (double, double) moved = controller.xRange!;
    expect(moved.$2 - moved.$1, closeTo(20, 1e-6));
    expect(moved.$1, greaterThan(20 + 20 * 60 / width));
    expect(moved.$1, lessThanOrEqualTo(20 + 20 * 100 / width + 1e-6));

    await tester.drag(find.byType(LvCartesianChart), const Offset(-3000, 0));
    _expectRange(controller.xRange, (80, 100));
    controller.dispose();
  });

  testWidgets('dragging an unzoomed chart changes nothing', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(_chart(controller: controller));
    await tester.drag(find.byType(LvCartesianChart), const Offset(-100, 0));
    expect(controller.xRange, isNull);
    controller.dispose();
  });

  testWidgets('a pinch zooms in around the fingers', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(_chart(controller: controller));
    final Offset center = _plotCenter(tester);
    final TestGesture a = await tester.startGesture(
      center - const Offset(40, 0),
    );
    final TestGesture b = await tester.startGesture(
      center + const Offset(40, 0),
      pointer: 2,
    );
    for (int i = 0; i < 10; i++) {
      await a.moveBy(const Offset(-8, 0));
      await b.moveBy(const Offset(8, 0));
      await tester.pump();
    }
    await a.up();
    await b.up();
    final (double, double) range = controller.xRange!;
    expect(range.$2 - range.$1, lessThan(70));
    // Flutter's scale recognizer reports where the fingers were when it
    // recognised the pinch, a few pixels in, so the centre drifts a little.
    expect((range.$1 + range.$2) / 2, closeTo(50, 2.5));
    controller.dispose();
  });

  testWidgets('a trackpad pinch zooms, and two fingers pan', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(_chart(controller: controller));
    final Offset center = _plotCenter(tester);
    final TestGesture pad = await tester.createGesture(
      kind: PointerDeviceKind.trackpad,
    );
    await pad.panZoomStart(center);
    await pad.panZoomUpdate(center, scale: 2);
    await pad.panZoomEnd();
    await tester.pump();
    final (double, double) zoomed = controller.xRange!;
    expect(zoomed.$2 - zoomed.$1, closeTo(50, 1e-6));

    await pad.panZoomStart(center);
    await pad.panZoomUpdate(center, pan: const Offset(-100, 0));
    await pad.panZoomEnd();
    await tester.pump();
    expect(controller.xRange!.$1, greaterThan(zoomed.$1));
    controller.dispose();
  });

  testWidgets('in a list, a vertical drag scrolls and a sideways one pans', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController(xRange: (20, 40));
    final ScrollController scroll = ScrollController();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(
          controller: scroll,
          children: <Widget>[
            SizedBox(
              height: 300,
              child: LvCartesianChart(
                controller: controller,
                zoomBehavior: _zoom,
                panBehavior: _pan,
                series: <LvCartesianSeries>[LvLineSeries(data: _line)],
              ),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    await tester.drag(find.byType(LvCartesianChart), const Offset(0, -100));
    expect(scroll.offset, greaterThan(0));
    _expectRange(controller.xRange, (20, 40));
    await tester.drag(find.byType(LvCartesianChart), const Offset(-100, 0));
    expect(controller.xRange!.$1, greaterThan(20));
    scroll.dispose();
    controller.dispose();
  });

  testWidgets('zoom and pan can act on the y-axis', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(
      _chart(
        controller: controller,
        zoom: const LvZoomBehavior(axes: LvAxes.y),
        pan: const LvPanBehavior(axes: LvAxes.both),
      ),
    );
    await _wheel(tester, _plotCenter(tester), const Offset(0, -200));
    expect(controller.xRange, isNull);
    _expectRange(controller.yRange, (-0.5, 0.5));
    final double height = _render(tester).plotRect.height;
    await tester.dragFrom(_plotCenter(tester), Offset(0, height));
    expect(controller.yRange!.$1, greaterThan(-0.5));
    controller.dispose();
  });

  testWidgets('a log axis zooms by ratios', (WidgetTester tester) async {
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(
      _chart(
        controller: controller,
        xAxis: const LvLogAxis(),
        data: LvXYIndexed(
          length: 4,
          x: (int i) => math.pow(10, i).toDouble(),
          y: (int i) => i.toDouble(),
        ),
      ),
    );
    expect(_render(tester).xRange, (1.0, 1000.0));
    await _wheel(tester, _plotCenter(tester), const Offset(0, -200));
    _expectRange(controller.xRange, (
      math.pow(10, 0.75).toDouble(),
      math.pow(10, 2.25).toDouble(),
    ));
    controller.xRange = (0, 10);
    await tester.pump();
    expect(_render(tester).xRange, (1.0, 1000.0), reason: 'reaches zero');
    controller.dispose();
  });

  testWidgets('a category axis zooms to fewer categories', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(
      _chart(
        controller: controller,
        xAxis: LvCategoryAxis(
          labels: <String>[for (int i = 0; i < 12; i++) 'M$i'],
        ),
        data: LvXYIndexed(
          length: 12,
          x: (int i) => i.toDouble(),
          y: (int i) => i.toDouble(),
        ),
      ),
    );
    controller.xRange = (2.5, 6.5);
    await tester.pump();
    expect(_render(tester).xLabelTexts, <String>['M3', 'M4', 'M5', 'M6']);
    controller.dispose();
  });

  testWidgets('a time axis shows finer ticks when zoomed', (
    WidgetTester tester,
  ) async {
    final DateTime start = DateTime(2026);
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(
      _chart(
        controller: controller,
        xAxis: const LvDateTimeAxis(),
        data: LvXYIndexed(
          length: 366,
          x: (int i) =>
              DateTime(2026, 1, 1 + i).millisecondsSinceEpoch.toDouble(),
          y: (int i) => i.toDouble(),
        ),
      ),
    );
    controller.xRange = (
      start.millisecondsSinceEpoch.toDouble(),
      DateTime(2026, 1, 8).millisecondsSinceEpoch.toDouble(),
    );
    await tester.pump();
    expect(_render(tester).xLabelTexts, contains('Jan 3'));
    controller.dispose();
  });

  testWidgets('screen readers can zoom and pan, and hear what is shown', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(_chart(controller: controller));
    expect(
      _node(tester),
      isSemantics(
        label: 'Line chart',
        value: 'Showing x 0 to 100',
        increasedValue: 'Showing x 25 to 75',
        decreasedValue: 'Showing x 0 to 100',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
        hasScrollLeftAction: false,
      ),
    );
    _act(tester, SemanticsAction.increase);
    await tester.pump();
    _expectRange(controller.xRange, (25, 75));
    expect(
      _node(tester),
      isSemantics(
        value: 'Showing x 25 to 75',
        hasScrollLeftAction: true,
        hasScrollRightAction: true,
      ),
    );
    _act(tester, SemanticsAction.scrollLeft);
    await tester.pump();
    _expectRange(controller.xRange, (50, 100));
    _act(tester, SemanticsAction.scrollRight);
    await tester.pump();
    _expectRange(controller.xRange, (25, 75));
    _act(tester, SemanticsAction.decrease);
    await tester.pump();
    expect(controller.xRange, isNull);
    handle.dispose();
    controller.dispose();
  });

  testWidgets('screen readers can pan the y-axis', (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final LvChartController controller = LvChartController(yRange: (-0.5, 0.5));
    await tester.pumpWidget(
      _chart(
        controller: controller,
        pan: const LvPanBehavior(axes: LvAxes.y),
      ),
    );
    expect(
      _node(tester),
      isSemantics(
        value: 'Showing x 0 to 100, y -0.5 to 0.5',
        hasScrollUpAction: true,
      ),
    );
    _act(tester, SemanticsAction.scrollUp);
    await tester.pump();
    _expectRange(controller.yRange, (-1, 0));
    _act(tester, SemanticsAction.scrollDown);
    await tester.pump();
    _expectRange(controller.yRange, (-0.5, 0.5));
    handle.dispose();
    controller.dispose();
  });

  testWidgets('a chart without behaviours is an image to screen readers', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(_chart(zoom: null, pan: null));
    expect(_node(tester), isSemantics(isImage: true, hasIncreaseAction: false));
    handle.dispose();
  });

  testWidgets('two charts with one controller zoom together', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: <Widget>[
            for (int i = 0; i < 2; i++)
              SizedBox(
                width: 400,
                height: 200,
                child: LvCartesianChart(
                  controller: controller,
                  zoomBehavior: _zoom,
                  series: <LvCartesianSeries>[LvLineSeries(data: _line)],
                ),
              ),
          ],
        ),
      ),
    );
    final List<RenderLvCartesianChart> charts = tester.allRenderObjects
        .whereType<RenderLvCartesianChart>()
        .toList();
    await _wheel(
      tester,
      charts.first.localToGlobal(charts.first.plotRect.center),
      const Offset(0, -200),
    );
    expect(charts[0].xRange, charts[1].xRange);
    _expectRange(charts[1].xRange, (25, 75));
    controller.dispose();
  });

  testWidgets('a chart keeps its own controller until it is given one', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_chart());
    await _wheel(tester, _plotCenter(tester), const Offset(0, -200));
    expect(_render(tester).xRange.$1, closeTo(25, 1e-6));
    final LvChartController given = LvChartController(xRange: (10, 20));
    await tester.pumpWidget(_chart(controller: given));
    expect(_render(tester).xRange, (10.0, 20.0));
    await tester.pumpWidget(_chart(controller: given, zoom: null, pan: null));
    expect(_render(tester).zoomBehavior, isNull);
    await tester.pumpWidget(const SizedBox());
    given.dispose();
  });

  testWidgets('a y-only pan follows vertical drags only', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController(yRange: (-0.5, 0.5));
    await tester.pumpWidget(
      _chart(
        controller: controller,
        zoom: null,
        pan: const LvPanBehavior(axes: LvAxes.y),
      ),
    );
    expect(_render(tester).panBehavior, const LvPanBehavior(axes: LvAxes.y));
    await tester.drag(find.byType(LvCartesianChart), const Offset(-100, 0));
    _expectRange(controller.yRange, (-0.5, 0.5));
    expect(controller.xRange, isNull);
    final double height = _render(tester).plotRect.height;
    // Dragging down shows what lies above.
    await tester.drag(find.byType(LvCartesianChart), Offset(0, height / 4));
    _expectRange(controller.yRange, (-0.25, 0.75));
    controller.dispose();
  });

  testWidgets('gestures use the platform touch slop', (
    WidgetTester tester,
  ) async {
    Widget withSlop(double slop) => MediaQuery(
      data: MediaQueryData(
        gestureSettings: DeviceGestureSettings(touchSlop: slop),
      ),
      child: _chart(),
    );
    await tester.pumpWidget(withSlop(4));
    expect(_render(tester).gestureSettings?.touchSlop, 4);
    await tester.pumpWidget(withSlop(9));
    expect(_render(tester).gestureSettings?.touchSlop, 9);
  });

  testWidgets('the semantic label can be set', (WidgetTester tester) async {
    await tester.pumpWidget(
      _host(
        LvCartesianChart(
          semanticLabel: 'Sales',
          series: <LvCartesianSeries>[LvLineSeries(data: _line)],
        ),
      ),
    );
    expect(_render(tester).semanticLabel, 'Sales');
  });

  test('behaviours have value equality', () {
    expect(const LvZoomBehavior(), const LvZoomBehavior());
    expect(const LvZoomBehavior().hashCode, const LvZoomBehavior().hashCode);
    expect(
      const LvZoomBehavior(),
      isNot(const LvZoomBehavior(axes: LvAxes.both)),
    );
    expect(const LvPanBehavior(), const LvPanBehavior());
    expect(const LvPanBehavior().hashCode, const LvPanBehavior().hashCode);
    expect(const LvPanBehavior(), isNot(const LvPanBehavior(axes: LvAxes.y)));
    expect(LvAxes.both.hasX && LvAxes.both.hasY, isTrue);
    expect(LvAxes.x.hasY || LvAxes.y.hasX, isFalse);
  });
}
