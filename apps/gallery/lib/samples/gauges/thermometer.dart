import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

class ThermometerSample extends StatelessWidget {
  const ThermometerSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:gauge]
    return const Center(
      child: LvLinearGauge(
        semanticLabel: 'Temperature',
        orientation: Axis.vertical,
        axes: [
          LvLinearAxis(
            min: -20,
            max: 40,
            tickCount: 6,
            lineWidth: 16,
            formatter: LvNumberFormatter(suffix: ' °C'),
            labelPosition: LvGaugeLabelPosition.outside,
            tickPosition: LvGaugeTickPosition.outside,
          ),
          // The same temperatures in Fahrenheit, on the other side.
          LvLinearAxis(
            min: -4,
            max: 104,
            tickCount: 6,
            lineWidth: 2,
            formatter: LvNumberFormatter(suffix: ' °F'),
          ),
        ],
        pointers: [
          LvGaugeBar(
            value: 23,
            color: Color(0xFFD55E00),
            strokeCap: StrokeCap.round,
          ),
        ],
      ),
    );
    // --8<-- [end:gauge]
  }
}
