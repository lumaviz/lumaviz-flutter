---
title: Custom Flutter chart renderers
description: Draw a Flutter chart series your own way with Lumaviz renderers. Gradient lines, lollipops, candles or error bars, with the chart's axes, zoom, trackball and legend still working.
image: images/custom-renderers.png
---

# Your own chart type

Any series can be drawn your own way by giving it an `LvSeriesRenderer`. `LvCustomSeries` is a series that only its renderer draws.

[[sample charts/lollipop:renderer]]

Give the renderer to a series:

[[code charts/lollipop:chart]]

## What `paint` gets

`paint` gets the canvas, clipped to the plot, and an `LvSeriesPaintContext`:

| Member | Gives |
| --- | --- |
| `series`, `seriesIndex`, `data` | The series, its options, and its points read in place |
| `color`, `theme`, `textDirection`, `textScaler` | The resolved colour and theme tokens, and what labels need |
| `plotRect`, `xRange`, `yRange`, `window` | The plot and the visible ranges |
| `mapX`, `mapY` | A data value's pixel position, log axes included |
| `visibleStart`, `visibleEnd` | The visible points' indices, found by binary search |
| `project()` | The visible points as screen (x, y) pairs, reduced per pixel column as the built-in line does |
| `smallestXGap` | The smallest gap between x values in pixels, for a bar or candle width |
| `paintDefault(canvas)` | The series type's own drawing, to draw on top of it |

## Candlestick

Wicks and bodies, from prices looked up by the point's index:

[[sample charts/candlestick:renderer]]

[[code charts/candlestick:chart]]

## Draw on top of the built-in drawing

`paintDefault` draws the series as usual. Call it first, then add your own, such as a [label on each bar](bar.md#value-labels).

## More to copy

[[cards charts/dashed_line charts/gradient_area charts/bar_negative charts/bar_labels]]

## Keep it fast

- `paint` runs on every frame the chart paints. Read only the points from `visibleStart` to `visibleEnd`, or draw what `project()` returns. Then a renderer over a million points costs about what the built-in line does.
- Give the renderer a `const` constructor and, if it has fields, `==` and `hashCode`. A rebuilt chart with an equal series then doesn't repaint.

## What stays the same

The axes fit the points as for the series type. The trackball and tooltip find the points where the data puts them. The legend shows the swatch that `paintSwatch` paints, or the type's own. To draw beyond the points, such as error bars, give the axes a `min` and `max` with room.

`LvCustomSeries` takes points in any order, marked `sortedByX: false`. All of them then count as visible, and `project()`, which needs sorted data, throws.

## Options

[[options LvCustomSeries]]
