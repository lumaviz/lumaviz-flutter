---
title: Flutter linear gauge
description: Build a Flutter linear gauge with Lumaviz, horizontal or vertical. Fuel, battery and volume gauges and thermometers, with range bands, bars, markers and annotations.
image: linear-gauges.png
---

# Linear gauge

!!! tip "Try it live"
    Change every option of the linear gauge and copy the code in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/linear-gauge).

![A fuel gauge, a volume control and a vertical thermometer](../assets/images/linear-gauges.png)

```dart
LvLinearGauge(
  semanticLabel: 'Battery',
  axes: const <LvLinearAxis>[
    LvLinearAxis(ranges: <LvRangeBand>[LvRangeBand(from: 0, to: 20)]),
  ],
  pointers: <LvPointer>[
    LvGaugeBar(value: charge, thickness: 10),
    LvGaugeMarker(
      value: charge,
      shape: LvGaugeMarkerShape.triangle,
      offset: 14,
    ),
  ],
  annotations: <LvLinearAnnotation>[
    LvLinearAnnotation(
      value: charge,
      offset: -18,
      child: Text('${charge.round()} %'),
    ),
  ],
)
```

## Orientation and direction

`orientation: Axis.vertical` stands the gauge up. A horizontal axis runs from left to right, or from right to left in right-to-left text, like a slider; a vertical one runs from bottom to top. `inverted: true` on an axis reverses either, such as a depth gauge that grows downwards.

## Linear axes

An `LvLinearAxis` takes the same `min`, `max`, `tickCount`, `minorTickCount`, `formatter`, colours, label style and `ranges` as an arc axis, plus:

- `tickPosition`: ticks `inside` the line (the default), `outside` it, or `cross`ing it.
- `labelPosition`: labels `inside` (the default) or `outside`.
- `inverted`: values grow the other way.

**Inside** is below a horizontal line and right of a vertical one, whatever the text direction. It's also where a positive `offset` on a band, pointer or annotation moves, so put a bar at a negative offset to keep it clear of the labels. Several axes stack across the gauge in order, `axisSpacing` apart, such as °C above the line and °F below it.

## Size

The gauge is as long as its constraints allow (240 logical pixels when unbounded) and as thick as its axes, labels and pointers need, like a slider. Annotations take no room of their own, so leave room for any that sit away from the axes.

Linear gauges take markers and bars. Needles are for the radial gauge.
