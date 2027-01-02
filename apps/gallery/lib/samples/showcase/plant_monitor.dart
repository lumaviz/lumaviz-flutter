import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

import 'panel.dart';

/// Readings a second, for each pump.
const _rate = 200;

/// Seconds of readings there are to start with.
const _history = 20;

class _Event {
  const _Event(this.time, this.pump, this.level, this.text);

  final String time;
  final String pump;
  final String level;
  final String text;
}

const _events = <_Event>[
  _Event('14:02:11', 'Pump 2', 'Warning', 'Pressure above 7 bar for 30 s'),
  _Event('13:58:40', 'Pump 1', 'Info', 'Started'),
  _Event('13:41:07', 'Pump 3', 'Info', 'Filter changed'),
  _Event('13:20:55', 'Pump 2', 'Alarm', 'Stopped: no flow'),
  _Event('12:47:30', 'Pump 2', 'Info', 'Restarted by operator'),
  _Event('12:03:18', 'Pump 1', 'Warning', 'Temperature above 70 °C'),
  _Event('11:30:02', 'Pump 3', 'Info', 'Started'),
  _Event('11:12:44', 'Pump 1', 'Info', 'Speed set to 80%'),
];

/// Three pumps streaming into a chart, with gauges on the latest readings.
class PlantMonitor extends StatefulWidget {
  const PlantMonitor({super.key});

  @override
  State<PlantMonitor> createState() => _PlantMonitorState();
}

class _PlantMonitorState extends State<PlantMonitor>
    with SingleTickerProviderStateMixin {
  final _pumps = [
    for (int i = 0; i < 3; i++) LvSeriesController(capacity: 60 * _rate),
  ];
  final _view = LvChartController();
  final _random = math.Random(5);
  final _levels = Float64List.fromList([4.2, 5.6, 3.1]);

  /// The gauges read the latest pressures twice a second, so their needles
  /// have time to move.
  final _latest = ValueNotifier<List<double>>(const [4.2, 5.6, 3.1]);
  late final Ticker _ticker = createTicker(_tick);
  int _sent = 0;
  int _shown = 0;
  double _target = 65;

  @override
  void initState() {
    super.initState();
    _send(_history * _rate);
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    _send(_history * _rate + elapsed.inMicroseconds * _rate ~/ 1000000);
    final half = elapsed.inMilliseconds ~/ 500;
    if (half != _shown) {
      _shown = half;
      _latest.value = List.of(_levels);
    }
  }

  void _send(int total) {
    final count = total - _sent;
    if (count <= 0) return;
    final times = Float64List(count);
    for (int i = 0; i < count; i++) {
      times[i] = (_sent + i) / _rate;
    }
    for (int p = 0; p < _pumps.length; p++) {
      final home = const [4.2, 5.6, 3.1][p];
      final values = Float64List(count);
      double level = _levels[p];
      for (int i = 0; i < count; i++) {
        level += (_random.nextDouble() - 0.5) * 0.14 + (home - level) * 0.004;
        values[i] = level;
      }
      _levels[p] = level;
      _pumps[p].appendAll(times, values);
    }
    _sent = total;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _view.dispose();
    _latest.dispose();
    for (final pump in _pumps) {
      pump.dispose();
    }
    super.dispose();
  }

  Widget _gauge(int pump) => Panel(
    title: 'Pump ${pump + 1}',
    child: ValueListenableBuilder(
      valueListenable: _latest,
      builder: (context, latest, _) => LvRadialGauge(
        semanticLabel: 'Pressure of pump ${pump + 1}',
        axes: const [
          LvArcAxis(
            max: 10,
            tickCount: 5,
            ranges: [
              LvRangeBand(from: 0, to: 6),
              LvRangeBand(from: 6, to: 8),
              LvRangeBand(from: 8, to: 10),
            ],
          ),
        ],
        pointers: [LvGaugeNeedle(value: latest[pump])],
        annotations: [
          LvRadialAnnotation(
            angle: 180,
            radius: 0.55,
            child: Text(
              '${latest[pump].toStringAsFixed(1)} bar',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PanelRows(
    rows: [
      PanelRow(height: 340, [
        (
          1,
          Panel(
            title: 'Pressure, the last 15 seconds',
            child: LvCartesianChart(
              semanticLabel: 'Live pressure of three pumps',
              controller: _view,
              followBehavior: const LvFollowBehavior(span: 15),
              yAxis: const LvNumericAxis(
                min: 0,
                max: 8,
                formatter: LvNumberFormatter(suffix: ' bar'),
              ),
              xAxis: const LvNumericAxis(
                nice: false,
                formatter: LvNumberFormatter(suffix: ' s'),
              ),
              legend: const LvLegend(),
              panBehavior: const LvPanBehavior(),
              trackballBehavior: const LvTrackballBehavior(),
              series: [
                for (int p = 0; p < _pumps.length; p++)
                  LvLineSeries(
                    name: 'Pump ${p + 1}',
                    data: _pumps[p].data,
                    width: 1.5,
                  ),
              ],
            ),
          ),
        ),
      ]),
      PanelRow(height: 260, [
        for (int pump = 0; pump < 3; pump++) (1, _gauge(pump)),
      ]),
      PanelRow(height: 320, [
        (
          1,
          Panel(
            title: 'Target speed: ${_target.round()}%',
            child: Center(
              child: LvLinearGauge(
                semanticLabel: 'Target speed',
                axes: const [LvLinearAxis(tickCount: 5, lineWidth: 10)],
                pointers: [
                  LvGaugeBar(value: _target),
                  LvGaugeMarker(
                    value: _target,
                    size: 26,
                    draggable: true,
                    step: 5,
                    semanticLabel: 'Target speed',
                    onChanged: (value) => setState(() => _target = value),
                  ),
                ],
              ),
            ),
          ),
        ),
        (
          2,
          Panel(
            title: 'Events',
            child: LvDataGrid<_Event>(
              rows: _events,
              columns: [
                LvGridColumn<_Event, String>(
                  id: 'time',
                  label: 'Time',
                  width: 90,
                  value: (e) => e.time,
                ),
                LvGridColumn<_Event, String>(
                  id: 'pump',
                  label: 'Pump',
                  width: 90,
                  value: (e) => e.pump,
                ),
                LvGridColumn<_Event, String>(
                  id: 'level',
                  label: 'Level',
                  width: 100,
                  value: (e) => e.level,
                ),
                LvGridColumn<_Event, String>(
                  id: 'text',
                  label: 'Event',
                  width: 380,
                  value: (e) => e.text,
                ),
              ],
            ),
          ),
        ),
      ]),
    ],
  );
}
