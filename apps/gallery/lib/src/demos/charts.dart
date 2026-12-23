import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import '../data.dart';
import '../widgets.dart';

/// A million points you can zoom, pan and read, next to a smaller chart
/// with a legend.
class LineDemo extends StatefulWidget {
  const LineDemo({super.key});

  @override
  State<LineDemo> createState() => _LineDemoState();
}

class _LineDemoState extends State<LineDemo> {
  final LvChartController _controller = LvChartController();
  final LvXYColumns _million = randomWalk(1000000, step: 0.8);
  final LvXYColumns _a = randomWalk(400, seed: 2, start: 40, step: 4);
  final LvXYColumns _b = randomWalk(400, seed: 3, start: 60, step: 4);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PanelGrid(
    height: 360,
    children: <Widget>[
      DemoPanel(
        title: '1,000,000 points',
        caption:
            'Pinch, scroll or drag to zoom and pan; hover for the trackball. '
            'From the keyboard: Tab to the chart, then + and - zoom, '
            'Shift+arrows pan, the arrows step through points and Home '
            'resets. The points stay in two Float64Lists, never copied.',
        actions: <Widget>[
          GalleryButton(label: 'Reset', onPressed: _controller.reset),
        ],
        child: LvCartesianChart(
          semanticLabel: 'Random walk of one million points',
          controller: _controller,
          zoomBehavior: const LvZoomBehavior(),
          panBehavior: const LvPanBehavior(),
          trackballBehavior: const LvTrackballBehavior(),
          series: <LvCartesianSeries>[
            LvLineSeries(name: 'Walk', data: _million, width: 1),
          ],
        ),
      ),
      DemoPanel(
        title: 'Line, area and step',
        caption: 'Tap a legend item, or focus it and press Enter, to hide it.',
        child: LvCartesianChart(
          semanticLabel: 'Three series over 400 points',
          legend: const LvLegend(),
          trackballBehavior: const LvTrackballBehavior(),
          series: <LvCartesianSeries>[
            LvAreaSeries(name: 'Capacity', data: _b, baseline: 0),
            LvLineSeries(name: 'Demand', data: _a),
            LvStepLineSeries(name: 'Target', data: _targets),
          ],
        ),
      ),
    ],
  );
}

final LvXYIndexed _targets = LvXYIndexed(
  length: 5,
  x: (int i) => i * 100.0,
  y: (int i) => 30.0 + i * 8,
);

/// Bars on a category axis, and a scatter plot with a tooltip.
class BarScatterDemo extends StatelessWidget {
  const BarScatterDemo({super.key});

  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  static const List<double> _sales = <double>[
    42,
    38,
    51,
    60,
    58,
    71,
    80,
    77,
    65,
    59,
    66,
    90,
  ];

  static final LvXYIndexed _bars = LvXYIndexed(
    length: _sales.length,
    x: (int i) => i.toDouble(),
    y: (int i) => _sales[i],
  );
  static final LvXYColumns _points = clusters(20000);

  @override
  Widget build(BuildContext context) => PanelGrid(
    height: 360,
    children: <Widget>[
      DemoPanel(
        title: 'Bars on a category axis',
        caption:
            'Tap or hover a bar for its value, or Tab to the chart and use '
            'the arrow keys.',
        child: LvCartesianChart(
          semanticLabel: 'Sales by month',
          xAxis: const LvCategoryAxis(labels: _months),
          tooltipBehavior: const LvTooltipBehavior(),
          series: <LvCartesianSeries>[LvBarSeries(name: 'Sales', data: _bars)],
        ),
      ),
      DemoPanel(
        title: '20,000 points in any order',
        caption: 'Scatter data needs no sorting; each pixel draws one marker.',
        child: LvCartesianChart(
          semanticLabel: 'Two clusters of points',
          tooltipBehavior: const LvTooltipBehavior(),
          zoomBehavior: const LvZoomBehavior(axes: LvAxes.both),
          panBehavior: const LvPanBehavior(axes: LvAxes.both),
          series: <LvCartesianSeries>[
            LvScatterSeries(name: 'Samples', data: _points, size: 4),
          ],
        ),
      ),
    ],
  );
}

/// Time and log axes, reading an app's own model objects through mappers.
class AxesDemo extends StatelessWidget {
  const AxesDemo({super.key});

  static final List<DailyReading> _readings = dailyReadings(DateTime(2026));
  static final LvXYMapped<DailyReading> _temperature = LvXYMapped<DailyReading>(
    _readings,
    x: (DailyReading r) => r.day.millisecondsSinceEpoch.toDouble(),
    y: (DailyReading r) => r.value,
  );
  static final LvXYIndexed _growth = LvXYIndexed(
    length: 40,
    x: (int i) => i.toDouble(),
    y: (int i) => 1.0 * (1 << (i ~/ 2)) * (1 + (i % 2) * 0.4),
  );

  @override
  Widget build(BuildContext context) => PanelGrid(
    height: 360,
    children: <Widget>[
      DemoPanel(
        title: 'A date-time axis',
        caption:
            'Daily readings for 2026, read from a List<DailyReading> in place. '
            'Zoom in and the ticks move from months to days.',
        child: LvCartesianChart(
          semanticLabel: 'Daily temperature in 2026',
          xAxis: const LvDateTimeAxis(),
          zoomBehavior: const LvZoomBehavior(),
          panBehavior: const LvPanBehavior(),
          trackballBehavior: const LvTrackballBehavior(),
          series: <LvCartesianSeries>[
            LvLineSeries(name: 'Temperature', data: _temperature),
          ],
        ),
      ),
      DemoPanel(
        title: 'A log axis',
        caption: 'Values that double every two steps make a straight line.',
        child: LvCartesianChart(
          semanticLabel: 'Exponential growth on a log axis',
          yAxis: const LvLogAxis(),
          trackballBehavior: const LvTrackballBehavior(),
          series: <LvCartesianSeries>[
            LvLineSeries(name: 'Users', data: _growth),
          ],
        ),
      ),
    ],
  );
}
