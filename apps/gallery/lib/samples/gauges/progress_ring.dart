import 'package:flutter/widgets.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

class ProgressRingSample extends StatelessWidget {
  const ProgressRingSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:gauge]
    // Three full circles, one inside the other, with a bar on each.
    return const LvRadialGauge(
      semanticLabel: 'Move, exercise and stand goals',
      axes: [
        LvArcAxis(
          startAngle: 0,
          sweepAngle: 360,
          showTicks: false,
          showLabels: false,
          lineWidth: 20,
        ),
        LvArcAxis(
          radius: 0.78, // a share of the gauge's radius
          startAngle: 0,
          sweepAngle: 360,
          showTicks: false,
          showLabels: false,
          lineWidth: 20,
        ),
        LvArcAxis(
          radius: 0.56,
          startAngle: 0,
          sweepAngle: 360,
          showTicks: false,
          showLabels: false,
          lineWidth: 20,
        ),
      ],
      pointers: [
        LvGaugeBar(
          value: 82,
          color: Color(0xFFD55E00),
          strokeCap: StrokeCap.round,
        ),
        LvGaugeBar(
          value: 64,
          axisIndex: 1,
          color: Color(0xFF009E73),
          strokeCap: StrokeCap.round,
        ),
        LvGaugeBar(
          value: 45,
          axisIndex: 2,
          color: Color(0xFF0072B2),
          strokeCap: StrokeCap.round,
        ),
      ],
    );
    // --8<-- [end:gauge]
  }
}
