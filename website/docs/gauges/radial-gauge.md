---
title: Flutter radial gauge
description: Build a Flutter radial gauge, speedometer, dial or progress ring with Lumaviz. Arc axes, range bands, needles, markers, bars and annotations.
image: images/radial-gauges.png
---

# Radial gauge

!!! tip "Try every option"
    Change the radial gauge with controls and copy the code it writes, in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/radial-gauge).

## Speedometer

A needle over coloured bands, with the value as a widget in the dial:

[[sample gauges/speedometer:gauge]]

Bands without a colour take the theme's green, orange and red in turn. When `value` changes, the needle [animates](pointers.md#animation) to it.

## Thermostat

A handle you can drag, and a bar that follows it:

[[sample gauges/thermostat:gauge]]

## Progress rings

A full circle starts at the top with `startAngle: 0` and `sweepAngle: 360`. Axes with a smaller `radius` nest inside:

[[sample gauges/progress_ring:gauge]]

## Half circle

[[sample gauges/half_circle:gauge]]

## Two scales on one dial

[[sample gauges/two_scales:gauge]]

## A needle of your own

[[sample gauges/custom_needle:gauge]]

[[code gauges/custom_needle:painter]]

See [Custom painters](pointers.md#custom-painters).

## Arc axes

Angles are in degrees, clockwise from 12 o'clock. The default axis runs from 0 to 100 over 270°, from -135° to 135°, leaving a gap at the bottom. A half circle is `LvArcAxis(startAngle: -90, sweepAngle: 180)`; a negative sweep runs anticlockwise.

- Ticks fall on round values: about `tickCount`, with `minorTickCount` minor ticks between each pair. Labels that would overlap are thinned.
- `formatter:` takes any `LvFormatter<double>`, such as `LvNumberFormatter(suffix: ' %')`. It also formats the values screen readers announce.
- `radius` places the axis as a fraction of the gauge's radius. Give several axes different radii to nest them, such as km/h outside and mph inside.
- `tickPosition` puts ticks `inside` the arc (the default), `outside` it or `cross`ing it, and `labelPosition` puts labels `inside` or `outside`.

## Size

The gauge fills its box and centres its arcs. Where a direction is unbounded, such as the height in a column, it takes the shape of its arcs: a half circle is about twice as wide as it is tall.

Ticks or labels placed outside the arc shrink it to fit.

## Options

### LvRadialGauge

[[options LvRadialGauge]]

### LvArcAxis

[[options LvArcAxis]]

### LvRangeBand

[[options LvRangeBand]]
