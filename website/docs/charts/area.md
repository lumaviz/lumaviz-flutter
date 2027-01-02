---
title: Flutter area chart
description: Draw a Flutter area chart filled down to a baseline, with overlapping series, your own fill colour or a gradient. Code to copy and every option.
image: images/line-area-step.png
---

# Area chart

A line with the space under it filled. Use it for amounts over time, where the size matters as much as the trend.

[[sample charts/area:chart]]

Later series sit on top, so put the smaller one last. The fill is the series colour at 25% opacity, which lets the one below show through.

## Baseline

An area fills down, or up, to its `baseline`, which is 0. The y-axis always includes it. Move it to show what lies above and below a target:

```dart
LvAreaSeries(name: 'Balance', data: balance, baseline: 1000)
```

## Gradient fill

`fillColor` sets one colour. For a gradient, use a [renderer](custom-renderers.md):

[[sample charts/gradient_area:renderer]]

```dart
LvAreaSeries(name: 'Load', data: load, renderer: const GradientAreaRenderer())
```

## Options

[[options LvAreaSeries]]
