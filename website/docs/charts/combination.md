---
title: Flutter combination chart with bars and lines
description: Mix bars, lines, areas and markers in one Flutter chart with Lumaviz, such as sales with a moving average and a target line. Code to copy.
image: images/line-area-step.png
---

# Combination chart

Any series can share a chart. Here, bars for the amounts, a line for their average, and one for the target.

[[sample charts/combination:chart]]

- **Order.** Series draw in the order you list them, so lines go after bars.
- **Axes.** All series share the x-axis and the y-axis, which fit the visible ones together. A second y-axis isn't there yet.
- **Values.** The [trackball](trackball-and-tooltip.md) lists every series at the pointer's x.
- **Hiding.** A tap on a [legend](legend.md) item hides its series, and the axes fit the rest.

## A target line

A straight line is a line series with two points:

```dart
LvLineSeries(
  name: 'Target',
  data: LvXYIndexed(length: 2, x: (i) => i == 0 ? 1 : 16, y: (i) => 75),
)
```
