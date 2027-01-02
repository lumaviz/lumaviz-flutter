import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

const _revenue = <double>[
  120500, 180200, 164000, 240900, 310400, 298000, 402300, 455800, //
];

final _revenueData = LvXYIndexed(
  length: _revenue.length,
  x: (i) => 2019 + i.toDouble(),
  y: (i) => _revenue[i],
);

// --8<-- [start:formatter]
/// Writes 240900 as "$241k" and 1200000 as "$1.2M".
///
/// A formatter is any class with a `format` method, so it can also wrap the
/// intl package for full locale support.
class CompactMoney implements LvFormatter<double> {
  const CompactMoney();

  @override
  String format(double value) => switch (value.abs()) {
    >= 1e6 => '\$${(value / 1e6).toStringAsFixed(1)}M',
    >= 1e3 => '\$${(value / 1e3).round()}k',
    _ => '\$${value.round()}',
  };
}
// --8<-- [end:formatter]

class AxisFormatSample extends StatelessWidget {
  const AxisFormatSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Revenue by year',
      xAxis: const LvNumericAxis(nice: false, tickCount: 8),
      yAxis: const LvNumericAxis(
        min: 0,
        max: 500000,
        formatter: CompactMoney(),
      ),
      series: [LvAreaSeries(name: 'Revenue', data: _revenueData)],
    );
    // --8<-- [end:chart]
  }
}
