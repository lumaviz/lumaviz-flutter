import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import '../sample_button.dart';

/// Points a second, for each sensor.
const _rate = 1000;

class LiveSample extends StatefulWidget {
  const LiveSample({super.key});

  @override
  State<LiveSample> createState() => _LiveSampleState();
}

class _LiveSampleState extends State<LiveSample>
    with SingleTickerProviderStateMixin {
  // --8<-- [start:stream]
  // Each controller keeps the newest 30 seconds in a ring buffer.
  final _sensors = [
    for (int i = 0; i < 3; i++) LvSeriesController(capacity: 30 * _rate),
  ];

  // Call this from a socket, a stream or a timer. The chart redraws once
  // per frame, however many points arrive in it.
  void _receive(int sensor, Float64List times, Float64List values) =>
      _sensors[sensor].appendAll(times, values);
  // --8<-- [end:stream]

  final _controller = LvChartController();
  final _random = math.Random(9);
  final _levels = Float64List(3);
  late final Ticker _ticker = createTicker(_tick)..start();
  int _sent = 0;

  @override
  void initState() {
    super.initState();
    _send(12 * _rate); // some history to start with
    _ticker; // starts the made-up feed
  }

  void _tick(Duration elapsed) =>
      _send(12 * _rate + elapsed.inMicroseconds * _rate ~/ 1000000);

  /// Makes up the readings until [total] have been sent.
  void _send(int total) {
    final count = total - _sent;
    if (count <= 0) return;
    final times = Float64List(count);
    for (int i = 0; i < count; i++) {
      times[i] = (_sent + i) / _rate;
    }
    for (int s = 0; s < _sensors.length; s++) {
      final values = Float64List(count);
      double level = _levels[s];
      for (int i = 0; i < count; i++) {
        level = (level + (_random.nextDouble() - 0.5) * 0.4) * 0.999;
        values[i] = level + s * 5 + (_random.nextDouble() - 0.5);
      }
      _levels[s] = level;
      _receive(s, times, values);
    }
    _sent = total;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _controller.dispose();
    for (final sensor in _sensors) {
      sensor.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // Zooming or panning stops following. Reset goes back to it.
      SampleButton(label: 'Follow', onPressed: _controller.reset),
      const SizedBox(height: 12),
      Expanded(
        // --8<-- [start:chart]
        child: LvCartesianChart(
          semanticLabel: 'Live readings from three sensors',
          controller: _controller,
          followBehavior: const LvFollowBehavior(span: 10), // seconds
          zoomBehavior: const LvZoomBehavior(),
          panBehavior: const LvPanBehavior(),
          trackballBehavior: const LvTrackballBehavior(),
          legend: const LvLegend(),
          series: [
            for (int s = 0; s < _sensors.length; s++)
              LvLineSeries(
                name: 'Sensor ${s + 1}',
                data: _sensors[s].data,
                width: 1,
              ),
          ],
        ),
        // --8<-- [end:chart]
      ),
    ],
  );
}
