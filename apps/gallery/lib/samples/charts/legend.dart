import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

LvXYIndexed _wave(double height, double phase) => LvXYIndexed(
  length: 120,
  x: (i) => i.toDouble(),
  y: (i) => 50 + height * math.sin(i / 14 + phase),
);
final _plans = [
  ('Free', _wave(18, 0)),
  ('Team', _wave(26, 1.1)),
  ('Business', _wave(34, 2.3)),
  ('Trial', _wave(42, 3.6)),
];

class LegendSample extends StatefulWidget {
  const LegendSample({super.key});

  @override
  State<LegendSample> createState() => _LegendSampleState();
}

class _LegendSampleState extends State<LegendSample> {
  // "Trial", the fourth series, starts hidden.
  final _controller = LvChartController(hiddenSeries: [3]);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Active users by plan',
      controller: _controller,
      // Tap an item to hide its series. The axes refit to the rest.
      legend: const LvLegend(position: LvLegendPosition.right),
      xAxis: const LvNumericAxis(nice: false),
      series: [
        for (final (name, data) in _plans)
          LvLineSeries(name: name, data: data, width: 2.5),
      ],
    );
    // --8<-- [end:chart]
  }
}
