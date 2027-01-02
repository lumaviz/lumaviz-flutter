import 'package:flutter/widgets.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

class ThermostatSample extends StatefulWidget {
  const ThermostatSample({super.key});

  @override
  State<ThermostatSample> createState() => _ThermostatSampleState();
}

class _ThermostatSampleState extends State<ThermostatSample> {
  double _target = 21.5;

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:gauge]
    return LvRadialGauge(
      semanticLabel: 'Thermostat',
      axes: const [
        LvArcAxis(
          min: 10,
          max: 30,
          startAngle: -120, // degrees, clockwise from 12 o'clock
          sweepAngle: 240,
          lineWidth: 14,
        ),
      ],
      pointers: [
        LvGaugeBar(value: _target, strokeCap: StrokeCap.round),
        LvGaugeMarker(
          value: _target,
          size: 28,
          draggable: true, // by touch, mouse, arrow keys or screen reader
          step: 0.5,
          semanticLabel: 'Target temperature',
          onChanged: (value) => setState(() => _target = value),
        ),
      ],
      annotations: [
        LvRadialAnnotation(
          child: Text(
            '${_target.toStringAsFixed(1)} °C',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
    // --8<-- [end:gauge]
  }
}
