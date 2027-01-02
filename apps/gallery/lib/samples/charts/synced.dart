import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

const _count = 2000;

LvXYColumns _walk(int seed, double start, double step, {double min = 0}) {
  final random = math.Random(seed);
  final xs = Float64List(_count);
  final ys = Float64List(_count);
  double y = start;
  for (int i = 0; i < _count; i++) {
    y = math.max(min, y + (random.nextDouble() - 0.5) * step);
    xs[i] = i.toDouble();
    ys[i] = y;
  }
  return LvXYColumns(x: xs, y: ys);
}

final _price = _walk(7, 120, 4);
final _volume = _walk(8, 30, 10, min: 4);

class SyncedSample extends StatefulWidget {
  const SyncedSample({super.key});

  @override
  State<SyncedSample> createState() => _SyncedSampleState();
}

class _SyncedSampleState extends State<SyncedSample> {
  final _controller = LvChartController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // --8<-- [start:chart]
  // One controller for both charts: zoom or pan either, and both move.
  Widget _chart(String label, LvCartesianSeries series) => LvCartesianChart(
    semanticLabel: label,
    controller: _controller,
    zoomBehavior: const LvZoomBehavior(),
    panBehavior: const LvPanBehavior(),
    series: [series],
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        flex: 2,
        child: _chart('Price', LvLineSeries(name: 'Price', data: _price)),
      ),
      const SizedBox(height: 8),
      Expanded(
        child: _chart(
          'Volume',
          LvAreaSeries(
            name: 'Volume',
            data: _volume,
            color: const Color(0xFFE69F00),
          ),
        ),
      ),
    ],
  );
  // --8<-- [end:chart]
}
