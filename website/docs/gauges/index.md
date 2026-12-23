---
title: "Flutter gauges: radial and linear"
description: Radial and linear gauges for Flutter with Lumaviz. Speedometers, thermostats, progress rings, fuel and battery gauges, with range bands, needles, markers, bars, animation and dragging.
image: radial-gauges.png
---

# Gauges

!!! tip "Try it live"
    Change every option of both gauges and copy the code in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/radial-gauge).

`lumaviz_gauges` draws radial and linear gauges: speedometers, dials, progress rings, thermometers, fuel and battery levels, and sliders.

```sh
flutter pub add lumaviz_gauges
```

<video autoplay muted loop playsinline width="800" poster="../assets/images/radial-gauges.png" aria-label="A speedometer needle and a fuel bar animating to new values">
  <source src="../assets/clips/gauges.mp4" type="video/mp4">
</video>

| Gauge | For |
| --- | --- |
| [`LvRadialGauge`](radial-gauge.md) | Dials along an arc or a full circle: speed, temperature, progress |
| [`LvLinearGauge`](linear-gauge.md) | Straight scales, horizontal or vertical: fuel, battery, volume, thermometers |

Both take axes, pointers and annotations:

- **Axes** draw the scale: a line, ticks on round values, labels and coloured range bands.
- **Pointers** show values: [needles, markers and bars](pointers.md), which animate to new values and can be dragged.
- **Annotations** place your own widgets, such as a value in the middle of a dial.

A gauge paints its axes once in a layer of their own and its pointers in another, so an animating pointer repaints only the pointer layer. Gauges follow the theme and the platform's text size, read as sliders to screen readers when draggable, and take keyboard input.

![Radial gauges](../assets/images/radial-gauges.png)

![Linear gauges](../assets/images/linear-gauges.png)
