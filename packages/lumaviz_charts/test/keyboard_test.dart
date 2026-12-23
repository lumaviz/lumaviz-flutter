import 'dart:typed_data';
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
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

// The platform's own key bindings and actions, as WidgetsApp installs them
// (on the web they differ), with a focused box before the chart to Tab
// from.
Widget _host(
  Widget chart, {
  TextDirection direction = TextDirection.ltr,
  ValueChanged<KeyEvent>? keysAbove,
}) => Shortcuts(
  shortcuts: WidgetsApp.defaultShortcuts,
  child: Actions(
    actions: WidgetsApp.defaultActions,
    child: Directionality(
      textDirection: direction,
      child: Column(
        children: <Widget>[
          const Focus(autofocus: true, child: SizedBox(width: 10, height: 10)),
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: (FocusNode node, KeyEvent event) {
              keysAbove?.call(event);
              return KeyEventResult.ignored;
            },
            child: SizedBox(width: 400, height: 300, child: chart),
          ),
        ],
      ),
    ),
  ),
);

RenderLvCartesianChart _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvCartesianChart>().single;

LvChartHit? _hit(WidgetTester tester) => _render(tester).hit?.value;

/// Whether keyboard focus is inside the chart.
bool _chartHasFocus(WidgetTester tester) {
  final BuildContext? focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return false;
  bool inside = false;
  focused.visitAncestorElements((Element e) {
    inside = e.widget is LvCartesianChart;
    return !inside;
  });
  return inside;
}

Future<void> _tabToChart(WidgetTester tester) async {
  await tester.pump(); // autofocus lands on the box before the chart
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
}

/// The border of the focus ring, or null when none shows.
Border? _ring(WidgetTester tester) {
  for (final DecoratedBox box in tester.widgetList<DecoratedBox>(
    find.descendant(
      of: find.byType(LvCartesianChart),
      matching: find.byType(DecoratedBox),
    ),
  )) {
    if (box.position != DecorationPosition.foreground) continue;
    final Decoration d = box.decoration;
    return d is BoxDecoration ? d.border as Border? : null;
  }
  return null;
}

/// Records what the chart announces to screen readers.
List<(String, TextDirection)> _announcements(WidgetTester tester) {
  final List<(String, TextDirection)> log = <(String, TextDirection)>[];
  tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
    SystemChannels.accessibility,
    (dynamic message) async {
      final Map<dynamic, dynamic> m = message as Map<dynamic, dynamic>;
      if (m['type'] == 'announce') {
        final Map<dynamic, dynamic> data = m['data'] as Map<dynamic, dynamic>;
        log.add((
          data['message'] as String,
          TextDirection.values[data['textDirection'] as int],
        ));
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger
        .setMockDecodedMessageHandler<dynamic>(
          SystemChannels.accessibility,
          null,
        ),
  );
  return log;
}

void _expectRange((double, double)? actual, (double, double) expected) {
  expect(actual, isNotNull);
  expect(actual!.$1, closeTo(expected.$1, 1e-6));
  expect(actual.$2, closeTo(expected.$2, 1e-6));
}

void main() {
  group('focus', () {
    testWidgets('a chart with a behaviour takes focus, with a ring', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            zoomBehavior: const LvZoomBehavior(),
            series: <LvCartesianSeries>[LvLineSeries(data: _rising)],
          ),
        ),
      );
      expect(_ring(tester), isNull);
      await _tabToChart(tester);
      expect(_chartHasFocus(tester), isTrue);
      expect(_ring(tester)!.top.color, const LvChartThemeData().axisLineColor);

      // Tab moves on, and the ring goes.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_chartHasFocus(tester), isFalse);
      expect(_ring(tester), isNull);
    });

    testWidgets('no ring when focus comes from a touch', (
      WidgetTester tester,
    ) async {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTouch;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            trackballBehavior: const LvTrackballBehavior(),
            series: <LvCartesianSeries>[LvLineSeries(data: _rising)],
          ),
        ),
      );
      await _tabToChart(tester);
      expect(_chartHasFocus(tester), isTrue);
      expect(_ring(tester), isNull);
    });

    testWidgets('screen readers hear the chart node as focusable', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            semanticLabel: 'Sales',
            trackballBehavior: const LvTrackballBehavior(),
            series: <LvCartesianSeries>[LvLineSeries(data: _rising)],
          ),
        ),
      );
      await tester.pump();
      SemanticsNode node = _render(tester).debugSemantics!;
      expect(
        node,
        matchesSemantics(
          label: 'Sales',
          textDirection: TextDirection.ltr,
          isImage: true,
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
      // No empty focusable node of its size wraps it (the parent here is
      // the page, with the focused box before the chart).
      expect(node.parent!.rect.size, isNot(node.rect.size));

      node.owner!.performAction(node.id, SemanticsAction.focus);
      await tester.pump();
      await tester.pump();
      expect(_chartHasFocus(tester), isTrue);
      node = _render(tester).debugSemantics!;
      expect(node.flagsCollection.isFocused, Tristate.isTrue);
      handle.dispose();
    });

    testWidgets('a chart without behaviours is not focusable', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            series: <LvCartesianSeries>[LvLineSeries(data: _rising)],
          ),
        ),
      );
      for (int i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_chartHasFocus(tester), isFalse);
      }
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pump();
      expect(
        _render(tester).debugSemantics!.flagsCollection.isFocused,
        Tristate.none,
      );
      handle.dispose();
    });
  });

  group('zoom and pan keys', () {
    testWidgets('+ and = zoom in, - zooms out, around the centre', (
      WidgetTester tester,
    ) async {
      final LvChartController controller = LvChartController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            controller: controller,
            zoomBehavior: const LvZoomBehavior(),
            series: <LvCartesianSeries>[LvLineSeries(data: _rising)],
          ),
        ),
      );
      await _tabToChart(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pump();
      _expectRange(controller.xRange, (25, 75));
      expect(controller.yRange, isNull, reason: 'the behaviour zooms x only');
      await tester.sendKeyEvent(LogicalKeyboardKey.equal, character: '+');
      await tester.pump();
      _expectRange(controller.xRange, (37.5, 62.5));
      await tester.sendKeyEvent(LogicalKeyboardKey.minus);
      await tester.pump();
      _expectRange(controller.xRange, (25, 75));
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadSubtract);
      await tester.pump();
      expect(controller.xRange, isNull, reason: 'all the way out');
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadAdd);
      await tester.pump();
      _expectRange(controller.xRange, (25, 75));
    });

    testWidgets('arrows pan on the axes the behaviour allows, in RTL too', (
      WidgetTester tester,
    ) async {
      for (final TextDirection direction in TextDirection.values) {
        final LvChartController controller = LvChartController(
          xRange: (20, 40),
          yRange: (20, 40),
        );
        final List<LogicalKeyboardKey> above = <LogicalKeyboardKey>[];
        await tester.pumpWidget(
          _host(
            LvCartesianChart(
              controller: controller,
              panBehavior: const LvPanBehavior(),
              series: <LvCartesianSeries>[LvLineSeries(data: _rising)],
            ),
            direction: direction,
            keysAbove: (KeyEvent e) {
              if (e is KeyDownEvent) above.add(e.logicalKey);
            },
          ),
        );
        await _tabToChart(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        _expectRange(controller.xRange, (22, 42));
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        _expectRange(controller.xRange, (18, 38));
        // Up and down pan nothing on an x-only pan, so they go on up.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pump();
        _expectRange(controller.yRange, (20, 40));
        expect(above, <LogicalKeyboardKey>[LogicalKeyboardKey.arrowUp]);
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      }
    });

    testWidgets('up and down pan y, shown values growing upwards', (
      WidgetTester tester,
    ) async {
      final LvChartController controller = LvChartController(
        xRange: (20, 40),
        yRange: (20, 40),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            controller: controller,
            panBehavior: const LvPanBehavior(axes: LvAxes.both),
            series: <LvCartesianSeries>[LvLineSeries(data: _rising)],
          ),
        ),
      );
      await _tabToChart(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      _expectRange(controller.yRange, (22, 42));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      _expectRange(controller.yRange, (18, 38));
      _expectRange(controller.xRange, (20, 40));
    });

    testWidgets('Home and 0 show everything, and following resumes', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = LvSeriesController(capacity: 1000);
      addTearDown(live.dispose);
      for (int i = 0; i < 100; i++) {
        live.append(i.toDouble(), i.toDouble());
      }
      final LvChartController controller = LvChartController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            controller: controller,
            panBehavior: const LvPanBehavior(),
            zoomBehavior: const LvZoomBehavior(),
            followBehavior: const LvFollowBehavior(span: 20),
            series: <LvCartesianSeries>[LvLineSeries(data: live.data)],
          ),
        ),
      );
      await _tabToChart(tester);
      expect(_render(tester).xRange, (79.0, 99.0));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      _expectRange(controller.xRange, (77, 97));

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(controller.xRange, isNull);
      for (int i = 100; i < 110; i++) {
        live.append(i.toDouble(), i.toDouble());
      }
      await tester.pump();
      await tester.pump();
      expect(_render(tester).xRange, (89.0, 109.0), reason: 'following');

      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pump();
      expect(controller.xRange, isNotNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
      await tester.pump();
      expect(controller.xRange, isNull);
    });

    testWidgets('arrows back to the newest points follow again', (
      WidgetTester tester,
    ) async {
      final LvSeriesController live = LvSeriesController(capacity: 1000);
      addTearDown(live.dispose);
      for (int i = 0; i < 100; i++) {
        live.append(i.toDouble(), i.toDouble());
      }
      final LvChartController controller = LvChartController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            controller: controller,
            panBehavior: const LvPanBehavior(axes: LvAxes.x),
            followBehavior: const LvFollowBehavior(span: 20),
            series: <LvCartesianSeries>[LvLineSeries(data: live.data)],
          ),
        ),
      );
      await _tabToChart(tester);
      // Right while following keeps following.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(controller.xRange, isNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      _expectRange(controller.xRange, (75, 95));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      _expectRange(controller.xRange, (77, 97));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(controller.xRange, isNull, reason: 'back at the newest point');
      live.append(100, 100);
      await tester.pump();
      expect(_render(tester).xRange, (80.0, 100.0), reason: 'following');
    });

    testWidgets('keys for behaviours the chart lacks go on up', (
      WidgetTester tester,
    ) async {
      final List<LogicalKeyboardKey> above = <LogicalKeyboardKey>[];
      final LvChartController controller = LvChartController(xRange: (0, 50));
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            controller: controller,
            zoomBehavior: const LvZoomBehavior(),
            series: <LvCartesianSeries>[LvLineSeries(data: _rising)],
          ),
          keysAbove: (KeyEvent e) {
            if (e is KeyDownEvent) above.add(e.logicalKey);
          },
        ),
      );
      await _tabToChart(tester);
      above.clear();
      // The app's own bindings then act on them: Up moves focus up, out of
      // the chart, so it goes last.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(above, <LogicalKeyboardKey>[
        LogicalKeyboardKey.escape,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowUp,
      ]);
      _expectRange(controller.xRange, (0, 50));
    });
  });

  group('stepping through points', () {
    testWidgets('Left and Right move the trackball, announced', (
      WidgetTester tester,
    ) async {
      final List<(String, TextDirection)> said = _announcements(tester);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            trackballBehavior: const LvTrackballBehavior(),
            series: <LvCartesianSeries>[
              LvLineSeries(data: _rising, name: 'Up'),
              LvLineSeries(data: _falling, name: 'Down'),
            ],
          ),
        ),
      );
      await _tabToChart(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      final RenderLvCartesianChart chart = _render(tester);
      LvChartHit hit = _hit(tester)!;
      // The first press shows the point nearest the centre.
      expect(hit.points.first.index, 50);
      expect(hit.lineX, closeTo(chart.mapX(50), 1e-9));
      expect(find.text('Up: 50'), findsOneWidget);
      expect(said.last, ('50, Up: 50, Down: 50', TextDirection.ltr));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      hit = _hit(tester)!;
      expect(hit.points.map((LvHitPoint p) => p.y), <double>[52, 48]);
      expect(said.last.$1, '52, Up: 52, Down: 48');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(_hit(tester)!.points.first.index, 51);
      expect(said, hasLength(4));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(_hit(tester), isNull);
      expect(find.text('Up: 51'), findsNothing);
    });

    testWidgets('steps stop at the visible edges', (WidgetTester tester) async {
      final LvChartController controller = LvChartController(xRange: (10, 12));
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            controller: controller,
            trackballBehavior: const LvTrackballBehavior(),
            series: <LvCartesianSeries>[LvLineSeries(data: _rising)],
          ),
        ),
      );
      await _tabToChart(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_hit(tester)!.points.first.index, 11);
      for (int i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      }
      await tester.pump();
      expect(_hit(tester)!.points.first.index, 12);
      for (int i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      }
      await tester.pump();
      expect(_hit(tester)!.points.first.index, 10);
    });

    testWidgets('Shift with an arrow pans while the trackball shows', (
      WidgetTester tester,
    ) async {
      final LvChartController controller = LvChartController(xRange: (20, 40));
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            controller: controller,
            panBehavior: const LvPanBehavior(),
            trackballBehavior: const LvTrackballBehavior(),
            series: <LvCartesianSeries>[LvLineSeries(data: _rising)],
          ),
        ),
      );
      await _tabToChart(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_hit(tester)!.points.first.index, 30);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      await tester.pump();
      _expectRange(controller.xRange, (22, 42));
      // The trackball stays where it was on screen, over a new point.
      expect(_hit(tester)!.points.first.index, 32);
    });

    testWidgets('with only a tooltip, the keys move the tooltip', (
      WidgetTester tester,
    ) async {
      final List<(String, TextDirection)> said = _announcements(tester);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            tooltipBehavior: const LvTooltipBehavior(),
            series: <LvCartesianSeries>[
              LvLineSeries(data: _rising, name: 'Up'),
            ],
          ),
        ),
      );
      await _tabToChart(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      final LvChartHit hit = _hit(tester)!;
      expect(hit.lineX, isNull, reason: 'a tooltip');
      expect(hit.points.single.index, 48);
      expect(find.text('Up: 48'), findsOneWidget);
      // Its box is a live region, which screen readers announce by
      // themselves.
      expect(said, isEmpty);
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pump();
      expect(
        tester.getSemantics(
          find
              .ancestor(
                of: find.text('Up: 48'),
                matching: find.byType(Semantics),
              )
              .first,
        ),
        isSemantics(isLiveRegion: true),
      );
      handle.dispose();
    });

    testWidgets('steps start from a point a pointer showed', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            tooltipBehavior: const LvTooltipBehavior(),
            series: <LvCartesianSeries>[
              LvLineSeries(data: _rising, name: 'Up'),
              LvLineSeries(data: _falling, name: 'Down'),
            ],
          ),
        ),
      );
      final RenderLvCartesianChart chart = _render(tester);
      await tester.tapAt(
        chart.localToGlobal(Offset(chart.mapX(20), chart.mapY(80))),
      );
      await tester.pump();
      expect(_hit(tester)!.points.single.series.name, 'Down');
      await _tabToChart(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      final LvHitPoint point = _hit(tester)!.points.single;
      expect(point.series.name, 'Down');
      expect(point.index, 21);
    });

    testWidgets('a trackball steps over points that share an x', (
      WidgetTester tester,
    ) async {
      final LvXYColumns data = LvXYColumns(
        x: Float64List.fromList(<double>[0, 1, 1, 1, 2]),
        y: Float64List.fromList(<double>[0, 1, 2, 3, 4]),
      );
      final LvChartController controller = LvChartController(xRange: (0, 2));
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            controller: controller,
            trackballBehavior: const LvTrackballBehavior(),
            series: <LvCartesianSeries>[LvLineSeries(data: data)],
          ),
        ),
      );
      await _tabToChart(tester);
      final List<double> xs = <double>[];
      for (final LogicalKeyboardKey key in <LogicalKeyboardKey>[
        LogicalKeyboardKey.arrowLeft, // shows the point nearest the centre
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowLeft,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pump();
        xs.add(_hit(tester)!.points.first.x);
      }
      expect(xs, <double>[1, 0, 1, 2, 2, 1, 0]);
    });

    testWidgets('scatter points in any order step in order of x', (
      WidgetTester tester,
    ) async {
      final LvXYColumns data = LvXYColumns(
        x: Float64List.fromList(<double>[3, 0, 4, 1, 2]),
        y: Float64List.fromList(<double>[3, 0, 4, 1, 2]),
        sortedByX: false,
      );
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            tooltipBehavior: const LvTooltipBehavior(),
            series: <LvCartesianSeries>[LvScatterSeries(data: data)],
          ),
        ),
      );
      await _tabToChart(tester);
      final List<double> xs = <double>[];
      for (final LogicalKeyboardKey key in <LogicalKeyboardKey>[
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowLeft,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pump();
        xs.add(_hit(tester)!.points.single.x);
      }
      expect(xs, <double>[2, 3, 4, 4, 3]);
    });

    testWidgets('right is larger x in right-to-left text too', (
      WidgetTester tester,
    ) async {
      final List<(String, TextDirection)> said = _announcements(tester);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            trackballBehavior: const LvTrackballBehavior(),
            series: <LvCartesianSeries>[
              LvLineSeries(data: _rising, name: 'Up'),
            ],
          ),
          direction: TextDirection.rtl,
        ),
      );
      await _tabToChart(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      final RenderLvCartesianChart chart = _render(tester);
      expect(_hit(tester)!.points.single.x, 51);
      expect(chart.mapX(51), greaterThan(chart.mapX(50)));
      expect(said.last, ('51, Up: 51', TextDirection.rtl));
    });

    testWidgets('losing focus hides what a key showed', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            trackballBehavior: const LvTrackballBehavior(),
            series: <LvCartesianSeries>[LvLineSeries(data: _rising)],
          ),
        ),
      );
      await _tabToChart(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_hit(tester), isNotNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_hit(tester), isNull);
    });
  });
}
