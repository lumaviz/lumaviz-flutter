import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// Points around a centre, in no particular order.
LvXYColumns _cluster(int seed, double cx, double cy, {int count = 150}) {
  final random = math.Random(seed);
  double spread() =>
      random.nextDouble() + random.nextDouble() + random.nextDouble() - 1.5;
  final xs = Float64List(count);
  final ys = Float64List(count);
  for (int i = 0; i < count; i++) {
    xs[i] = cx + spread() * 14;
    ys[i] = cy + spread() * 18;
  }
  // Unsorted data has to say so. Only scatter and custom series take it.
  return LvXYColumns(x: xs, y: ys, sortedByX: false);
}

final _returning = _cluster(1, 32, 68);
final _fresh = _cluster(2, 48, 40);

class ScatterSample extends StatelessWidget {
  const ScatterSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Basket value against minutes on the site',
      legend: const LvLegend(),
      tooltipBehavior: const LvTooltipBehavior(),
      zoomBehavior: const LvZoomBehavior(axes: LvAxes.both),
      panBehavior: const LvPanBehavior(axes: LvAxes.both),
      series: [
        LvScatterSeries(name: 'Returning', data: _returning, size: 7),
        LvScatterSeries(
          name: 'New',
          data: _fresh,
          size: 7,
          shape: LvMarkerShape.square,
        ),
      ],
    );
    // --8<-- [end:chart]
  }
}
