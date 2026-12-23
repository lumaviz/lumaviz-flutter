import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import '../data.dart';
import '../widgets.dart';

/// Series drawn by renderers of the app's own: a gradient line over a
/// million points, a lollipop chart, and a built-in area with a label on
/// its last point.
class RendererDemo extends StatelessWidget {
  const RendererDemo({super.key});

  static final LvXYColumns _million = randomWalk(1000000, step: 0.8);
  static final LvXYColumns _monthly = randomWalk(24, seed: 6, step: 18);
  static final LvXYColumns _visits = randomWalk(200, seed: 8, step: 5);

  @override
  Widget build(BuildContext context) => PanelGrid(
    height: 340,
    children: <Widget>[
      DemoPanel(
        title: 'A gradient line over 1,000,000 points',
        caption:
            'The renderer draws the points the chart already reduced to at '
            'most four per pixel column, so zooming stays fast.',
        child: LvCartesianChart(
          semanticLabel: 'Random walk drawn with a gradient',
          zoomBehavior: const LvZoomBehavior(),
          panBehavior: const LvPanBehavior(),
          series: <LvCartesianSeries>[
            LvLineSeries(
              name: 'Walk',
              data: _million,
              renderer: const GradientLineRenderer(),
            ),
          ],
        ),
      ),
      DemoPanel(
        title: 'A chart type of your own',
        caption: 'LvCustomSeries with a lollipop renderer: a stem and a dot.',
        child: LvCartesianChart(
          semanticLabel: 'Monthly orders as lollipops',
          legend: const LvLegend(),
          tooltipBehavior: const LvTooltipBehavior(),
          series: <LvCartesianSeries>[
            LvCustomSeries(
              name: 'Orders',
              data: _monthly,
              renderer: const LollipopRenderer(),
            ),
          ],
        ),
      ),
      DemoPanel(
        title: 'Decorating a built-in series',
        caption: 'The area draws as usual, then the renderer labels its end.',
        child: LvCartesianChart(
          semanticLabel: 'Visits with the latest value labelled',
          series: <LvCartesianSeries>[
            LvAreaSeries(
              name: 'Visits',
              data: _visits,
              renderer: const LastValueRenderer(),
            ),
          ],
        ),
      ),
    ],
  );
}

/// Strokes the decimated line with a gradient from the series colour at
/// the top of the plot to a lighter tint at the bottom.
class GradientLineRenderer extends LvSeriesRenderer {
  const GradientLineRenderer();

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) {
    final Float32List points = context.project();
    if (points.length < 4) return;
    final Rect plot = context.plotRect;
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..shader = ui.Gradient.linear(plot.topCenter, plot.bottomCenter, <Color>[
        context.color,
        context.color.withValues(alpha: 0.35),
      ]);
    canvas.drawRawPoints(ui.PointMode.polygon, points, paint);
  }

  @override
  bool paintSwatch(Canvas canvas, Size size, Color color) {
    final Paint paint = Paint()
      ..shader = ui.Gradient.linear(Offset.zero, Offset(size.width, 0), <Color>[
        color,
        color.withValues(alpha: 0.35),
      ])
      ..strokeWidth = 2;
    final double y = size.height / 2;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    return true;
  }

  @override
  bool operator ==(Object other) => other is GradientLineRenderer;

  @override
  int get hashCode => (GradientLineRenderer).hashCode;
}

/// A stem from zero to each point, and a dot at the point.
class LollipopRenderer extends LvSeriesRenderer {
  const LollipopRenderer({this.radius = 5});

  final double radius;

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) {
    final LvXYData data = context.data;
    final Paint stem = Paint()
      ..color = context.color.withValues(alpha: 0.6)
      ..strokeWidth = math.max(1, math.min(3, context.smallestXGap / 6));
    final Paint dot = Paint()..color = context.color;
    final double base = context.mapY(0);
    for (int i = context.visibleStart; i < context.visibleEnd; i++) {
      final Offset at = Offset(
        context.mapX(data.xAt(i)),
        context.mapY(data.yAt(i)),
      );
      canvas
        ..drawLine(Offset(at.dx, base), at, stem)
        ..drawCircle(at, radius, dot);
    }
  }

  @override
  bool paintSwatch(Canvas canvas, Size size, Color color) {
    final Paint paint = Paint()..color = color;
    final Offset dot = Offset(size.width / 2, size.height * 0.35);
    canvas
      ..drawLine(Offset(dot.dx, size.height), dot, paint..strokeWidth = 1.5)
      ..drawCircle(dot, size.height * 0.3, paint);
    return true;
  }

  @override
  bool operator ==(Object other) =>
      other is LollipopRenderer && other.radius == radius;

  @override
  int get hashCode => radius.hashCode;
}

/// Paints the series as usual, then a label with the last visible value.
class LastValueRenderer extends LvSeriesRenderer {
  const LastValueRenderer();

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) {
    context.paintDefault(canvas);
    final int last = context.visibleEnd - 1;
    if (last < context.visibleStart) return;
    final LvXYData data = context.data;
    final Offset at = Offset(
      context.mapX(data.xAt(last)),
      context.mapY(data.yAt(last)),
    );
    final TextPainter label = TextPainter(
      text: TextSpan(
        text: data.yAt(last).toStringAsFixed(1),
        style: context.theme.labelStyle.copyWith(
          color: const Color(0xFFFFFFFF),
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: context.textDirection,
      textScaler: context.textScaler,
    )..layout();
    final Rect box = Rect.fromCenter(
      center: at.translate(-label.width / 2 - 8, -label.height / 2 - 8),
      width: label.width + 8,
      height: label.height + 4,
    );
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(4)),
        Paint()..color = context.color,
      )
      ..drawCircle(at, 3, Paint()..color = context.color);
    label
      ..paint(canvas, box.topLeft + const Offset(4, 2))
      ..dispose();
  }

  @override
  bool operator ==(Object other) => other is LastValueRenderer;

  @override
  int get hashCode => (LastValueRenderer).hashCode;
}
