import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import '../widgets.dart';

/// Three sensors streaming 1,000 points a second each into ring buffers,
/// with the chart following the newest ten seconds.
class LiveDemo extends StatefulWidget {
  const LiveDemo({super.key, this.running = true});

  /// Whether the stream starts at once. Tests turn it off.
  final bool running;

  @override
  State<LiveDemo> createState() => _LiveDemoState();
}

class _LiveDemoState extends State<LiveDemo>
    with SingleTickerProviderStateMixin {
  static const int _rate = 1000;
  static const double _span = 10;

  final List<LvSeriesController> _sensors = <LvSeriesController>[
    for (int i = 0; i < 3; i++) LvSeriesController(capacity: 30 * _rate),
  ];
  final math.Random _random = math.Random(9);
  final Float64List _walks = Float64List(3);
  late final Ticker _ticker = createTicker(_tick);
  final LvChartController _controller = LvChartController();
  int _sent = 0;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    if (widget.running) _toggle();
  }

  void _toggle() {
    setState(() => _running = !_running);
    if (_running) {
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  // Sends the points due since the stream started, one batch per sensor.
  void _tick(Duration elapsed) {
    final int due = (elapsed.inMicroseconds * _rate) ~/ 1000000;
    final int count = due - _sent;
    if (count <= 0) return;
    final Float64List xs = Float64List(count);
    for (int i = 0; i < count; i++) {
      xs[i] = (_sent + i) / _rate;
    }
    for (int s = 0; s < _sensors.length; s++) {
      final Float64List ys = Float64List(count);
      double walk = _walks[s];
      for (int i = 0; i < count; i++) {
        walk += (_random.nextDouble() - 0.5) * 0.4;
        walk *= 0.999;
        ys[i] = walk + s * 4 + (_random.nextDouble() - 0.5);
      }
      _walks[s] = walk;
      _sensors[s].appendAll(xs, ys);
    }
    _sent = due;
  }

  @override
  void dispose() {
    _ticker.dispose();
    for (final LvSeriesController c in _sensors) {
      c.dispose();
    }
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PanelGrid(
    height: 420,
    children: <Widget>[
      DemoPanel(
        title: '3 × 1,000 points a second',
        caption:
            'Each sensor keeps its newest 30,000 points in a ring buffer. '
            'Zoom or pan to look back; Follow returns to the newest data.',
        actions: <Widget>[
          GalleryButton(
            label: _running ? 'Pause' : 'Resume',
            onPressed: _toggle,
          ),
          const SizedBox(width: 8),
          GalleryButton(label: 'Follow', onPressed: _controller.reset),
        ],
        child: LvCartesianChart(
          semanticLabel: 'Live sensor readings',
          controller: _controller,
          followBehavior: const LvFollowBehavior(span: _span),
          zoomBehavior: const LvZoomBehavior(),
          panBehavior: const LvPanBehavior(),
          trackballBehavior: const LvTrackballBehavior(),
          legend: const LvLegend(position: LvLegendPosition.top),
          series: <LvCartesianSeries>[
            for (int s = 0; s < _sensors.length; s++)
              LvLineSeries(
                name: 'Sensor ${s + 1}',
                data: _sensors[s].data,
                width: 1,
              ),
          ],
        ),
      ),
    ],
  );
}
