import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

const _stores = <String>['Delft', 'Ghent', 'Lyon', 'Porto', 'Turin'];
const _ratings = <double>[4.1, 4.6, 3.8, 4.8, 4.3];

final _ratingData = LvXYIndexed(
  length: _ratings.length,
  x: (i) => i.toDouble(),
  y: (i) => _ratings[i],
);

class BarLabelsSample extends StatelessWidget {
  const BarLabelsSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Average rating by store',
      xAxis: const LvCategoryAxis(labels: _stores),
      // Leave room above the tallest bar for its label.
      yAxis: const LvNumericAxis(min: 0, max: 6),
      series: [
        LvBarSeries(
          name: 'Rating',
          data: _ratingData,
          renderer: const ValueLabelRenderer(),
        ),
      ],
    );
    // --8<-- [end:chart]
  }
}

/// Draws the series as usual, then each point's value above it.
class ValueLabelRenderer extends LvSeriesRenderer {
  const ValueLabelRenderer({this.decimals = 1});

  final int decimals;

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) {
    context.paintDefault(canvas);
    final data = context.data;
    for (int i = context.visibleStart; i < context.visibleEnd; i++) {
      final label = TextPainter(
        text: TextSpan(
          text: data.yAt(i).toStringAsFixed(decimals),
          style: context.theme.labelStyle.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        textDirection: context.textDirection,
        textScaler: context.textScaler,
      )..layout();
      label.paint(
        canvas,
        Offset(
          context.mapX(data.xAt(i)) - label.width / 2,
          context.mapY(data.yAt(i)) - label.height - 6,
        ),
      );
      label.dispose();
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ValueLabelRenderer && other.decimals == decimals;

  @override
  int get hashCode => decimals.hashCode;
}
