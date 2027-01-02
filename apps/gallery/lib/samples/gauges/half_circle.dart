import 'package:flutter/widgets.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

class HalfCircleSample extends StatelessWidget {
  const HalfCircleSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:gauge]
    return const LvRadialGauge(
      semanticLabel: 'Credit score',
      axes: [
        LvArcAxis(
          min: 300,
          max: 850,
          startAngle: -90,
          sweepAngle: 180,
          showTicks: false,
          showLabels: false,
          lineWidth: 26,
          ranges: [
            LvRangeBand(from: 300, to: 580, color: Color(0xFFD55E00)),
            LvRangeBand(from: 585, to: 670, color: Color(0xFFE69F00)),
            LvRangeBand(from: 675, to: 740, color: Color(0xFF7FB800)),
            LvRangeBand(from: 745, to: 850, color: Color(0xFF009E73)),
          ],
        ),
      ],
      pointers: [
        LvGaugeMarker(
          value: 718,
          shape: LvGaugeMarkerShape.triangle,
          offset: 26, // inside the band
          size: 20,
        ),
      ],
      annotations: [
        LvRadialAnnotation(
          radius: 0.22,
          child: Text(
            '718',
            style: TextStyle(fontSize: 44, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
    // --8<-- [end:gauge]
  }
}
