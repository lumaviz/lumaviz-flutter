---
title: Flutter radial gauge
description: Build a Flutter radial gauge, speedometer, dial or progress ring with Lumaviz. Arc axes, range bands, needles, markers, bars and annotations.
image: radial-gauges.png
---

# Radial gauge

!!! tip "Try it live"
    Change every option of the radial gauge and copy the code in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/radial-gauge).

![A speedometer, a thermostat and a progress ring](../assets/images/radial-gauges.png)

## A speedometer

```dart
LvRadialGauge(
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
  pointers: <LvPointer>[LvGaugeNeedle(value: speed)],
  annotations: <LvRadialAnnotation>[
    LvRadialAnnotation(
      angle: 180,
      radius: 0.45,
      child: Text('${speed.round()} km/h'),
    ),
  ],
)
```

Bands without a colour take the theme's green, orange and red in turn.

## A thermostat

```dart
LvRadialGauge(
  semanticLabel: 'Thermostat',
  axes: const <LvArcAxis>[
    LvArcAxis(min: 10, max: 30, startAngle: -120, sweepAngle: 240),
  ],
  pointers: <LvPointer>[
    LvGaugeBar(value: setpoint, strokeCap: StrokeCap.round),
    LvGaugeMarker(
      value: setpoint,
      draggable: true,
      step: 0.5,
      semanticLabel: 'Setpoint',
      onChanged: (double v) => setState(() => setpoint = v),
    ),
  ],
  annotations: <LvRadialAnnotation>[
    LvRadialAnnotation(child: Text('${setpoint.toStringAsFixed(1)} °C')),
  ],
)
```

## A progress ring

```dart
LvRadialGauge(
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
  pointers: <LvPointer>[LvGaugeBar(value: progress, strokeCap: StrokeCap.round)],
  annotations: <LvRadialAnnotation>[
    LvRadialAnnotation(child: Text('${(progress * 100).round()}%')),
  ],
)
```

## Arc axes

Angles are in degrees, clockwise from 12 o'clock. The default axis runs from 0 to 100 over 270°, from -135° to 135°, leaving a gap at the bottom. A half circle is `LvArcAxis(startAngle: -90, sweepAngle: 180)`; a negative sweep runs anticlockwise.

- Ticks fall on round values: about `tickCount`, with `minorTickCount` minor ticks between each pair. Labels that would overlap are thinned.
- `formatter:` takes any `LvFormatter<double>`, such as `LvNumberFormatter(suffix: ' %')`. It also formats the values screen readers announce.
- `radius` places the axis as a fraction of the gauge's radius. Give several axes different radii to nest them, such as km/h outside and mph inside.
- `tickPosition` puts ticks `inside` the arc (the default), `outside` it or `cross`ing it, and `labelPosition` puts labels `inside` or `outside`.

## Size

The gauge fills its box and centres its arcs. Where a direction is unbounded, such as the height in a column, it takes the shape of its arcs: a half circle is about twice as wide as it is tall.
