import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

const _quarters = <String>[
  'Q1 25', 'Q2 25', 'Q3 25', 'Q4 25', //
  'Q1 26', 'Q2 26', 'Q3 26', 'Q4 26',
];
const _profit = <double>[-18, -11, -4, 6, 3, 12, 19, 27];

final _profitData = LvXYIndexed(
  length: _profit.length,
  x: (i) => i.toDouble(),
  y: (i) => _profit[i],
);

class BarNegativeSample extends StatelessWidget {
  const BarNegativeSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Profit by quarter',
      xAxis: const LvCategoryAxis(labels: _quarters),
      tooltipBehavior: const LvTooltipBehavior(),
      series: [
        LvBarSeries(
          name: 'Profit',
          data: _profitData,
          // A renderer draws the series your own way.
          renderer: const GainLossRenderer(),
        ),
      ],
    );
    // --8<-- [end:chart]
  }
}

/// Bars in one colour above zero and another below it.
class GainLossRenderer extends LvSeriesRenderer {
  const GainLossRenderer({
    this.gain = const Color(0xFF009E73),
    this.loss = const Color(0xFFD55E00),
  });

  final Color gain;
  final Color loss;

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) {
    final data = context.data;
    final half = context.smallestXGap * 0.3;
    final zero = context.mapY(0);
    for (int i = context.visibleStart; i < context.visibleEnd; i++) {
      final x = context.mapX(data.xAt(i));
      final y = data.yAt(i);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromPoints(
            Offset(x - half, zero),
            Offset(x + half, context.mapY(y)),
          ),
          const Radius.circular(3),
        ),
        Paint()..color = y < 0 ? loss : gain,
      );
    }
  }

  // Equal renderers let the chart skip repainting when it rebuilds.
  @override
  bool operator ==(Object other) =>
      other is GainLossRenderer && other.gain == gain && other.loss == loss;

  @override
  int get hashCode => Object.hash(gain, loss);
}
