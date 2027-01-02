import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

class TwoScalesSample extends StatelessWidget {
  const TwoScalesSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:gauge]
    return const LvRadialGauge(
      semanticLabel: 'Tyre pressure',
      axes: [
        LvArcAxis(
          max: 4,
          tickCount: 8,
          formatter: LvNumberFormatter(decimals: 1),
          ranges: [
            LvRangeBand(from: 0, to: 1.8, color: Color(0xFFE69F00)),
            LvRangeBand(from: 1.8, to: 2.8, color: Color(0xFF009E73)),
            LvRangeBand(from: 2.8, to: 4, color: Color(0xFFD55E00)),
          ],
        ),
        // The same arc in psi, nested inside the first.
        LvArcAxis(radius: 0.62, max: 58, tickCount: 6, lineWidth: 2),
      ],
      pointers: [LvGaugeNeedle(value: 2.3, length: 0.9, tailLength: 0.12)],
      annotations: [
        LvRadialAnnotation(angle: 180, radius: 0.34, child: Text('bar / psi')),
      ],
    );
    // --8<-- [end:gauge]
  }
}
