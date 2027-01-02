import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

const _months = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _sales = <double>[42, 38, 51, 60, 58, 71, 80, 77, 65, 59, 66, 90];

// On a category axis, x is the category's index.
final _salesData = LvXYIndexed(
  length: _sales.length,
  x: (i) => i.toDouble(),
  y: (i) => _sales[i],
);

class BarSample extends StatelessWidget {
  const BarSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Sales by month',
      xAxis: const LvCategoryAxis(labels: _months),
      yAxis: const LvNumericAxis(
        formatter: LvNumberFormatter(prefix: r'$', suffix: 'k'),
      ),
      tooltipBehavior: const LvTooltipBehavior(),
      series: [
        // widthFactor is the share of each category's width a bar fills.
        LvBarSeries(name: 'Sales', data: _salesData, widthFactor: 0.6),
      ],
    );
    // --8<-- [end:chart]
  }
}
