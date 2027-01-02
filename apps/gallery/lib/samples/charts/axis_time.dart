import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// A day's reading, as an app's own model might hold it.
class Reading {
  const Reading(this.day, this.value);

  final DateTime day;
  final double value;
}

final List<Reading> _readings = () {
  final random = math.Random(3);
  return [
    for (int i = 0; i < 365; i++)
      Reading(
        DateTime(2026, 1, 1 + i),
        14 +
            10 * math.sin((i - 100) / 365 * 2 * math.pi) +
            (random.nextDouble() - 0.5) * 4,
      ),
  ];
}();

// Times go in as milliseconds since the epoch.
final _temperature = LvXYMapped<Reading>(
  _readings,
  x: (r) => r.day.millisecondsSinceEpoch.toDouble(),
  y: (r) => r.value,
);

class AxisTimeSample extends StatelessWidget {
  const AxisTimeSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Daily temperature in 2026',
      // Ticks fall on calendar boundaries: months here, days once zoomed in.
      xAxis: const LvDateTimeAxis(),
      yAxis: const LvNumericAxis(formatter: LvNumberFormatter(suffix: ' °C')),
      zoomBehavior: const LvZoomBehavior(),
      panBehavior: const LvPanBehavior(),
      trackballBehavior: const LvTrackballBehavior(),
      series: [LvLineSeries(name: 'Temperature', data: _temperature)],
    );
    // --8<-- [end:chart]
  }
}
