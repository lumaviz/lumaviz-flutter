import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

class LinearLevelsSample extends StatelessWidget {
  const LinearLevelsSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:gauge]
    return const Center(
      child: LvLinearGauge(
        semanticLabel: 'Battery',
        axes: [
          LvLinearAxis(
            lineWidth: 24,
            tickCount: 5,
            formatter: LvNumberFormatter(suffix: '%'),
            ranges: [LvRangeBand(from: 0, to: 20, color: Color(0xFFF2C4A8))],
          ),
        ],
        pointers: [
          LvGaugeBar(value: 64, thickness: 14, color: Color(0xFF009E73)),
          LvGaugeMarker(
            value: 80, // where charging stops
            shape: LvGaugeMarkerShape.triangle,
            offset: -20,
            size: 14,
          ),
        ],
        annotations: [
          LvLinearAnnotation(value: 80, offset: -42, child: Text('Limit')),
        ],
      ),
    );
    // --8<-- [end:gauge]
  }
}
