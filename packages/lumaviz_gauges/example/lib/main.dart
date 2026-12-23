// Gauges from lumaviz_gauges, on Flutter's widgets layer alone:
//
// - a radial gauge with three range bands, a needle and a bar that animate
//   to each new reading, a marker you drag (or move with the arrow keys) to
//   set a target, and an annotation showing the value;
// - a linear gauge with a low range, a bar and a marker you drag like a
//   slider.
//
// Run it with `flutter run -d chrome`. Only the web platform is checked in:
// add another with `flutter create . --platforms macos` (or android, ios,
// windows, linux), and in the Lumaviz repository delete the
// test/widget_test.dart that adds.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

void main() => runApp(const GaugesExample());

/// The example app, in a plain [WidgetsApp].
class GaugesExample extends StatelessWidget {
  /// Creates the app.
  const GaugesExample({super.key});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'lumaviz_gauges',
    color: const Color(0xFF0072B2),
    textStyle: const TextStyle(fontSize: 14, color: Color(0xFF111827)),
    builder: (BuildContext context, Widget? child) => const ColoredBox(
      color: Color(0xFFFFFFFF),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: Center(
            child: Column(
              children: <Widget>[
                SpeedGauge(),
                SizedBox(height: 32),
                FuelGauge(),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// A speedometer with a new reading every two seconds and a target to drag.
class SpeedGauge extends StatefulWidget {
  /// Creates the gauge.
  const SpeedGauge({super.key});

  @override
  State<SpeedGauge> createState() => _SpeedGaugeState();
}

class _SpeedGaugeState extends State<SpeedGauge> {
  final math.Random _random = math.Random(7);
  late final Timer _timer;
  double _speed = 80;
  double _target = 120;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      setState(() => _speed = 40 + _random.nextDouble() * 150);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      SizedBox.square(
        dimension: 300,
        child: LvRadialGauge(
          semanticLabel: 'Speed',
          axes: const <LvArcAxis>[
            LvArcAxis(
              max: 200,
              formatter: LvNumberFormatter(),
              ranges: <LvRangeBand>[
                LvRangeBand(from: 0, to: 120),
                LvRangeBand(from: 120, to: 160),
                LvRangeBand(from: 160, to: 200),
              ],
            ),
          ],
          pointers: <LvPointer>[
            LvGaugeBar(value: _speed, thickness: 6, offset: 14),
            LvGaugeNeedle(value: _speed, semanticLabel: 'Speed'),
            LvGaugeMarker(
              value: _target,
              shape: LvGaugeMarkerShape.triangle,
              size: 18,
              offset: -14,
              color: const Color(0xFFCC79A7),
              draggable: true,
              step: 5,
              semanticLabel: 'Target speed',
              onChanged: (double value) => setState(() => _target = value),
            ),
          ],
          annotations: <LvRadialAnnotation>[
            LvRadialAnnotation(
              angle: 180,
              radius: 0.45,
              child: Text(
                '${_speed.round()} km/h',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
      Text('Target: ${_target.round()} km/h (drag the pink marker)'),
    ],
  );
}

/// A horizontal fuel gauge whose level you drag.
class FuelGauge extends StatefulWidget {
  /// Creates the gauge.
  const FuelGauge({super.key});

  @override
  State<FuelGauge> createState() => _FuelGaugeState();
}

class _FuelGaugeState extends State<FuelGauge> {
  double _fuel = 40;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      SizedBox(
        width: 300,
        child: LvLinearGauge(
          semanticLabel: 'Fuel',
          axes: const <LvLinearAxis>[
            LvLinearAxis(
              tickCount: 4,
              formatter: LvNumberFormatter(suffix: '%'),
              ranges: <LvRangeBand>[
                LvRangeBand(from: 0, to: 15, color: Color(0xFFD55E00)),
              ],
            ),
          ],
          pointers: <LvPointer>[
            LvGaugeBar(value: _fuel, thickness: 10),
            LvGaugeMarker(
              value: _fuel,
              shape: LvGaugeMarkerShape.triangle,
              offset: -14,
              draggable: true,
              step: 1,
              semanticLabel: 'Fuel level',
              onChanged: (double value) => setState(() => _fuel = value),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Text('Fuel: ${_fuel.round()}% (drag the triangle)'),
    ],
  );
}
