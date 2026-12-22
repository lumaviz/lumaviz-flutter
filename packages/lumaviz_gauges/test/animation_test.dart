import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
import 'package:lumaviz_gauges/src/render_face.dart';
import 'package:lumaviz_gauges/src/render_pointers.dart';

import 'support.dart';

/// A gauge whose pointers follow the harness's values, under [theme].
Widget _gauge({
  required List<double> values,
  Duration duration = const Duration(milliseconds: 400),
  Curve curve = Curves.linear,
  LvThemeData theme = LvThemeData.fallback,
}) => LvTheme(
  data: theme,
  child: host(
    Harness(
      values: values,
      builder: (List<double> v, void Function(int, double) set) =>
          LvRadialGauge(
            animationDuration: duration,
            animationCurve: curve,
            axes: const <LvArcAxis>[
              LvArcAxis(ranges: <LvRangeBand>[LvRangeBand(from: 80, to: 100)]),
            ],
            pointers: <LvPointer>[
              LvGaugeBar(value: v[0]),
              LvGaugeNeedle(value: v[0]),
            ],
            annotations: <LvRadialAnnotation>[
              const LvRadialAnnotation(
                angle: 180,
                radius: 0.4,
                child: Text('km/h'),
              ),
              LvRadialAnnotation(
                child: CustomPaint(
                  size: const Size.square(10),
                  painter: _annotationPainter,
                ),
              ),
            ],
          ),
    ),
  ),
);

/// Counts how often an annotation paints.
class _CountingPainter extends CustomPainter {
  int count = 0;

  @override
  void paint(Canvas canvas, Size size) => count++;

  @override
  bool shouldRepaint(_CountingPainter oldDelegate) => false;
}

final _CountingPainter _annotationPainter = _CountingPainter();

HarnessState _harness(WidgetTester tester) =>
    tester.state<HarnessState>(find.byType(Harness));

void main() {
  testWidgets('only the pointer layer repaints while pointers animate', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_gauge(values: <double>[20]));
    final RenderGaugeFace face = faceOf(tester);
    final RenderGaugePointers pointers = pointersOf(tester);
    final ContainerLayer? faceLayer = face.debugLayer;
    expect(face.isRepaintBoundary, isTrue);
    expect(pointers.isRepaintBoundary, isTrue);
    expect(face.debugPaintCount, 1);
    expect(pointers.debugPaintCount, 1);
    final int annotationPaints = _annotationPainter.count;

    // The app rebuilds the gauge with a new value, then it animates.
    _harness(tester).set(0, 80);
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
    expect(_annotationPainter.count, annotationPaints);

    // A change to the face does repaint it, so the counter is live.
    await tester.pumpWidget(
      _gauge(
        values: <double>[80],
        theme: const LvThemeData(
          gauge: LvGaugeThemeData(axisLineColor: Color(0xFF000000)),
        ),
      ),
    );
    expect(faceOf(tester), same(face));
    expect(face.debugPaintCount, 2);
  });

  testWidgets('values ease to their targets, from wherever they are', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_gauge(values: <double>[20]));
    final RenderGaugePointers pointers = pointersOf(tester);
    _harness(tester).set(0, 60);
    await tester.pump();
    expect(pointers.debugValues.first, 20);
    await tester.pump(const Duration(milliseconds: 100));
    expect(pointers.debugValues.first, closeTo(30, 1e-9));
    await tester.pump(const Duration(milliseconds: 100));
    expect(pointers.debugValues.first, closeTo(40, 1e-9));

    // A new target mid-way starts from the value shown now.
    _harness(tester).set(0, 0);
    await tester.pump();
    expect(pointers.debugValues.first, closeTo(40, 1e-9));
    await tester.pump(const Duration(milliseconds: 200));
    expect(pointers.debugValues.first, closeTo(20, 1e-9));
    await tester.pumpAndSettle();
    expect(pointers.debugValues, <double>[0, 0]);
  });

  testWidgets('values past the axis are drawn at its ends', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _gauge(values: <double>[150], duration: Duration.zero),
    );
    expect(pointersOf(tester).debugValues, <double>[100, 100]);
  });

  testWidgets('pointers jump with no duration or with reduced motion', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _gauge(values: <double>[20], duration: Duration.zero),
    );
    _harness(tester).set(0, 70);
    await tester.pump();
    expect(pointersOf(tester).debugValues, <double>[70, 70]);
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _gauge(values: <double>[20]),
      ),
    );
    _harness(tester).set(0, 90);
    await tester.pump();
    expect(pointersOf(tester).debugValues, <double>[90, 90]);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('new pointers appear at their value', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        const LvRadialGauge(pointers: <LvPointer>[LvGaugeMarker(value: 20)]),
      ),
    );
    await tester.pumpWidget(
      host(
        const LvRadialGauge(
          pointers: <LvPointer>[
            LvGaugeMarker(value: 20),
            LvGaugeMarker(value: 70),
          ],
        ),
      ),
    );
    expect(pointersOf(tester).debugValues, <double>[20, 70]);
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.pumpWidget(
      host(
        const LvRadialGauge(pointers: <LvPointer>[LvGaugeMarker(value: 20)]),
      ),
    );
    expect(pointersOf(tester).debugValues, <double>[20]);
  });

  testWidgets('a rebuild that keeps the values starts no animation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(const LvRadialGauge(pointers: <LvPointer>[LvGaugeBar(value: 20)])),
    );
    await tester.pumpWidget(
      host(
        const LvRadialGauge(
          semanticLabel: 'Load',
          pointers: <LvPointer>[
            LvGaugeBar(value: 20, color: Color(0xFF000000)),
          ],
        ),
      ),
    );
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('takes a new duration and curve', (WidgetTester tester) async {
    Widget gauge(double value, Duration duration) => host(
      LvRadialGauge(
        animationDuration: duration,
        animationCurve: Curves.linear,
        pointers: <LvPointer>[LvGaugeBar(value: value)],
      ),
    );
    await tester.pumpWidget(gauge(0, const Duration(milliseconds: 100)));
    await tester.pumpWidget(gauge(100, const Duration(seconds: 1)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(pointersOf(tester).debugValues.single, closeTo(50, 1e-9));
    await tester.pumpAndSettle();
  });

  testWidgets('the pointer layer follows a new animation', (
    WidgetTester tester,
  ) async {
    final AnimationController a = AnimationController(
      vsync: tester,
      duration: const Duration(seconds: 1),
    );
    final AnimationController b = AnimationController(
      vsync: tester,
      duration: const Duration(seconds: 1),
    );
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    Widget layer(Animation<double> progress) => host(
      GaugePointers(
        axes: const <LvArcAxis>[LvArcAxis()],
        pads: const <double>[0],
        pointers: const <LvPointer>[LvGaugeBar(value: 100)],
        from: const <double>[0],
        to: const <double>[100],
        progress: progress,
        theme: const LvGaugeThemeData(),
      ),
    );
    await tester.pumpWidget(layer(a));
    await tester.pumpWidget(layer(b));
    final RenderGaugePointers pointers = pointersOf(tester);
    expect(pointers.progress, same(b));
    final int painted = pointers.debugPaintCount;
    a.value = 0.5;
    await tester.pump();
    expect(pointers.debugPaintCount, painted);
    b.value = 0.25;
    await tester.pump();
    expect(pointers.debugPaintCount, painted + 1);
    expect(pointers.debugValues.single, 25);
  });
}
