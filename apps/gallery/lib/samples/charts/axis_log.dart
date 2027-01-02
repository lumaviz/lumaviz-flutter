import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

// Doubles every 2 weeks, and every 5 weeks.
final _fast = LvXYIndexed(
  length: 40,
  x: (week) => week.toDouble(),
  y: (week) => 10 * math.pow(2, week / 2).toDouble(),
);
final _slow = LvXYIndexed(
  length: 40,
  x: (week) => week.toDouble(),
  y: (week) => 10 * math.pow(2, week / 5).toDouble(),
);

class AxisLogSample extends StatelessWidget {
  const AxisLogSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Users by week on a log axis',
      xAxis: const LvNumericAxis(nice: false),
      // Every power of ten takes the same height, so steady growth is a
      // straight line.
      yAxis: const LvLogAxis(),
      legend: const LvLegend(),
      trackballBehavior: const LvTrackballBehavior(),
      series: [
        LvLineSeries(name: 'Doubles every 2 weeks', data: _fast),
        LvLineSeries(name: 'Doubles every 5 weeks', data: _slow),
      ],
    );
    // --8<-- [end:chart]
  }
}
