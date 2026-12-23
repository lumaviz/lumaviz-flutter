import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
import 'package:lumaviz_gauges/src/linear_geometry.dart';
import 'package:lumaviz_gauges/src/render_linear.dart';

import 'support.dart';

const LvGaugeThemeData _theme = LvGaugeThemeData();

// The test font draws each character as a square of the font size, so the
// default labels are 11 high and "100" is 33 wide. A default axis's lane
// reaches 3 outside its line's middle and 3 + 8 + 4 + 11 = 26 inside, and
// its line ends stay half of "100", 16.5, from the gauge's ends.
const double _inside = 26;
const double _pad = 16.5;

/// The main coordinate of [fraction] along the linear gauge's lines.
double _along(WidgetTester tester, double fraction, {bool reversed = false}) =>
    linearFaceOf(tester).frame.along(fraction, reversed);

/// Where the middle of axis [i]'s line is, across the gauge.
double _line(WidgetTester tester, [int i = 0]) =>
    linearFaceOf(tester).frame.lines[i];

/// Matches a drawLine call whose paint has [cap].
PaintPatternPredicate _lineWithCap(StrokeCap cap) =>
    (Symbol method, List<dynamic> arguments) =>
        method == #drawLine && (arguments[2] as Paint).strokeCap == cap;

/// Matches a drawLine call from [p1] to [p2].
PaintPatternPredicate _lineFrom(Offset p1, Offset p2) =>
    (Symbol method, List<dynamic> arguments) =>
        method == #drawLine && arguments[0] == p1 && arguments[1] == p2;

/// Counts how often an annotation paints.
class _CountingPainter extends CustomPainter {
  int count = 0;

  @override
  void paint(Canvas canvas, Size size) => count++;

  @override
  bool shouldRepaint(_CountingPainter oldDelegate) => false;
}

void main() {
  group('face', () {
    testWidgets('draws the axis line, bands, ticks and labels', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            axes: <LvLinearAxis>[
              LvLinearAxis(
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
      final RenderLinearGaugeFace face = linearFaceOf(tester);
      expect(face.size, const Size(300, 300));
      // The lane is 29 thick, centred in the 300 px box.
      final double y = _line(tester);
      expect(y, (300 - 3 - _inside) / 2 + 3);
      expect(face.frame.start, _pad);
      expect(face.frame.end, 300 - _pad);
      // At this length, every second label fits.
      expect(face.debugLabels.single, <String>[
        '0',
        '20',
        '40',
        '60',
        '80',
        '100',
      ]);
      expect(
        face,
        paints
          ..line(
            p1: Offset(_pad, y),
            p2: Offset(300 - _pad, y),
            strokeWidth: 6,
            color: _theme.axisLineColor,
          )
          ..line(
            p1: Offset(_pad, y),
            p2: Offset(_along(tester, 0.6), y),
            strokeWidth: 6,
            color: LvGaugeThemeData.trafficLight[0],
          )
          ..line(
            p1: Offset(_along(tester, 0.8), y + 3),
            p2: Offset(300 - _pad, y + 3),
            strokeWidth: 12,
            color: const Color(0xFF123456),
          )
          // Minor ticks start at the line's inside edge: the first, at 2.
          ..line(
            p1: Offset(_along(tester, 0.02), y + 3),
            p2: Offset(_along(tester, 0.02), y + 7),
            strokeWidth: 1,
            color: _theme.minorTickColor,
          )
          // Then major ticks, 8 long: the first, at 0.
          ..something(_lineFrom(Offset(_pad, y + 3), Offset(_pad, y + 11)))
          ..paragraph(),
      );
      expect(face, paintsExactlyCountTimes(#drawLine, 3 + 40 + 11));
      expect(face, paintsExactlyCountTimes(#drawParagraph, 6));
      // Labels sit below the ticks, centred on their values.
      expect(
        face.debugLabelRects.single.first,
        Rect.fromLTWH(_pad - 5.5, y + 15, 11, 11),
      );
      expect(
        face.debugLabelRects.single.last,
        Rect.fromLTWH(300 - _pad - 16.5, y + 15, 33, 11),
      );
    });

    testWidgets('can hide the line, ticks and labels', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            axes: <LvLinearAxis>[
              LvLinearAxis(
                showAxisLine: false,
                showLabels: false,
                ranges: <LvRangeBand>[LvRangeBand(from: 50, to: 50)],
              ),
            ],
          ),
        ),
      );
      final RenderLinearGaugeFace face = linearFaceOf(tester);
      // No line, and the empty band draws nothing: only ticks are left.
      expect(face, paintsExactlyCountTimes(#drawLine, 51));
      expect(face, paintsExactlyCountTimes(#drawParagraph, 0));
      // The hidden line keeps its room, so ticks still start at its edge,
      // and with no labels the line runs from end to end.
      final double y = _line(tester);
      expect(face.frame.start, 0);
      expect(face, paints..line(p1: Offset(_along(tester, 0.02), y + 3)));

      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            axes: <LvLinearAxis>[LvLinearAxis(showTicks: false, lineWidth: 0)],
          ),
        ),
      );
      expect(linearFaceOf(tester), paintsExactlyCountTimes(#drawLine, 0));
      expect(linearFaceOf(tester), paintsExactlyCountTimes(#drawParagraph, 6));
    });

    testWidgets('puts ticks and labels outside or across the line', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            axes: <LvLinearAxis>[
              LvLinearAxis(
                minorTickCount: 0,
                tickPosition: LvGaugeTickPosition.outside,
                labelPosition: LvGaugeLabelPosition.outside,
              ),
            ],
          ),
        ),
      );
      double y = _line(tester);
      expect(y, (300 - 29) / 2 + 26);
      expect(
        linearFaceOf(tester),
        paints..something(_lineFrom(Offset(_pad, y - 11), Offset(_pad, y - 3))),
      );
      expect(
        linearFaceOf(tester).debugLabelRects.single.first,
        Rect.fromLTWH(_pad - 5.5, y - 15 - 11, 11, 11),
      );

      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            axes: <LvLinearAxis>[
              LvLinearAxis(
                minorTickCount: 0,
                tickPosition: LvGaugeTickPosition.cross,
              ),
            ],
          ),
        ),
      );
      y = _line(tester);
      expect(
        linearFaceOf(tester),
        paints..something(_lineFrom(Offset(_pad, y - 7), Offset(_pad, y + 7))),
      );
      // Labels clear half a crossing tick.
      expect(
        linearFaceOf(tester).debugLabelRects.single.first.top,
        y + 3 + 4 + 4,
      );
    });

    testWidgets('runs a vertical axis from bottom to top, labels right', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(const LvLinearGauge(orientation: Axis.vertical)),
      );
      final RenderLinearGaugeFace face = linearFaceOf(tester);
      // Vertical labels need room for "100" across the line, and half
      // their height past its ends.
      expect(face.metrics.lanes.single, (outside: 3.0, inside: 48.0));
      final double x = _line(tester);
      expect(x, (300 - 51) / 2 + 3);
      expect(face.frame.start, 5.5);
      expect(face.frame.end, 294.5);
      expect(face.debugLabels.single, hasLength(11));
      expect(
        face.debugLabelRects.single.first,
        Rect.fromLTWH(x + 15, 294.5 - 5.5, 11, 11),
      );
      expect(
        face.debugLabelRects.single.last,
        Rect.fromLTWH(x + 15, 0, 33, 11),
      );
      expect(
        face,
        paints..line(p1: Offset(x, 5.5), p2: Offset(x, 294.5), strokeWidth: 6),
      );

      // Labels outside a vertical line sit on its left, against it.
      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            orientation: Axis.vertical,
            axes: <LvLinearAxis>[
              LvLinearAxis(labelPosition: LvGaugeLabelPosition.outside),
            ],
          ),
        ),
      );
      final double left = _line(tester);
      expect(
        linearFaceOf(tester).debugLabelRects.single.last.right,
        left - 3 - 4,
      );
    });

    testWidgets('runs right to left in right-to-left text, unless inverted', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(const LvLinearGauge(), textDirection: TextDirection.rtl),
      );
      final RenderLinearGaugeFace face = linearFaceOf(tester);
      expect(face.debugLabelRects.single.first.center.dx, 300 - _pad);
      expect(face.debugLabelRects.single.last.center.dx, _pad);

      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            axes: <LvLinearAxis>[LvLinearAxis(inverted: true)],
          ),
          textDirection: TextDirection.rtl,
        ),
      );
      expect(linearFaceOf(tester).debugLabelRects.single.first.center.dx, _pad);

      // Inverted, a vertical axis runs from top to bottom.
      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            orientation: Axis.vertical,
            axes: <LvLinearAxis>[LvLinearAxis(inverted: true)],
          ),
        ),
      );
      expect(linearFaceOf(tester).debugLabelRects.single.first.center.dy, 5.5);
    });

    testWidgets('thins labels that would overlap', (WidgetTester tester) async {
      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            axes: <LvLinearAxis>[LvLinearAxis(tickCount: 20)],
          ),
          width: 120,
        ),
      );
      final List<String> labels = linearFaceOf(tester).debugLabels.single;
      expect(labels.length, lessThan(21));
      expect(labels.first, '0');
    });

    testWidgets('takes an axis formatter, colours and label style', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            axes: <LvLinearAxis>[
              LvLinearAxis(
                tickCount: 4,
                formatter: LvNumberFormatter(suffix: '%'),
                lineColor: Color(0xFF00FF00),
                lineWidth: 10,
                labelStyle: TextStyle(fontSize: 8),
              ),
            ],
          ),
          width: 400,
        ),
      );
      final RenderLinearGaugeFace face = linearFaceOf(tester);
      expect(face.debugLabels.single, <String>[
        '0%',
        '20%',
        '40%',
        '60%',
        '80%',
        '100%',
      ]);
      expect(face.debugLabelRects.single.first.height, 8);
      expect(
        face,
        paints..line(color: const Color(0xFF00FF00), strokeWidth: 10),
      );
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
        labelStyle: TextStyle(fontSize: 5),
      );
      await tester.pumpWidget(
        LvTheme(
          data: const LvThemeData(gauge: custom),
          child: host(
            const LvLinearGauge(
              axes: <LvLinearAxis>[
                LvLinearAxis(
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
        linearFaceOf(tester),
        paints
          ..line(color: const Color(0xFF111111), strokeWidth: 3)
          ..line(color: const Color(0xFF333333), strokeWidth: 3)
          ..line(color: const Color(0xFF333333), strokeWidth: 3)
          ..line(color: const Color(0xFF222222)),
      );
      expect(linearFaceOf(tester).debugLabelRects.single.first.height, 5);
      expect(
        linearPointersOf(tester),
        paints
          ..line(color: const Color(0xFF444444), strokeWidth: 3)
          ..circle(color: const Color(0xFF555555)),
      );
    });

    testWidgets('follows the text scale and direction', (
      WidgetTester tester,
    ) async {
      Widget gauge(TextScaler scaler, TextDirection direction) => MediaQuery(
        data: MediaQueryData(textScaler: scaler),
        child: host(
          const Align(alignment: Alignment.topLeft, child: LvLinearGauge()),
          textDirection: direction,
        ),
      );
      await tester.pumpWidget(gauge(TextScaler.noScaling, TextDirection.ltr));
      final RenderLinearGaugeFace face = linearFaceOf(tester);
      expect(face.textScaler, TextScaler.noScaling);
      expect(face.textDirection, TextDirection.ltr);
      expect(face.axes, const <LvLinearAxis>[LvLinearAxis()]);
      expect(face.theme, _theme);
      expect(tester.getSize(find.byType(LvLinearGauge)).height, 29);

      await tester.pumpWidget(
        gauge(const TextScaler.linear(2), TextDirection.rtl),
      );
      expect(linearFaceOf(tester), same(face));
      expect(face.textScaler, const TextScaler.linear(2));
      expect(face.textDirection, TextDirection.rtl);
      // Labels twice the size need twice the room.
      expect(tester.getSize(find.byType(LvLinearGauge)).height, 3 + 15 + 22);
      expect(face.frame.start, 33);
      expect(face.debugLabelRects.single.first.height, 22);
    });
  });

  group('layout', () {
    testWidgets('fills its length and takes its thickness', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: Column(children: <Widget>[LvLinearGauge()]),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(LvLinearGauge)), const Size(300, 29));

      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              height: 200,
              child: Row(
                children: <Widget>[LvLinearGauge(orientation: Axis.vertical)],
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(LvLinearGauge)), const Size(51, 200));

      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: UnconstrainedBox(child: LvLinearGauge()),
        ),
      );
      expect(
        tester.getSize(find.byType(LvLinearGauge)),
        const Size(LinearMetrics.defaultLength, 29),
      );
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: UnconstrainedBox(
            child: LvLinearGauge(orientation: Axis.vertical),
          ),
        ),
      );
      expect(
        tester.getSize(find.byType(LvLinearGauge)),
        const Size(51, LinearMetrics.defaultLength),
      );
    });

    testWidgets('stacks several axes in order, apart', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const Align(
            alignment: Alignment.topLeft,
            child: LvLinearGauge(
              axisSpacing: 10,
              axes: <LvLinearAxis>[
                LvLinearAxis(labelPosition: LvGaugeLabelPosition.outside),
                LvLinearAxis(max: 50, lineWidth: 2),
              ],
              pointers: <LvPointer>[LvGaugeBar(value: 25, axisIndex: 1)],
            ),
          ),
        ),
      );
      final RenderLinearGaugeFace face = linearFaceOf(tester);
      // The first lane: labels outside (3 + 4 + 11) above a 3 px half line
      // with ticks (3 + 8) below. The second: a 1 px half line, ticks and
      // labels below.
      expect(face.metrics.lanes, <({double outside, double inside})>[
        (outside: 18.0, inside: 11.0),
        (outside: 1.0, inside: 24.0),
      ]);
      expect(face.frame.lines, <double>[18, 18 + 11 + 10 + 1]);
      expect(
        tester.getSize(find.byType(LvLinearGauge)).height,
        18 + 11 + 10 + 25,
      );
      expect(face.debugLabels, hasLength(2));
      expect(
        linearPointersOf(tester),
        paints..line(
          p1: Offset(_pad, 40),
          p2: Offset(_along(tester, 0.5), 40),
          strokeWidth: 2,
        ),
      );
    });

    testWidgets('leaves room for markers past the line and its ends', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const Align(
            alignment: Alignment.topLeft,
            child: LvLinearGauge(
              axes: <LvLinearAxis>[LvLinearAxis(showLabels: false)],
              pointers: <LvPointer>[LvGaugeMarker(value: 50, size: 30)],
            ),
          ),
        ),
      );
      final RenderLinearGaugeFace face = linearFaceOf(tester);
      expect(face.metrics.lanes.single, (outside: 15.0, inside: 15.0));
      expect(face.frame.start, 15);
      final RenderLinearGaugePointers pointers = linearPointersOf(tester);
      expect(pointers.metrics, face.metrics);
      expect(pointers.axes, const <LvLinearAxis>[
        LvLinearAxis(showLabels: false),
      ]);
      expect(pointers.pointers, const <LvPointer>[
        LvGaugeMarker(value: 50, size: 30),
      ]);
      expect(pointers.from, <double>[50]);
      expect(pointers.to, <double>[50]);
      expect(pointers.theme, _theme);
      expect(pointers.textDirection, TextDirection.ltr);
    });

    testWidgets('places annotations by value and offset', (
      WidgetTester tester,
    ) async {
      Widget gauge({
        double value = 50,
        Alignment alignment = Alignment.center,
        double width = 20,
        TextDirection textDirection = TextDirection.ltr,
        Axis orientation = Axis.horizontal,
      }) => host(
        LvLinearGauge(
          orientation: orientation,
          annotations: <LvLinearAnnotation>[
            LvLinearAnnotation(
              value: value,
              offset: -20,
              alignment: alignment,
              child: SizedBox(key: const Key('note'), width: width, height: 10),
            ),
          ],
        ),
        textDirection: textDirection,
      );
      final Finder note = find.byKey(const Key('note'));
      await tester.pumpWidget(gauge());
      expect(tester.getCenter(note), linearPoint(tester, 50, cross: -20));

      await tester.pumpWidget(
        gauge(value: 25, alignment: Alignment.bottomCenter),
      );
      final Offset spot = linearPoint(tester, 25, cross: -20);
      expect(tester.getTopLeft(note), spot - const Offset(10, 10));

      // A child that changes size, in the same place, is placed again.
      await tester.pumpWidget(
        gauge(value: 25, alignment: Alignment.bottomCenter, width: 60),
      );
      expect(tester.getTopLeft(note), spot - const Offset(30, 10));

      // Values past the ends sit at the ends, which follow the direction.
      await tester.pumpWidget(
        gauge(value: 500, textDirection: TextDirection.rtl),
      );
      expect(
        tester.getCenter(note).dx,
        tester.getTopLeft(find.byType(LvLinearGauge)).dx + _pad,
      );

      await tester.pumpWidget(gauge(orientation: Axis.vertical));
      expect(tester.getCenter(note), linearPoint(tester, 50, cross: -20));
      expect(
        tester.getCenter(note).dx,
        tester.getTopLeft(find.byType(LvLinearGauge)).dx + _line(tester) - 20,
      );
    });

    testWidgets('annotations get taps away from draggable pointers', (
      WidgetTester tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        host(
          LvLinearGauge(
            pointers: <LvPointer>[
              LvGaugeMarker(value: 0, draggable: true, onChanged: (_) {}),
            ],
            annotations: <LvLinearAnnotation>[
              LvLinearAnnotation(
                value: 80,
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
      await tester.tapAt(linearPoint(tester, 80));
      expect(taps, 1);
    });

    testWidgets('says what is wrong with a bad configuration', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(const LvLinearGauge(axes: <LvLinearAxis>[])),
      );
      expect(
        tester.takeException().toString(),
        contains('LvLinearGauge needs at least one axis'),
      );
      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            pointers: <LvPointer>[LvGaugeBar(value: 1, axisIndex: 1)],
          ),
        ),
      );
      expect(
        tester.takeException().toString(),
        contains(
          'Pointer 0 of an LvLinearGauge is on axis 1, but the gauge '
          'has 1 axis.',
        ),
      );
      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            pointers: <LvPointer>[
              LvGaugeBar(value: 1),
              LvGaugeNeedle(value: 1),
            ],
          ),
        ),
      );
      expect(
        tester.takeException().toString(),
        contains('Pointer 1 of an LvLinearGauge is an LvGaugeNeedle'),
      );
      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            axes: <LvLinearAxis>[LvLinearAxis(), LvLinearAxis()],
            annotations: <LvLinearAnnotation>[
              LvLinearAnnotation(value: 1, axisIndex: 2, child: SizedBox()),
            ],
          ),
        ),
      );
      expect(
        tester.takeException().toString(),
        contains(
          'Annotation 0 of an LvLinearGauge is on axis 2, but the '
          'gauge has 2 axes.',
        ),
      );
    });
  });

  group('pointers', () {
    testWidgets('a bar runs from its origin to its value, clamped', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            pointers: <LvPointer>[
              LvGaugeBar(value: 150, strokeCap: StrokeCap.round),
              LvGaugeBar(value: 20, origin: 50, thickness: 4, offset: 10),
              LvGaugeBar(value: 0),
            ],
          ),
        ),
      );
      final double y = _line(tester);
      expect(
        linearPointersOf(tester),
        paints
          ..line(
            p1: Offset(_pad, y),
            p2: Offset(300 - _pad, y),
            strokeWidth: 6,
            color: _theme.barColor,
          )
          ..line(
            p1: Offset(_along(tester, 0.5), y + 10),
            p2: Offset(_along(tester, 0.2), y + 10),
            strokeWidth: 4,
          ),
      );
      expect(
        linearPointersOf(tester),
        paints
          ..something(_lineWithCap(StrokeCap.round))
          ..something(_lineWithCap(StrokeCap.butt)),
      );
      // The bar at its origin has no length, so draws nothing.
      expect(linearPointersOf(tester), paintsExactlyCountTimes(#drawLine, 2));
    });

    testWidgets('a painter replaces a bar, along the line it would stroke', (
      WidgetTester tester,
    ) async {
      final List<(Path, double, Color)> calls = <(Path, double, Color)>[];
      void record(Canvas canvas, Path path, double thickness, Color color) =>
          calls.add((path, thickness, color));
      await tester.pumpWidget(
        host(
          LvLinearGauge(
            orientation: Axis.vertical,
            pointers: <LvPointer>[
              LvGaugeBar(
                value: 75,
                origin: 25,
                color: const Color(0xFF00AA00),
                painter: record,
              ),
              LvGaugeBar(value: 0, painter: record),
            ],
          ),
        ),
      );
      final (Path path, double thickness, Color color) = calls.single;
      expect(thickness, 6);
      expect(color, const Color(0xFF00AA00));
      final PathMetric metric = path.computeMetrics().single;
      final Offset start = metric.getTangentForOffset(0)!.position;
      final Offset end = metric.getTangentForOffset(metric.length)!.position;
      final double x = _line(tester);
      // A vertical bar grows upwards, from its origin to its value.
      expect(start, Offset(x, _along(tester, 0.25, reversed: true)));
      expect(end, Offset(x, _along(tester, 0.75, reversed: true)));
      expect(linearPointersOf(tester), paintsExactlyCountTimes(#drawLine, 0));
    });

    testWidgets('markers draw each shape, the right way round', (
      WidgetTester tester,
    ) async {
      Future<void> pumpShape(LvGaugeMarkerShape shape) => tester.pumpWidget(
        host(
          LvLinearGauge(
            pointers: <LvPointer>[LvGaugeMarker(value: 75, shape: shape)],
          ),
        ),
      );
      await pumpShape(LvGaugeMarkerShape.circle);
      final Offset at = Offset(_along(tester, 0.75), _line(tester));
      expect(
        linearPointersOf(tester),
        paints
          ..translate(x: 0, y: 0)
          ..translate(x: at.dx, y: at.dy)
          ..circle(x: 0, y: 0, radius: 8, color: _theme.pointerColor),
      );
      // Left to right, the canvas is only moved, not turned.
      expect(linearPointersOf(tester), paintsExactlyCountTimes(#rotate, 0));
      expect(linearPointersOf(tester), paintsExactlyCountTimes(#scale, 0));
      await pumpShape(LvGaugeMarkerShape.square);
      expect(
        linearPointersOf(tester),
        paints..rect(rect: const Rect.fromLTRB(-8, -8, 8, 8)),
      );
      await pumpShape(LvGaugeMarkerShape.diamond);
      expect(
        linearPointersOf(tester),
        paints..path(
          includes: const <Offset>[Offset(0, -7), Offset(7, 0)],
          excludes: const <Offset>[Offset(6, -6)],
        ),
      );
      await pumpShape(LvGaugeMarkerShape.triangle);
      expect(
        linearPointersOf(tester),
        paints..path(
          includes: const <Offset>[Offset(0, -7), Offset(7, 7)],
          excludes: const <Offset>[Offset(-6, -6)],
        ),
      );
    });

    testWidgets('a painter gets +x the way values grow and -y outwards', (
      WidgetTester tester,
    ) async {
      final List<(Size, Color)> calls = <(Size, Color)>[];
      Widget gauge(
        Axis orientation, {
        bool inverted = false,
        TextDirection textDirection = TextDirection.ltr,
      }) => host(
        LvLinearGauge(
          orientation: orientation,
          axes: <LvLinearAxis>[LvLinearAxis(inverted: inverted)],
          pointers: <LvPointer>[
            LvGaugeMarker(
              value: 50,
              size: 10,
              offset: 12,
              color: const Color(0xFF00AA00),
              painter: (Canvas canvas, Size size, Color color) =>
                  calls.add((size, color)),
            ),
          ],
        ),
        textDirection: textDirection,
      );
      await tester.pumpWidget(gauge(Axis.horizontal));
      expect(calls.single, (const Size(10, 10), const Color(0xFF00AA00)));
      final Offset at = Offset(_along(tester, 0.5), _line(tester) + 12);
      expect(
        linearPointersOf(tester),
        paints
          ..translate(x: 0, y: 0)
          ..translate(x: at.dx, y: at.dy),
      );

      await tester.pumpWidget(
        gauge(Axis.horizontal, textDirection: TextDirection.rtl),
      );
      expect(linearPointersOf(tester), paints..scale(x: -1, y: 1));

      await tester.pumpWidget(gauge(Axis.vertical));
      // A vertical marker sits right of the line, turned so +x is up.
      final Offset upright = Offset(
        _line(tester) + 12,
        linearFaceOf(tester).frame.along(0.5, true),
      );
      expect(
        linearPointersOf(tester),
        paints
          ..translate(x: 0, y: 0)
          ..translate(x: upright.dx, y: upright.dy)
          ..rotate(angle: -math.pi / 2),
      );
      expect(linearPointersOf(tester), paintsExactlyCountTimes(#scale, 0));

      await tester.pumpWidget(gauge(Axis.vertical, inverted: true));
      expect(
        linearPointersOf(tester),
        paints
          ..rotate(angle: -math.pi / 2)
          ..scale(x: -1, y: 1),
      );
    });

    testWidgets('a pointer shows its value on its own axis', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          const LvLinearGauge(
            axes: <LvLinearAxis>[LvLinearAxis(), LvLinearAxis(min: 50)],
            pointers: <LvPointer>[LvGaugeMarker(value: 75, axisIndex: 1)],
          ),
        ),
      );
      final Offset at = Offset(_along(tester, 0.5), _line(tester, 1));
      expect(
        linearPointersOf(tester),
        paints
          ..translate(x: 0, y: 0)
          ..translate(x: at.dx, y: at.dy),
      );
    });

    testWidgets('the pointer layer leaves needles out', (
      WidgetTester tester,
    ) async {
      final AnimationController progress = AnimationController(
        vsync: tester,
        value: 1,
      );
      addTearDown(progress.dispose);
      const LvLinearAxis axis = LvLinearAxis();
      final LinearMetrics metrics = layoutLinear(
        axes: const <LvLinearAxis>[axis],
        pointers: const <LvPointer>[],
        theme: _theme,
        labels: const <LabelRoom>[(across: 0, along: 0)],
        orientation: Axis.horizontal,
        spacing: 0,
      );
      await tester.pumpWidget(
        host(
          LinearGaugePointers(
            axes: const <LvLinearAxis>[axis],
            metrics: metrics,
            textDirection: TextDirection.ltr,
            pointers: <LvPointer>[
              LvGaugeNeedle(value: 50, draggable: true, onChanged: (_) {}),
            ],
            from: const <double>[50],
            to: const <double>[50],
            progress: progress,
            theme: _theme,
            focused: 0,
          ),
        ),
      );
      final RenderLinearGaugePointers layer = linearPointersOf(tester);
      for (final Symbol draw in <Symbol>[
        #drawLine,
        #drawCircle,
        #drawPath,
        #drawRect,
      ]) {
        expect(layer, paintsExactlyCountTimes(draw, 0));
      }
      final Offset middle = layer.size.center(Offset.zero);
      expect(layer.hitTestSelf(middle), isFalse);
    });
  });

  group('animation', () {
    testWidgets('only the pointer layer repaints while pointers animate', (
      WidgetTester tester,
    ) async {
      final _CountingPainter annotation = _CountingPainter();
      Widget gauge(LvThemeData theme) => LvTheme(
        data: theme,
        child: host(
          Harness(
            values: const <double>[20],
            builder: (List<double> v, void Function(int, double) set) =>
                LvLinearGauge(
                  animationDuration: const Duration(milliseconds: 400),
                  animationCurve: Curves.linear,
                  axes: const <LvLinearAxis>[
                    LvLinearAxis(
                      ranges: <LvRangeBand>[LvRangeBand(from: 80, to: 100)],
                    ),
                  ],
                  pointers: <LvPointer>[
                    LvGaugeBar(value: v[0]),
                    LvGaugeMarker(value: v[0], offset: 14),
                  ],
                  annotations: <LvLinearAnnotation>[
                    const LvLinearAnnotation(
                      value: 50,
                      offset: -20,
                      child: Text('kW'),
                    ),
                    LvLinearAnnotation(
                      value: 0,
                      child: CustomPaint(
                        size: const Size.square(10),
                        painter: annotation,
                      ),
                    ),
                  ],
                ),
          ),
        ),
      );
      await tester.pumpWidget(gauge(LvThemeData.fallback));
      final RenderLinearGaugeFace face = linearFaceOf(tester);
      final RenderLinearGaugePointers pointers = linearPointersOf(tester);
      final ContainerLayer? faceLayer = face.debugLayer;
      expect(face.isRepaintBoundary, isTrue);
      expect(pointers.isRepaintBoundary, isTrue);
      expect(face.debugPaintCount, 1);
      expect(pointers.debugPaintCount, 1);
      final int annotationPaints = annotation.count;

      // The app rebuilds the gauge with a new value, then it animates.
      tester.state<HarnessState>(find.byType(Harness)).set(0, 80);
      await tester.pump();
      int frames = 0;
      while (tester.binding.hasScheduledFrame) {
        await tester.pump(const Duration(milliseconds: 16));
        frames++;
      }
      expect(frames, greaterThan(20));
      expect(pointers.debugValues, <double>[80, 80]);
      expect(pointers.debugPaintCount, greaterThanOrEqualTo(frames));
      // The face neither painted again nor lost its layer, and annotations,
      // which paint between the two layers, did not paint again either.
      expect(face.debugPaintCount, 1);
      expect(face.debugLayer, same(faceLayer));
      expect(annotation.count, annotationPaints);

      // A change to the face does repaint it, so the counter is live.
      await tester.pumpWidget(
        gauge(
          const LvThemeData(
            gauge: LvGaugeThemeData(axisLineColor: Color(0xFF000000)),
          ),
        ),
      );
      expect(linearFaceOf(tester), same(face));
      expect(face.debugPaintCount, 2);
    });

    testWidgets('values ease to their targets and jump under reduced motion', (
      WidgetTester tester,
    ) async {
      Widget gauge(double value, {bool reduced = false}) => MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: host(
          LvLinearGauge(
            animationDuration: const Duration(milliseconds: 400),
            animationCurve: Curves.linear,
            pointers: <LvPointer>[LvGaugeBar(value: value)],
          ),
        ),
      );
      await tester.pumpWidget(gauge(20));
      await tester.pumpWidget(gauge(60));
      await tester.pump(const Duration(milliseconds: 100));
      expect(linearPointersOf(tester).debugValues.single, closeTo(30, 1e-9));
      await tester.pumpAndSettle();
      expect(linearPointersOf(tester).debugValues.single, 60);

      await tester.pumpWidget(gauge(60, reduced: true));
      await tester.pumpWidget(gauge(10, reduced: true));
      expect(linearPointersOf(tester).debugValues.single, 10);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  testWidgets('describes itself to screen readers', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(host(const LvLinearGauge()));
    expect(
      tester.getSemantics(find.byType(LvLinearGauge)),
      isSemantics(label: 'Gauge', value: ''),
    );

    await tester.pumpWidget(
      host(
        LvLinearGauge(
          semanticLabel: 'Tank',
          axes: const <LvLinearAxis>[
            LvLinearAxis(formatter: LvNumberFormatter(suffix: ' L')),
          ],
          pointers: <LvPointer>[
            const LvGaugeBar(value: 42, semanticLabel: 'Level'),
            const LvGaugeMarker(value: 180),
            LvGaugeMarker(value: 7, draggable: true, onChanged: (_) {}),
          ],
        ),
      ),
    );
    expect(
      tester.getSemantics(find.byType(LvLinearGauge)),
      isSemantics(label: 'Tank', value: 'Level 42 L, 100 L'),
    );
    handle.dispose();
  });
}
