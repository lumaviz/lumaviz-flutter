import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import '../sample_button.dart';

/// A million points in two typed lists: 16 MB, and no object per point.
final LvXYColumns _million = () {
  const count = 1000000;
  final random = math.Random(1);
  final xs = Float64List(count);
  final ys = Float64List(count);
  double y = 50;
  for (int i = 0; i < count; i++) {
    y += (random.nextDouble() - 0.5) * 0.8;
    xs[i] = i.toDouble();
    ys[i] = y;
  }
  return LvXYColumns(x: xs, y: ys);
}();

class ZoomPanSample extends StatefulWidget {
  const ZoomPanSample({super.key});

  @override
  State<ZoomPanSample> createState() => _ZoomPanSampleState();
}

class _ZoomPanSampleState extends State<ZoomPanSample> {
  final _controller = LvChartController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          // The controller moves the view from code.
          SampleButton(
            label: 'First 10,000',
            onPressed: () => _controller.xRange = (0, 10000),
          ),
          SampleButton(label: 'Show all', onPressed: _controller.reset),
        ],
      ),
      const SizedBox(height: 12),
      Expanded(
        // --8<-- [start:chart]
        child: LvCartesianChart(
          semanticLabel: 'A random walk of one million points',
          controller: _controller,
          zoomBehavior: const LvZoomBehavior(), // pinch, trackpad, wheel
          panBehavior: const LvPanBehavior(), // drag, arrow keys
          trackballBehavior: const LvTrackballBehavior(),
          series: [LvLineSeries(name: 'Walk', data: _million, width: 1)],
        ),
        // --8<-- [end:chart]
      ),
    ],
  );
}
