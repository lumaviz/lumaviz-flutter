import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

const Color _red = Color(0xFFE53935);
final List<Color> _palette = LvChartThemeData.okabeIto;

LvXYColumns _xy(List<double> xs, List<double> ys, {bool sorted = true}) =>
    LvXYColumns(
      x: Float64List.fromList(xs),
      y: Float64List.fromList(ys),
      sortedByX: sorted,
    );

final LvXYColumns _five = _xy(<double>[0, 1, 2, 3, 4], <double>[5, 8, 6, 9, 7]);

/// [n] points, x from 0 to n - 1.
LvXYColumns _many(int n) => LvXYColumns(
  x: Float64List.fromList(<double>[for (int i = 0; i < n; i++) i.toDouble()]),
  y: Float64List.fromList(<double>[for (int i = 0; i < n; i++) math.sin(i)]),
);

Widget _host(Widget chart) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(child: SizedBox(width: 400, height: 300, child: chart)),
);

RenderLvCartesianChart _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvCartesianChart>().single;

/// What one paint gave a renderer.
final class _Seen {
  _Seen(LvSeriesPaintContext c)
    : seriesIndex = c.seriesIndex,
      series = c.series,
      length = c.data.length,
      color = c.color,
      plotRect = c.plotRect,
      xRange = c.xRange,
      yRange = c.yRange,
      window = c.window,
      logX = c.logX,
      logY = c.logY,
      visibleStart = c.visibleStart,
      visibleEnd = c.visibleEnd,
      textDirection = c.textDirection,
      lineWidth = c.theme.lineWidth;

  final int seriesIndex;
  final LvCartesianSeries series;
  final int length;
  final Color color;
  final Rect plotRect;
  final (double, double) xRange;
  final (double, double) yRange;
  final LvXYWindow window;
  final bool logX;
  final bool logY;
  final int visibleStart;
  final int visibleEnd;
  final TextDirection textDirection;
  final double lineWidth;
}

/// Draws a circle at each visible point, after [also] (if any), and records
/// what each paint got. It compares by identity, so tests keep one instance
/// across pumps.
final class _Probe extends LvSeriesRenderer {
  _Probe({this.also, this.dots = true});

  final void Function(Canvas canvas, LvSeriesPaintContext context)? also;
  final bool dots;
  final List<_Seen> seen = <_Seen>[];

  _Seen get last => seen.last;

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) {
    seen.add(_Seen(context));
    also?.call(canvas, context);
    if (!dots) return;
    final Paint paint = Paint()..color = context.color;
    final LvXYData data = context.data;
    for (int i = context.visibleStart; i < context.visibleEnd; i++) {
      canvas.drawCircle(
        Offset(context.mapX(data.xAt(i)), context.mapY(data.yAt(i))),
        2,
        paint,
      );
    }
  }
}

/// A const renderer with value equality, counting its paints in [_paints].
final class _Const extends LvSeriesRenderer {
  const _Const([this.radius = 3]);

  final double radius;

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) => _paints++;

  @override
  bool paintSwatch(Canvas canvas, Size size, Color color) {
    canvas.drawCircle(size.center(Offset.zero), radius, Paint()..color = color);
    return true;
  }

  @override
  bool operator ==(Object other) => other is _Const && other.radius == radius;

  @override
  int get hashCode => radius.hashCode;
}

int _paints = 0;

void main() {
  group('LvCustomSeries', () {
    testWidgets('paints through its renderer, with a resolved colour', (
      WidgetTester tester,
    ) async {
      final _Probe probe = _Probe();
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            series: <LvCartesianSeries>[
              LvLineSeries(data: _five),
              LvCustomSeries(data: _five, renderer: probe, name: 'Dots'),
            ],
          ),
        ),
      );
      final RenderLvCartesianChart chart = _render(tester);
      expect(probe.seen, hasLength(1));
      final _Seen seen = probe.last;
      expect(seen.seriesIndex, 1);
      expect(seen.color, _palette[1]);
      expect(seen.plotRect, chart.plotRect);
      expect(seen.xRange, chart.xRange);
      expect(seen.yRange, chart.yRange);
      expect(seen.logX, isFalse);
      expect(seen.textDirection, TextDirection.ltr);
      expect(seen.lineWidth, const LvChartThemeData().lineWidth);
      expect((seen.visibleStart, seen.visibleEnd), (0, 5));
      expect(
        chart,
        paints
          ..path(color: _palette[0], style: PaintingStyle.stroke)
          ..circle(x: chart.mapX(0), y: chart.mapY(5), color: _palette[1])
          ..circle(x: chart.mapX(1), y: chart.mapY(8))
          ..circle(x: chart.mapX(2), y: chart.mapY(6))
          ..circle(x: chart.mapX(3), y: chart.mapY(9))
          ..circle(x: chart.mapX(4), y: chart.mapY(7)),
      );
      expect(chart, paintsExactlyCountTimes(#drawPath, 1));
    });

    testWidgets('paints inside a clip to the plot, saved and restored', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            series: <LvCartesianSeries>[
              LvCustomSeries(
                data: _five,
                renderer: _Probe(
                  dots: false,
                  also: (Canvas canvas, LvSeriesPaintContext c) =>
                      canvas.translate(1000, 0),
                ),
              ),
              LvLineSeries(data: _five, color: _red),
            ],
          ),
        ),
      );
      final RenderLvCartesianChart chart = _render(tester);
      expect(
        chart,
        paints
          ..clipRect(rect: chart.plotRect)
          ..save()
          ..translate(x: 1000, y: 0)
          ..restore()
          ..path(color: _red),
      );
    });

    testWidgets('a renderer that leaves a save open is reported', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            series: <LvCartesianSeries>[
              LvCustomSeries(
                data: _five,
                renderer: _Probe(
                  dots: false,
                  also: (Canvas canvas, LvSeriesPaintContext c) =>
                      canvas.save(),
                ),
              ),
            ],
          ),
        ),
      );
      final Object? error = tester.takeException();
      expect(error, isA<FlutterError>());
      expect(
        '$error',
        contains('called canvas.save() 1 more time than canvas.restore()'),
      );
    });

    testWidgets('takes data in any order, all of it visible', (
      WidgetTester tester,
    ) async {
      Object? error;
      final _Probe probe = _Probe(
        also: (Canvas canvas, LvSeriesPaintContext c) {
          try {
            c.project();
          } on StateError catch (e) {
            error = e;
          }
        },
      );
      final LvXYColumns unsorted = _xy(
        <double>[3, 0, 4, 1],
        <double>[1, 2, 3, 4],
        sorted: false,
      );
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            series: <LvCartesianSeries>[
              LvCustomSeries(data: unsorted, renderer: probe),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect((probe.last.visibleStart, probe.last.visibleEnd), (0, 4));
      expect(error, isA<StateError>());
      expect(
        _render(tester),
        paints
          ..circle()
          ..circle()
          ..circle()
          ..circle(),
      );
    });

    testWidgets('a hidden series is not painted', (WidgetTester tester) async {
      final _Probe probe = _Probe();
      final LvChartController controller = LvChartController(
        hiddenSeries: <int>[0],
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            controller: controller,
            series: <LvCartesianSeries>[
              LvCustomSeries(data: _five, renderer: probe),
            ],
          ),
        ),
      );
      expect(probe.seen, isEmpty);
      controller.showAllSeries();
      await tester.pump();
      expect(probe.seen, hasLength(1));
    });

    testWidgets('screen readers hear a chart with its names', (
      WidgetTester tester,
    ) async {
      final LvCartesianChart chart = LvCartesianChart(
        series: <LvCartesianSeries>[
          LvCustomSeries(data: _five, renderer: const _Const(), name: 'Bands'),
        ],
      );
      expect(chart.describe(), 'Chart: Bands');
    });
  });

  group('a renderer on a built-in series', () {
    testWidgets('replaces its drawing', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            series: <LvCartesianSeries>[
              LvLineSeries(data: _five, renderer: _Probe(dots: false)),
            ],
          ),
        ),
      );
      expect(_render(tester), paintsExactlyCountTimes(#drawPath, 0));
    });

    testWidgets('can paint the default beneath its own drawing', (
      WidgetTester tester,
    ) async {
      final _Probe probe = _Probe(
        also: (Canvas canvas, LvSeriesPaintContext c) => c.paintDefault(canvas),
      );
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            series: <LvCartesianSeries>[
              LvAreaSeries(data: _five, color: _red, renderer: probe),
            ],
          ),
        ),
      );
      final RenderLvCartesianChart chart = _render(tester);
      expect(chart.yRange.$1, 0, reason: 'the area still fits its baseline');
      expect(
        chart,
        paints
          ..path(color: _red.withValues(alpha: 0.25), style: PaintingStyle.fill)
          ..path(color: _red, style: PaintingStyle.stroke)
          ..circle(x: chart.mapX(0), y: chart.mapY(5), color: _red),
      );
    });

    testWidgets('paintDefault draws nothing for a custom series', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            series: <LvCartesianSeries>[
              LvCustomSeries(
                data: _five,
                renderer: _Probe(
                  dots: false,
                  also: (Canvas canvas, LvSeriesPaintContext c) =>
                      c.paintDefault(canvas),
                ),
              ),
            ],
          ),
        ),
      );
      expect(_render(tester), isNot(paints..path()));
      expect(_render(tester), paintsExactlyCountTimes(#drawRawPoints, 0));
    });

    testWidgets('bars keep their padding, width and default', (
      WidgetTester tester,
    ) async {
      double? gap;
      final _Probe probe = _Probe(
        dots: false,
        also: (Canvas canvas, LvSeriesPaintContext c) {
          gap = c.smallestXGap;
          c.paintDefault(canvas);
        },
      );
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            series: <LvCartesianSeries>[
              LvBarSeries(data: _five, renderer: probe),
            ],
          ),
        ),
      );
      final RenderLvCartesianChart chart = _render(tester);
      expect(chart.xRange.$1, lessThanOrEqualTo(-0.5));
      expect(gap, closeTo(chart.mapX(1) - chart.mapX(0), 1e-9));
      expect(
        chart,
        paints..something((Symbol method, List<dynamic> args) {
          if (method != #drawRawPoints || args[0] != PointMode.lines) {
            return false;
          }
          final Paint paint = args[2] as Paint;
          return (args[1] as Float32List).length == 20 &&
              (paint.strokeWidth - 0.7 * gap!).abs() < 1e-3;
        }),
      );
    });
  });

  group('the paint context', () {
    testWidgets('follows zooming and panning', (WidgetTester tester) async {
      final LvXYColumns data = _many(1001);
      final _Probe probe = _Probe(dots: false);
      final LvChartController controller = LvChartController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            controller: controller,
            zoomBehavior: const LvZoomBehavior(),
            panBehavior: const LvPanBehavior(),
            series: <LvCartesianSeries>[
              LvLineSeries(data: data, renderer: probe),
            ],
          ),
        ),
      );
      expect(probe.last.visibleStart, 0);
      expect(probe.last.visibleEnd, 1001);

      controller.xRange = (200, 300);
      await tester.pump();
      RenderLvCartesianChart chart = _render(tester);
      _Seen seen = probe.last;
      expect(seen.xRange, (200.0, 300.0));
      expect(seen.window.xStart, 200);
      expect(seen.window.xEnd, 300);
      expect(seen.window.left, chart.plotRect.left);
      expect(seen.window.width, chart.plotRect.width);
      // One point beyond each edge.
      expect((seen.visibleStart, seen.visibleEnd), (199, 302));

      // A drag pans; the context follows the chart.
      await tester.dragFrom(
        chart.localToGlobal(chart.plotRect.center),
        const Offset(-100, 0),
      );
      await tester.pump();
      chart = _render(tester);
      seen = probe.last;
      final (double from, double to) = controller.xRange!;
      expect(from, greaterThan(200));
      expect(seen.xRange, (from, to));
      expect(seen.visibleStart, data.lowerBoundX(from) - 1);
      expect(seen.visibleEnd, data.lowerBoundX(to) + (to % 1 == 0 ? 2 : 1));
    });

    testWidgets('maps values onto the plot like the chart', (
      WidgetTester tester,
    ) async {
      final List<(double, double)> mapped = <(double, double)>[];
      final LvChartController controller = LvChartController(
        xRange: (1, 3),
        yRange: (6, 9),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            controller: controller,
            series: <LvCartesianSeries>[
              LvCustomSeries(
                data: _five,
                renderer: _Probe(
                  dots: false,
                  also: (Canvas canvas, LvSeriesPaintContext c) {
                    mapped
                      ..add((c.mapX(1), c.mapY(6)))
                      ..add((c.mapX(3), c.mapY(9)))
                      ..add((c.mapX(2.5), c.mapY(7.25)));
                  },
                ),
              ),
            ],
          ),
        ),
      );
      final RenderLvCartesianChart chart = _render(tester);
      final Rect plot = chart.plotRect;
      expect(mapped[0].$1, closeTo(plot.left, 1e-9));
      expect(mapped[0].$2, closeTo(plot.bottom, 1e-9));
      expect(mapped[1].$1, closeTo(plot.right, 1e-9));
      expect(mapped[1].$2, closeTo(plot.top, 1e-9));
      expect(mapped[2].$1, closeTo(chart.mapX(2.5), 1e-9));
      expect(mapped[2].$2, closeTo(chart.mapY(7.25), 1e-9));
    });

    testWidgets('projects with the built-in decimation, a few per column', (
      WidgetTester tester,
    ) async {
      final LvXYColumns data = _many(200000);
      late Float32List minMax;
      late Float32List lttb;
      late Float32List expected;
      late LvXYWindow window;
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            series: <LvCartesianSeries>[
              LvCustomSeries(
                data: data,
                renderer: _Probe(
                  dots: false,
                  also: (Canvas canvas, LvSeriesPaintContext c) {
                    window = c.window;
                    minMax = Float32List.fromList(c.project());
                    lttb = Float32List.fromList(
                      c.project(downsampling: LvDownsampling.lttb),
                    );
                    final Float32List out = Float32List(window.capacity);
                    final int n = data.project(window, out);
                    expected = Float32List.sublistView(out, 0, 2 * n);
                  },
                ),
              ),
            ],
          ),
        ),
      );
      final int columns = window.width.ceil();
      expect(minMax, expected);
      expect(minMax.length ~/ 2, lessThanOrEqualTo(4 * (columns + 2)));
      expect(minMax.length ~/ 2, greaterThan(columns));
      expect(lttb.length ~/ 2, lessThanOrEqualTo(columns + 2));
      expect(lttb.length ~/ 2, greaterThan(columns ~/ 2));
    });

    testWidgets('on log axes, maps through log10 and places zeros below', (
      WidgetTester tester,
    ) async {
      late Float32List points;
      late double mappedY;
      final _Probe probe = _Probe(
        dots: false,
        also: (Canvas canvas, LvSeriesPaintContext c) {
          points = Float32List.fromList(c.project());
          mappedY = c.mapY(10);
        },
      );
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            xAxis: const LvLogAxis(),
            yAxis: const LvLogAxis(),
            series: <LvCartesianSeries>[
              LvCustomSeries(
                data: _xy(
                  <double>[0, 1, 10, 100, 1000],
                  <double>[5, 1, 10, 0, 1000],
                ),
                renderer: probe,
              ),
            ],
          ),
        ),
      );
      final RenderLvCartesianChart chart = _render(tester);
      final _Seen seen = probe.last;
      expect(seen.logX && seen.logY, isTrue);
      expect(
        seen.window.yStart,
        closeTo(math.log(chart.yRange.$1) / math.ln10, 1e-9),
      );
      expect(mappedY, closeTo(chart.mapY(10), 1e-9));
      // x = 0 has no place on a log axis and is skipped.
      expect(seen.visibleStart, 1);
      // The point at y = 0 is drawn below the plot.
      expect(points.length, 8);
      expect(points[4], closeTo(chart.mapX(100), 1e-3));
      expect(points[5], greaterThan(chart.plotRect.bottom));
    });

    testWidgets('follows live data', (WidgetTester tester) async {
      final LvSeriesController live = LvSeriesController(capacity: 100);
      addTearDown(live.dispose);
      for (int i = 0; i < 10; i++) {
        live.append(i.toDouble(), i.toDouble());
      }
      final _Probe probe = _Probe(dots: false);
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            followBehavior: const LvFollowBehavior(span: 20),
            series: <LvCartesianSeries>[
              LvCustomSeries(data: live.data, renderer: probe),
            ],
          ),
        ),
      );
      expect(probe.last.length, 10);
      expect((probe.last.visibleStart, probe.last.visibleEnd), (0, 10));

      for (int i = 10; i < 60; i++) {
        live.append(i.toDouble(), i.toDouble());
      }
      await tester.pump();
      await tester.pump();
      _Seen seen = probe.last;
      expect(seen.length, 60);
      expect(seen.xRange, (39.0, 59.0));
      expect((seen.visibleStart, seen.visibleEnd), (38, 60));

      // Past the capacity, old points drop and indices move down.
      for (int i = 60; i < 160; i++) {
        live.append(i.toDouble(), i.toDouble());
      }
      await tester.pump();
      await tester.pump();
      seen = probe.last;
      expect(seen.length, 100);
      expect(seen.xRange, (139.0, 159.0));
      expect((seen.visibleStart, seen.visibleEnd), (78, 100));
    });
  });

  group('legend', () {
    RenderObject swatch(WidgetTester tester, String name) =>
        tester.renderObject(
          find.descendant(
            of: find.ancestor(
              of: find.text(name),
              matching: find.byType(LvLegendTile),
            ),
            matching: find.byType(CustomPaint),
          ),
        );

    testWidgets('shows the renderer\'s swatch, or the type\'s', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            legend: const LvLegend(),
            series: <LvCartesianSeries>[
              LvCustomSeries(
                data: _five,
                renderer: const _Const(4),
                name: 'own',
              ),
              LvCustomSeries(data: _five, renderer: _Probe(), name: 'plain'),
              LvLineSeries(data: _five, renderer: _Probe(), name: 'line'),
              LvBarSeries(data: _five, renderer: const _Const(5), name: 'bar'),
            ],
          ),
        ),
      );
      expect(
        swatch(tester, 'own'),
        paints..circle(radius: 4, color: _palette[0]),
      );
      expect(swatch(tester, 'plain'), paints..rect(color: _palette[1]));
      expect(swatch(tester, 'line'), paints..line(color: _palette[2]));
      expect(swatch(tester, 'bar'), paints..circle(radius: 5));
      expect(swatch(tester, 'bar'), isNot(paints..rect()));
    });
  });

  group('trackball and tooltip', () {
    testWidgets('find a custom series\' points where its data puts them', (
      WidgetTester tester,
    ) async {
      final LvCustomSeries series = LvCustomSeries(
        data: _five,
        renderer: const _Const(),
        name: 'Dots',
      );
      await tester.pumpWidget(
        _host(
          LvCartesianChart(
            trackballBehavior: const LvTrackballBehavior(),
            tooltipBehavior: const LvTooltipBehavior(),
            series: <LvCartesianSeries>[series],
          ),
        ),
      );
      final RenderLvCartesianChart chart = _render(tester);
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(
        chart.localToGlobal(Offset(chart.mapX(2.2), chart.plotRect.center.dy)),
      );
      await tester.pump();
      final LvHitPoint point = chart.hit!.value!.points.single;
      expect(point.series, series);
      expect(point.index, 2);
      expect(point.position, Offset(chart.mapX(2), chart.mapY(6)));
      expect(find.text('Dots: 6'), findsOneWidget);

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      await tester.tapAt(
        chart.localToGlobal(Offset(chart.mapX(3), chart.mapY(9))),
      );
      await tester.pump();
      expect(chart.hit!.value!.lineX, isNull);
      expect(chart.hit!.value!.points.single.index, 3);
    });
  });

  group('equality', () {
    test('series with equal renderers are equal', () {
      expect(
        LvCustomSeries(data: _five, renderer: const _Const()),
        LvCustomSeries(data: _five, renderer: const _Const()),
      );
      expect(
        LvCustomSeries(data: _five, renderer: const _Const()).hashCode,
        LvCustomSeries(data: _five, renderer: const _Const()).hashCode,
      );
      expect(
        LvLineSeries(data: _five, renderer: const _Const(2)),
        LvLineSeries(data: _five, renderer: const _Const(2)),
      );
      expect(
        LvCustomSeries(data: _five, renderer: const _Const()),
        isNot(LvCustomSeries(data: _five, renderer: const _Const(4))),
      );
      expect(
        LvLineSeries(data: _five, renderer: const _Const()),
        isNot(LvLineSeries(data: _five)),
      );
      // A renderer without == compares by identity.
      final _Probe probe = _Probe();
      expect(
        LvCustomSeries(data: _five, renderer: probe),
        LvCustomSeries(data: _five, renderer: probe),
      );
      expect(
        LvCustomSeries(data: _five, renderer: _Probe()),
        isNot(LvCustomSeries(data: _five, renderer: _Probe())),
      );
      expect(
        LvCustomSeries(data: _five, renderer: const _Const()),
        isNot(LvLineSeries(data: _five, renderer: const _Const())),
      );
    });

    testWidgets('rebuilding with an equal series paints nothing again', (
      WidgetTester tester,
    ) async {
      Widget build(double radius) => _host(
        LvCartesianChart(
          series: <LvCartesianSeries>[
            LvCustomSeries(data: _five, renderer: _Const(radius)),
          ],
        ),
      );
      _paints = 0;
      await tester.pumpWidget(build(3));
      expect(_paints, 1);
      await tester.pumpWidget(build(3));
      expect(_paints, 1);
      await tester.pumpWidget(build(4));
      expect(_paints, 2);
    });
  });
}
