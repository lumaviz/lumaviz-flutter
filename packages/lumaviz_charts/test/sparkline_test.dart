import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

const Color _red = Color(0xFFE53935);
const Color _green = Color(0xFF43A047);
const Color _blue = Color(0xFF1E88E5);

final Color _palette0 = const LvChartThemeData().seriesColor(0);

/// y = 5, 8, 6, 9, 7 at x = 0 to 4.
final Float64List _five = Float64List.fromList(<double>[5, 8, 6, 9, 7]);

Widget _host(
  Widget child, {
  double? width = 100,
  double? height = 24,
  TextDirection direction = TextDirection.ltr,
}) => Directionality(
  textDirection: direction,
  child: Center(
    child: SizedBox(width: width, height: height, child: child),
  ),
);

RenderLvSparkline _render(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderLvSparkline>().single;

/// The segments and paint of the sparkline's bars.
(Float32List, Paint) _bars(RenderLvSparkline sparkline) {
  late Float32List segments;
  late Paint paint;
  expect(
    sparkline,
    paints..something((Symbol method, List<dynamic> args) {
      if (method != #drawRawPoints || args[0] != PointMode.lines) return false;
      segments = args[1] as Float32List;
      paint = args[2] as Paint;
      return true;
    }),
  );
  return (segments, paint);
}

/// The path of the sparkline's line.
Path _linePath(RenderLvSparkline sparkline) {
  late Path path;
  expect(
    sparkline,
    paints..something((Symbol method, List<dynamic> args) {
      if (method != #drawPath) return false;
      final Paint paint = args[1] as Paint;
      if (paint.style != PaintingStyle.stroke) return false;
      path = args[0] as Path;
      return true;
    }),
  );
  return path;
}

Float64List _million() {
  const int n = 1000000;
  final Float64List ys = Float64List(n);
  for (int i = 0; i < n; i++) {
    ys[i] = math.sin(i / 5000) + (i % 7) / 10;
  }
  return ys;
}

void main() {
  group('line', () {
    testWidgets('strokes the values in the theme colour and width', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(LvSparkline.values(_five)));
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.size, const Size(100, 24));
      expect(sparkline.resolvedXRange, (0.0, 4.0));
      expect(sparkline.resolvedYRange, (5.0, 9.0));
      // Room for half the 2-pixel line all round.
      expect(sparkline.plotRect, const Rect.fromLTRB(1, 1, 99, 23));
      expect(sparkline.mapX(0), 1);
      expect(sparkline.mapX(4), 99);
      expect(sparkline.mapY(5), 23);
      expect(sparkline.mapY(9), 1);
      expect(
        sparkline,
        paints
          ..clipRect(rect: const Rect.fromLTWH(0, 0, 100, 24))
          ..path(color: _palette0, strokeWidth: 2, style: PaintingStyle.stroke),
      );
      final Rect bounds = _linePath(sparkline).getBounds();
      expect(bounds.left, closeTo(1, 1e-3));
      expect(bounds.right, closeTo(99, 1e-3));
      expect(bounds.top, closeTo(1, 1e-3));
      expect(bounds.bottom, closeTo(23, 1e-3));
    });

    testWidgets('takes a colour and line width', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(LvSparkline.values(_five, color: _red, lineWidth: 4)),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.plotRect, const Rect.fromLTRB(2, 2, 98, 22));
      expect(
        sparkline,
        paints..path(color: _red, strokeWidth: 4, style: PaintingStyle.stroke),
      );
    });

    testWidgets('reads x from LvXYData', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          LvSparkline(
            data: LvXYColumns(
              x: Float64List.fromList(<double>[10, 20, 40]),
              y: Float64List.fromList(<double>[1, 3, 2]),
            ),
          ),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedXRange, (10.0, 40.0));
      expect(sparkline.resolvedYRange, (1.0, 3.0));
      expect(sparkline, paints..path(style: PaintingStyle.stroke));
    });

    testWidgets('reads values from any list of doubles', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(LvSparkline.values(<double>[3, 1, 2])));
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedXRange, (0.0, 2.0));
      expect(sparkline.resolvedYRange, (1.0, 3.0));
      expect(sparkline, paints..path(style: PaintingStyle.stroke));
    });

    testWidgets('a line ignores the baseline', (WidgetTester tester) async {
      await tester.pumpWidget(_host(LvSparkline.values(_five, baseline: -20)));
      expect(_render(tester).resolvedYRange, (5.0, 9.0));
    });

    testWidgets('draws a single point as a dot', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(LvSparkline.values(<double>[3], color: _red)),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedXRange, (-0.5, 0.5));
      expect(sparkline.resolvedYRange, (2.0, 4.0));
      expect(sparkline, paints..circle(x: 50, y: 12, radius: 2, color: _red));
      expect(sparkline, isNot(paints..path()));
    });

    testWidgets('centres flat data', (WidgetTester tester) async {
      await tester.pumpWidget(_host(LvSparkline.values(<double>[4, 4, 4])));
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedYRange, (3.0, 5.0));
      expect(sparkline.mapY(4), 12);
    });

    testWidgets('a zero line width draws no line', (WidgetTester tester) async {
      await tester.pumpWidget(_host(LvSparkline.values(_five, lineWidth: 0)));
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.plotRect, const Rect.fromLTWH(0, 0, 100, 24));
      expect(sparkline, isNot(paints..path()));
    });
  });

  group('area', () {
    testWidgets('fills down to the baseline, then strokes the line', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(_five, kind: LvSparklineKind.area, color: _red),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedYRange, (0.0, 9.0), reason: 'includes 0');
      expect(
        sparkline,
        paints
          ..path(
            color: _red.withValues(alpha: 0.25),
            style: PaintingStyle.fill,
            includes: <Offset>[Offset(sparkline.mapX(2), 20)],
            excludes: <Offset>[Offset(sparkline.mapX(2), 3)],
          )
          ..path(color: _red, style: PaintingStyle.stroke),
      );
    });

    testWidgets('with no baseline, fills to the bottom edge', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(
            _five,
            kind: LvSparklineKind.area,
            baseline: null,
            fillColor: _green,
            lineWidth: 0,
          ),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedYRange, (5.0, 9.0));
      late Path fill;
      expect(
        sparkline,
        paints..something((Symbol method, List<dynamic> args) {
          if (method != #drawPath) return false;
          fill = args[0] as Path;
          return (args[1] as Paint).color.toARGB32() == _green.toARGB32();
        }),
      );
      expect(fill.getBounds().bottom, closeTo(24, 1e-3));
      expect(sparkline, isNot(paints..path(style: PaintingStyle.stroke)));
    });

    testWidgets('a single point is a dot, with no fill', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(LvSparkline.values(<double>[3], kind: LvSparklineKind.area)),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline, paints..circle(radius: 2));
      expect(sparkline, isNot(paints..path()));
    });
  });

  group('bar', () {
    testWidgets('draws a bar from zero to each value', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(_five, kind: LvSparklineKind.bar, color: _red),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.plotRect, const Rect.fromLTWH(0, 0, 100, 24));
      expect(sparkline.resolvedXRange, (-0.5, 4.5), reason: 'half a gap');
      expect(sparkline.resolvedYRange, (0.0, 9.0));
      final (Float32List bars, Paint paint) = _bars(sparkline);
      expect(bars.length ~/ 4, 5);
      // The bar at x = 3 runs from y = 0 up to y = 9.
      expect(bars[12], closeTo(70, 1e-3));
      expect(bars[13], closeTo(0, 1e-3));
      expect(bars[15], closeTo(24, 1e-3));
      // 0.7 of the 20-pixel gap.
      expect(paint.strokeWidth, closeTo(14, 1e-3));
      expect(paint.strokeCap, StrokeCap.butt);
      expect(paint.color.toARGB32(), _red.toARGB32());
    });

    testWidgets('bars below the baseline point down', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(
            <double>[2, -2],
            kind: LvSparklineKind.bar,
            baseline: 0,
          ),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      final (Float32List bars, Paint _) = _bars(sparkline);
      expect(bars[1], closeTo(0, 1e-3));
      expect(bars[3], closeTo(12, 1e-3));
      expect(bars[5], closeTo(12, 1e-3));
      expect(bars[7], closeTo(24, 1e-3));
    });

    testWidgets('with no baseline, bars grow from the bottom edge', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(_five, kind: LvSparklineKind.bar, baseline: null),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedYRange, (5.0, 9.0));
      final (Float32List bars, Paint _) = _bars(sparkline);
      expect(bars[3], closeTo(24, 1e-3));
    });

    testWidgets('finds the bar width from the smallest x gap', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvSparkline(
            kind: LvSparklineKind.bar,
            data: LvXYColumns(
              x: Float64List.fromList(<double>[0, 1, 3]),
              y: Float64List.fromList(<double>[1, 2, 3]),
            ),
          ),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedXRange, (-0.5, 3.5));
      // 0.7 of a 1-unit gap, at 25 pixels a unit.
      expect(_bars(sparkline).$2.strokeWidth, closeTo(17.5, 1e-3));
    });

    testWidgets('a single bar takes a unit gap', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          LvSparkline(
            kind: LvSparklineKind.bar,
            data: LvXYColumns(
              x: Float64List.fromList(<double>[7]),
              y: Float64List.fromList(<double>[2]),
            ),
          ),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedXRange, (6.5, 7.5));
      expect(_bars(sparkline).$1.length, 4);
    });
  });

  group('large data', () {
    testWidgets('a million bars draw as one bar per pixel column', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(_million(), kind: LvSparklineKind.bar),
          width: 200,
          height: 40,
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedXRange, (-0.5, 999999.5));
      final (Float32List bars, Paint paint) = _bars(sparkline);
      expect(bars.length ~/ 4, inInclusiveRange(200, 202));
      expect(paint.strokeWidth, 1);
    });

    testWidgets('a million points draw as one decimated line', (
      WidgetTester tester,
    ) async {
      final Float64List ys = _million();
      final Float64List xs = Float64List(ys.length);
      for (int i = 0; i < xs.length; i++) {
        xs[i] = i.toDouble();
      }
      await tester.pumpWidget(
        _host(
          LvSparkline(
            data: LvXYColumns(x: xs, y: ys),
          ),
          width: 200,
          height: 40,
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedXRange, (0.0, 999999.0));
      final Rect bounds = _linePath(sparkline).getBounds();
      final Rect plot = sparkline.plotRect.inflate(1e-3);
      expect(plot.contains(bounds.topLeft), isTrue);
      expect(plot.contains(bounds.bottomRight), isTrue);
    });

    testWidgets('a million values fill an area', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(_million(), kind: LvSparklineKind.area),
          width: 200,
          height: 40,
        ),
      );
      expect(
        _render(tester),
        paints
          ..path(style: PaintingStyle.fill)
          ..path(style: PaintingStyle.stroke),
      );
    });
  });

  group('markers', () {
    testWidgets('mark the first, last, low and high points', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(
            _five,
            color: _red,
            markers: const LvSparklineMarkers(
              first: true,
              last: true,
              low: true,
              high: true,
              size: 6,
              lowColor: _blue,
              highColor: _green,
            ),
          ),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      // Room for half a marker all round.
      expect(sparkline.plotRect, const Rect.fromLTRB(3, 3, 97, 21));
      expect(
        sparkline,
        paints
          ..path(color: _red)
          ..circle(x: 3, y: 21, radius: 3, color: _red)
          ..circle(x: 97, y: 12, radius: 3, color: _red)
          ..circle(x: 3, y: 21, radius: 3, color: _blue)
          ..circle(x: 73.5, y: 3, radius: 3, color: _green),
      );
    });

    testWidgets('take one colour for all', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(
            _five,
            markers: const LvSparklineMarkers(high: true, color: _blue),
          ),
        ),
      );
      expect(_render(tester), paints..circle(color: _blue, radius: 2.5));
    });

    testWidgets('of equal highs, mark the first', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(<double>[
            1,
            9,
            9,
          ], markers: const LvSparklineMarkers(high: true)),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline, paints..circle(x: sparkline.mapX(1)));
    });

    testWidgets('none show when all are off', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(LvSparkline.values(_five, markers: const LvSparklineMarkers())),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.plotRect, const Rect.fromLTRB(1, 1, 99, 23));
      expect(sparkline, isNot(paints..circle()));
    });

    testWidgets('recolour the marked bars', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(
            _five,
            kind: LvSparklineKind.bar,
            markers: const LvSparklineMarkers(high: true, highColor: _green),
          ),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      final double x = sparkline.mapX(3);
      expect(x, closeTo(70, 1e-9));
      expect(
        sparkline,
        paints..line(
          p1: Offset(x, 24),
          p2: Offset(x, 0),
          color: _green,
          strokeWidth: 14,
        ),
      );
    });

    testWidgets('skip a point that is not a number', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(
            <double>[double.nan, 2, 3],
            kind: LvSparklineKind.bar,
            markers: const LvSparklineMarkers(
              first: true,
              last: true,
              color: _blue,
            ),
          ),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedYRange, (0.0, 3.0));
      expect(sparkline, paints..line(color: _blue));
      expect(
        sparkline,
        isNot(
          paints
            ..line()
            ..line(),
        ),
      );
    });
  });

  group('reference line', () {
    testWidgets('draws at a value, which the range includes', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(
            _five,
            referenceLine: const LvSparklineReferenceLine(13),
          ),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedYRange, (5.0, 13.0));
      expect(
        sparkline,
        paints
          ..line(
            p1: const Offset(0, 1),
            p2: const Offset(100, 1),
            color: const LvChartThemeData().axisLineColor,
            strokeWidth: 1,
          )
          ..path(style: PaintingStyle.stroke),
      );
    });

    testWidgets('draws at the average', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(
            _five,
            referenceLine: const LvSparklineReferenceLine.average(
              color: _red,
              width: 2,
            ),
          ),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedYRange, (5.0, 9.0));
      final double y = sparkline.mapY(7);
      expect(
        sparkline,
        paints..line(
          p1: Offset(0, y),
          p2: Offset(100, y),
          color: _red,
          strokeWidth: 2,
        ),
      );
    });

    testWidgets('a value that is not finite draws nothing', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(
            _five,
            referenceLine: const LvSparklineReferenceLine(double.infinity),
          ),
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedYRange, (5.0, 9.0));
      expect(sparkline, isNot(paints..line()));
    });
  });

  testWidgets('a fixed y range overrides the data, and clips', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvSparkline.values(
          _five,
          kind: LvSparklineKind.bar,
          yRange: (6, 8),
          baseline: 0,
          referenceLine: const LvSparklineReferenceLine(20),
        ),
      ),
    );
    final RenderLvSparkline sparkline = _render(tester);
    expect(sparkline.resolvedYRange, (6.0, 8.0));
    final (Float32List bars, Paint _) = _bars(sparkline);
    // The bar at x = 3 runs from y = 9, above the top edge, down to the
    // baseline, far below, which is drawn just past the bottom edge.
    expect(bars[13], closeTo(-12, 1e-3));
    expect(bars[15], closeTo(25, 1e-3));
    expect(
      sparkline,
      paints..clipRect(rect: const Rect.fromLTWH(0, 0, 100, 24)),
    );
  });

  testWidgets('an empty fixed range is widened', (WidgetTester tester) async {
    await tester.pumpWidget(_host(LvSparkline.values(_five, yRange: (3, 3))));
    expect(_render(tester).resolvedYRange, (2.0, 4.0));
  });

  group('size', () {
    testWidgets('fills tight constraints, however small', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(
            _five,
            markers: const LvSparklineMarkers(last: true, size: 8),
          ),
          width: 12,
          height: 4,
        ),
      );
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.size, const Size(12, 4));
      // The room for markers shrinks to a quarter of the short side.
      expect(sparkline.plotRect, const Rect.fromLTRB(1, 1, 11, 3));
      expect(
        sparkline,
        paints
          ..path()
          ..circle(x: 11, y: 2, radius: 4),
      );
    });

    testWidgets('paints nothing at zero size', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(LvSparkline.values(_five), width: 0, height: 0),
      );
      expect(_render(tester), paintsNothing);
    });

    testWidgets('takes its default size when unconstrained', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: UnconstrainedBox(child: LvSparkline.values(_five)),
        ),
      );
      expect(_render(tester).size, RenderLvSparkline.defaultSize);
      expect(RenderLvSparkline.defaultSize, const Size(100, 24));
    });

    testWidgets('takes the default height in a column', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[LvSparkline.values(_five)],
          ),
          width: 300,
          height: null,
        ),
      );
      expect(_render(tester).size, const Size(300, 24));
    });

    testWidgets('reports its default size as intrinsic and dry sizes', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(LvSparkline.values(_five)));
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.getMaxIntrinsicWidth(10), 100);
      expect(sparkline.getMaxIntrinsicHeight(10), 24);
      expect(sparkline.getMinIntrinsicWidth(10), 0);
      expect(
        sparkline.getDryLayout(const BoxConstraints()),
        const Size(100, 24),
      );
      expect(
        sparkline.getDryLayout(const BoxConstraints(maxWidth: 50)),
        const Size(50, 24),
      );
    });
  });

  group('semantics', () {
    testWidgets('summarises the values by default, as an image', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(LvSparkline.values(_five)));
      const String label = 'Sparkline, 5 points, low 5, high 9, last 7';
      expect(_render(tester).describe(), label);
      expect(find.bySemanticsLabel(label), findsOneWidget);
      final SemanticsData data = tester
          .getSemantics(find.byType(LvSparkline))
          .getSemanticsData();
      expect(data.label, label);
      expect(data.flagsCollection.isImage, isTrue);
      expect(data.textDirection, TextDirection.ltr);
      handle.dispose();
    });

    testWidgets('takes a label, and its text direction', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          LvSparkline.values(_five, semanticLabel: 'Sales, rising'),
          direction: TextDirection.rtl,
        ),
      );
      final SemanticsData data = tester
          .getSemantics(find.byType(LvSparkline))
          .getSemanticsData();
      expect(data.label, 'Sales, rising');
      expect(data.textDirection, TextDirection.rtl);
      handle.dispose();
    });

    testWidgets('an empty label hides it', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(LvSparkline.values(_five, semanticLabel: '')),
      );
      expect(find.bySemanticsLabel(RegExp('Sparkline')), findsNothing);
      handle.dispose();
    });

    testWidgets('formats values with the given formatter', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LvSparkline.values(
            _five,
            formatter: const LvNumberFormatter(decimals: 1, suffix: ' %'),
          ),
        ),
      );
      expect(
        _render(tester).describe(),
        'Sparkline, 5 points, low 5.0 %, high 9.0 %, last 7.0 %',
      );
    });

    testWidgets('shows as many decimals as the range needs', (
      WidgetTester tester,
    ) async {
      Future<String> describe(List<double> values) async {
        await tester.pumpWidget(_host(LvSparkline.values(values)));
        return _render(tester).describe();
      }

      expect(
        await describe(<double>[0.12, 0.5, 0.31]),
        'Sparkline, 3 points, low 0.1, high 0.5, last 0.3',
      );
      expect(
        await describe(<double>[0.004, 0.004]),
        'Sparkline, 2 points, low 0.004, high 0.004, last 0.004',
      );
      expect(await describe(<double>[41]), 'Sparkline, 1 point: 41');
      expect(await describe(<double>[]), 'Sparkline, no data');
      expect(
        await describe(<double>[double.nan, double.nan]),
        'Sparkline, 2 points',
      );
      expect(await describe(<double>[double.nan]), 'Sparkline, 1 point');
    });
  });

  group('no values', () {
    testWidgets('empty data paints nothing', (WidgetTester tester) async {
      await tester.pumpWidget(_host(LvSparkline.values(Float64List(0))));
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedXRange, isNull);
      expect(sparkline.resolvedYRange, isNull);
      expect(sparkline, paintsNothing);
    });

    testWidgets('values that are not numbers paint nothing', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(LvSparkline.values(<double>[double.nan, double.nan])),
      );
      expect(_render(tester), paintsNothing);
    });
  });

  group('caching', () {
    testWidgets('reads every point once per data object', (
      WidgetTester tester,
    ) async {
      int reads = 0;
      LvXYIndexed counted() => LvXYIndexed(
        length: 1000,
        x: (int i) => i.toDouble(),
        y: (int i) {
          reads++;
          return (i % 10).toDouble();
        },
      );
      final LvXYIndexed data = counted();
      Widget sparkline({Color? color, LvXYData? points}) =>
          _host(LvSparkline(data: points ?? data, color: color), width: 200);

      // A full read for the summary (plus the first and last y), then one
      // for the projection.
      await tester.pumpWidget(sparkline());
      expect(reads, 2002);

      // The same data again: nothing to do.
      reads = 0;
      await tester.pumpWidget(sparkline());
      expect(reads, 0);

      // A new colour repaints, reading only for the projection.
      await tester.pumpWidget(sparkline(color: _red));
      expect(reads, 1000);

      // New data is read in full again.
      reads = 0;
      await tester.pumpWidget(sparkline(color: _red, points: counted()));
      expect(reads, 2002);
    });

    testWidgets('notices a list of values that grew in place', (
      WidgetTester tester,
    ) async {
      final List<double> values = <double>[1, 2, 3];
      await tester.pumpWidget(_host(LvSparkline.values(values)));
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedXRange, (0.0, 2.0));

      // The next look at the points, here a paint, finds the new length.
      values.add(4);
      expect(sparkline, paints..path());
      expect(sparkline.resolvedXRange, (0.0, 3.0));
      expect(sparkline.resolvedYRange, (1.0, 4.0));
    });

    testWidgets('switches between data and values', (
      WidgetTester tester,
    ) async {
      final LvXYColumns columns = LvXYColumns(
        x: Float64List.fromList(<double>[10, 20]),
        y: Float64List.fromList(<double>[1, 2]),
      );
      await tester.pumpWidget(_host(LvSparkline(data: columns)));
      final RenderLvSparkline sparkline = _render(tester);
      expect(sparkline.resolvedXRange, (10.0, 20.0));
      expect(sparkline.data, same(columns));
      expect(sparkline.values, isNull);

      await tester.pumpWidget(_host(LvSparkline.values(_five)));
      expect(sparkline.resolvedXRange, (0.0, 4.0));
      expect(sparkline.data, isNull);
      expect(sparkline.values, same(_five));

      await tester.pumpWidget(_host(LvSparkline(data: columns)));
      expect(sparkline.resolvedXRange, (10.0, 20.0));
    });
  });

  testWidgets('updates every option in place', (WidgetTester tester) async {
    const LvSparklineMarkers markers = LvSparklineMarkers(last: true);
    const LvSparklineReferenceLine reference = LvSparklineReferenceLine(0);
    const LvNumberFormatter formatter = LvNumberFormatter(decimals: 2);
    await tester.pumpWidget(
      LvTheme(
        data: LvThemeData.fallback,
        child: _host(LvSparkline.values(_five)),
      ),
    );
    final RenderLvSparkline sparkline = _render(tester);

    Widget changed() => LvTheme(
      data: const LvThemeData(
        chart: LvChartThemeData(palette: <Color>[_green]),
      ),
      child: _host(
        LvSparkline.values(
          _five,
          kind: LvSparklineKind.area,
          color: _red,
          fillColor: _blue,
          lineWidth: 3,
          baseline: 1,
          yRange: (0, 10),
          markers: markers,
          referenceLine: reference,
          semanticLabel: 'Sales',
          formatter: formatter,
        ),
        direction: TextDirection.rtl,
      ),
    );

    await tester.pumpWidget(changed());
    expect(_render(tester), same(sparkline));
    expect(sparkline.kind, LvSparklineKind.area);
    expect(sparkline.theme.palette, <Color>[_green]);
    expect(sparkline.color, _red);
    expect(sparkline.fillColor, _blue);
    expect(sparkline.lineWidth, 3);
    expect(sparkline.baseline, 1);
    expect(sparkline.yRange, (0.0, 10.0));
    expect(sparkline.markers, markers);
    expect(sparkline.referenceLine, reference);
    expect(sparkline.semanticLabel, 'Sales');
    expect(sparkline.formatter, formatter);
    expect(sparkline.textDirection, TextDirection.rtl);
    expect(
      sparkline,
      paints
        ..line(p1: const Offset(0, 21.5), p2: const Offset(100, 21.5))
        ..path(color: _blue)
        ..path(color: _red, strokeWidth: 3),
    );

    // The same options again change nothing.
    await tester.pumpWidget(changed());
    expect(sparkline.color, _red);
  });

  testWidgets('follows the theme', (WidgetTester tester) async {
    await tester.pumpWidget(
      LvTheme(
        data: const LvThemeData(
          chart: LvChartThemeData(palette: <Color>[_green], lineWidth: 1),
        ),
        child: _host(LvSparkline.values(_five)),
      ),
    );
    expect(
      _render(tester),
      paints..path(color: _green, strokeWidth: 1, style: PaintingStyle.stroke),
    );
  });

  testWidgets('a gesture detector around it gets taps', (
    WidgetTester tester,
  ) async {
    int taps = 0;
    await tester.pumpWidget(
      _host(
        GestureDetector(onTap: () => taps++, child: LvSparkline.values(_five)),
      ),
    );
    await tester.tap(find.byType(LvSparkline));
    expect(taps, 1);
  });

  testWidgets('refuses data not sorted by x', (WidgetTester tester) async {
    final LvXYColumns unsorted = LvXYColumns(
      x: Float64List.fromList(<double>[2, 1]),
      y: Float64List.fromList(<double>[1, 2]),
      sortedByX: false,
    );
    await tester.pumpWidget(_host(LvSparkline(data: unsorted)));
    expect(
      tester.takeException(),
      isA<FlutterError>().having(
        (FlutterError e) => e.message,
        'message',
        contains('sorted by x'),
      ),
    );
  });

  test('setPoints refuses unsorted data', () {
    final RenderLvSparkline sparkline = RenderLvSparkline(
      values: _five,
      kind: LvSparklineKind.line,
      theme: const LvChartThemeData(),
    );
    expect(
      () => sparkline.setPoints(
        data: LvXYColumns(
          x: Float64List.fromList(<double>[2, 1]),
          y: Float64List.fromList(<double>[1, 2]),
          sortedByX: false,
        ),
      ),
      throwsA(isA<FlutterError>()),
    );
  });

  test('checks its arguments', () {
    expect(
      () => LvSparkline.values(_five, lineWidth: -1),
      throwsAssertionError,
    );
    expect(
      () => LvSparkline(
        data: LvXYIndexed(length: 1, x: (int i) => 0, y: (int i) => 0),
        lineWidth: -1,
      ),
      throwsAssertionError,
    );
    expect(() => LvSparklineMarkers(size: 0), throwsAssertionError);
    expect(() => LvSparklineReferenceLine(1, width: 0), throwsAssertionError);
    expect(
      () => LvSparklineReferenceLine.average(width: 0),
      throwsAssertionError,
    );
    expect(
      () => RenderLvSparkline(
        kind: LvSparklineKind.line,
        theme: const LvChartThemeData(),
      ),
      throwsAssertionError,
    );
    final RenderLvSparkline sparkline = RenderLvSparkline(
      values: _five,
      kind: LvSparklineKind.line,
      theme: const LvChartThemeData(),
    );
    expect(
      () => sparkline.setPoints(data: null, values: null),
      throwsAssertionError,
    );
  });

  group('value equality', () {
    test('markers', () {
      const LvSparklineMarkers a = LvSparklineMarkers(
        first: true,
        last: true,
        high: true,
        low: true,
        size: 6,
        color: _red,
        highColor: _green,
        lowColor: _blue,
      );
      // Not const, so the objects are distinct.
      final LvSparklineMarkers b = LvSparklineMarkers(
        first: a.first,
        last: a.last,
        high: a.high,
        low: a.low,
        size: a.size,
        color: a.color,
        highColor: a.highColor,
        lowColor: a.lowColor,
      );
      expect(b, a);
      expect(b.hashCode, a.hashCode);
      expect(a.any, isTrue);
      expect(const LvSparklineMarkers().any, isFalse);
      for (final LvSparklineMarkers other in <LvSparklineMarkers>[
        const LvSparklineMarkers(last: true, high: true, low: true, size: 6),
        const LvSparklineMarkers(first: true, high: true, low: true, size: 6),
        const LvSparklineMarkers(first: true, last: true, low: true, size: 6),
        const LvSparklineMarkers(first: true, last: true, high: true, size: 6),
        const LvSparklineMarkers(
          first: true,
          last: true,
          high: true,
          low: true,
        ),
      ]) {
        expect(
          other,
          isNot(
            const LvSparklineMarkers(
              first: true,
              last: true,
              high: true,
              low: true,
              size: 6,
            ),
          ),
        );
      }
      expect(
        const LvSparklineMarkers(high: true, color: _red),
        isNot(const LvSparklineMarkers(high: true)),
      );
      expect(
        const LvSparklineMarkers(high: true, highColor: _red),
        isNot(const LvSparklineMarkers(high: true)),
      );
      expect(
        const LvSparklineMarkers(high: true, lowColor: _red),
        isNot(const LvSparklineMarkers(high: true)),
      );
      expect(a, isNot(Object()));
    });

    test('reference lines', () {
      final LvSparklineReferenceLine a = LvSparklineReferenceLine(
        3,
        color: _red,
        width: 2,
      );
      final LvSparklineReferenceLine b = LvSparklineReferenceLine(
        3,
        color: _red,
        width: 2,
      );
      expect(b, a);
      expect(b.hashCode, a.hashCode);
      expect(
        a,
        isNot(const LvSparklineReferenceLine(4, color: _red, width: 2)),
      );
      expect(a, isNot(const LvSparklineReferenceLine(3, width: 2)));
      expect(a, isNot(const LvSparklineReferenceLine(3, color: _red)));
      expect(
        const LvSparklineReferenceLine.average(),
        LvSparklineReferenceLine.average(),
      );
      expect(const LvSparklineReferenceLine.average().value, isNull);
      expect(
        const LvSparklineReferenceLine.average(),
        isNot(const LvSparklineReferenceLine(0)),
      );
      expect(a, isNot(Object()));
    });
  });

  testWidgets('follows an LvSeriesController as points arrive', (
    WidgetTester tester,
  ) async {
    final LvSeriesController live = LvSeriesController(capacity: 4);
    live.appendAll(<double>[0, 1], <double>[5, 7]);
    await tester.pump();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 100,
            height: 24,
            child: LvSparkline(data: live.data),
          ),
        ),
      ),
    );
    final RenderLvSparkline sparkline = tester.renderObject(
      find.byType(LvSparkline),
    );
    expect(sparkline.resolvedYRange, (5.0, 7.0));
    expect(sparkline.describe(), contains('2 points'));

    live.appendAll(<double>[2, 3, 4], <double>[1, 9, 3]);
    await tester.pump();
    await tester.pump();
    expect(sparkline.describe(), contains('4 points'));
    expect(sparkline.resolvedYRange, (1.0, 9.0));
    expect(sparkline.resolvedXRange, (1.0, 4.0));

    // Detached, it stops listening; a new data object moves the listener.
    final LvSeriesController other = LvSeriesController(capacity: 2);
    other.append(0, 2);
    await tester.pump();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 100,
            height: 24,
            child: LvSparkline(data: other.data),
          ),
        ),
      ),
    );
    live.append(5, 100);
    await tester.pump();
    await tester.pump();
    expect(sparkline.describe(), startsWith('Sparkline, 1 point: 2'));
    await tester.pumpWidget(const SizedBox());
    other.append(1, 3);
    await tester.pump();
    live.dispose();
    other.dispose();
  });
}
