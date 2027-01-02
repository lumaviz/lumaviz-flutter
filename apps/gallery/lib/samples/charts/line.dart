import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

const _months = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _lisbon = <double>[11, 12, 15, 16, 18, 21, 24, 24, 22, 19, 15, 12];
const _oslo = <double>[-4, -4, 0, 5, 11, 15, 17, 16, 11, 6, 1, -3];
const _sydney = <double>[23, 23, 21, 19, 16, 13, 12, 14, 16, 18, 20, 22];

// Data objects read a list in place. Keep them outside build, so the chart
// sees that nothing changed when its parent rebuilds.
LvXYIndexed _monthly(List<double> values) => LvXYIndexed(
  length: values.length,
  x: (i) => i.toDouble(),
  y: (i) => values[i],
);
final _lisbonData = _monthly(_lisbon);
final _osloData = _monthly(_oslo);
final _sydneyData = _monthly(_sydney);

class LineSample extends StatelessWidget {
  const LineSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Average temperature by month in three cities',
      xAxis: const LvCategoryAxis(labels: _months),
      yAxis: const LvNumericAxis(formatter: LvNumberFormatter(suffix: '°')),
      legend: const LvLegend(),
      trackballBehavior: const LvTrackballBehavior(),
      series: [
        LvLineSeries(name: 'Lisbon', data: _lisbonData),
        LvLineSeries(name: 'Oslo', data: _osloData),
        LvLineSeries(name: 'Sydney', data: _sydneyData),
      ],
    );
    // --8<-- [end:chart]
  }
}
