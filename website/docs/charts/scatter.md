---
title: Flutter scatter chart
description: Draw a Flutter scatter chart, or scatter plot, with points in any order, circle and square markers, tooltips, and zoom on both axes, over up to a million points. Code to copy and every option.
image: images/scatter.png
---

# Scatter chart

A marker at each point. Use it to see how two measures relate, and where points gather.

[[sample charts/scatter:chart]]

## Points in any order

Scatter points don't need sorting. Say so on the data:

```dart
LvXYColumns(x: heights, y: weights, sortedByX: false)
```

## Large data

The chart draws at most one marker on each pixel, so 20,000 or 1,000,000 points cost about the same to draw. Finding the point under the pointer reads unsorted data in full, about 3 ms at a million points on a Mac. Sort by x where you can.

## Options

[[options LvScatterSeries]]
