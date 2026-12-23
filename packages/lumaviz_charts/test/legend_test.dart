import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// 11 points: x from 0 to 10, y = x.
final LvXYIndexed _small = LvXYIndexed(
  length: 11,
  x: (int i) => i.toDouble(),
  y: (int i) => i.toDouble(),
);

/// 11 points: x from 0 to 10, y = 10x.
final LvXYIndexed _large = LvXYIndexed(
  length: 11,
  x: (int i) => i.toDouble(),
  y: (int i) => i * 10.0,
);

List<LvCartesianSeries> _twoLines() => <LvCartesianSeries>[
  LvLineSeries(data: _small, name: 'Small'),
  LvLineSeries(data: _large),
];

Widget _host(Widget chart, {TextDirection direction = TextDirection.ltr}) =>
    TapRegionSurface(
      // The platform's own key bindings, as WidgetsApp installs them: on the
      // web, Enter sends ButtonActivateIntent rather than ActivateIntent.
      child: Shortcuts(
        shortcuts: WidgetsApp.defaultShortcuts,
        child: Directionality(
          textDirection: direction,
          child: Center(child: SizedBox(width: 400, height: 300, child: chart)),
        ),
      ),
    );

Widget _chart({
  LvLegend? legend = const LvLegend(),
  List<LvCartesianSeries>? series,
  LvChartController? controller,
  LvTrackballBehavior? trackball,
  LvTooltipBehavior? tooltip,
  TextDirection direction = TextDirection.ltr,
}) => _host(
  LvCartesianChart(
    legend: legend,
    controller: controller,
    trackballBehavior: trackball,
    tooltipBehavior: tooltip,
    series: series ?? _twoLines(),
  ),
  direction: direction,
);

RenderLvCartesianChart _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvCartesianChart>().single;

Rect _plotRect(WidgetTester tester) {
  final RenderLvCartesianChart chart = _render(tester);
  return chart.localToGlobal(Offset.zero) & chart.size;
}

void main() {
  group('LvChartController hidden series', () {
    test('hides and shows series, notifying on changes only', () {
      final LvChartController controller = LvChartController(
        hiddenSeries: <int>[2],
      );
      int calls = 0;
      controller.addListener(() => calls++);
      expect(controller.hiddenSeries, <int>{2});
      expect(() => controller.hiddenSeries.add(1), throwsUnsupportedError);
      controller.setSeriesHidden(2, hidden: true);
      expect(calls, 0);
      controller.toggleSeries(0);
      expect(controller.isSeriesHidden(0), isTrue);
      controller.toggleSeries(0);
      expect(controller.isSeriesHidden(0), isFalse);
      expect(calls, 2);
      controller.showAllSeries();
      controller.showAllSeries();
      expect(controller.hiddenSeries, isEmpty);
      expect(calls, 3);
      controller.dispose();
    });
  });

  testWidgets('shows an item per series below the chart', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_chart());
    expect(find.text('Small'), findsOneWidget);
    expect(find.text('Series 2'), findsOneWidget);
    expect(find.byType(LvLegendTile), findsNWidgets(2));
    expect(
      tester.getRect(find.text('Small')).top,
      greaterThanOrEqualTo(_plotRect(tester).bottom),
    );
    expect(tester.getSize(find.byType(LvCartesianChart)), const Size(400, 300));
  });

  testWidgets('a tap hides a series, refitting the axes, and shows it again', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(_chart(controller: controller));
    expect(_render(tester).yRange, (0.0, 100.0));
    expect(_render(tester), paintsExactlyCountTimes(#drawPath, 2));

    await tester.tap(find.text('Series 2'));
    await tester.pump();
    expect(controller.isSeriesHidden(1), isTrue);
    expect(_render(tester).yRange, (0.0, 10.0));
    expect(_render(tester), paintsExactlyCountTimes(#drawPath, 1));
    final Opacity faded = tester.widget<Opacity>(
      find.ancestor(of: find.text('Series 2'), matching: find.byType(Opacity)),
    );
    expect(faded.opacity, 0.4);

    await tester.tap(find.text('Series 2'));
    await tester.pump();
    expect(controller.hiddenSeries, isEmpty);
    expect(_render(tester).yRange, (0.0, 100.0));
    controller.dispose();
  });

  testWidgets('a chart without a controller still hides series', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_chart());
    await tester.tap(find.text('Small'));
    await tester.pump();
    expect(_render(tester), paintsExactlyCountTimes(#drawPath, 1));
  });

  testWidgets('hiding every series leaves an empty chart', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _chart(controller: LvChartController(hiddenSeries: <int>[0, 1])),
    );
    expect(_render(tester), paintsExactlyCountTimes(#drawPath, 0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('hidden series have no trackball or tooltip', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(
      _chart(
        controller: controller,
        trackball: const LvTrackballBehavior(),
        tooltip: const LvTooltipBehavior(),
      ),
    );
    RenderLvCartesianChart chart = _render(tester);
    // A tooltip on the second series hides when it does.
    await tester.tapAt(
      chart.localToGlobal(Offset(chart.mapX(8), chart.mapY(80))),
    );
    await tester.pump();
    expect(chart.hit!.value!.points.single.seriesIndex, 1);
    controller.toggleSeries(1);
    await tester.pump();
    await tester.pump();
    expect(chart.hit!.value, isNull);

    chart = _render(tester);
    final TestGesture mouse = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
    );
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(chart.localToGlobal(chart.plotRect.center));
    await tester.pump();
    expect(chart.hit!.value!.points.map((LvHitPoint p) => p.label), <String>[
      'Small',
    ]);
    controller.dispose();
  });

  testWidgets('toggleSeries: false makes items plain', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(
      _chart(
        controller: controller,
        legend: const LvLegend(toggleSeries: false),
      ),
    );
    await tester.tap(find.text('Small'), warnIfMissed: false);
    await tester.pump();
    expect(controller.hiddenSeries, isEmpty);
    expect(
      tester.getSemantics(find.text('Small')),
      isSemantics(isButton: false, hasToggledState: false),
    );
    handle.dispose();
    controller.dispose();
  });

  testWidgets('items are toggle buttons to screen readers', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(_chart(controller: controller));
    expect(
      tester.getSemantics(find.text('Small')),
      isSemantics(
        label: 'Small',
        isButton: true,
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
        isFocusable: true,
      ),
    );
    final SemanticsNode node = tester.getSemantics(find.text('Small'));
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await tester.pump();
    expect(controller.isSeriesHidden(0), isTrue);
    expect(
      tester.getSemantics(find.text('Small')),
      isSemantics(isToggled: false),
    );
    handle.dispose();
    controller.dispose();
  });

  testWidgets('Enter toggles a focused item, which shows a focus ring', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(_chart(controller: controller));
    Focus.of(tester.element(find.text('Small'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(controller.isSeriesHidden(0), isTrue);
    final DecoratedBox ring = tester.widget<DecoratedBox>(
      find
          .ancestor(of: find.text('Small'), matching: find.byType(DecoratedBox))
          .first,
    );
    expect(
      ((ring.decoration as BoxDecoration).border! as Border).top.color,
      const LvChartThemeData().axisLineColor,
    );
    controller.dispose();
  });

  testWidgets('sits on any side, following the reading direction', (
    WidgetTester tester,
  ) async {
    Future<(Rect, Rect)> layout(
      LvLegendPosition position, {
      TextDirection direction = TextDirection.ltr,
    }) async {
      await tester.pumpWidget(
        _chart(
          legend: LvLegend(position: position),
          direction: direction,
        ),
      );
      return (_plotRect(tester), tester.getRect(find.text('Small')));
    }

    var (Rect plot, Rect item) = await layout(LvLegendPosition.top);
    expect(item.bottom, lessThanOrEqualTo(plot.top));
    (plot, item) = await layout(LvLegendPosition.bottom);
    expect(item.top, greaterThanOrEqualTo(plot.bottom));
    (plot, item) = await layout(LvLegendPosition.left);
    expect(item.right, lessThanOrEqualTo(plot.left));
    expect(plot.height, 300);
    (plot, item) = await layout(LvLegendPosition.right);
    expect(item.left, greaterThanOrEqualTo(plot.right));
    (plot, item) = await layout(
      LvLegendPosition.left,
      direction: TextDirection.rtl,
    );
    expect(item.left, greaterThanOrEqualTo(plot.right));
  });

  testWidgets('in a scrolling list, the chart takes its default height', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(
          children: <Widget>[
            LvCartesianChart(legend: const LvLegend(), series: _twoLines()),
          ],
        ),
      ),
    );
    expect(
      _render(tester).size.height,
      RenderLvCartesianChart.defaultSize.height,
    );
    expect(
      tester.getSize(find.byType(LvCartesianChart)).height,
      greaterThan(RenderLvCartesianChart.defaultSize.height),
    );
  });

  testWidgets('adding or removing the legend keeps the chart', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_chart(legend: null));
    final RenderLvCartesianChart before = _render(tester);
    await tester.pumpWidget(_chart());
    expect(_render(tester), same(before));
    await tester.pumpWidget(_chart(legend: null));
    expect(_render(tester), same(before));
  });

  testWidgets('uses its item builder, still toggling', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController();
    await tester.pumpWidget(
      _chart(
        controller: controller,
        legend: LvLegend(
          itemBuilder: (BuildContext context, LvLegendItem item) => Text(
            '${item.label} ${item.hidden ? 'off' : 'on'}',
            style: TextStyle(color: item.color),
          ),
        ),
      ),
    );
    expect(find.text('Small on'), findsOneWidget);
    await tester.tap(find.text('Small on'));
    await tester.pump();
    expect(find.text('Small off'), findsOneWidget);
    expect(controller.isSeriesHidden(0), isTrue);
    controller.dispose();
  });

  testWidgets('swatches look like their series, in the theme text style', (
    WidgetTester tester,
  ) async {
    const TextStyle style = TextStyle(fontSize: 15, color: Color(0xFF00AA00));
    const Color fill = Color(0x33123456);
    await tester.pumpWidget(
      LvTheme(
        data: const LvThemeData(
          chart: LvChartThemeData(legendTextStyle: style),
        ),
        child: _chart(
          series: <LvCartesianSeries>[
            LvLineSeries(data: _small, name: 'line'),
            LvAreaSeries(data: _small, name: 'area', fillColor: fill),
            LvBarSeries(data: _small, name: 'bar'),
            LvScatterSeries(data: _small, name: 'dot'),
            LvScatterSeries(
              data: _small,
              name: 'square',
              shape: LvMarkerShape.square,
            ),
            LvStepLineSeries(data: _small, name: 'step'),
          ],
        ),
      ),
    );
    RenderObject swatch(String name) => tester.renderObject(
      find.descendant(
        of: find.ancestor(
          of: find.text(name),
          matching: find.byType(LvLegendTile),
        ),
        matching: find.byType(CustomPaint),
      ),
    );
    final List<Color> palette = LvChartThemeData.okabeIto;
    expect(swatch('line'), paints..line(color: palette[0]));
    expect(swatch('step'), paints..line(color: palette[5]));
    expect(
      swatch('area'),
      paints
        ..rect(color: fill)
        ..line(color: palette[1]),
    );
    expect(swatch('bar'), paints..rect(color: palette[2]));
    expect(swatch('dot'), paints..circle(color: palette[3]));
    expect(swatch('square'), paints..rect(color: palette[4]));
    expect(tester.widget<Text>(find.text('bar')).style, style);
  });

  test('legends and items have value equality', () {
    expect(const LvLegend(), const LvLegend());
    expect(const LvLegend().hashCode, const LvLegend().hashCode);
    expect(
      const LvLegend(),
      isNot(const LvLegend(position: LvLegendPosition.top)),
    );
    final LvLineSeries series = LvLineSeries(data: _small);
    LvLegendItem item({bool hidden = false}) => LvLegendItem(
      seriesIndex: 0,
      series: series,
      color: const Color(0xFF000000),
      hidden: hidden,
    );
    expect(item(), item());
    expect(item().hashCode, item().hashCode);
    expect(item(), isNot(item(hidden: true)));
    expect(item().label, 'Series 1');
    expect(LvLegendPosition.top.isHorizontal, isTrue);
    expect(LvLegendPosition.right.isHorizontal, isFalse);
  });
  group('accessibility guidelines', () {
    // The guidelines read the semantics tree, and text contrast needs an
    // opaque background behind the chart.
    Widget onWhite(Widget chart) =>
        ColoredBox(color: const Color(0xFFFFFFFF), child: chart);

    for (final (TargetPlatform, AccessibilityGuideline) target
        in <(TargetPlatform, AccessibilityGuideline)>[
          (TargetPlatform.android, androidTapTargetGuideline),
          (TargetPlatform.iOS, iOSTapTargetGuideline),
        ]) {
      testWidgets('items are large enough to tap on ${target.$1.name}', (
        WidgetTester tester,
      ) async {
        debugDefaultTargetPlatformOverride = target.$1;
        final SemanticsHandle semantics = tester.ensureSemantics();
        for (final LvLegendPosition position in LvLegendPosition.values) {
          await tester.pumpWidget(
            onWhite(_chart(legend: LvLegend(position: position))),
          );
          await expectLater(tester, meetsGuideline(target.$2));
        }
        semantics.dispose();
        debugDefaultTargetPlatformOverride = null;
      });
    }

    testWidgets('items are labelled and their text has enough contrast', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await tester.pumpWidget(onWhite(_chart()));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });

    testWidgets('the visible item keeps its own size', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await tester.pumpWidget(_chart());
      final Size tile = tester.getSize(find.byType(LvLegendTile).first);
      expect(tile.height, lessThan(48));
      final Size target = tester.getSize(
        find
            .ancestor(
              of: find.byType(LvLegendTile).first,
              matching: find.byType(ConstrainedBox),
            )
            .first,
      );
      expect(target.height, greaterThanOrEqualTo(48));
      expect(target.width, greaterThanOrEqualTo(48));
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
