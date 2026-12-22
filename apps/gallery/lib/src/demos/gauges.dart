import 'package:flutter/widgets.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

import '../theme.dart';
import '../widgets.dart';

/// A speedometer, a draggable setpoint and a progress ring.
class RadialGaugeDemo extends StatefulWidget {
  const RadialGaugeDemo({super.key});

  @override
  State<RadialGaugeDemo> createState() => _RadialGaugeDemoState();
}

class _RadialGaugeDemoState extends State<RadialGaugeDemo> {
  double _speed = 72;
  double _setpoint = 21;
  double _progress = 0.35;

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    final TextStyle big = TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      color: colors.text,
    );
    return PanelGrid(
      height: 340,
      children: <Widget>[
        DemoPanel(
          title: 'Speedometer',
          caption: 'Ranges, a needle and an annotation. New values animate.',
          actions: <Widget>[
            GalleryButton(
              label: 'Slower',
              onPressed: () =>
                  setState(() => _speed = (_speed - 25).clamp(0, 200)),
            ),
            const SizedBox(width: 8),
            GalleryButton(
              label: 'Faster',
              onPressed: () =>
                  setState(() => _speed = (_speed + 25).clamp(0, 200)),
            ),
          ],
          child: LvRadialGauge(
            semanticLabel: 'Speed',
            axes: const <LvArcAxis>[
              LvArcAxis(
                max: 200,
                ranges: <LvRangeBand>[
                  LvRangeBand(from: 0, to: 120),
                  LvRangeBand(from: 120, to: 160),
                  LvRangeBand(from: 160, to: 200),
                ],
              ),
            ],
            pointers: <LvPointer>[LvGaugeNeedle(value: _speed)],
            annotations: <LvRadialAnnotation>[
              LvRadialAnnotation(
                angle: 180,
                radius: 0.45,
                child: Text('${_speed.round()} km/h', style: big),
              ),
            ],
          ),
        ),
        DemoPanel(
          title: 'A setpoint you can drag',
          caption:
              'Drag the marker, or focus it and use the arrow keys. It snaps '
              'to half degrees.',
          child: LvRadialGauge(
            semanticLabel: 'Thermostat',
            axes: const <LvArcAxis>[
              LvArcAxis(min: 10, max: 30, startAngle: -120, sweepAngle: 240),
            ],
            pointers: <LvPointer>[
              LvGaugeBar(value: _setpoint, strokeCap: StrokeCap.round),
              LvGaugeMarker(
                value: _setpoint,
                draggable: true,
                step: 0.5,
                semanticLabel: 'Setpoint',
                size: 22,
                onChanged: (double v) => setState(() => _setpoint = v),
              ),
            ],
            annotations: <LvRadialAnnotation>[
              LvRadialAnnotation(
                child: Text('${_setpoint.toStringAsFixed(1)} °C', style: big),
              ),
            ],
          ),
        ),
        DemoPanel(
          title: 'Progress ring',
          caption: 'A full circle with no ticks or labels, and a bar pointer.',
          actions: <Widget>[
            GalleryButton(
              label: 'Step',
              onPressed: () => setState(
                () => _progress = _progress >= 1
                    ? 0
                    : (_progress + 0.15).clamp(0, 1).toDouble(),
              ),
            ),
          ],
          child: LvRadialGauge(
            semanticLabel: 'Upload progress',
            axes: const <LvArcAxis>[
              LvArcAxis(
                max: 1,
                startAngle: 0,
                sweepAngle: 360,
                showTicks: false,
                showLabels: false,
                lineWidth: 14,
              ),
            ],
            pointers: <LvPointer>[
              LvGaugeBar(value: _progress, strokeCap: StrokeCap.round),
            ],
            annotations: <LvRadialAnnotation>[
              LvRadialAnnotation(
                child: Text('${(_progress * 100).round()}%', style: big),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
