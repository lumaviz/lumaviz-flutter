import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

const _actual = <double>[20, 24, 23, 29, 33, 32, 38, 41];
const _forecast = <double>[41, 44, 46, 50, 53]; // starts at the last actual

final _actualData = LvXYIndexed(
  length: _actual.length,
  x: (i) => i.toDouble(),
  y: (i) => _actual[i],
);
final _forecastData = LvXYIndexed(
  length: _forecast.length,
  x: (i) => i + 7,
  y: (i) => _forecast[i],
);

class DashedLineSample extends StatelessWidget {
  const DashedLineSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Revenue so far, and the forecast',
      yAxis: const LvNumericAxis(min: 0),
      legend: const LvLegend(),
      trackballBehavior: const LvTrackballBehavior(),
      series: [
        LvLineSeries(
          name: 'Actual',
          data: _actualData,
          color: const Color(0xFF0072B2),
          width: 3,
        ),
        LvLineSeries(
          name: 'Forecast',
          data: _forecastData,
          color: const Color(0xFF56B4E9),
          renderer: const DashedLineRenderer(width: 3),
        ),
      ],
    );
    // --8<-- [end:chart]
  }
}

// --8<-- [start:renderer]
/// Strokes a line series in dashes.
class DashedLineRenderer extends LvSeriesRenderer {
  const DashedLineRenderer({this.width = 2, this.dash = 8, this.gap = 5});

  final double width;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) {
    // x, y, x, y ... in pixels, already thinned to the plot's width.
    final points = context.project();
    if (points.length < 4) return;
    final line = Path()..moveTo(points[0], points[1]);
    for (int i = 2; i < points.length; i += 2) {
      line.lineTo(points[i], points[i + 1]);
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = context.color;
    for (final metric in line.computeMetrics()) {
      for (double at = 0; at < metric.length; at += dash + gap) {
        canvas.drawPath(metric.extractPath(at, at + dash), paint);
      }
    }
  }

  // The legend's swatch is dashed too.
  @override
  bool paintSwatch(Canvas canvas, Size size, Color color) {
    final paint = Paint()
      ..strokeWidth = 2
      ..color = color;
    final y = size.height / 2;
    final third = size.width / 3;
    canvas
      ..drawLine(Offset(0, y), Offset(third, y), paint)
      ..drawLine(Offset(third * 2, y), Offset(size.width, y), paint);
    return true;
  }

  @override
  bool operator ==(Object other) =>
      other is DashedLineRenderer &&
      other.width == width &&
      other.dash == dash &&
      other.gap == gap;

  @override
  int get hashCode => Object.hash(width, dash, gap);
}
// --8<-- [end:renderer]
