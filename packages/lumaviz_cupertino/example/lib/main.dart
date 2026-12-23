// An iOS-style app whose Lumaviz chart and gauge follow its Cupertino theme
// through lumaviz_cupertino. Switch the appearance: the series take Apple's
// system colours for light or dark, and the increased-contrast setting in
// the system's accessibility options switches them to their high-contrast
// variants.
//
// Run it with `flutter run -d chrome`. Only the web platform is checked in:
// add another with `flutter create . --platforms macos` (or android, ios,
// windows, linux), and in the Lumaviz repository delete the
// test/widget_test.dart that adds.

import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_cupertino/lumaviz_cupertino.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

void main() => runApp(const CupertinoExample());

/// The example app.
class CupertinoExample extends StatefulWidget {
  /// Creates the app.
  const CupertinoExample({super.key});

  @override
  State<CupertinoExample> createState() => _CupertinoExampleState();
}

class _CupertinoExampleState extends State<CupertinoExample> {
  bool _dark = false;

  @override
  Widget build(BuildContext context) => CupertinoApp(
    title: 'lumaviz_cupertino',
    theme: CupertinoThemeData(
      brightness: _dark ? Brightness.dark : Brightness.light,
    ),
    // Below the app's theme, so every route gets tokens that follow it.
    builder: (BuildContext context, Widget? child) =>
        LvCupertinoTheme(child: child!),
    home: CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Lumaviz + Cupertino'),
        trailing: CupertinoSwitch(
          value: _dark,
          onChanged: (bool value) => setState(() => _dark = value),
        ),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: const <Widget>[
            _Heading('Activity this week'),
            SizedBox(height: 220, child: _ActivityChart()),
            SizedBox(height: 24),
            _Heading('Daily goal'),
            SizedBox(height: 240, child: _GoalGauge()),
          ],
        ),
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: CupertinoTheme.of(context).textTheme.navTitleTextStyle,
    ),
  );
}

/// Bars for each day's minutes, with a line for the average heart rate.
class _ActivityChart extends StatelessWidget {
  const _ActivityChart();

  static const List<String> _days = <String>[
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', //
  ];
  static const List<double> _minutes = <double>[32, 45, 28, 60, 52, 75, 40];

  @override
  Widget build(BuildContext context) => LvCartesianChart(
    semanticLabel: 'Exercise minutes and heart rate per day',
    xAxis: const LvCategoryAxis(labels: _days),
    yAxis: const LvNumericAxis(min: 0),
    tooltipBehavior: const LvTooltipBehavior(),
    legend: const LvLegend(),
    series: <LvCartesianSeries>[
      LvBarSeries(
        name: 'Minutes',
        data: LvXYIndexed(
          length: _minutes.length,
          x: (int i) => i.toDouble(),
          y: (int i) => _minutes[i],
        ),
      ),
      LvLineSeries(
        name: 'Heart rate',
        data: LvXYIndexed(
          length: _minutes.length,
          x: (int i) => i.toDouble(),
          y: (int i) => 70 + 10 * math.sin(i.toDouble()),
        ),
      ),
    ],
  );
}

/// A ring-style gauge: a bar on a full-width track, with a draggable goal.
class _GoalGauge extends StatefulWidget {
  const _GoalGauge();

  @override
  State<_GoalGauge> createState() => _GoalGaugeState();
}

class _GoalGaugeState extends State<_GoalGauge> {
  double _goal = 60;

  @override
  Widget build(BuildContext context) => LvRadialGauge(
    semanticLabel: 'Exercise minutes today',
    axes: const <LvArcAxis>[
      LvArcAxis(max: 90, lineWidth: 18, formatter: LvNumberFormatter()),
    ],
    pointers: <LvPointer>[
      const LvGaugeBar(value: 52, strokeCap: StrokeCap.round),
      LvGaugeMarker(
        value: _goal,
        shape: LvGaugeMarkerShape.diamond,
        draggable: true,
        step: 5,
        semanticLabel: 'Goal',
        onChanged: (double value) => setState(() => _goal = value),
      ),
    ],
    annotations: <LvRadialAnnotation>[
      LvRadialAnnotation(
        child: Text(
          '52 of ${_goal.round()} min',
          style: CupertinoTheme.of(context).textTheme.textStyle,
        ),
      ),
    ],
  );
}
