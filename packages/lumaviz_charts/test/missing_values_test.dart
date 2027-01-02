import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_charts/src/geometry.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

// What missing values look like, in pixels: an engine that is given a NaN
// drops the whole path without an error, which only the picture shows.

const Color _red = Color(0xFFFF0000);
const double _nan = double.nan;
const double _inf = double.infinity;

LvXYColumns _columns(List<double> ys) => LvXYColumns(
  x: Float64List.fromList(<double>[
    for (int i = 0; i < ys.length; i++) i.toDouble(),
  ]),
  y: Float64List.fromList(ys),
);

/// Paints [child] 200 by 100 and returns, for each pixel column, how many of
/// its pixels are mostly red.
Future<List<int>> _redPerColumn(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(
          child: SizedBox(width: 200, height: 100, child: child),
        ),
      ),
    ),
  );
  expect(tester.takeException(), isNull);
  final RenderRepaintBoundary boundary = tester.renderObject(
    find
        .ancestor(
          of: find.byWidget(child),
          matching: find.byType(RepaintBoundary),
        )
        .first,
  );
  final ByteData bytes = (await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage();
    final ByteData? data = await image.toByteData();
    image.dispose();
    return data!;
  }))!;
  return <int>[
    for (int x = 0; x < 200; x++)
      <int>[
        for (int y = 0; y < 100; y++)
          if (bytes.getUint8(4 * (y * 200 + x)) > 128 &&
              bytes.getUint8(4 * (y * 200 + x) + 3) > 128 &&
              bytes.getUint8(4 * (y * 200 + x) + 1) < 100)
            1,
      ].length,
  ];
}

// Axes that take no room, so that x maps onto the full 200 pixels.
const LvNumericAxis _bareX = LvNumericAxis(
  showLabels: false,
  showGridLines: false,
  showAxisLine: false,
);

Widget _chart(
  LvCartesianSeries series, {
  LvAxis xAxis = _bareX,
  LvValueAxis yAxis = _bareX,
}) => LvCartesianChart(
  xAxis: xAxis,
  yAxis: yAxis,
  series: <LvCartesianSeries>[series],
);

RenderLvCartesianChart _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvCartesianChart>().single;

/// The number of columns from [from] up to [to] with any red in them.
int _inked(List<int> columns, int from, int to) =>
    columns.sublist(from, to).where((int n) => n > 0).length;

/// The loop in website/docs/charts/custom-renderers.md, "Missing values".
class _DocumentedRenderer extends LvSeriesRenderer {
  const _DocumentedRenderer();

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) {
    final Float32List points = context.project();
    final Path path = Path();
    bool drawing = false;
    for (int i = 0; i < points.length; i += 2) {
      final double y = points[i + 1];
      if (!y.isFinite) {
        drawing = false;
      } else if (drawing) {
        path.lineTo(points[i], y);
      } else {
        path.moveTo(points[i], y);
        drawing = true;
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = _red,
    );
  }
}

void main() {
  // Eleven points, 20 pixels apart; the one at x = 100 px is missing.
  List<double> withHole(double hole) => <double>[
    for (int i = 0; i <= 10; i++)
      i == 5 ? hole : 5 + 3 * math.sin(i.toDouble()),
  ];

  final Map<String, LvCartesianSeries Function(LvXYData)> series =
      <String, LvCartesianSeries Function(LvXYData)>{
        'line': (LvXYData d) => LvLineSeries(data: d, color: _red),
        'line, LTTB': (LvXYData d) => LvLineSeries(
          data: d,
          color: _red,
          downsampling: LvDownsampling.lttb,
        ),
        for (final LvStepMode mode in LvStepMode.values)
          'step line, ${mode.name}': (LvXYData d) =>
              LvStepLineSeries(data: d, color: _red, mode: mode),
        'area': (LvXYData d) =>
            LvAreaSeries(data: d, color: _red, fillColor: _red, baseline: 0),
        'area, LTTB': (LvXYData d) => LvAreaSeries(
          data: d,
          color: _red,
          fillColor: _red,
          downsampling: LvDownsampling.lttb,
        ),
      };

  for (final MapEntry<String, LvCartesianSeries Function(LvXYData)> s
      in series.entries) {
    group(s.key, () {
      for (final double hole in <double>[_nan, _inf, -_inf]) {
        testWidgets('breaks at $hole and draws the rest', (
          WidgetTester tester,
        ) async {
          final List<int> red = await _redPerColumn(
            tester,
            _chart(s.value(_columns(withHole(hole)))),
          );
          expect(_inked(red, 2, 78), 76, reason: 'before the gap');
          expect(_inked(red, 83, 117), 0, reason: 'the gap');
          expect(_inked(red, 122, 198), 76, reason: 'after the gap');
        });
      }

      testWidgets('breaks dense data at a run of missing values', (
        WidgetTester tester,
      ) async {
        final List<double> ys = <double>[
          for (int i = 0; i < 20000; i++)
            i >= 8000 && i < 12000 ? _nan : 5 + math.sin(i / 300),
        ];
        final List<int> red = await _redPerColumn(
          tester,
          _chart(s.value(_columns(ys))),
        );
        expect(_inked(red, 2, 78), 76, reason: 'before the gap');
        expect(_inked(red, 83, 117), 0, reason: 'the gap');
        expect(_inked(red, 122, 198), 76, reason: 'after the gap');
      });

      testWidgets('draws nothing, and throws nothing, without a value', (
        WidgetTester tester,
      ) async {
        final List<int> red = await _redPerColumn(
          tester,
          _chart(s.value(_columns(<double>[_nan, _nan, _nan]))),
        );
        expect(_inked(red, 0, 200), 0);
      });

      testWidgets('marks a point with no neighbours', (
        WidgetTester tester,
      ) async {
        final List<int> red = await _redPerColumn(
          tester,
          _chart(
            s.value(_columns(<double>[_nan, 3, _nan, 5, _nan])),
            yAxis: const LvNumericAxis(
              min: 0,
              max: 10,
              showLabels: false,
              showGridLines: false,
              showAxisLine: false,
            ),
          ),
        );
        expect(_inked(red, 46, 54), greaterThan(2));
        expect(_inked(red, 146, 154), greaterThan(2));
        expect(_inked(red, 56, 144), 0);
      });
    });
  }

  testWidgets('a line of one point draws a dot', (WidgetTester tester) async {
    final List<int> red = await _redPerColumn(
      tester,
      _chart(LvLineSeries(data: _columns(<double>[4]), color: _red)),
    );
    expect(_inked(red, 0, 200), inInclusiveRange(3, 6));
  });

  testWidgets('live data breaks at a missing value', (
    WidgetTester tester,
  ) async {
    final LvSeriesController live = LvSeriesController(capacity: 11);
    addTearDown(live.dispose);
    // Enough points for the buffer to have wrapped.
    for (int i = -7; i < 0; i++) {
      live.append(i.toDouble(), 5);
    }
    final List<double> ys = withHole(_nan);
    for (int i = 0; i <= 10; i++) {
      live.append(i.toDouble(), ys[i]);
    }
    final List<int> red = await _redPerColumn(
      tester,
      _chart(LvLineSeries(data: live.data, color: _red)),
    );
    expect(_inked(red, 2, 78), 76);
    expect(_inked(red, 83, 117), 0);
    expect(_inked(red, 122, 198), 76);
  });

  testWidgets('bars leave out a missing value and keep the others', (
    WidgetTester tester,
  ) async {
    for (final double hole in <double>[_nan, _inf, -_inf]) {
      final List<int> red = await _redPerColumn(
        tester,
        _chart(
          LvBarSeries(
            data: _columns(<double>[4, hole, 6, 2]),
            color: _red,
            widthFactor: 1,
          ),
          xAxis: const LvNumericAxis(
            min: -0.5,
            max: 3.5,
            showLabels: false,
            showGridLines: false,
            showAxisLine: false,
          ),
        ),
      );
      expect(_inked(red, 1, 49), 48, reason: '$hole');
      expect(_inked(red, 51, 99), 0, reason: '$hole');
      expect(_inked(red, 101, 199), 98, reason: '$hole');
    }
  });

  group('on a log y-axis', () {
    const LvLogAxis log = LvLogAxis(
      showLabels: false,
      showGridLines: false,
      showAxisLine: false,
    );

    testWidgets('a missing value is a gap', (WidgetTester tester) async {
      for (final double hole in <double>[_nan, _inf]) {
        final List<int> red = await _redPerColumn(
          tester,
          _chart(
            LvLineSeries(data: _columns(withHole(hole)), color: _red),
            yAxis: log,
          ),
        );
        expect(_inked(red, 2, 78), 76, reason: '$hole');
        expect(_inked(red, 83, 117), 0, reason: '$hole');
        expect(_inked(red, 122, 198), 76, reason: '$hole');
      }
    });

    testWidgets('zero and below still drop out of the bottom', (
      WidgetTester tester,
    ) async {
      for (final double low in <double>[0, -4]) {
        final List<int> red = await _redPerColumn(
          tester,
          _chart(
            LvLineSeries(
              data: _columns(<double>[5, 5, low, 5, 5]),
              color: _red,
            ),
            yAxis: const LvLogAxis(
              min: 1,
              max: 10,
              showLabels: false,
              showGridLines: false,
              showAxisLine: false,
            ),
          ),
        );
        // The line leaves (50, mid) downwards, so it has ink past x = 50.
        expect(_inked(red, 52, 56), 4, reason: '$low');
        expect(_inked(red, 95, 105), 0, reason: '$low: below the plot');
      }
    });

    testWidgets('an axis with no value at all still has a range', (
      WidgetTester tester,
    ) async {
      await _redPerColumn(
        tester,
        _chart(
          LvLineSeries(data: _columns(<double>[_nan, _nan]), color: _red),
          yAxis: log,
        ),
      );
      final (double, double) y = _render(tester).yRange;
      expect(y.$1.isFinite && y.$2.isFinite, isTrue, reason: '$y');
    });
  });

  group('axes', () {
    Future<((double, double), (double, double))> ranges(
      WidgetTester tester,
      List<LvCartesianSeries> all, {
      LvAxis xAxis = const LvNumericAxis(),
      LvValueAxis yAxis = const LvNumericAxis(),
      LvChartController? controller,
    }) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: LvCartesianChart(
            series: all,
            xAxis: xAxis,
            yAxis: yAxis,
            controller: controller,
          ),
        ),
      );
      final RenderLvCartesianChart chart = _render(tester);
      return (chart.xRange, chart.yRange);
    }

    testWidgets('fit the finite values', (WidgetTester tester) async {
      final (_, (double, double) expected) = await ranges(
        tester,
        <LvCartesianSeries>[
          LvLineSeries(data: _columns(<double>[1, 2, 9])),
        ],
      );
      for (final double hole in <double>[_nan, _inf, -_inf]) {
        final (_, (double, double) y) = await ranges(
          tester,
          <LvCartesianSeries>[
            LvLineSeries(data: _columns(<double>[1, hole, 2, 9])),
          ],
        );
        expect(y, expected, reason: '$hole');
      }
    });

    testWidgets('leave out a series with no value, but keep its x', (
      WidgetTester tester,
    ) async {
      final ((double, double) x, (double, double) y) = await ranges(
        tester,
        <LvCartesianSeries>[
          LvLineSeries(data: _columns(<double>[10, 20])),
          LvLineSeries(data: _columns(List<double>.filled(9, _nan))),
        ],
      );
      expect(x, (0, 8));
      expect(y, (10, 20));
    });

    testWidgets('fitVisible fits the finite values in view', (
      WidgetTester tester,
    ) async {
      final LvChartController controller = LvChartController(xRange: (2, 6));
      addTearDown(controller.dispose);
      final (_, (double, double) y) = await ranges(
        tester,
        <LvCartesianSeries>[
          LvLineSeries(
            data: _columns(<double>[900, 1, 1, 2, _inf, 5, 3, 1, 900]),
          ),
        ],
        yAxis: const LvNumericAxis(fitVisible: true),
        controller: controller,
      );
      expect(y, (1, 5));
    });
  });

  group('stepping through the points', () {
    final List<double> ys = <double>[_nan, 1, _nan, _inf, 4, -_inf, 7, _nan];

    for (final bool trackball in <bool>[true, false]) {
      for (final bool sorted in <bool>[true, false]) {
        testWidgets('skips missing ones, ${trackball ? 'trackball' : 'tooltip'}'
            ', ${sorted ? 'sorted' : 'any order'}', (
          WidgetTester tester,
        ) async {
          Future<RenderLvCartesianChart> show(List<double> values) async {
            await tester.pumpWidget(
              Directionality(
                textDirection: TextDirection.ltr,
                child: LvCartesianChart(
                  key: UniqueKey(),
                  trackballBehavior: trackball
                      ? const LvTrackballBehavior()
                      : null,
                  tooltipBehavior: trackball ? null : const LvTooltipBehavior(),
                  series: <LvCartesianSeries>[
                    LvScatterSeries(
                      data: LvXYColumns(
                        x: Float64List.fromList(<double>[
                          for (int i = 0; i < values.length; i++) i.toDouble(),
                        ]),
                        y: Float64List.fromList(values),
                        sortedByX: sorted,
                      ),
                    ),
                  ],
                ),
              ),
            );
            return _render(tester);
          }

          Future<List<int?>> steps(
            RenderLvCartesianChart chart,
            List<int> by,
          ) async {
            final List<int?> at = <int?>[];
            for (final int step in by) {
              at.add(chart.stepHit(step)?.points.single.index);
              await tester.pump();
            }
            return at;
          }

          RenderLvCartesianChart chart = await show(ys);
          expect(await steps(chart, <int>[1, 1, 1, -1, -1, -1]), <int>[
            4,
            6,
            6,
            4,
            1,
            1,
          ], reason: 'starts nearest the middle and stops at the ends');
          // Nothing near the middle: the nearest side that has a point.
          chart = await show(<double>[3, _nan, _nan, _nan, _nan]);
          expect(await steps(chart, <int>[1, 1, -1]), <int>[0, 0, 0]);
          chart = await show(<double>[_nan, _nan]);
          expect(await steps(chart, <int>[1, -1]), <int?>[null, null]);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  testWidgets('the documented renderer breaks its line', (
    WidgetTester tester,
  ) async {
    final List<int> red = await _redPerColumn(
      tester,
      _chart(
        LvCustomSeries(
          data: _columns(withHole(_nan)),
          renderer: const _DocumentedRenderer(),
        ),
      ),
    );
    expect(_inked(red, 2, 78), 76);
    expect(_inked(red, 83, 117), 0);
    expect(_inked(red, 122, 198), 76);
  });

  group('finiteBounds', () {
    test('is the data\'s own when all is finite', () {
      final LvXYColumns data = _columns(<double>[3, 1, 2]);
      expect(finiteBounds(data), data.bounds());
      expect(finiteBounds(_columns(<double>[])), isNull);
    });

    test('leaves out infinite y and x, in any order', () {
      final LvXYColumns data = LvXYColumns(
        x: Float64List.fromList(<double>[4, _nan, -2, _inf, 1]),
        y: Float64List.fromList(<double>[_inf, 7, 3, 5, -_inf]),
        sortedByX: false,
      );
      expect(finiteBounds(data), const LvXYBounds(-2, 4, 3, 7));
    });

    test('is null without a finite x', () {
      expect(
        finiteBounds(
          LvXYIndexed(
            length: 3,
            x: (int i) => _nan,
            y: (int i) => 1,
            sortedByX: false,
          ),
        ),
        isNull,
      );
    });
  });

  group('sparkline', () {
    for (final LvSparklineKind kind in <LvSparklineKind>[
      LvSparklineKind.line,
      LvSparklineKind.area,
    ]) {
      testWidgets('$kind breaks at a missing value', (
        WidgetTester tester,
      ) async {
        for (final double hole in <double>[_nan, _inf, -_inf]) {
          final List<int> red = await _redPerColumn(
            tester,
            LvSparkline.values(
              withHole(hole),
              kind: kind,
              color: _red,
              fillColor: _red,
            ),
          );
          expect(_inked(red, 4, 76), 72, reason: '$hole');
          expect(_inked(red, 85, 115), 0, reason: '$hole');
          expect(_inked(red, 124, 196), 72, reason: '$hole');
        }
      });
    }

    testWidgets('describes the finite values', (WidgetTester tester) async {
      Future<String> describe(List<double> values) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: LvSparkline.values(values),
          ),
        );
        return tester.allRenderObjects
            .whereType<RenderLvSparkline>()
            .first
            .describe();
      }

      expect(
        await describe(<double>[2, _inf, 9, 4]),
        'Sparkline, 4 points, low 2, high 9, last 4',
      );
      expect(
        await describe(<double>[2, 9, _nan]),
        'Sparkline, 3 points, low 2, high 9',
        reason: 'the last value is missing',
      );
    });
  });

  group('geometry', () {
    Float32List pts(List<double> v) => Float32List.fromList(v);

    test('lonePoints finds single points, and repeats of one', () {
      expect(lonePoints(pts(<double>[0, 0, 1, 1]), 2), isNull);
      expect(lonePoints(pts(<double>[]), 0), isNull);
      expect(lonePoints(pts(<double>[3, 4]), 1), <double>[3, 4]);
      expect(
        lonePoints(
          pts(<double>[
            0,
            _nan,
            1,
            5,
            1,
            5,
            2,
            _inf,
            3,
            1,
            4,
            1,
            5,
            _nan,
            6,
            2,
          ]),
          8,
        ),
        <double>[1, 5, 6, 2],
      );
    });

    test('areaPath closes each run on its own', () {
      final Path path = areaPath(
        pts(<double>[0, 0, 10, 0, 20, _nan, 30, 0, 40, 0]),
        5,
        10,
      );
      expect(path.contains(const Offset(5, 5)), isTrue);
      expect(path.contains(const Offset(20, 5)), isFalse);
      expect(path.contains(const Offset(35, 5)), isTrue);
      expect(path.computeMetrics().length, 2);
    });
  });

  test('a dense column with missing values keeps its real extremes', () {
    // Four columns of 500 points, each starting at a NaN, with its lowest and
    // highest values in the middle.
    final Float64List xs = Float64List(2000);
    final Float64List ys = Float64List(2000);
    for (int i = 0; i < 2000; i++) {
      xs[i] = i / 500;
      ys[i] = switch (i % 500) {
        0 => _nan,
        200 => 10,
        300 => 90,
        _ => 50,
      };
    }
    final LvXYColumns data = LvXYColumns(x: xs, y: ys);
    const LvXYWindow window = LvXYWindow(
      xStart: 0,
      xEnd: 4,
      yStart: 0,
      yEnd: 100,
      left: 0,
      top: 0,
      width: 4,
      height: 100,
    );
    final Float32List plain = Float32List(window.capacity);
    final Float32List fast = Float32List(window.capacity);
    expect(data.project(window, plain), 16);
    expect(
      projectMinMax(data, MinMaxSummary(xs, ys), window, fast, minPerColumn: 0),
      16,
    );
    for (final Float32List out in <Float32List>[plain, fast]) {
      for (int column = 0; column < 4; column++) {
        final List<double> y = <double>[
          for (int k = 0; k < 4; k++) out[8 * column + 2 * k + 1],
        ];
        expect(y[0], isNaN);
        expect(y.sublist(1), <double>[90, 10, 50]);
      }
    }
  });
}
