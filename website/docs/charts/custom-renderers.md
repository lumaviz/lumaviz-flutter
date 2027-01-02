---
title: Custom Flutter chart renderers
description: Draw a Flutter chart series your own way with Lumaviz renderers. Gradient lines, lollipops, candles or error bars, with the chart's axes, zoom, trackball and legend still working.
image: custom-renderers.png
---

# Custom renderers

![A gradient line and a lollipop series, both drawn by custom renderers](../assets/images/custom-renderers.png)

Any series can be drawn your own way by giving it an `LvSeriesRenderer`. `LvCustomSeries` is a series that only its renderer draws.

```dart
class LollipopRenderer extends LvSeriesRenderer {
  const LollipopRenderer();

  @override
  void paint(Canvas canvas, LvSeriesPaintContext context) {
    final Paint stem = Paint()
      ..color = context.color
      ..strokeWidth = 1;
    final Paint head = Paint()..color = context.color;
    final double base = context.mapY(0);
    final LvXYData data = context.data;
    for (int i = context.visibleStart; i < context.visibleEnd; i++) {
      final Offset top = Offset(
        context.mapX(data.xAt(i)),
        context.mapY(data.yAt(i)),
      );
      canvas
        ..drawLine(Offset(top.dx, base), top, stem)
        ..drawCircle(top, 3, head);
    }
  }
}

LvCartesianChart(
  series: <LvCartesianSeries>[
    LvCustomSeries(name: 'Orders', data: orders, renderer: const LollipopRenderer()),
    // A built-in series drawn another way:
    LvLineSeries(name: 'Trend', data: trend, renderer: const DashedRenderer()),
  ],
)
```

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

## Missing values

A [missing value](series.md#missing-values) reaches your renderer as a y that isn't finite, from `project()` as from the data. Start a new line after it. One such coordinate in a `Path` can make the whole path vanish, without an error:

```dart
final Float32List points = context.project();
final Path path = Path();
bool drawing = false;
for (int i = 0; i < points.length; i += 2) {
  final double y = points[i + 1];
  if (!y.isFinite) {
    drawing = false;
  } else if (drawing) {
    path.lineTo(points[i], y);
  } else {
    path.moveTo(points[i], y);
    drawing = true;
  }
}
```

## Keep it fast

- `paint` runs on every frame the chart paints. Read only the points from `visibleStart` to `visibleEnd`, or draw what `project()` returns. Then a renderer over a million points costs about what the built-in line does.
- Give the renderer a `const` constructor and, if it has fields, `==` and `hashCode`. A rebuilt chart with an equal series then doesn't repaint.

## What stays the same

The axes fit the points as for the series type. The trackball and tooltip find the points where the data puts them. The legend shows the swatch that `paintSwatch` paints, or the type's own. To draw beyond the points, such as error bars, give the axes a `min` and `max` with room.
