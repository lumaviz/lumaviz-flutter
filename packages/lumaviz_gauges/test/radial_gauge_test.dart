import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
import 'package:lumaviz_gauges/src/geometry.dart';
import 'package:lumaviz_gauges/src/render_face.dart';
import 'package:lumaviz_gauges/src/render_pointers.dart';

import 'support.dart';

const LvGaugeThemeData _theme = LvGaugeThemeData();

void main() {
  group('face', () {
    testWidgets('draws the axis line, bands, ticks and labels', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            axes: <LvArcAxis>[
              LvArcAxis(
                ranges: <LvRangeBand>[
                  LvRangeBand(from: 0, to: 60),
                  LvRangeBand(
                    from: 80,
                    to: 100,
                    color: Color(0xFF123456),
                    thickness: 12,
                    offset: 3,
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      final RenderGaugeFace face = faceOf(tester);
      expect(face.debugLabels, <List<String>>[
        <String>[
          '0',
          '10',
          '20',
          '30',
          '40',
          '50',
          '60',
          '70',
          '80',
          '90',
          '100',
        ],
      ]);
      final Offset c = face.frame.center;
      expect(face.frame.radius, 150);
      expect(
        face,
        paints
          ..arc(
            rect: Rect.fromCircle(center: c, radius: 147),
            startAngle: canvasRadians(-135),
            sweepAngle: radians(270),
            color: _theme.axisLineColor,
            strokeWidth: 6,
          )
          ..arc(
            rect: Rect.fromCircle(center: c, radius: 147),
            startAngle: canvasRadians(-135),
            sweepAngle: radians(270 * 0.6),
            color: LvGaugeThemeData.trafficLight[0],
            strokeWidth: 6,
          )
          ..arc(
            rect: Rect.fromCircle(center: c, radius: 144),
            color: const Color(0xFF123456),
            strokeWidth: 12,
          )
          // Ticks start inside the line: the first minor tick, at 2.
          ..line(
            p1: face.frame.point(-135 + 270 * 0.02, 144),
            p2: face.frame.point(-135 + 270 * 0.02, 140),
            color: _theme.minorTickColor,
            strokeWidth: 1,
          )
          ..paragraph(),
      );
      expect(face, paintsExactlyCountTimes(#drawLine, 51));
      expect(face, paintsExactlyCountTimes(#drawParagraph, 11));
    });

    testWidgets('can hide the line, ticks and labels', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            axes: <LvArcAxis>[
              LvArcAxis(showAxisLine: false, showLabels: false),
            ],
          ),
        ),
      );
      final RenderGaugeFace face = faceOf(tester);
      expect(face, paintsExactlyCountTimes(#drawArc, 0));
      expect(face, paintsExactlyCountTimes(#drawParagraph, 0));
      // Without the line, ticks start at the axis's edge.
      expect(face, paints..line(p1: face.frame.point(-135 + 270 * 0.02, 150)));

      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            axes: <LvArcAxis>[
              LvArcAxis(
                showTicks: false,
                ranges: <LvRangeBand>[LvRangeBand(from: 50, to: 50)],
              ),
            ],
          ),
        ),
      );
      // The empty band draws nothing.
      expect(faceOf(tester), paintsExactlyCountTimes(#drawArc, 1));
      expect(faceOf(tester), paintsExactlyCountTimes(#drawLine, 0));
      expect(faceOf(tester), paintsExactlyCountTimes(#drawParagraph, 11));
    });

    testWidgets('puts ticks and labels outside the arc, with room for them', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            axes: <LvArcAxis>[
              LvArcAxis(
                minorTickCount: 0,
                tickPosition: LvGaugeTickPosition.outside,
                labelPosition: LvGaugeLabelPosition.outside,
              ),
            ],
          ),
        ),
      );
      final RenderGaugeFace face = faceOf(tester);
      // The widest reach is "100" at 135°: 33 wide and 11 high, seen at 45°,
      // past 8 of tick and a 4 px gap.
      final double reach = 8 + 4 + (33 + 11) * math.sqrt1_2;
      expect(face.frame.radius, closeTo(150 - reach, 1e-9));
      final double r = face.frame.radius;
      // Ticks start at the line's outer edge and reach outwards.
      expect(
        face,
        paints..something(
          (Symbol method, List<dynamic> args) =>
              method == #drawLine &&
              args[0] == face.frame.point(0, r) &&
              args[1] == face.frame.point(0, r + 8),
        ),
      );
      final List<Rect> rects = face.debugLabelRects.single;
      // "50" sits straight above the top tick, its bottom edge 4 px away.
      expect(rects[5].bottom, closeTo(face.frame.center.dy - r - 12, 1e-9));
      expect(rects[5].center.dx, closeTo(face.frame.center.dx, 1e-9));
      // Every label fits in the gauge.
      for (final Rect rect in rects) {
        expect(
          const Rect.fromLTWH(
                0,
                0,
                300,
                300,
              ).inflate(1e-9).contains(rect.topLeft) &&
              const Rect.fromLTWH(
                0,
                0,
                300,
                300,
              ).inflate(1e-9).contains(rect.bottomRight),
          isTrue,
          reason: '$rect',
        );
      }
      expect(gaugeRadius(tester), r);
      expect(pointersOf(tester).pads.single, closeTo(reach, 1e-9));
    });

    testWidgets('ticks can cross the line; labels clear the ticks they meet', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            axes: <LvArcAxis>[
              LvArcAxis(
                minorTickCount: 0,
                tickPosition: LvGaugeTickPosition.cross,
              ),
            ],
          ),
        ),
      );
      RenderGaugeFace face = faceOf(tester);
      // Half a crossing tick reaches past the line, so the gauge shrinks.
      expect(face.frame.radius, 146);
      expect(
        face,
        paints..something(
          (Symbol method, List<dynamic> args) =>
              method == #drawLine &&
              args[0] == face.frame.point(0, 140 - 4) &&
              args[1] == face.frame.point(0, 146 + 4),
        ),
      );
      // Inside labels start past half a tick and the gap: at 132.
      expect(
        face.debugLabelRects.single[5].top,
        closeTo(face.frame.center.dy - 132, 1e-9),
      );

      // Ticks outside leave inside labels next to the line; a hidden line
      // leaves outside ticks at the axis's edge.
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            axes: <LvArcAxis>[
              LvArcAxis(
                minorTickCount: 0,
                showAxisLine: false,
                tickPosition: LvGaugeTickPosition.outside,
              ),
            ],
          ),
        ),
      );
      face = faceOf(tester);
      expect(face.frame.radius, 142);
      expect(
        face.debugLabelRects.single[5].top,
        closeTo(face.frame.center.dy - 142 + 4, 1e-9),
      );
      expect(
        face,
        paints..something(
          (Symbol method, List<dynamic> args) =>
              method == #drawLine &&
              args[0] == face.frame.point(0, 142) &&
              args[1] == face.frame.point(0, 150),
        ),
      );
    });

    testWidgets('labels a full circle once where its ends meet', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            axes: <LvArcAxis>[LvArcAxis(startAngle: 0, sweepAngle: 360)],
          ),
        ),
      );
      expect(faceOf(tester).debugLabels.single, hasLength(10));
      expect(faceOf(tester).debugLabels.single.last, '90');
    });

    testWidgets('thins labels that would overlap', (WidgetTester tester) async {
      await tester.pumpWidget(
        host(
          const LvRadialGauge(axes: <LvArcAxis>[LvArcAxis(tickCount: 20)]),
          width: 120,
          height: 120,
        ),
      );
      final List<String> labels = faceOf(tester).debugLabels.single;
      expect(labels.length, lessThan(21));
      expect(labels.first, '0');

      // With no room at all, only the first label is left.
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            axes: <LvArcAxis>[LvArcAxis(max: 1, tickCount: 1)],
          ),
          width: 20,
          height: 20,
        ),
      );
      expect(faceOf(tester).debugLabels.single, <String>['0']);
    });

    testWidgets('takes an axis formatter, colours and label style', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            axes: <LvArcAxis>[
              LvArcAxis(
                tickCount: 4,
                formatter: LvNumberFormatter(suffix: ' %'),
                lineColor: Color(0xFF00FF00),
                lineWidth: 10,
              ),
            ],
          ),
        ),
      );
      expect(faceOf(tester).debugLabels.single, <String>[
        '0 %',
        '20 %',
        '40 %',
        '60 %',
        '80 %',
        '100 %',
      ]);
      expect(
        faceOf(tester),
        paints..arc(color: const Color(0xFF00FF00), strokeWidth: 10),
      );

      // Big labels on a small gauge are thinned.
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            axes: <LvArcAxis>[LvArcAxis(labelStyle: TextStyle(fontSize: 40))],
          ),
        ),
      );
      expect(faceOf(tester).debugLabels.single.length, lessThan(11));
    });

    testWidgets('takes its tokens from the nearest LvTheme', (
      WidgetTester tester,
    ) async {
      const LvGaugeThemeData custom = LvGaugeThemeData(
        axisLineColor: Color(0xFF111111),
        axisLineWidth: 3,
        tickColor: Color(0xFF222222),
        rangeColors: <Color>[Color(0xFF333333)],
        barColor: Color(0xFF444444),
        pointerColor: Color(0xFF555555),
      );
      await tester.pumpWidget(
        LvTheme(
          data: const LvThemeData(gauge: custom),
          child: host(
            const LvRadialGauge(
              axes: <LvArcAxis>[
                LvArcAxis(
                  minorTickCount: 0,
                  ranges: <LvRangeBand>[
                    LvRangeBand(from: 0, to: 10),
                    LvRangeBand(from: 10, to: 20),
                  ],
                ),
              ],
              pointers: <LvPointer>[
                LvGaugeBar(value: 40),
                LvGaugeMarker(value: 40),
              ],
            ),
          ),
        ),
      );
      expect(
        faceOf(tester),
        paints
          ..arc(color: const Color(0xFF111111), strokeWidth: 3)
          ..arc(color: const Color(0xFF333333), strokeWidth: 3)
          ..arc(color: const Color(0xFF333333), strokeWidth: 3)
          ..line(color: const Color(0xFF222222)),
      );
      expect(
        pointersOf(tester),
        paints
          ..arc(color: const Color(0xFF444444), strokeWidth: 3)
          ..circle(color: const Color(0xFF555555)),
      );
    });

    testWidgets('follows the text scale and direction', (
      WidgetTester tester,
    ) async {
      Widget gauge(TextScaler scaler, TextDirection direction) => MediaQuery(
        data: MediaQueryData(textScaler: scaler),
        child: host(const LvRadialGauge(), textDirection: direction),
      );
      await tester.pumpWidget(gauge(TextScaler.noScaling, TextDirection.ltr));
      final RenderGaugeFace face = faceOf(tester);
      expect(face.textScaler, TextScaler.noScaling);
      expect(face.textDirection, TextDirection.ltr);
      expect(face.axes, const <LvArcAxis>[LvArcAxis()]);
      expect(face.pads, <double>[0]);
      expect(face.theme, _theme);
      await tester.pumpWidget(
        gauge(const TextScaler.linear(2), TextDirection.rtl),
      );
      expect(faceOf(tester), same(face));
      expect(face.textScaler, const TextScaler.linear(2));
      expect(face.textDirection, TextDirection.rtl);
    });
  });

  group('layout', () {
    const List<LvArcAxis> half = <LvArcAxis>[
      LvArcAxis(startAngle: -90, sweepAngle: 180),
    ];

    testWidgets('fills a bounded box and centres its arcs', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(const LvRadialGauge(axes: half), width: 400, height: 300),
      );
      expect(tester.getSize(find.byType(LvRadialGauge)), const Size(400, 300));
      final RenderGaugeFace face = faceOf(tester);
      expect(face.frame.radius, 200);
      expect(face.frame.center.dx, 200);
    });

    testWidgets('takes the shape of its arcs where unbounded', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: Column(children: <Widget>[LvRadialGauge(axes: half)]),
            ),
          ),
        ),
      );
      Size size = tester.getSize(find.byType(LvRadialGauge));
      expect(size.width, 300);
      expect(size.height, closeTo(165, 1e-9));

      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              height: 110,
              child: Row(children: <Widget>[LvRadialGauge(axes: half)]),
            ),
          ),
        ),
      );
      size = tester.getSize(find.byType(LvRadialGauge));
      expect(size.width, closeTo(200, 1e-9));
      expect(size.height, 110);

      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: UnconstrainedBox(child: LvRadialGauge(axes: half)),
        ),
      );
      expect(
        tester.getSize(find.byType(LvRadialGauge)).width,
        RadialFrame.defaultWidth,
      );
    });

    testWidgets('leaves room for markers and bands past the axis line', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvRadialGauge(pointers: <LvPointer>[LvGaugeMarker(value: 50)]),
        ),
      );
      // A 16 px marker on a 6 px line reaches 5 px past it.
      expect(gaugeRadius(tester), 145);
      final RenderGaugePointers pointers = pointersOf(tester);
      expect(pointers.pads, <double>[5]);
      expect(pointers.axes, const <LvArcAxis>[LvArcAxis()]);
      expect(pointers.pointers, const <LvPointer>[LvGaugeMarker(value: 50)]);
      expect(pointers.from, <double>[50]);
      expect(pointers.to, <double>[50]);
      expect(pointers.theme, _theme);
    });

    testWidgets('places annotations by angle and radius', (
      WidgetTester tester,
    ) async {
      Widget gauge(double angle, Alignment alignment) => host(
        LvRadialGauge(
          annotations: <LvRadialAnnotation>[
            LvRadialAnnotation(
              angle: angle,
              radius: 0.5,
              alignment: alignment,
              child: const SizedBox(key: Key('note'), width: 20, height: 10),
            ),
          ],
        ),
      );
      await tester.pumpWidget(gauge(90, Alignment.center));
      final Finder note = find.byKey(const Key('note'));
      expect(tester.getCenter(note), gaugePoint(tester, 90, 75));

      await tester.pumpWidget(gauge(180, Alignment.topCenter));
      final Offset spot = gaugePoint(tester, 180, 75);
      expect(tester.getTopLeft(note), spot - const Offset(10, 0));

      // A child that changes size, in the same place, is placed again.
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            annotations: <LvRadialAnnotation>[
              LvRadialAnnotation(
                angle: 180,
                radius: 0.5,
                alignment: Alignment.topCenter,
                child: SizedBox(key: Key('note'), width: 60, height: 10),
              ),
            ],
          ),
        ),
      );
      expect(tester.getTopLeft(note), spot - const Offset(30, 0));
    });

    testWidgets('annotations get taps away from draggable pointers', (
      WidgetTester tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        host(
          LvRadialGauge(
            pointers: <LvPointer>[
              LvGaugeMarker(value: 0, draggable: true, onChanged: (_) {}),
            ],
            annotations: <LvRadialAnnotation>[
              LvRadialAnnotation(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => taps++,
                  child: const SizedBox(width: 40, height: 40),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.tapAt(gaugePoint(tester, 0, 0));
      expect(taps, 1);
    });

    testWidgets('says what is wrong with a bad configuration', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(host(const LvRadialGauge(axes: <LvArcAxis>[])));
      expect(
        tester.takeException().toString(),
        contains('needs at least one axis'),
      );
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            pointers: <LvPointer>[LvGaugeBar(value: 1, axisIndex: 1)],
          ),
        ),
      );
      expect(
        tester.takeException().toString(),
        contains('is on axis 1, but the gauge has 1 axis.'),
      );
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            axes: <LvArcAxis>[LvArcAxis(), LvArcAxis(radius: 0.5)],
            pointers: <LvPointer>[LvGaugeBar(value: 1, axisIndex: 2)],
          ),
        ),
      );
      expect(tester.takeException().toString(), contains('has 2 axes.'));
    });
  });

  group('pointers', () {
    testWidgets('a needle points at its value from the centre', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvRadialGauge(pointers: <LvPointer>[LvGaugeNeedle(value: 50)]),
        ),
      );
      final Offset c = faceOf(tester).frame.center;
      expect(
        pointersOf(tester),
        paints
          ..translate(x: 0, y: 0)
          ..translate(x: c.dx, y: c.dy)
          ..rotate(angle: 0)
          ..path(
            includes: const <Offset>[Offset(0, -100), Offset(0, -1)],
            excludes: const <Offset>[Offset(0, -115), Offset(4, 0)],
            color: _theme.pointerColor,
          )
          ..circle(x: 0, y: 0, radius: 6, color: _theme.pointerColor),
      );

      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            pointers: <LvPointer>[
              LvGaugeNeedle(
                value: 100,
                tailLength: 0.2,
                hubRadius: 0,
                width: 10,
                color: Color(0xFFAA0000),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        pointersOf(tester),
        paints
          ..rotate(angle: radians(135))
          ..path(
            includes: const <Offset>[Offset(0, 25)],
            color: const Color(0xFFAA0000),
          ),
      );
      expect(pointersOf(tester), paintsExactlyCountTimes(#drawCircle, 0));
    });

    testWidgets('a painter replaces a needle', (WidgetTester tester) async {
      final List<(Size, Color)> calls = <(Size, Color)>[];
      await tester.pumpWidget(
        host(
          LvRadialGauge(
            pointers: <LvPointer>[
              LvGaugeNeedle(
                value: 50,
                painter: (Canvas canvas, Size size, Color color) =>
                    calls.add((size, color)),
              ),
            ],
          ),
        ),
      );
      expect(calls.single, (const Size(4, 112.5), _theme.pointerColor));
    });

    testWidgets('markers draw each shape, turned to the axis', (
      WidgetTester tester,
    ) async {
      Future<void> pumpShape(LvGaugeMarkerShape shape) => tester.pumpWidget(
        host(
          LvRadialGauge(
            pointers: <LvPointer>[LvGaugeMarker(value: 75, shape: shape)],
          ),
        ),
      );
      await pumpShape(LvGaugeMarkerShape.circle);
      // The marker reaches 5 px past the line, so the radius is 145.
      final Offset at = faceOf(tester).frame.point(67.5, 142);
      expect(
        pointersOf(tester),
        paints
          ..translate(x: 0, y: 0)
          ..translate(x: at.dx, y: at.dy)
          ..rotate(angle: radians(67.5))
          ..circle(x: 0, y: 0, radius: 8, color: _theme.pointerColor),
      );
      await pumpShape(LvGaugeMarkerShape.square);
      expect(
        pointersOf(tester),
        paints..rect(rect: const Rect.fromLTRB(-8, -8, 8, 8)),
      );
      await pumpShape(LvGaugeMarkerShape.diamond);
      expect(
        pointersOf(tester),
        paints..path(
          includes: const <Offset>[Offset(0, -7), Offset(7, 0)],
          excludes: const <Offset>[Offset(6, -6)],
        ),
      );
      await pumpShape(LvGaugeMarkerShape.triangle);
      expect(
        pointersOf(tester),
        paints..path(
          includes: const <Offset>[Offset(0, -7), Offset(7, 7)],
          excludes: const <Offset>[Offset(-6, -6)],
        ),
      );
    });

    testWidgets('a painter replaces a marker; anticlockwise axes flip it', (
      WidgetTester tester,
    ) async {
      final List<(Size, Color)> calls = <(Size, Color)>[];
      await tester.pumpWidget(
        host(
          LvRadialGauge(
            axes: const <LvArcAxis>[
              LvArcAxis(startAngle: 135, sweepAngle: -270),
            ],
            pointers: <LvPointer>[
              LvGaugeMarker(
                value: 50,
                size: 10,
                color: const Color(0xFF00AA00),
                painter: (Canvas canvas, Size size, Color color) =>
                    calls.add((size, color)),
              ),
            ],
          ),
        ),
      );
      expect(calls.single, (const Size(10, 10), const Color(0xFF00AA00)));
      expect(pointersOf(tester), paints..scale(x: -1, y: 1));
    });

    testWidgets('a bar runs from its origin to its value, clamped', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            pointers: <LvPointer>[
              LvGaugeBar(value: 150, strokeCap: StrokeCap.round),
              LvGaugeBar(value: 20, origin: 50, thickness: 4, offset: 10),
              LvGaugeBar(value: 0),
            ],
          ),
        ),
      );
      final Offset c = faceOf(tester).frame.center;
      expect(
        pointersOf(tester),
        paints
          ..arc(
            rect: Rect.fromCircle(center: c, radius: 147),
            startAngle: canvasRadians(-135),
            sweepAngle: radians(270),
            color: _theme.barColor,
            strokeWidth: 6,
            strokeCap: StrokeCap.round,
          )
          ..arc(
            rect: Rect.fromCircle(center: c, radius: 137),
            startAngle: canvasRadians(0),
            sweepAngle: radians(-81),
            strokeWidth: 4,
            strokeCap: StrokeCap.butt,
          ),
      );
      // The bar at its origin has no length, so draws nothing.
      expect(pointersOf(tester), paintsExactlyCountTimes(#drawArc, 2));
    });

    testWidgets('a painter replaces a bar, along the arc it would stroke', (
      WidgetTester tester,
    ) async {
      final List<(Path, double, Color)> calls = <(Path, double, Color)>[];
      void record(Canvas canvas, Path path, double thickness, Color color) =>
          calls.add((path, thickness, color));
      await tester.pumpWidget(
        host(
          LvRadialGauge(
            pointers: <LvPointer>[
              LvGaugeBar(value: 50, thickness: 8, painter: record),
              LvGaugeBar(value: 0, painter: record),
            ],
          ),
        ),
      );
      // The bar at its origin has no length, so its painter is not called.
      final (Path path, double thickness, Color color) = calls.single;
      expect(thickness, 8);
      expect(color, _theme.barColor);
      // 8 px on a 6 px line reaches 1 px past it: the radius is 149, and the
      // bar's middle is 3 px in from the outer edge, at 146.
      final double radius = gaugeRadius(tester) - 3;
      expect(radius, 146);
      final PathMetric metric = path.computeMetrics().single;
      // Path metrics measure arcs as curves in single precision.
      expect(metric.length, closeTo(radius * radians(135), 0.5));
      final Offset start = metric.getTangentForOffset(0)!.position;
      final Offset end = metric.getTangentForOffset(metric.length)!.position;
      final RenderGaugeFace face = faceOf(tester);
      expect((start - face.frame.point(-135, radius)).distance, lessThan(0.01));
      expect((end - face.frame.point(0, radius)).distance, lessThan(0.01));
      expect(pointersOf(tester), paintsExactlyCountTimes(#drawArc, 0));
    });

    testWidgets('a pointer shows its value on its own axis', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            axes: <LvArcAxis>[
              LvArcAxis(),
              LvArcAxis(max: 50, radius: 0.5, lineWidth: 2),
            ],
            pointers: <LvPointer>[LvGaugeBar(value: 25, axisIndex: 1)],
          ),
        ),
      );
      expect(faceOf(tester).debugLabels, hasLength(2));
      expect(
        pointersOf(tester),
        paints..arc(
          rect: Rect.fromCircle(
            center: faceOf(tester).frame.center,
            radius: 74,
          ),
          sweepAngle: radians(135),
          strokeWidth: 2,
        ),
      );
    });
  });

  testWidgets('describes itself to screen readers', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(host(const LvRadialGauge()));
    expect(
      tester.getSemantics(find.byType(LvRadialGauge)),
      isSemantics(label: 'Gauge', value: ''),
    );

    await tester.pumpWidget(
      host(
        LvRadialGauge(
          semanticLabel: 'Engine',
          axes: const <LvArcAxis>[
            LvArcAxis(formatter: LvNumberFormatter(suffix: ' rpm')),
          ],
          pointers: <LvPointer>[
            const LvGaugeNeedle(value: 42, semanticLabel: 'Speed'),
            const LvGaugeBar(value: 180),
            LvGaugeMarker(value: 7, draggable: true, onChanged: (_) {}),
          ],
        ),
      ),
    );
    expect(
      tester.getSemantics(find.byType(LvRadialGauge)),
      isSemantics(label: 'Engine', value: 'Speed 42 rpm, 100 rpm'),
    );
    handle.dispose();
  });
}
