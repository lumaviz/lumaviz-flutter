import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

const _days = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _steps = <double>[8200, 7400, 9100, 6800, 10400, 12600, 9800];
const _goal = <double>[8000, 8000, 8000, 8000, 8000, 10000, 10000];

LvXYIndexed _daily(List<double> values) => LvXYIndexed(
  length: values.length,
  x: (i) => i.toDouble(),
  y: (i) => values[i],
);
final _stepData = _daily(_steps);
final _goalData = _daily(_goal);

class TrackballSample extends StatelessWidget {
  const TrackballSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:chart]
    return LvCartesianChart(
      semanticLabel: 'Steps by day, against the goal',
      xAxis: const LvCategoryAxis(labels: _days),
      yAxis: const LvNumericAxis(min: 0),
      // Hover, or long-press on a touch screen, to read every series at once.
      trackballBehavior: LvTrackballBehavior(
        builder: (context, hit) => _StepsCard(hit: hit),
      ),
      series: [
        LvAreaSeries(name: 'Steps', data: _stepData),
        LvLineSeries(name: 'Goal', data: _goalData),
      ],
    );
    // --8<-- [end:chart]
  }
}

// --8<-- [start:builder]
/// Your own box: [LvChartHit] has each series' point, value and colour.
class _StepsCard extends StatelessWidget {
  const _StepsCard({required this.hit});

  final LvChartHit hit;

  @override
  Widget build(BuildContext context) {
    final steps = hit.points.first.y;
    final goal = hit.points.last.y;
    final reached = steps >= goal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: reached ? const Color(0xFF00664A) : const Color(0xFF9A3412),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '${hit.xText}: ${steps.round()} steps\n'
        '${reached ? 'Goal reached' : '${(goal - steps).round()} to go'}',
        style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 13),
      ),
    );
  }
}
// --8<-- [end:builder]
