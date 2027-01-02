import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

final _load = LvXYIndexed(
  length: 200,
  x: (i) => i / 2,
  y: (i) => 46 + 24 * math.sin(i / 21) + 9 * math.sin(i / 5),
);

class GradientAreaSample extends StatelessWidget {
  const GradientAreaSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Server load',
      xAxis: const LvNumericAxis(nice: false, showGridLines: false),
      yAxis: const LvNumericAxis(
        min: 0,
        max: 100,
        formatter: LvNumberFormatter(suffix: '%'),
      ),
      trackballBehavior: const LvTrackballBehavior(),
      series: [
        LvAreaSeries(
          name: 'Load',
          data: _load,
          renderer: const GradientAreaRenderer(),
        ),
      ],
    );
    // --8<-- [end:chart]
  }
}

// --8<-- [start:renderer]
/// An area that fades out towards the bottom of the plot.
class GradientAreaRenderer extends LvSeriesRenderer {
  const GradientAreaRenderer();

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) {
    final points = context.project();
    if (points.length < 4) return;
    final plot = context.plotRect;
    final top = Path()..moveTo(points[0], points[1]);
    for (int i = 2; i < points.length; i += 2) {
      top.lineTo(points[i], points[i + 1]);
    }
    final fill = Path.from(top)
      ..lineTo(points[points.length - 2], plot.bottom)
      ..lineTo(points[0], plot.bottom)
      ..close();
    canvas
      ..drawPath(
        fill,
        Paint()
          ..shader = ui.Gradient.linear(plot.topCenter, plot.bottomCenter, [
            context.color.withValues(alpha: 0.55),
            context.color.withValues(alpha: 0),
          ]),
      )
      ..drawPath(
        top,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = context.color,
      );
  }

  @override
  bool operator ==(Object other) => other is GradientAreaRenderer;

  @override
  int get hashCode => (GradientAreaRenderer).hashCode;
}
// --8<-- [end:renderer]
