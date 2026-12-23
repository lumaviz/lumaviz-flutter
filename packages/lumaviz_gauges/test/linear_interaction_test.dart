import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
import 'package:lumaviz_gauges/src/render_linear.dart';

import 'support.dart';

const LvGaugeThemeData _theme = LvGaugeThemeData();

/// A linear gauge with the pointers [build] makes from the harness's
/// values.
Widget _gauge(
  List<double> values,
  List<LvPointer> Function(List<double> v, void Function(int, double) set)
  build, {
  Axis orientation = Axis.horizontal,
  List<LvLinearAxis> axes = const <LvLinearAxis>[LvLinearAxis()],
  String? semanticLabel,
  TextDirection textDirection = TextDirection.ltr,
}) => host(
  Harness(
    values: values,
    builder: (List<double> v, void Function(int, double) set) => LvLinearGauge(
      orientation: orientation,
      axes: axes,
      semanticLabel: semanticLabel,
      pointers: build(v, set),
    ),
  ),
  textDirection: textDirection,
);

/// A draggable circle marker on the harness's first value.
List<LvPointer> _marker(List<double> v, void Function(int, double) set) =>
    <LvPointer>[
      LvGaugeMarker(
        value: v[0],
        draggable: true,
        onChanged: (double x) => set(0, x),
      ),
    ];

HarnessState _harness(WidgetTester tester) =>
    tester.state<HarnessState>(find.byType(Harness));

List<double> _reported(WidgetTester tester) => <double>[
  for (final (int _, double value) in _harness(tester).reported) value,
];

Future<void> _focusPointer(WidgetTester tester, int i) async {
  final Focus focus = tester.widget<Focus>(
    find.byWidgetPredicate(
      (Widget w) =>
          w is Focus && w.focusNode?.debugLabel == 'LvLinearGauge pointer $i',
    ),
  );
  focus.focusNode!.requestFocus();
  // Focus moves in a microtask, and the ring follows a frame later.
  await tester.pump();
  await tester.pump();
}

/// Presses each of [keys] in turn, and returns the harness's first value
/// after each.
Future<List<double>> _press(
  WidgetTester tester,
  List<LogicalKeyboardKey> keys,
) async {
  final List<double> values = <double>[];
  for (final LogicalKeyboardKey key in keys) {
    await tester.sendKeyEvent(key);
    await tester.pump();
    values.add(_harness(tester).values.first);
  }
  return values;
}

void main() {
  group('drag', () {
    testWidgets('moves a marker along a horizontal axis, with no animation', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_gauge(<double>[50], _marker));
      final TestGesture g = await tester.startGesture(linearPoint(tester, 50));
      // Across the line makes no difference; only along it counts.
      await g.moveTo(linearPoint(tester, 75, cross: 30));
      await tester.pump();
      expect(_reported(tester).single, closeTo(75, 1e-9));
      expect(linearPointersOf(tester).debugValues.single, closeTo(75, 1e-9));
      expect(tester.binding.hasScheduledFrame, isFalse);
      // Past the end, it stays at the end.
      await g.moveTo(linearPoint(tester, 100) + const Offset(80, 0));
      await tester.pump();
      expect(_reported(tester).last, 100);
      await g.moveTo(linearPoint(tester, 0) - const Offset(80, 0));
      await tester.pump();
      expect(_reported(tester).last, 0);
      await g.up();
      await tester.pump();

      // After the drag, new values animate again.
      _harness(tester).set(0, 90);
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pumpAndSettle();
    });

    testWidgets('follows the direction: right to left, and bottom to top', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _gauge(<double>[50], _marker, textDirection: TextDirection.rtl),
      );
      Offset start = linearPoint(tester, 50);
      await tester.dragFrom(
        start,
        linearPoint(tester, 50) - start + const Offset(-40, 0),
      );
      // Leftwards is up the axis in right-to-left text.
      expect(_harness(tester).values.single, greaterThan(50));

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _gauge(<double>[50], _marker, orientation: Axis.vertical),
      );
      start = linearPoint(tester, 50);
      final TestGesture g = await tester.startGesture(start);
      await g.moveTo(linearPoint(tester, 80));
      await tester.pump();
      expect(linearPoint(tester, 80).dy, lessThan(start.dy));
      expect(_reported(tester).single, closeTo(80, 1e-9));
      await g.up();

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _gauge(
          <double>[50],
          _marker,
          orientation: Axis.vertical,
          axes: const <LvLinearAxis>[LvLinearAxis(inverted: true)],
        ),
      );
      start = linearPoint(tester, 50);
      await tester.dragFrom(start, const Offset(0, 40));
      // Inverted, downwards is up the axis.
      expect(_harness(tester).values.single, greaterThan(50));
    });

    testWidgets('snaps to the step', (WidgetTester tester) async {
      await tester.pumpWidget(
        _gauge(
          <double>[50],
          (List<double> v, void Function(int, double) set) => <LvPointer>[
            LvGaugeMarker(
              value: v[0],
              draggable: true,
              step: 5,
              onChanged: (double x) => set(0, x),
            ),
          ],
        ),
      );
      final TestGesture g = await tester.startGesture(linearPoint(tester, 50));
      await g.moveTo(linearPoint(tester, 56));
      await tester.pump();
      expect(_reported(tester), <double>[55]);
      // A tiny move that snaps to the same value reports nothing.
      await g.moveTo(linearPoint(tester, 56.5));
      await tester.pump();
      expect(_reported(tester), <double>[55]);
      await g.up();
    });

    testWidgets('grabs bars by their end, on their axis', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _gauge(
          <double>[50, 30],
          (List<double> v, void Function(int, double) set) => <LvPointer>[
            LvGaugeBar(
              value: v[0],
              draggable: true,
              onChanged: (double x) => set(0, x),
            ),
            LvGaugeMarker(
              value: v[1],
              axisIndex: 1,
              draggable: true,
              offset: -10,
              onChanged: (double x) => set(1, x),
            ),
          ],
          axes: const <LvLinearAxis>[LvLinearAxis(), LvLinearAxis()],
        ),
      );
      await tester.dragFrom(
        linearPoint(tester, 50),
        linearPoint(tester, 60) - linearPoint(tester, 50),
      );
      expect(_harness(tester).reported.last.$1, 0);
      expect(_harness(tester).values[0], closeTo(60, 1e-9));
      // The bar's start is not a handle.
      final int before = _harness(tester).reported.length;
      await tester.dragFrom(linearPoint(tester, 0), const Offset(40, 0));
      expect(_harness(tester).reported, hasLength(before));
      // The marker sits on the second axis, 10 px outside its line.
      final Offset marker = linearPoint(tester, 30, axis: 1, cross: -10);
      await tester.dragFrom(
        marker,
        linearPoint(tester, 20, axis: 1, cross: -10) - marker,
      );
      expect(_harness(tester).reported.last.$1, 1);
      expect(_harness(tester).values[1], closeTo(20, 1e-9));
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
            scrollDirection: Axis.horizontal,
            children: <Widget>[
              SizedBox(
                width: 300,
                child: Harness(
                  values: const <double>[50],
                  builder: (List<double> v, void Function(int, double) set) =>
                      LvLinearGauge(pointers: _marker(v, set)),
                ),
              ),
              const SizedBox(width: 2000),
            ],
          ),
        ),
      );
      // Grab the marker and drag along the list: the marker moves.
      await tester.dragFrom(linearPoint(tester, 50), const Offset(-60, 0));
      await tester.pumpAndSettle();
      expect(scroll.offset, 0);
      expect(_reported(tester), isNotEmpty);

      // Away from the marker, the same drag scrolls.
      final int before = _harness(tester).reported.length;
      await tester.dragFrom(
        linearPoint(tester, 90, cross: 40),
        const Offset(-200, 0),
      );
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(0));
      expect(_harness(tester).reported, hasLength(before));
    });

    testWidgets('ignores pointers that are not draggable', (
      WidgetTester tester,
    ) async {
      final List<double> changes = <double>[];
      await tester.pumpWidget(
        host(
          LvLinearGauge(
            pointers: <LvPointer>[
              LvGaugeMarker(value: 50, onChanged: changes.add),
            ],
          ),
        ),
      );
      final RenderLinearGaugePointers layer = linearPointersOf(tester);
      final Offset at = linearPoint(tester, 50);
      expect(layer.hitTestSelf(layer.globalToLocal(at)), isFalse);
      await tester.dragFrom(at, const Offset(60, 0));
      expect(changes, isEmpty);
    });

    testWidgets('a drag ends when its pointer stops being draggable', (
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
                LvLinearGauge(
                  pointers: <LvPointer>[
                    LvGaugeMarker(
                      value: 50,
                      draggable: on,
                      onChanged: changes.add,
                    ),
                  ],
                ),
          ),
        ),
      );
      final TestGesture g = await tester.startGesture(linearPoint(tester, 50));
      await g.moveTo(linearPoint(tester, 60));
      expect(changes, hasLength(1));
      draggable.value = false;
      await tester.pump();
      await g.moveTo(linearPoint(tester, 70));
      await g.up();
      expect(changes, hasLength(1));
    });

    testWidgets('shows a grab cursor over handles, grabbing while dragging', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_gauge(<double>[50], _marker));
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: linearPoint(tester, 0, cross: -60));
      addTearDown(mouse.removePointer);
      MouseCursor cursor() =>
          RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1)!;
      expect(cursor(), SystemMouseCursors.basic);
      await mouse.moveTo(linearPoint(tester, 50));
      expect(cursor(), SystemMouseCursors.grab);
      await mouse.down(linearPoint(tester, 50));
      await mouse.moveTo(linearPoint(tester, 55));
      await tester.pump();
      expect(cursor(), SystemMouseCursors.grabbing);
      await mouse.up();
    });

    testWidgets('dragging gives the pointer keyboard focus', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_gauge(<double>[50], _marker));
      await tester.dragFrom(linearPoint(tester, 50), const Offset(5, 0));
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'LvLinearGauge pointer 0',
      );
    });
  });

  group('keyboard', () {
    testWidgets('arrows, page keys, Home and End move a focused pointer', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_gauge(<double>[50], _marker));
      await _focusPointer(tester, 0);
      expect(
        await _press(tester, <LogicalKeyboardKey>[
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.arrowUp,
          LogicalKeyboardKey.arrowLeft,
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.pageUp,
          LogicalKeyboardKey.pageDown,
          LogicalKeyboardKey.end,
          LogicalKeyboardKey.home,
        ]),
        <double>[52, 54, 52, 50, 60, 50, 100, 0],
      );
      await tester.pumpAndSettle();
    });

    testWidgets('left and right follow the way the axis runs', (
      WidgetTester tester,
    ) async {
      const List<LogicalKeyboardKey> keys = <LogicalKeyboardKey>[
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowUp,
      ];
      // Right to left: the right arrow moves right, down the axis.
      await tester.pumpWidget(
        _gauge(<double>[50], _marker, textDirection: TextDirection.rtl),
      );
      await _focusPointer(tester, 0);
      expect(await _press(tester, keys), <double>[48, 50]);

      // Inverted left to right does the same.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _gauge(
          <double>[50],
          _marker,
          axes: const <LvLinearAxis>[LvLinearAxis(inverted: true)],
        ),
      );
      await _focusPointer(tester, 0);
      expect(await _press(tester, keys), <double>[48, 50]);
      await tester.pumpAndSettle();
    });

    testWidgets('up and down follow a vertical axis', (
      WidgetTester tester,
    ) async {
      const List<LogicalKeyboardKey> keys = <LogicalKeyboardKey>[
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowDown,
      ];
      await tester.pumpWidget(
        _gauge(<double>[50], _marker, orientation: Axis.vertical),
      );
      await _focusPointer(tester, 0);
      expect(await _press(tester, keys), <double>[52, 54, 52]);

      // Top to bottom, up moves the pointer up: down the axis. Across a
      // vertical axis, right increases, or left in right-to-left text.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _gauge(
          <double>[50],
          _marker,
          orientation: Axis.vertical,
          axes: const <LvLinearAxis>[LvLinearAxis(inverted: true)],
          textDirection: TextDirection.rtl,
        ),
      );
      await _focusPointer(tester, 0);
      expect(await _press(tester, keys), <double>[48, 46, 48]);
      await tester.pumpAndSettle();
    });

    testWidgets('rings the focused pointer for keyboard users', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _gauge(
          <double>[20, 80],
          (List<double> v, void Function(int, double) set) => <LvPointer>[
            LvGaugeBar(value: v[0], draggable: true, onChanged: (_) {}),
            LvGaugeMarker(value: v[1], draggable: true, onChanged: (_) {}),
          ],
        ),
      );
      final RenderLinearGaugePointers pointers = linearPointersOf(tester);
      await _focusPointer(tester, 0);
      // A key press switches to keyboard highlighting.
      await tester.sendKeyEvent(LogicalKeyboardKey.shift);
      await tester.pump();
      expect(pointers.focused, 0);
      final Offset end = pointers.frame.point(
        pointers.frame.along(0.2, false),
        pointers.frame.lines.single,
      );
      expect(
        pointers,
        paints
          ..line()
          ..circle()
          // Round the bar's end: half its thickness, plus 3.
          ..circle(
            x: end.dx,
            y: end.dy,
            radius: 6,
            color: _theme.focusColor,
            style: PaintingStyle.stroke,
          ),
      );
      await _focusPointer(tester, 1);
      expect(pointers.focused, 1);
      expect(
        pointers,
        paints
          ..circle(radius: 8)
          ..circle(radius: 11, color: _theme.focusColor),
      );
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
            LvGaugeMarker(
              value: v[0],
              draggable: true,
              semanticLabel: 'Volume',
              onChanged: (double x) => set(0, x),
            ),
          ],
          axes: const <LvLinearAxis>[
            LvLinearAxis(formatter: LvNumberFormatter(suffix: ' %')),
          ],
          semanticLabel: 'Mixer',
        ),
      );
      expect(
        tester.getSemantics(find.byType(LvLinearGauge)),
        isSemantics(label: 'Mixer', value: ''),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Volume')),
        isSemantics(
          label: 'Volume',
          value: '50 %',
          increasedValue: '52 %',
          decreasedValue: '48 %',
          isSlider: true,
          isFocusable: true,
          hasIncreaseAction: true,
          hasDecreaseAction: true,
          hasFocusAction: true,
        ),
      );
      final SemanticsNode node = tester.getSemantics(
        find.bySemanticsLabel('Volume'),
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
  });
}
