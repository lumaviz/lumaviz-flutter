import 'package:flutter/foundation.dart' show DebugPrintCallback;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
import 'package:lumaviz_gauges/src/render_pointers.dart';

import 'support.dart';

const LvGaugeThemeData _theme = LvGaugeThemeData();

/// A gauge with the pointers [build] makes from the harness's values.
Widget _gauge(
  List<double> values,
  List<LvPointer> Function(List<double> v, void Function(int, double) set)
  build, {
  List<LvArcAxis> axes = const <LvArcAxis>[LvArcAxis()],
  String? semanticLabel,
  TextDirection textDirection = TextDirection.ltr,
}) => host(
  Harness(
    values: values,
    builder: (List<double> v, void Function(int, double) set) => LvRadialGauge(
      axes: axes,
      semanticLabel: semanticLabel,
      pointers: build(v, set),
    ),
  ),
  textDirection: textDirection,
);

/// A draggable needle on the harness's first value.
List<LvPointer> _needle(List<double> v, void Function(int, double) set) =>
    <LvPointer>[
      LvGaugeNeedle(
        value: v[0],
        draggable: true,
        onValueChanged: (double x) => set(0, x),
      ),
    ];

HarnessState _harness(WidgetTester tester) =>
    tester.state<HarnessState>(find.byType(Harness));

List<double> _reported(WidgetTester tester) => <double>[
  for (final (int _, double value) in _harness(tester).reported) value,
];

/// The angle of [value] on the default axis.
double _angle(double value) => -135 + 270 * value / 100;

Future<void> _focusPointer(WidgetTester tester, int i) async {
  final Focus focus = tester.widget<Focus>(
    find.byWidgetPredicate(
      (Widget w) =>
          w is Focus && w.focusNode?.debugLabel == 'LvRadialGauge pointer $i',
    ),
  );
  focus.focusNode!.requestFocus();
  // Focus moves in a microtask, and the ring follows a frame later.
  await tester.pump();
  await tester.pump();
}

void main() {
  group('drag', () {
    testWidgets('moves a needle along the axis, with no animation', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_gauge(<double>[50], _needle));
      final double r = gaugeRadius(tester);
      final TestGesture g = await tester.startGesture(
        gaugePoint(tester, 0, r * 0.5),
      );
      await g.moveTo(gaugePoint(tester, 90, r * 0.5));
      await tester.pump();
      expect(_reported(tester).single, closeTo(50 + 100 / 3, 1e-9));
      expect(
        pointersOf(tester).debugValues.single,
        closeTo(50 + 100 / 3, 1e-9),
      );
      expect(tester.binding.hasScheduledFrame, isFalse);
      await g.moveTo(gaugePoint(tester, -90, r * 0.5));
      await tester.pump();
      expect(_reported(tester).last, closeTo(50 - 100 / 3, 1e-9));
      await g.up();
      await tester.pump();

      // After the drag, new values animate again.
      _harness(tester).set(0, 90);
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pumpAndSettle();
    });

    testWidgets('snaps to the step and stays at an end', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _gauge(
          <double>[50],
          (List<double> v, void Function(int, double) set) => <LvPointer>[
            LvGaugeNeedle(
              value: v[0],
              draggable: true,
              step: 5,
              onValueChanged: (double x) => set(0, x),
            ),
          ],
        ),
      );
      final double r = gaugeRadius(tester);
      final TestGesture g = await tester.startGesture(
        gaugePoint(tester, 0, r * 0.5),
      );
      await g.moveTo(gaugePoint(tester, 10, r * 0.5));
      await tester.pump();
      expect(_reported(tester), <double>[55]);
      // A tiny move that snaps to the same value reports nothing.
      await g.moveTo(gaugePoint(tester, 11, r * 0.5));
      await tester.pump();
      expect(_reported(tester), <double>[55]);
      // Round past the end, through the gap, and back in at the start.
      for (final double a in <double>[90, 135, 160, -160, -120]) {
        await g.moveTo(gaugePoint(tester, a, r * 0.5));
        await tester.pump();
      }
      expect(_reported(tester).last, 100);
      expect(_harness(tester).values.single, 100);
      await g.up();
    });

    testWidgets('ignores pointers that are not draggable', (
      WidgetTester tester,
    ) async {
      final List<double> changes = <double>[];
      await tester.pumpWidget(
        host(
          LvRadialGauge(
            pointers: <LvPointer>[
              LvGaugeNeedle(value: 50, onValueChanged: changes.add),
            ],
          ),
        ),
      );
      final RenderGaugePointers pointers = pointersOf(tester);
      final Offset tip = gaugePoint(tester, 0, gaugeRadius(tester) * 0.5);
      expect(pointers.hitTestSelf(pointers.globalToLocal(tip)), isFalse);
      await tester.dragFrom(tip, const Offset(100, 0));
      expect(changes, isEmpty);
    });

    testWidgets('a grab wins over a scrolling parent; a miss scrolls', (
      WidgetTester tester,
    ) async {
      final ScrollController scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ListView(
            controller: scroll,
            children: <Widget>[
              SizedBox(
                height: 300,
                child: Harness(
                  values: const <double>[50],
                  builder: (List<double> v, void Function(int, double) set) =>
                      LvRadialGauge(pointers: _needle(v, set)),
                ),
              ),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      );
      final double r = gaugeRadius(tester);
      // Grab the needle and drag straight down: the needle turns.
      await tester.dragFrom(
        gaugePoint(tester, 0, r * 0.5),
        const Offset(0, 200),
      );
      await tester.pumpAndSettle();
      expect(scroll.offset, 0);
      expect(_reported(tester), isNotEmpty);

      // Away from the needle, the same drag scrolls.
      final int before = _harness(tester).reported.length;
      await tester.dragFrom(
        gaugePoint(tester, -90, r * 0.6),
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(0));
      expect(_harness(tester).reported, hasLength(before));
    });

    testWidgets('grabs markers and bars by their handles', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _gauge(
          <double>[50, 50],
          (List<double> v, void Function(int, double) set) => <LvPointer>[
            LvGaugeBar(
              value: v[0],
              draggable: true,
              onValueChanged: (double x) => set(0, x),
            ),
            LvGaugeMarker(
              value: v[1],
              draggable: true,
              offset: 40,
              onValueChanged: (double x) => set(1, x),
            ),
          ],
        ),
      );
      final double r = gaugeRadius(tester);
      // The bar's end, on the line.
      await tester.dragFrom(
        gaugePoint(tester, 0, r - 3),
        gaugePoint(tester, 27, r - 3) - gaugePoint(tester, 0, r - 3),
      );
      expect(_harness(tester).reported.last.$1, 0);
      expect(_harness(tester).values[0], closeTo(60, 0.5));
      // The bar's start is not a handle, and the marker sits further in.
      final int before = _harness(tester).reported.length;
      await tester.dragFrom(
        gaugePoint(tester, -100, r - 3),
        const Offset(40, 0),
      );
      expect(_harness(tester).reported, hasLength(before));
      await tester.dragFrom(
        gaugePoint(tester, 0, r - 43),
        gaugePoint(tester, -27, r - 43) - gaugePoint(tester, 0, r - 43),
      );
      expect(_harness(tester).reported.last.$1, 1);
      expect(_harness(tester).values[1], closeTo(40, 0.5));
    });

    testWidgets('of two pointers in reach, the nearer one, then the later', (
      WidgetTester tester,
    ) async {
      List<LvPointer> two(List<double> v, void Function(int, double) set) =>
          <LvPointer>[
            for (int i = 0; i < 2; i++)
              LvGaugeMarker(
                value: v[i],
                draggable: true,
                onValueChanged: (double x) => set(i, x),
              ),
          ];
      await tester.pumpWidget(_gauge(<double>[50, 50], two));
      final double r = gaugeRadius(tester) - 3;
      await tester.dragFrom(gaugePoint(tester, 0, r), const Offset(30, 0));
      expect(_harness(tester).reported.last.$1, 1);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_gauge(<double>[48, 55], two));
      await tester.dragFrom(
        gaugePoint(tester, _angle(49), r),
        const Offset(-30, 0),
      );
      expect(_harness(tester).reported.last.$1, 0);
    });

    testWidgets('ignores a second finger while dragging', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _gauge(
          <double>[50, 20],
          (List<double> v, void Function(int, double) set) => <LvPointer>[
            ..._needle(v, set),
            LvGaugeMarker(
              value: v[1],
              draggable: true,
              onValueChanged: (double x) => set(1, x),
            ),
          ],
        ),
      );
      final double r = gaugeRadius(tester);
      final TestGesture first = await tester.startGesture(
        gaugePoint(tester, 0, r * 0.5),
      );
      final TestGesture second = await tester.startGesture(
        gaugePoint(tester, _angle(20), r - 3),
        pointer: 7,
      );
      await second.moveBy(const Offset(0, -40));
      await tester.pump();
      expect(_harness(tester).reported, isEmpty);
      await first.moveTo(gaugePoint(tester, 45, r * 0.5));
      await tester.pump();
      expect(_harness(tester).reported.single.$1, 0);
      await second.up();
      await first.up();
    });

    testWidgets('a drag ends when its pointer goes or stops being draggable', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<bool> draggable = ValueNotifier<bool>(true);
      addTearDown(draggable.dispose);
      final List<double> changes = <double>[];
      await tester.pumpWidget(
        host(
          ValueListenableBuilder<bool>(
            valueListenable: draggable,
            builder: (BuildContext context, bool on, Widget? _) =>
                LvRadialGauge(
                  pointers: <LvPointer>[
                    LvGaugeNeedle(
                      value: 50,
                      draggable: on,
                      onValueChanged: changes.add,
                    ),
                  ],
                ),
          ),
        ),
      );
      final double r = gaugeRadius(tester);
      final TestGesture g = await tester.startGesture(
        gaugePoint(tester, 0, r * 0.5),
      );
      await g.moveTo(gaugePoint(tester, 20, r * 0.5));
      expect(changes, hasLength(1));
      draggable.value = false;
      await tester.pump();
      await g.moveTo(gaugePoint(tester, 60, r * 0.5));
      await g.up();
      expect(changes, hasLength(1));

      // Removing the pointer ends a drag too.
      draggable.value = true;
      await tester.pump();
      final TestGesture h = await tester.startGesture(
        gaugePoint(tester, 0, r * 0.5),
      );
      await tester.pumpWidget(host(const LvRadialGauge()));
      await h.moveTo(gaugePoint(tester, 60, r * 0.5));
      await h.up();
      expect(changes, hasLength(1));
    });

    testWidgets('a cancelled drag ends cleanly', (WidgetTester tester) async {
      await tester.pumpWidget(_gauge(<double>[50], _needle));
      final double r = gaugeRadius(tester);
      final TestGesture g = await tester.startGesture(
        gaugePoint(tester, 0, r * 0.5),
      );
      await g.moveTo(gaugePoint(tester, 20, r * 0.5));
      await g.cancel();
      await tester.pump();
      _harness(tester).set(0, 10);
      await tester.pump();
      // No longer dragged, so the new value animates.
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pumpAndSettle();
    });

    testWidgets('loses the pointer to a gesture that claimed it first', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          Stack(
            children: <Widget>[
              Harness(
                values: const <double>[50],
                builder: (List<double> v, void Function(int, double) set) =>
                    LvRadialGauge(pointers: _needle(v, set)),
              ),
              Positioned.fill(
                child: RawGestureDetector(
                  behavior: HitTestBehavior.translucent,
                  gestures: <Type, GestureRecognizerFactory>{
                    EagerGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                          EagerGestureRecognizer
                        >(EagerGestureRecognizer.new, (_) {}),
                  },
                ),
              ),
            ],
          ),
        ),
      );
      final double r = gaugeRadius(tester);
      await tester.dragFrom(
        gaugePoint(tester, 0, r * 0.5),
        const Offset(100, 0),
      );
      expect(_harness(tester).reported, isEmpty);
    });

    testWidgets('shows a grab cursor over handles, grabbing while dragging', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_gauge(<double>[50], _needle));
      final double r = gaugeRadius(tester);
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: gaugePoint(tester, -90, r * 0.9));
      addTearDown(mouse.removePointer);
      MouseCursor cursor() =>
          RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1)!;
      expect(cursor(), SystemMouseCursors.basic);
      await mouse.moveTo(gaugePoint(tester, 0, r * 0.5));
      expect(cursor(), SystemMouseCursors.grab);
      await mouse.down(gaugePoint(tester, 0, r * 0.5));
      await mouse.moveTo(gaugePoint(tester, 10, r * 0.5));
      await tester.pump();
      expect(cursor(), SystemMouseCursors.grabbing);
      await mouse.up();
      await mouse.moveTo(gaugePoint(tester, -90, r * 0.9));
      expect(cursor(), SystemMouseCursors.basic);
    });

    testWidgets('shows up when tracing gesture callbacks', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_gauge(<double>[50], _needle));
      final List<String> log = <String>[];
      final DebugPrintCallback print = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) => log.add('$message');
      debugPrintRecognizerCallbacksTrace = true;
      try {
        await tester.tapAt(gaugePoint(tester, 0, gaugeRadius(tester) * 0.5));
      } finally {
        debugPrintRecognizerCallbacksTrace = false;
        debugPrint = print;
      }
      // The callbacks run through invokeCallback, which reports errors.
      expect(log.join('\n'), contains('calling onStart callback'));
      expect(log.join('\n'), contains('calling onEnd callback'));
    });

    testWidgets('dragging gives the pointer keyboard focus', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_gauge(<double>[50], _needle));
      final double r = gaugeRadius(tester);
      await tester.dragFrom(gaugePoint(tester, 0, r * 0.5), const Offset(5, 0));
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'LvRadialGauge pointer 0',
      );
    });
  });

  group('keyboard', () {
    testWidgets('arrows, page keys, Home and End move a focused pointer', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_gauge(<double>[50], _needle));
      await _focusPointer(tester, 0);
      Future<double> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pump();
        return _harness(tester).values.single;
      }

      expect(await press(LogicalKeyboardKey.arrowUp), 52);
      expect(await press(LogicalKeyboardKey.arrowRight), 54);
      expect(await press(LogicalKeyboardKey.arrowDown), 52);
      expect(await press(LogicalKeyboardKey.arrowLeft), 50);
      expect(await press(LogicalKeyboardKey.pageUp), 60);
      expect(await press(LogicalKeyboardKey.pageDown), 50);
      expect(await press(LogicalKeyboardKey.end), 100);
      expect(await press(LogicalKeyboardKey.arrowUp), 100);
      expect(await press(LogicalKeyboardKey.home), 0);
      expect(_reported(tester), <double>[52, 54, 52, 50, 60, 50, 100, 0]);
      await tester.pumpAndSettle();
    });

    testWidgets('keys follow the step and the text direction', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _gauge(
          <double>[52],
          (List<double> v, void Function(int, double) set) => <LvPointer>[
            LvGaugeMarker(
              value: v[0],
              draggable: true,
              step: 5,
              onValueChanged: (double x) => set(0, x),
            ),
          ],
          textDirection: TextDirection.rtl,
        ),
      );
      await _focusPointer(tester, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(_harness(tester).values.single, 55);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_harness(tester).values.single, 50);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.pump();
      expect(_harness(tester).values.single, 60);
      await tester.pumpAndSettle();
    });

    testWidgets('rings the focused pointer for keyboard users', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _gauge(
          <double>[20, 50, 80],
          (List<double> v, void Function(int, double) set) => <LvPointer>[
            LvGaugeBar(value: v[0], draggable: true, onValueChanged: (_) {}),
            LvGaugeNeedle(value: v[1], draggable: true, onValueChanged: (_) {}),
            LvGaugeMarker(value: v[2], draggable: true, onValueChanged: (_) {}),
          ],
        ),
      );
      final RenderGaugePointers pointers = pointersOf(tester);
      // A key press switches to keyboard highlighting.
      await _focusPointer(tester, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.shift);
      await tester.pump();
      expect(pointers.focused, 0);
      expect(
        pointers,
        paints
          ..arc()
          ..path()
          ..circle()
          ..circle()
          // Round the bar's end: half its thickness, plus 3.
          ..circle(
            radius: 6,
            color: _theme.focusColor,
            style: PaintingStyle.stroke,
          ),
      );
      await _focusPointer(tester, 1);
      expect(pointers.focused, 1);
      // After the needle's hub and the marker comes the ring.
      expect(
        pointers,
        paints
          ..circle(radius: 6)
          ..circle(radius: 8)
          ..circle(radius: 9, color: _theme.focusColor),
      );
      await _focusPointer(tester, 2);
      expect(pointers.focused, 2);
      // After the needle's hub and the marker comes the ring.
      expect(
        pointers,
        paints
          ..circle(radius: 6)
          ..circle(radius: 8)
          ..circle(radius: 11, color: _theme.focusColor),
      );

      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      await tester.pump();
      expect(pointers.focused, isNull);

      // Touch hides the ring.
      await _focusPointer(tester, 2);
      expect(pointers.focused, 2);
      await tester.tapAt(const Offset(1, 1));
      await tester.pump();
      expect(pointers.focused, isNull);
    });

    testWidgets('lets go of focus nodes when pointers stop being draggable', (
      WidgetTester tester,
    ) async {
      Widget gauge({required bool draggable}) => host(
        LvRadialGauge(
          pointers: <LvPointer>[
            LvGaugeMarker(
              value: 40,
              draggable: draggable,
              onValueChanged: (_) {},
            ),
          ],
        ),
      );
      await tester.pumpWidget(gauge(draggable: true));
      await _focusPointer(tester, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.shift);
      await tester.pump();
      expect(pointersOf(tester).focused, 0);
      await tester.pumpWidget(gauge(draggable: false));
      expect(pointersOf(tester).focused, isNull);
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is Focus &&
              (w.focusNode?.debugLabel?.startsWith('LvRadialGauge') ?? false),
        ),
        findsNothing,
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('semantics', () {
    testWidgets('each draggable pointer is a slider', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _gauge(
          <double>[50],
          (List<double> v, void Function(int, double) set) => <LvPointer>[
            LvGaugeNeedle(
              value: v[0],
              draggable: true,
              semanticLabel: 'Speed',
              onValueChanged: (double x) => set(0, x),
            ),
          ],
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Speed')),
        isSemantics(
          label: 'Speed',
          value: '50',
          increasedValue: '52',
          decreasedValue: '48',
          isSlider: true,
          isFocusable: true,
          hasIncreaseAction: true,
          hasDecreaseAction: true,
          hasFocusAction: true,
        ),
      );
      final SemanticsNode node = tester.getSemantics(
        find.bySemanticsLabel('Speed'),
      );
      node.owner!.performAction(node.id, SemanticsAction.increase);
      await tester.pump();
      expect(_harness(tester).values.single, 52);
      node.owner!.performAction(node.id, SemanticsAction.decrease);
      await tester.pump();
      expect(_harness(tester).values.single, 50);
      await tester.pumpAndSettle();
      handle.dispose();
    });

    testWidgets('a slider at its end offers only the other way', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _gauge(
          <double>[100],
          (List<double> v, void Function(int, double) set) => <LvPointer>[
            LvGaugeBar(
              value: v[0],
              draggable: true,
              step: 0.5,
              onValueChanged: (double x) => set(0, x),
            ),
          ],
          axes: const <LvArcAxis>[
            LvArcAxis(formatter: LvNumberFormatter(suffix: ' km/h')),
          ],
          semanticLabel: 'Speed',
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Speed').last),
        isSemantics(
          label: 'Speed',
          value: '100 km/h',
          increasedValue: '100 km/h',
          decreasedValue: '100 km/h',
          isSlider: true,
          hasIncreaseAction: false,
          hasDecreaseAction: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('a pointer without a callback offers no actions', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          const LvRadialGauge(
            pointers: <LvPointer>[
              LvGaugeMarker(value: 40, draggable: true, step: 0.5),
            ],
          ),
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Gauge').last),
        isSemantics(
          label: 'Gauge',
          value: '40.0',
          isSlider: true,
          hasIncreaseAction: false,
          hasDecreaseAction: false,
        ),
      );
      handle.dispose();
    });
  });
}
