import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

const _weeks = 16;
const _orders = <double>[
  31, 44, 38, 52, 47, 63, 58, 71, //
  55, 69, 74, 66, 82, 78, 91, 86,
];

/// The mean of week [i] and up to three weeks before it.
double _average(int i) {
  final from = i < 3 ? 0 : i - 3;
  double sum = 0;
  for (int k = from; k <= i; k++) {
    sum += _orders[k];
  }
  return sum / (i - from + 1);
}

final _orderData = LvXYIndexed(
  length: _weeks,
  x: (i) => i + 1,
  y: (i) => _orders[i],
);
final _averageData = LvXYIndexed(length: _weeks, x: (i) => i + 1, y: _average);
final _targetData = LvXYIndexed(
  length: 2,
  x: (i) => i == 0 ? 1 : 16,
  y: (i) => 75,
);

class CombinationSample extends StatelessWidget {
  const CombinationSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Orders by week, with their average and the target',
      xAxis: const LvNumericAxis(nice: false, showGridLines: false),
      legend: const LvLegend(),
      trackballBehavior: const LvTrackballBehavior(),
      series: [
        // Any series share a chart. They draw in order, so lines go last.
        LvBarSeries(
          name: 'Orders',
          data: _orderData,
          color: const Color(0xFF9CC9E3),
        ),
        LvLineSeries(
          name: '4-week average',
          data: _averageData,
          color: const Color(0xFF0072B2),
          width: 3,
        ),
        LvLineSeries(
          name: 'Target',
          data: _targetData,
          color: const Color(0xFFD55E00),
          width: 1.5,
        ),
      ],
    );
    // --8<-- [end:chart]
  }
}
