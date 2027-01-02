import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// One day's prices.
class Candle {
  const Candle(this.day, this.open, this.high, this.low, this.close);

  final DateTime day;
  final double open;
  final double high;
  final double low;
  final double close;
}

final List<Candle> _candles = () {
  final random = math.Random(12);
  double price = 100;
  return [
    for (int i = 0; i < 60; i++)
      () {
        final open = price;
        final close = open + (random.nextDouble() - 0.46) * 7;
        price = close;
        return Candle(
          DateTime(2026, 9, 1 + i),
          open,
          math.max(open, close) + random.nextDouble() * 3,
          math.min(open, close) - random.nextDouble() * 3,
          close,
        );
      }(),
  ];
}();

// The chart positions each candle by its close. The renderer reads the rest.
final _closes = LvXYMapped<Candle>(
  _candles,
  x: (c) => c.day.millisecondsSinceEpoch.toDouble(),
  y: (c) => c.close,
);

class CandlestickSample extends StatelessWidget {
  const CandlestickSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Daily share price',
      xAxis: const LvDateTimeAxis(),
      // Axes fit the closes, so give the highs and lows room.
      yAxis: const LvNumericAxis(min: 90, max: 130),
      zoomBehavior: const LvZoomBehavior(),
      panBehavior: const LvPanBehavior(),
      trackballBehavior: const LvTrackballBehavior(showMarkers: false),
      series: [
        LvCustomSeries(
          name: 'Close',
          data: _closes,
          renderer: CandleRenderer(_candles),
        ),
      ],
    );
    // --8<-- [end:chart]
  }
}

// --8<-- [start:renderer]
/// A wick from low to high and a body from open to close.
class CandleRenderer extends LvSeriesRenderer {
  const CandleRenderer(this.candles);

  final List<Candle> candles;

  static const _up = Color(0xFF009E73);
  static const _down = Color(0xFFD55E00);

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) {
    final half = math.max(1.0, context.smallestXGap * 0.32);
    final paint = Paint()..strokeWidth = 1.2;
    // Only the candles in view: zoomed in, the rest cost nothing.
    for (int i = context.visibleStart; i < context.visibleEnd; i++) {
      final candle = candles[i];
      final x = context.mapX(context.data.xAt(i));
      paint.color = candle.close >= candle.open ? _up : _down;
      canvas
        ..drawLine(
          Offset(x, context.mapY(candle.high)),
          Offset(x, context.mapY(candle.low)),
          paint,
        )
        ..drawRect(
          Rect.fromLTRB(
            x - half,
            context.mapY(math.max(candle.open, candle.close)),
            x + half,
            context.mapY(math.min(candle.open, candle.close)) + 1,
          ),
          paint,
        );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is CandleRenderer && identical(other.candles, candles);

  @override
  int get hashCode => identityHashCode(candles);
}
// --8<-- [end:renderer]
