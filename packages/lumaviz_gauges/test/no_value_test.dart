import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
import 'package:lumaviz_gauges/src/render_layer.dart';

import 'support.dart';

// A pointer whose value is NaN has no value to show. Dart's clamp turns NaN
// into the upper end, so without care a dead sensor reads as full scale.

const double _nan = double.nan;

Widget _gauge(
  bool linear,
  List<LvPointer> pointers, {
  Duration duration = Duration.zero,
}) => host(
  linear
      ? LvLinearGauge(
          semanticLabel: 'Boiler',
          pointers: pointers,
          animationDuration: duration,
        )
      : LvRadialGauge(
          semanticLabel: 'Boiler',
          pointers: pointers,
          animationDuration: duration,
        ),
);

RenderGaugePointerBox _layer(WidgetTester tester) =>
    find.byType(LvLinearGauge).evaluate().isEmpty
    ? pointersOf(tester)
    : linearPointersOf(tester);

void main() {
  for (final bool linear in <bool>[false, true]) {
    final Type type = linear ? LvLinearGauge : LvRadialGauge;

    group('$type', () {
      testWidgets('draws no pointer without a value', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _gauge(linear, <LvPointer>[
            const LvGaugeBar(value: _nan),
            const LvGaugeMarker(value: _nan),
            if (!linear) const LvGaugeNeedle(value: _nan),
          ]),
        );
        expect(tester.takeException(), isNull);
        for (final Symbol draw in const <Symbol>[
          #drawArc,
          #drawCircle,
          #drawLine,
          #drawPath,
          #drawRect,
        ]) {
          expect(_layer(tester), paintsExactlyCountTimes(draw, 0));
        }
      });

      testWidgets('draws the other pointers', (WidgetTester tester) async {
        await tester.pumpWidget(
          _gauge(linear, const <LvPointer>[
            LvGaugeMarker(value: _nan),
            LvGaugeMarker(value: 40, shape: LvGaugeMarkerShape.circle),
          ]),
        );
        expect(_layer(tester).debugValues, <Matcher>[isNaN, equals(40)]);
        expect(_layer(tester), paints..circle());
      });

      testWidgets('draws an infinite value at the axis end', (
        WidgetTester tester,
      ) async {
        const Duration duration = Duration(milliseconds: 400);
        Widget at(double value) => _gauge(linear, <LvPointer>[
          LvGaugeMarker(value: value),
        ], duration: duration);
        await tester.pumpWidget(at(double.infinity));
        expect(_layer(tester).debugValues, <double>[100]);
        await tester.pumpWidget(at(double.negativeInfinity));
        await tester.pump(const Duration(milliseconds: 200));
        final double between = _layer(tester).debugValues.single;
        expect(between, allOf(greaterThan(0), lessThan(100)));
        await tester.pumpAndSettle();
        expect(_layer(tester).debugValues, <double>[0]);
        expect(tester.takeException(), isNull);
      });

      testWidgets('goes to and from no value at once', (
        WidgetTester tester,
      ) async {
        const Duration duration = Duration(milliseconds: 400);
        Widget at(double value) => _gauge(linear, <LvPointer>[
          LvGaugeMarker(value: value),
        ], duration: duration);
        await tester.pumpWidget(at(20));
        await tester.pumpWidget(at(80));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpWidget(at(_nan));
        expect(_layer(tester).debugValues.single, isNaN);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(at(60));
        expect(_layer(tester).debugValues, <double>[60]);
      });

      testWidgets('a rebuild without a value neither animates nor paints', (
        WidgetTester tester,
      ) async {
        const Duration duration = Duration(milliseconds: 400);
        Widget gauge(double other) => _gauge(linear, <LvPointer>[
          const LvGaugeMarker(value: _nan),
          LvGaugeMarker(value: other),
        ], duration: duration);
        await tester.pumpWidget(gauge(10));
        final int paints = _layer(tester).debugPaintCount;
        await tester.pumpWidget(gauge(10));
        expect(tester.hasRunningAnimations, isFalse);
        expect(_layer(tester).debugPaintCount, paints);
        // An animation of another pointer runs on through a rebuild.
        await tester.pumpWidget(gauge(90));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpWidget(gauge(90));
        await tester.pump(const Duration(milliseconds: 101));
        expect(_layer(tester).debugValues.last, 90);
      });

      testWidgets('announces no value', (WidgetTester tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _gauge(linear, const <LvPointer>[
            LvGaugeMarker(value: _nan, semanticLabel: 'Pressure'),
            LvGaugeMarker(value: 40, semanticLabel: 'Heat'),
          ]),
        );
        expect(
          tester.getSemantics(find.byType(type)),
          matchesSemantics(label: 'Boiler', value: 'Heat 40'),
        );
        handle.dispose();
      });

      testWidgets('a draggable pointer is set from the keyboard, not grabbed', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        addTearDown(
          () => FocusManager.instance.highlightStrategy =
              FocusHighlightStrategy.automatic,
        );
        final List<double> reported = <double>[];
        await tester.pumpWidget(
          _gauge(linear, <LvPointer>[
            LvGaugeMarker(
              value: _nan,
              draggable: true,
              step: 5,
              onChanged: reported.add,
              semanticLabel: 'Target',
            ),
          ]),
        );
        expect(tester.takeException(), isNull);
        final SemanticsData data = tester
            .getSemantics(find.bySemanticsLabel('Target'))
            .getSemanticsData();
        expect(data.value, isEmpty);
        expect(data.hasAction(SemanticsAction.increase), isTrue);

        await tester.dragFrom(
          tester.getTopLeft(find.byType(type)) + const Offset(5, 5),
          const Offset(80, 0),
        );
        final RenderGaugePointerBox layer = _layer(tester);
        for (double x = 0; x < layer.size.width; x += 10) {
          for (double y = 0; y < layer.size.height; y += 10) {
            expect(layer.hitTestSelf(Offset(x, y)), isFalse);
          }
        }
        expect(reported, isEmpty);

        tester
            .widget<Focus>(
              find.byWidgetPredicate(
                (Widget w) =>
                    w is Focus && w.focusNode?.debugLabel == '$type pointer 0',
              ),
            )
            .focusNode!
            .requestFocus();
        await tester.pump();
        await tester.pump();
        expect(layer, paints..circle(), reason: 'the focus ring');
        expect(tester.takeException(), isNull);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        expect(reported, <double>[5]);
        handle.dispose();
      });
    });
  }

  test('pointers without a value are equal', () {
    expect(const LvGaugeBar(value: _nan), const LvGaugeBar(value: _nan));
    expect(const LvGaugeBar(value: _nan), isNot(const LvGaugeBar(value: 0)));
  });
}
