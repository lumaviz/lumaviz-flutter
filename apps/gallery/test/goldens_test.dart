// The web draws with another engine; its renders are not compared.
@TestOn('vm')
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gallery/src/theme.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

// Chrome compiles this file even though it doesn't run it.
import 'golden_comparator_web.dart'
    if (dart.library.io) 'golden_comparator.dart';

// Pictures of every component, so that a change to what one draws shows in
// review. After a change that is meant: flutter test --update-goldens, and
// look at the images. Text is drawn in the test font, whose glyphs are boxes.

const Color _white = Color(0xFFFFFFFF);
const Color _black = Color(0xFF16181D);

LvXYIndexed _wave(int n, double phase, {double lift = 0}) => LvXYIndexed(
  length: n,
  x: (int i) => i.toDouble(),
  y: (int i) =>
      lift + 40 + 30 * math.sin(i / 6 + phase) + 6 * math.sin(i * 1.7),
);

LvXYIndexed _bars(List<double> values) => LvXYIndexed(
  length: values.length,
  x: (int i) => i.toDouble(),
  y: (int i) => values[i],
);

void main() {
  late GoldenFileComparator before;

  setUpAll(() {
    before = goldenFileComparator;
    goldenFileComparator = tolerantComparator(before);
  });
  tearDownAll(() => goldenFileComparator = before);

  /// Compares [child], [size] big, with goldens/[name].png, after [then].
  void golden(
    String name,
    Widget child, {
    Size size = const Size(400, 240),
    Color background = _white,
    TextDirection direction = TextDirection.ltr,
    Future<void> Function(WidgetTester tester)? then,
  }) {
    testWidgets(name, (WidgetTester tester) async {
      const Key key = ValueKey<String>('golden');
      await tester.pumpWidget(
        Directionality(
          textDirection: direction,
          child: Overlay(
            initialEntries: <OverlayEntry>[
              OverlayEntry(
                builder: (BuildContext context) => Center(
                  child: RepaintBoundary(
                    key: key,
                    child: ColoredBox(
                      color: background,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: SizedBox.fromSize(size: size, child: child),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (then != null) {
        await then(tester);
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byKey(key),
        matchesGoldenFile('goldens/$name.png'),
      );
    });
  }

  group('charts', () {
    golden(
      'chart_line_area_step',
      LvCartesianChart(
        legend: const LvLegend(),
        series: <LvCartesianSeries>[
          LvAreaSeries(name: 'Area', data: _wave(60, 0)),
          LvLineSeries(name: 'Line', data: _wave(60, 2, lift: 20), width: 2),
          LvStepLineSeries(name: 'Step', data: _wave(20, 4), width: 2),
        ],
      ),
    );

    golden(
      'chart_dense_line',
      LvCartesianChart(
        series: <LvCartesianSeries>[
          LvLineSeries(
            // A fast wave whose height changes slowly, with one spike that
            // decimation has to keep.
            data: LvXYIndexed(
              length: 20000,
              x: (int i) => i.toDouble(),
              y: (int i) => i == 12345
                  ? 95
                  : 50 + 30 * math.sin(i / 2500) * math.sin(i * 0.7),
            ),
          ),
        ],
      ),
    );

    golden(
      'chart_bars_with_negatives',
      LvCartesianChart(
        xAxis: const LvCategoryAxis(
          labels: <String>['A', 'B', 'C', 'D', 'E', 'F'],
        ),
        series: <LvCartesianSeries>[
          LvBarSeries(data: _bars(<double>[12, 30, -8, 22, -15, 5])),
        ],
      ),
    );

    golden(
      'chart_scatter',
      LvCartesianChart(
        series: <LvCartesianSeries>[
          LvScatterSeries(
            data: LvXYColumns(
              x: Float64List.fromList(<double>[
                for (int i = 0; i < 80; i++) 50 + 45 * math.cos(i * 2.4),
              ]),
              y: Float64List.fromList(<double>[
                for (int i = 0; i < 80; i++) 50 + i / 2 * math.sin(i * 2.4),
              ]),
              sortedByX: false,
            ),
          ),
        ],
      ),
    );

    golden(
      'chart_log_axis',
      LvCartesianChart(
        yAxis: const LvLogAxis(),
        series: <LvCartesianSeries>[
          LvLineSeries(
            data: LvXYIndexed(
              length: 40,
              x: (int i) => i.toDouble(),
              y: (int i) => math.exp(i / 5),
            ),
            width: 2,
          ),
        ],
      ),
    );

    golden(
      'chart_time_axis',
      LvCartesianChart(
        xAxis: const LvDateTimeAxis(utc: true),
        series: <LvCartesianSeries>[
          LvLineSeries(
            data: LvXYIndexed(
              length: 365,
              x: (int i) =>
                  DateTime.utc(2026, 1, 1 + i).millisecondsSinceEpoch + 0.0,
              y: (int i) => 50 + 30 * math.sin(i / 40),
            ),
          ),
        ],
      ),
    );

    golden(
      'chart_zoomed_trackball_dark',
      LvTheme(
        data: GalleryColors.dark.components,
        child: LvCartesianChart(
          controller: LvChartController(xRange: (10, 30)),
          trackballBehavior: const LvTrackballBehavior(),
          series: <LvCartesianSeries>[
            LvLineSeries(name: 'One', data: _wave(60, 0), width: 2),
            LvLineSeries(name: 'Two', data: _wave(60, 2), width: 2),
          ],
        ),
      ),
      background: _black,
      then: (WidgetTester tester) async {
        final TestGesture mouse = await tester.createGesture(
          kind: ui.PointerDeviceKind.mouse,
        );
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(find.byType(LvCartesianChart)));
      },
    );

    golden(
      'sparklines',
      Column(
        spacing: 12,
        children: <Widget>[
          for (final LvSparklineKind kind in LvSparklineKind.values)
            Expanded(
              child: LvSparkline(
                data: _wave(40, 1),
                kind: kind,
                markers: const LvSparklineMarkers(high: true, low: true),
                referenceLine: const LvSparklineReferenceLine.average(),
              ),
            ),
        ],
      ),
      size: const Size(200, 120),
    );
  });

  group('gauges', () {
    golden(
      'gauge_radial',
      const LvRadialGauge(
        animationDuration: Duration.zero,
        axes: <LvArcAxis>[
          LvArcAxis(
            ranges: <LvRangeBand>[
              LvRangeBand(from: 0, to: 60),
              LvRangeBand(from: 60, to: 85),
              LvRangeBand(from: 85, to: 100),
            ],
          ),
        ],
        pointers: <LvPointer>[
          LvGaugeBar(value: 40, offset: 24, strokeCap: StrokeCap.round),
          LvGaugeNeedle(value: 72),
          LvGaugeMarker(value: 90, shape: LvGaugeMarkerShape.triangle),
        ],
      ),
      size: const Size(240, 240),
    );

    for (final Axis orientation in Axis.values) {
      golden(
        'gauge_linear_${orientation.name}',
        LvLinearGauge(
          orientation: orientation,
          animationDuration: Duration.zero,
          axes: const <LvLinearAxis>[
            LvLinearAxis(ranges: <LvRangeBand>[LvRangeBand(from: 0, to: 20)]),
          ],
          pointers: const <LvPointer>[
            LvGaugeBar(value: 65, thickness: 10),
            LvGaugeMarker(value: 65, offset: 14),
          ],
        ),
        size: orientation == Axis.horizontal
            ? const Size(300, 90)
            : const Size(90, 300),
      );
    }
  });

  group('grid', () {
    LvDataGrid<int> grid(LvGridController controller) => LvDataGrid<int>(
      rows: <int>[for (int i = 0; i < 40; i++) i],
      controller: controller,
      pinnedColumns: 1,
      selection: const LvGridSelectionBehavior(
        mode: LvGridSelectionMode.multiple,
      ),
      headerGroups: const <LvGridHeaderGroup>[
        LvGridHeaderGroup(label: 'Trade', columns: <String>['price', 'side']),
      ],
      columns: <LvGridColumn<int, Object?>>[
        LvGridColumn<int, String>(
          id: 'name',
          label: 'Name',
          value: (int i) => 'Row ${i * 7 % 40}',
        ),
        LvGridColumn<int, double>(
          id: 'price',
          label: 'Price',
          value: (int i) => i * 37 % 100 + 0.5,
          alignment: AlignmentDirectional.centerEnd,
        ),
        LvGridColumn<int, String>(
          id: 'side',
          label: 'Side',
          value: (int i) => i.isEven ? 'Buy' : 'Sell',
        ),
      ],
    );

    for (final TextDirection direction in TextDirection.values) {
      final LvGridController controller = LvGridController();
      golden(
        'grid_sorted_selected_${direction.name}',
        grid(controller),
        size: const Size(420, 260),
        direction: direction,
        then: (WidgetTester tester) async {
          controller
            ..sortBy('price')
            ..setSelected(3, true)
            ..setSelected(0, true);
          await tester.pumpAndSettle();
        },
      );
    }

    final LvGridController grouped = LvGridController();
    golden(
      'grid_grouped',
      grid(grouped),
      size: const Size(420, 260),
      then: (WidgetTester tester) async {
        grouped.groupBy('side');
        await tester.pumpAndSettle();
      },
    );
  });

  group('the comparator', () {
    Future<Uint8List> picture(void Function(Canvas canvas) draw) async {
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final Canvas canvas = Canvas(recorder)..drawColor(_white, BlendMode.src);
      draw(canvas);
      final ui.Image image = await recorder.endRecording().toImage(400, 240);
      final ByteData png = (await image.toByteData(
        format: ui.ImageByteFormat.png,
      ))!;
      image.dispose();
      return png.buffer.asUint8List();
    }

    Paint ink([Color color = _black]) => Paint()
      ..color = color
      ..strokeWidth = 1.5;

    test('lets faint differences pass, and nothing you would see', () async {
      void line(Canvas c, {double y = 120, Color color = _black}) =>
          c.drawLine(Offset(40, y), Offset(360, y + 30), ink(color));
      final Uint8List base = await picture(line);
      expect(await difference(base, base), isNull);
      expect(
        await difference(await picture((Canvas c) => line(c, y: 120.1)), base),
        isNull,
        reason: 'anti-aliasing',
      );
      for (final (String what, void Function(Canvas) draw)
          in <(String, void Function(Canvas))>[
            ('no line', (Canvas c) {}),
            ('a pixel lower', (Canvas c) => line(c, y: 121)),
            (
              'another colour',
              (Canvas c) => line(c, color: const Color(0xFF2563EB)),
            ),
          ]) {
        expect(
          await difference(await picture(draw), base),
          isNotNull,
          reason: what,
        );
      }
    });

    test('lets text sit a pixel off, and no more', () async {
      const Color text = Color(0xFF4B5563); // The axis labels' colour.
      void box(Canvas c, double x, {Color color = text}) =>
          c.drawRect(Rect.fromLTWH(x, 100, 60, 60), ink(color));
      final Uint8List base = await picture((Canvas c) => box(c, 100));
      Future<String?> off(double by) async =>
          difference(await picture((Canvas c) => box(c, 100 + by)), base);
      expect(await off(1), isNull);
      expect(await off(3), isNotNull);
      expect(await difference(await picture((Canvas c) {}), base), isNotNull);
      const Color bar = Color(0xFF0072B2);
      expect(
        await difference(
          await picture((Canvas c) => box(c, 101, color: bar)),
          await picture((Canvas c) => box(c, 100, color: bar)),
        ),
        isNotNull,
        reason: 'a shape that is not text',
      );
    });
  });
}
