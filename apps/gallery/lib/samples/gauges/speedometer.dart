import 'package:flutter/widgets.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

import '../sample_button.dart';

class SpeedometerSample extends StatefulWidget {
  const SpeedometerSample({super.key});

  @override
  State<SpeedometerSample> createState() => _SpeedometerSampleState();
}

class _SpeedometerSampleState extends State<SpeedometerSample> {
  double _speed = 96;

  void _change(double by) =>
      setState(() => _speed = (_speed + by).clamp(0, 200));

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SampleButton(label: 'Slower', onPressed: () => _change(-30)),
          const SizedBox(width: 8),
          SampleButton(label: 'Faster', onPressed: () => _change(30)),
        ],
      ),
      const SizedBox(height: 12),
      Expanded(
        // --8<-- [start:gauge]
        child: LvRadialGauge(
          semanticLabel: 'Speed',
          axes: const [
            LvArcAxis(
              max: 200,
              ranges: [
                LvRangeBand(from: 0, to: 120), // green, orange and red
                LvRangeBand(from: 120, to: 160), // come from the theme
                LvRangeBand(from: 160, to: 200),
              ],
            ),
          ],
          // Change the value, and the needle animates to it.
          pointers: [LvGaugeNeedle(value: _speed)],
          annotations: [
            LvRadialAnnotation(
              angle: 180,
              radius: 0.5,
              child: Text(
                '${_speed.round()} km/h',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        // --8<-- [end:gauge]
      ),
    ],
  );
}
