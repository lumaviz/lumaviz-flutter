import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
import 'package:lumaviz_gauges/src/render_layer.dart';

import 'support.dart';

const Color _white = Color(0xFFFFFFFF);
const LvGaugeThemeData _theme = LvGaugeThemeData();

void _ignore(double value) {}

// A radial gauge with each kind of draggable pointer: a needle, a marker
// far smaller than a touch target, and a bar.
Widget _radial({ValueChanged<double> onChanged = _ignore}) => LvRadialGauge(
  semanticLabel: 'Speed',
  pointers: <LvPointer>[
    LvGaugeBar(
      value: 20,
      draggable: true,
      onChanged: onChanged,
      semanticLabel: 'Bar',
    ),
    LvGaugeNeedle(
      value: 50,
      draggable: true,
      onChanged: onChanged,
      semanticLabel: 'Needle',
    ),
    LvGaugeMarker(
      value: 80,
      size: 8,
      draggable: true,
      onChanged: onChanged,
      semanticLabel: 'Marker',
    ),
  ],
  annotations: const <LvRadialAnnotation>[
    LvRadialAnnotation(
      radius: 0.4,
      angle: 180,
      child: Text('km/h', style: TextStyle(color: Color(0xFF1F2937))),
    ),
  ],
);

Widget _linear({
  ValueChanged<double> onChanged = _ignore,
  double markerSize = 8,
}) => LvLinearGauge(
  semanticLabel: 'Level',
  pointers: <LvPointer>[
    LvGaugeBar(
      value: 30,
      draggable: true,
      onChanged: onChanged,
      semanticLabel: 'Bar',
    ),
    LvGaugeMarker(
      value: 70,
      size: markerSize,
      draggable: true,
      onChanged: onChanged,
      semanticLabel: 'Marker',
    ),
  ],
  annotations: const <LvLinearAnnotation>[
    LvLinearAnnotation(
      value: 50,
      offset: -30,
      child: Text('litres', style: TextStyle(color: Color(0xFF1F2937))),
    ),
  ],
);

Widget _onWhite(Widget gauge) =>
    ColoredBox(color: _white, child: host(gauge, height: 200));

// WCAG's contrast ratio between two opaque colours.
double _contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  group('touch targets', () {
    testWidgets('draggable pointers meet the Android and iOS guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      for (final (TargetPlatform platform, AccessibilityGuideline guideline)
          in <(TargetPlatform, AccessibilityGuideline)>[
            (TargetPlatform.android, androidTapTargetGuideline),
            (TargetPlatform.iOS, iOSTapTargetGuideline),
          ]) {
        debugDefaultTargetPlatformOverride = platform;
        for (final Widget gauge in <Widget>[_radial(), _linear()]) {
          await tester.pumpWidget(_onWhite(gauge));
          await expectLater(tester, meetsGuideline(guideline));
        }
      }
      debugDefaultTargetPlatformOverride = null;
      handle.dispose();
    });

    testWidgets('labelled, and annotations readable, on white', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      for (final Widget gauge in <Widget>[_radial(), _linear()]) {
        await tester.pumpWidget(_onWhite(gauge));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        // An annotation's text joins the gauge's label, which the guideline
        // above cannot match to a Text widget, so the annotations are also
        // checked by finder.
        await expectLater(
          tester,
          meetsGuideline(
            CustomMinimumContrastGuideline(finder: find.byType(Text)),
          ),
        );
      }
      handle.dispose();
    });

    test('the theme draws labels and major ticks readably on white', () {
      // The guidelines only see Text widgets, and the gauge paints its own
      // labels, so their colours are checked here: text needs 4.5:1, and
      // ticks, which carry the scale, 3:1.
      expect(_contrast(_theme.labelStyle.color!, _white), greaterThan(4.5));
      expect(_contrast(_theme.tickColor, _white), greaterThan(3));
    });

    test('the touch target follows the platform', () {
      final Map<TargetPlatform, double> expected = <TargetPlatform, double>{
        TargetPlatform.android: 48,
        TargetPlatform.fuchsia: 48,
        TargetPlatform.iOS: 44,
        TargetPlatform.macOS: 24,
        TargetPlatform.windows: 24,
        TargetPlatform.linux: 24,
      };
      for (final MapEntry<TargetPlatform, double> e in expected.entries) {
        debugDefaultTargetPlatformOverride = e.key;
        expect(gaugeTapTarget, e.value, reason: '${e.key}');
        expect(RenderGaugePointerBox.hitRadius, e.value / 2);
      }
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets(
      'screen readers find each pointer over it, in a touch target at least',
      (WidgetTester tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        for (final TargetPlatform platform in <TargetPlatform>[
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        ]) {
          debugDefaultTargetPlatformOverride = platform;
          final double target = gaugeTapTarget;

          await tester.pumpWidget(_onWhite(_radial()));
          final double track = gaugeRadius(tester) - 3;
          final double tip = 0.75 * gaugeRadius(tester);
          for (final (String label, Offset center, double side)
              in <(String, Offset, double)>[
                // The bar's end, at 20 on -135° … 135°.
                ('Bar', gaugePoint(tester, -135 + 0.2 * 270, track), target),
                // The needle's tip.
                ('Needle', gaugePoint(tester, 0, tip), target),
                ('Marker', gaugePoint(tester, -135 + 0.8 * 270, track), target),
              ]) {
            final Rect rect = tester.getRect(find.bySemanticsLabel(label));
            expect(rect.width, closeTo(side, 1e-9), reason: '$platform');
            expect(rect.height, closeTo(side, 1e-9));
            expect((rect.center - center).distance, lessThan(1e-9));
          }

          await tester.pumpWidget(_onWhite(_linear(markerSize: 60)));
          for (final (String label, Offset center, double side)
              in <(String, Offset, double)>[
                ('Bar', linearPoint(tester, 30), target),
                // A marker bigger than a touch target keeps its own size.
                ('Marker', linearPoint(tester, 70), 60),
              ]) {
            final Rect rect = tester.getRect(find.bySemanticsLabel(label));
            expect(rect.size, Size.square(side), reason: '$platform');
            expect((rect.center - center).distance, lessThan(1e-9));
          }
        }
        debugDefaultTargetPlatformOverride = null;
        handle.dispose();
      },
    );

    testWidgets('a control moves to where its pointer is going', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_onWhite(_linear()));
      expect(
        tester.getRect(find.bySemanticsLabel('Marker')).center,
        linearPoint(tester, 70),
      );
      await tester.pumpWidget(
        _onWhite(
          const LvLinearGauge(
            pointers: <LvPointer>[
              LvGaugeMarker(
                value: 40,
                draggable: true,
                semanticLabel: 'Marker',
              ),
            ],
          ),
        ),
      );
      // At once, without waiting for the marker to get there.
      expect(
        tester.getRect(find.bySemanticsLabel('Marker')).center,
        linearPoint(tester, 40),
      );
      handle.dispose();
    });

    testWidgets(
      'a small marker is grabbed anywhere in a touch target, drawn at its size',
      (WidgetTester tester) async {
        for (final TargetPlatform platform in <TargetPlatform>[
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        ]) {
          debugDefaultTargetPlatformOverride = platform;
          final double reach = gaugeTapTarget / 2;
          final List<double> changes = <double>[];
          await tester.pumpWidget(_onWhite(_linear(onChanged: changes.add)));
          // An 8 px marker is drawn 8 px across, whatever the platform.
          expect(
            linearPointersOf(tester),
            paints..something(
              (Symbol method, List<dynamic> args) =>
                  method == #drawCircle && args[1] == 4.0,
            ),
          );
          final Offset marker = linearPoint(tester, 70);
          // Just inside the touch target, across the axis, grabs it.
          TestGesture gesture = await tester.startGesture(
            marker + Offset(0, reach - 1),
          );
          await gesture.moveBy(const Offset(20, 0));
          await gesture.up();
          expect(changes, isNotEmpty, reason: '$platform');
          changes.clear();
          // Just outside it misses.
          gesture = await tester.startGesture(marker + Offset(0, reach + 1));
          await gesture.moveBy(const Offset(20, 0));
          await gesture.up();
          expect(changes, isEmpty, reason: '$platform');
        }
        debugDefaultTargetPlatformOverride = null;
      },
    );
  });
}
