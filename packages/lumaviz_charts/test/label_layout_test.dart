import 'dart:ui' show Paragraph;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

// Where axis labels are drawn: never outside the chart, and never over each
// other.

RenderLvCartesianChart _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvCartesianChart>().single;

/// The box of each label the chart paints: the x labels, then the y labels.
List<Rect> _labels(WidgetTester tester) {
  final TestRecordingCanvas canvas = TestRecordingCanvas();
  _render(tester).paint(TestRecordingPaintingContext(canvas), Offset.zero);
  return <Rect>[
    for (final RecordedInvocation i in canvas.invocations)
      if (i.invocation.memberName == #drawParagraph)
        switch (i.invocation.positionalArguments) {
          [final Paragraph p, final Offset at] =>
            at & Size(p.longestLine, p.height),
          _ => throw StateError('drawParagraph takes a paragraph and offset'),
        },
  ];
}

Future<List<Rect>> _pump(
  WidgetTester tester, {
  LvAxis xAxis = const LvNumericAxis(),
  LvValueAxis yAxis = const LvNumericAxis(),
  Size size = const Size(300, 150),
  int points = 5,
  LvChartController? controller,
}) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox.fromSize(
          size: size,
          child: LvCartesianChart(
            xAxis: xAxis,
            yAxis: yAxis,
            controller: controller,
            series: <LvCartesianSeries>[
              LvLineSeries(
                data: LvXYIndexed(
                  length: points,
                  x: (int i) => i.toDouble(),
                  y: (int i) => 1000.0 * i,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  expect(tester.takeException(), isNull);
  return _labels(tester);
}

void _expectInside(List<Rect> labels, Size size, String reason) {
  expect(labels, isNotEmpty, reason: reason);
  for (final Rect r in labels) {
    expect(r.left, greaterThanOrEqualTo(-0.01), reason: '$reason: $r');
    expect(r.top, greaterThanOrEqualTo(-0.01), reason: '$reason: $r');
    expect(r.right, lessThanOrEqualTo(size.width + 0.01), reason: '$reason $r');
    expect(
      r.bottom,
      lessThanOrEqualTo(size.height + 0.01),
      reason: '$reason: $r',
    );
  }
  for (int i = 0; i < labels.length; i++) {
    for (int j = 0; j < i; j++) {
      expect(
        labels[i].deflate(0.01).overlaps(labels[j].deflate(0.01)),
        isFalse,
        reason: '$reason: ${labels[i]} over ${labels[j]}',
      );
    }
  }
}

void main() {
  const LvNumericAxis bareY = LvNumericAxis(showLabels: false);
  const LvNumericAxis bareX = LvNumericAxis(showLabels: false);
  final LvNumericAxis wide = LvNumericAxis(
    formatter: LvNumberFormatter(suffix: ' km/h', decimals: 2),
  );
  LvCategoryAxis categories(String label) =>
      LvCategoryAxis(labels: List<String>.filled(5, label));

  for (final Size size in const <Size>[Size(300, 150), Size(90, 60)]) {
    testWidgets('labels stay inside a chart of $size', (
      WidgetTester tester,
    ) async {
      final Map<String, (LvAxis, LvValueAxis)> cases =
          <String, (LvAxis, LvValueAxis)>{
            'no y labels': (const LvNumericAxis(), bareY),
            'no y labels, wide x labels': (wide, bareY),
            'no x labels': (bareX, const LvNumericAxis()),
            'long categories': (categories('North-west region'), bareY),
            'log': (const LvLogAxis(), bareY),
            'reversed y': (
              const LvNumericAxis(),
              const LvNumericAxis(min: 4000, max: 0),
            ),
          };
      for (final MapEntry<String, (LvAxis, LvValueAxis)> c in cases.entries) {
        final List<Rect> labels = await _pump(
          tester,
          xAxis: c.value.$1,
          yAxis: c.value.$2,
          size: size,
        );
        _expectInside(labels, size, c.key);
      }
    });
  }

  testWidgets('a label wider than the chart ends in an ellipsis', (
    WidgetTester tester,
  ) async {
    LvNumericAxis long() => LvNumericAxis(
      formatter: LvNumberFormatter(suffix: ' kilometres away from the depot'),
    );
    final List<Rect> labels = await _pump(tester, xAxis: long(), yAxis: bareY);
    expect(labels, hasLength(1));
    _expectInside(labels, const Size(300, 150), 'one label');

    // It comes back whole when there is room.
    final double full = (await _pump(
      tester,
      xAxis: long(),
      yAxis: bareY,
      size: const Size(780, 150),
    )).first.width;
    expect(full, greaterThan(300));
  });

  testWidgets('labels stay inside, and the plot still, while panning', (
    WidgetTester tester,
  ) async {
    final LvChartController controller = LvChartController(xRange: (0, 40));
    addTearDown(controller.dispose);
    Rect? plot;
    for (double x = 0; x < 20; x += 0.7) {
      controller.xRange = (x, x + 40);
      final List<Rect> labels = await _pump(
        tester,
        yAxis: bareY,
        points: 100,
        controller: controller,
      );
      _expectInside(labels, const Size(300, 150), 'from $x');
      final Rect now = _render(tester).plotRect;
      expect(now.left, 0);
      expect(now.right, closeTo((plot ??= now).right, 0.01));
    }
  });

  testWidgets('labels away from the edges stay centred on their ticks', (
    WidgetTester tester,
  ) async {
    final List<Rect> labels = await _pump(tester, yAxis: bareY);
    final RenderLvCartesianChart chart = _render(tester);
    expect(labels, hasLength(5));
    expect(labels.first.left, 0, reason: 'moved in from the edge');
    for (int i = 1; i < 5; i++) {
      expect(labels[i].center.dx, closeTo(chart.mapX(i.toDouble()), 0.01));
    }
  });

  group('category names', () {
    const List<String> regions = <String>[
      'North-west England',
      'Yorkshire and Humber',
      'Wales',
      'East of England',
      'Scotland',
    ];
    const LvCategoryAxis axis = LvCategoryAxis(labels: regions);

    testWidgets('shorten where they would overlap', (
      WidgetTester tester,
    ) async {
      List<Rect> labels = await _pump(
        tester,
        xAxis: axis,
        yAxis: bareY,
        size: const Size(400, 150),
      );
      RenderLvCartesianChart chart = _render(tester);
      expect(chart.xLabelTexts, regions);
      _expectInside(labels, const Size(400, 150), 'five names');
      for (int i = 0; i < 5; i++) {
        expect(labels[i].center.dx, closeTo(chart.mapX(i.toDouble()), 0.51));
        expect(labels[i].width, lessThanOrEqualTo(80 - 6));
      }
      expect(labels[2].width, 55, reason: 'Wales fits, so it stays whole');

      // Names that fit stay whole, and leave the plot its usual margin.
      labels = await _pump(
        tester,
        xAxis: const LvCategoryAxis(
          labels: <String>['North', 'East', 'South', 'West', 'Wales'],
        ),
        yAxis: bareY,
        size: const Size(400, 150),
      );
      chart = _render(tester);
      expect(labels.first.width, 55);
      expect(chart.plotRect.right, 400 - 55 / 2);
    });

    testWidgets('thin out where bands are too narrow to read', (
      WidgetTester tester,
    ) async {
      const Size size = Size(200, 150);
      final List<Rect> labels = await _pump(
        tester,
        xAxis: LvCategoryAxis(
          labels: <String>[for (int i = 0; i < 20; i++) 'Category number $i'],
        ),
        yAxis: bareY,
        size: size,
      );
      expect(_render(tester).xLabelTexts.first, 'Category number 0');
      expect(labels.length, inInclusiveRange(2, 5));
      _expectInside(labels, size, '10 px bands');
    });

    testWidgets('stay apart, and the plot still, while panning', (
      WidgetTester tester,
    ) async {
      final LvChartController controller = LvChartController();
      addTearDown(controller.dispose);
      const Size size = Size(400, 150);
      Rect? plot;
      for (double x = -0.5; x < 14; x += 0.13) {
        controller.xRange = (x, x + 5);
        final List<Rect> labels = await _pump(
          tester,
          xAxis: LvCategoryAxis(
            labels: <String>[for (int i = 0; i < 20; i++) 'A long name, $i'],
          ),
          yAxis: bareY,
          size: size,
          points: 20,
          controller: controller,
        );
        expect(labels.length, greaterThanOrEqualTo(5), reason: 'from $x');
        _expectInside(labels, size, 'from $x');
        expect(_render(tester).plotRect, plot ??= _render(tester).plotRect);
      }
    });
  });

  group('axis titles', () {
    const String xTitle = 'Month';
    const String yTitle = 'Revenue';

    Future<RenderLvCartesianChart> pump(
      WidgetTester tester, {
      String? x = xTitle,
      String? y = yTitle,
      Size size = const Size(300, 200),
      bool showLabels = true,
    }) async {
      await _pump(
        tester,
        xAxis: LvNumericAxis(title: x, showLabels: showLabels),
        yAxis: LvNumericAxis(title: y, showLabels: showLabels),
        size: size,
      );
      return _render(tester);
    }

    testWidgets('take room of their own, and none without a title', (
      WidgetTester tester,
    ) async {
      final Rect bare = (await pump(tester, x: null, y: null)).plotRect;
      final Rect titled = (await pump(tester)).plotRect;
      // 11 px of text and a gap of 6.
      expect(titled.left, bare.left + 17);
      expect(titled.bottom, bare.bottom - 17);
      expect(titled.top, bare.top);
      expect(titled.right, bare.right);
      expect((await pump(tester, x: '', y: '')).plotRect, bare);

      final Rect alone = (await pump(tester, showLabels: false)).plotRect;
      expect(alone, const Rect.fromLTRB(17, 0, 300, 200 - 17));
    });

    testWidgets('are centred on the plot, the y title reading upwards', (
      WidgetTester tester,
    ) async {
      final RenderLvCartesianChart chart = await pump(tester);
      final List<(double, double, double)> turned =
          <(double, double, double)>[];
      final TestRecordingCanvas canvas = TestRecordingCanvas();
      chart.paint(TestRecordingPaintingContext(canvas), Offset.zero);
      Offset origin = Offset.zero;
      final List<Rect> flat = <Rect>[];
      double angle = 0;
      for (final RecordedInvocation r in canvas.invocations) {
        final List<Object?> a = r.invocation.positionalArguments
            .cast<Object?>();
        switch (r.invocation.memberName) {
          case #translate:
            origin = Offset(a[0]! as double, a[1]! as double);
          case #rotate:
            angle = a[0]! as double;
          case #restore:
            angle = 0;
          case #drawParagraph:
            final Paragraph p = a[0]! as Paragraph;
            if (angle == 0) {
              flat.add((a[1]! as Offset) & Size(p.longestLine, p.height));
            } else {
              turned.add((origin.dx, origin.dy, p.longestLine));
            }
        }
      }
      final Rect x = flat.last;
      expect(x.width, 55);
      expect(x.center.dx, closeTo(chart.plotRect.center.dx, 0.01));
      expect(x.bottom, 200);
      final (double left, double bottom, double length) = turned.single;
      expect(length, 77);
      expect(left, 0);
      expect(bottom - length / 2, closeTo(chart.plotRect.center.dy, 0.01));
    });

    testWidgets('end in an ellipsis, and survive any size', (
      WidgetTester tester,
    ) async {
      for (final Size size in const <Size>[
        Size(120, 80),
        Size(40, 30),
        Size(10, 10),
        Size.zero,
      ]) {
        final RenderLvCartesianChart chart = await pump(
          tester,
          x: 'A title that is much too long for this chart',
          y: 'Another title that is much too long',
          size: size,
        );
        expect(chart.plotRect.width, greaterThanOrEqualTo(0));
        expect(chart.plotRect.height, greaterThanOrEqualTo(0));
      }
    });

    testWidgets('are told to screen readers', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pump(tester);
      void says(String value) =>
          expect(find.semantics.byValue(value), findsOne);
      says('x: Month, y: Revenue');
      await pump(tester, x: null);
      says('y: Revenue');

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: LvCartesianChart(
            xAxis: const LvNumericAxis(title: xTitle),
            zoomBehavior: const LvZoomBehavior(),
            series: <LvCartesianSeries>[
              LvLineSeries(
                data: LvXYIndexed(
                  length: 5,
                  x: (int i) => i.toDouble(),
                  y: (int i) => i.toDouble(),
                ),
              ),
            ],
          ),
        ),
      );
      says('Showing Month 0 to 4');
      handle.dispose();
    });

    test('count in equality', () {
      expect(
        const LvNumericAxis(title: 'a'),
        isNot(const LvNumericAxis(title: 'b')),
      );
      expect(
        const LvCategoryAxis(title: 'a'),
        const LvCategoryAxis(title: 'a'),
      );
      expect(
        const LvLogAxis(title: 'a').hashCode,
        isNot(const LvLogAxis().hashCode),
      );
      expect(const LvDateTimeAxis(title: 'a'), isNot(const LvDateTimeAxis()));
    });
  });
}
