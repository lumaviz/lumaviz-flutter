import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

final LvXYColumns _price = () {
  const count = 5000;
  final random = math.Random(4);
  final xs = Float64List(count);
  final ys = Float64List(count);
  double y = 100;
  for (int i = 0; i < count; i++) {
    y *= 1 + (random.nextDouble() - 0.495) * 0.03;
    xs[i] = i.toDouble();
    ys[i] = y;
  }
  return LvXYColumns(x: xs, y: ys);
}();

class AxisFitVisibleSample extends StatefulWidget {
  const AxisFitVisibleSample({super.key});

  @override
  State<AxisFitVisibleSample> createState() => _AxisFitVisibleSampleState();
}

class _AxisFitVisibleSampleState extends State<AxisFitVisibleSample> {
  // Starts zoomed in to the points from 3,000 to 3,600.
  final _controller = LvChartController(xRange: (3000, 3600));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Share price',
      controller: _controller,
      // The y-axis follows the points in view as you zoom and pan x.
      yAxis: const LvNumericAxis(fitVisible: true),
      zoomBehavior: const LvZoomBehavior(),
      panBehavior: const LvPanBehavior(),
      trackballBehavior: const LvTrackballBehavior(),
      series: [LvLineSeries(name: 'Price', data: _price)],
    );
    // --8<-- [end:chart]
  }
}
