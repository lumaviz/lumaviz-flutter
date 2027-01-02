import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

const _days = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _hours = <double>[6.5, 7.2, 5.8, 7.9, 6.1, 8.8, 8.3];

final _sleep = LvXYIndexed(
  length: _hours.length,
  x: (i) => i.toDouble(),
  y: (i) => _hours[i],
);

class LollipopSample extends StatelessWidget {
  const LollipopSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Hours of sleep by day',
      xAxis: const LvCategoryAxis(labels: _days),
      yAxis: const LvNumericAxis(min: 0, max: 10),
      tooltipBehavior: const LvTooltipBehavior(),
      series: [
        LvCustomSeries(
          name: 'Sleep',
          data: _sleep,
          renderer: const LollipopRenderer(radius: 9),
        ),
      ],
    );
    // --8<-- [end:chart]
  }
}

// --8<-- [start:renderer]
/// A stem from zero to each point, and a dot at the point.
class LollipopRenderer extends LvSeriesRenderer {
  const LollipopRenderer({this.radius = 5});

  final double radius;

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) {
    final data = context.data;
    final base = context.mapY(0);
    final stem = Paint()
      ..color = context.color.withValues(alpha: 0.5)
      ..strokeWidth = 3;
    final dot = Paint()..color = context.color;
    for (int i = context.visibleStart; i < context.visibleEnd; i++) {
      final at = Offset(context.mapX(data.xAt(i)), context.mapY(data.yAt(i)));
      canvas
        ..drawLine(Offset(at.dx, base), at, stem)
        ..drawCircle(at, radius, dot);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is LollipopRenderer && other.radius == radius;

  @override
  int get hashCode => radius.hashCode;
}
// --8<-- [end:renderer]
