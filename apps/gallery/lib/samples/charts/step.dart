import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// A price, and the day it came into force.
class PriceChange {
  const PriceChange(this.from, this.price);

  final DateTime from;
  final double price;
}

final _changes = [
  PriceChange(DateTime(2024), 9),
  PriceChange(DateTime(2024, 6), 10),
  PriceChange(DateTime(2025, 2), 12),
  PriceChange(DateTime(2025, 9), 11),
  PriceChange(DateTime(2026, 3), 14),
  PriceChange(DateTime(2027), 14),
];

// Your own objects, read in place through two functions.
final _prices = LvXYMapped<PriceChange>(
  _changes,
  x: (change) => change.from.millisecondsSinceEpoch.toDouble(),
  y: (change) => change.price,
);

class StepSample extends StatelessWidget {
  const StepSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Subscription price since 2024',
      xAxis: const LvDateTimeAxis(),
      yAxis: const LvNumericAxis(
        min: 0,
        formatter: LvNumberFormatter(prefix: r'$'),
      ),
      trackballBehavior: const LvTrackballBehavior(),
      series: [
        // `after` holds each value until the next point. `before` and
        // `middle` change level earlier.
        LvStepLineSeries(
          name: 'Price',
          data: _prices,
          mode: LvStepMode.after,
          width: 3,
        ),
      ],
    );
    // --8<-- [end:chart]
  }
}
