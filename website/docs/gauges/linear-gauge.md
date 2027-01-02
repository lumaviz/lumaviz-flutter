---
title: Flutter linear gauge
description: Build a Flutter linear gauge with Lumaviz, horizontal or vertical. Fuel, battery and volume gauges and thermometers, with range bands, bars, markers and annotations.
image: images/linear-gauges.png
---

# Linear gauge

!!! tip "Try every option"
    Change the linear gauge with controls and copy the code it writes, in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/linear-gauge).

## Level

A bar on a scale, a band for the low end, and a marker for a limit:

[[sample gauges/linear_levels:gauge]]

## Range slider

Two handles you can drag, with a bar between them:

[[sample gauges/slider:gauge]]

## Thermometer

Upright, with a second axis for the same values in another unit:

[[sample gauges/thermometer:gauge]]

## Orientation and direction

`orientation: Axis.vertical` stands the gauge up. A horizontal axis runs from left to right, or from right to left in right-to-left text, like a slider; a vertical one runs from bottom to top. `inverted: true` on an axis reverses either, such as a depth gauge that grows downwards.

## Linear axes

An `LvLinearAxis` takes the same `min`, `max`, `tickCount`, `minorTickCount`, `formatter`, colours, label style and `ranges` as an arc axis, plus:

- `tickPosition`: ticks `inside` the line (the default), `outside` it, or `cross`ing it.
- `labelPosition`: labels `inside` (the default) or `outside`.
- `inverted`: values grow the other way.

**Inside** is below a horizontal line and right of a vertical one, whatever the text direction. It's also where a positive `offset` on a band, pointer or annotation moves, so put a bar at a negative offset to keep it clear of the labels. A hidden axis line keeps its room; `lineWidth: 0` drops it. Several axes stack across the gauge in order, `axisSpacing` apart, such as °C above the line and °F below it.

## Size

The gauge is as long as its constraints allow (240 logical pixels when unbounded) and as thick as its axes, labels and pointers need, like a slider. Annotations take no room of their own, so leave room for any that sit away from the axes.

Linear gauges take markers and bars. Needles are for the radial gauge.

## Options

### LvLinearGauge

[[options LvLinearGauge]]

### LvLinearAxis

[[options LvLinearAxis]]
