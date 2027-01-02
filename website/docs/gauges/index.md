---
title: "Flutter gauges: radial and linear"
description: Radial and linear gauges for Flutter with Lumaviz. Speedometers, thermostats, progress rings, fuel and battery gauges, with range bands, needles, markers, bars, animation and dragging.
image: images/radial-gauges.png
---

# Gauges

`lumaviz_gauges` draws radial and linear gauges: speedometers, dials, progress rings, thermometers, fuel and battery levels, and sliders.

```sh
flutter pub add lumaviz_gauges
```

[[sample gauges/speedometer:gauge]]

| Gauge | For |
| --- | --- |
| [`LvRadialGauge`](radial-gauge.md) | Dials along an arc or a full circle: speed, temperature, progress |
| [`LvLinearGauge`](linear-gauge.md) | Straight scales, horizontal or vertical: fuel, battery, volume, thermometers |

Both take axes, pointers and annotations:

- **Axes** draw the scale: a line, ticks on round values, labels and coloured range bands.
- **Pointers** show values: [needles, markers and bars](pointers.md), which animate to new values and can be dragged.
- **Annotations** place your own widgets, such as a value in the middle of a dial.

## Examples

[[cards gauges/speedometer gauges/thermostat gauges/progress_ring gauges/half_circle gauges/two_scales gauges/custom_needle gauges/linear_levels gauges/slider gauges/thermometer]]

A gauge paints its axes once in a layer of their own and its pointers in another, so an animating pointer repaints only the pointer layer. Gauges follow the theme and the platform's text size, read as sliders to screen readers when draggable, and take keyboard input.

## Try every option

The playground has controls for every option of the [radial gauge](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/radial-gauge) and the [linear gauge](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/linear-gauge), and writes the code.
