import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// Visits to a website, by hour of the day.
const _visits = <double>[
  120, 84, 60, 48, 52, 90, 210, 420, 690, 820, 860, 910, //
  940, 900, 880, 860, 830, 790, 760, 720, 640, 480, 310, 190,
];
const _signUps = <double>[
  14, 9, 6, 4, 5, 10, 32, 70, 118, 150, 162, 171, //
  180, 168, 160, 152, 148, 139, 130, 121, 104, 76, 45, 26,
];

LvXYIndexed _hourly(List<double> values) => LvXYIndexed(
  length: values.length,
  x: (hour) => hour.toDouble(),
  y: (hour) => values[hour],
);
final _visitData = _hourly(_visits);
final _signUpData = _hourly(_signUps);

class AreaSample extends StatelessWidget {
  const AreaSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Visits and sign-ups by hour',
      xAxis: const LvNumericAxis(
        nice: false,
        formatter: LvNumberFormatter(suffix: ':00'),
      ),
      legend: const LvLegend(),
      trackballBehavior: const LvTrackballBehavior(),
      series: [
        // Fills down to baseline, 0 by default. Later series draw on top.
        LvAreaSeries(name: 'Visits', data: _visitData),
        LvAreaSeries(name: 'Sign-ups', data: _signUpData),
      ],
    );
    // --8<-- [end:chart]
  }
}
