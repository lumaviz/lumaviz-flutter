---
title: Zoom and pan in Flutter charts
description: Pinch to zoom, mouse wheel zoom and drag to pan in Flutter charts with Lumaviz, smooth over a million points. Drive the view from code with LvChartController.
image: line-million.png
---

# Zoom and pan

!!! tip "Try it live"
    Change every option of zoom and pan and copy the code in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart).

<video autoplay muted loop playsinline width="800" poster="../../assets/images/line-million.png" aria-label="Zooming into one million points, panning, and zooming out">
  <source src="../../assets/clips/zoom-pan.mp4" type="video/mp4">
</video>

Zooming and panning are off until a chart is given behaviours:

```dart
final LvChartController controller = LvChartController();

LvCartesianChart(
  controller: controller,
  zoomBehavior: const LvZoomBehavior(), // pinch, trackpad and mouse wheel
  panBehavior: const LvPanBehavior(),   // drag, two-finger trackpad, sideways wheel
  series: series,
)
```

| Input | Does |
| --- | --- |
| Pinch, or trackpad pinch | Zooms around the fingers |
| Mouse wheel | Zooms around the pointer |
| Drag, two fingers on a trackpad, sideways wheel | Pans a zoomed chart |
| + and -, arrow keys, Home | Zoom, pan and reset from the keyboard |
| Screen reader increase and decrease | Zooms in and out around the middle |
| Screen reader scroll | Pans by half the plot |

Both act on the x-axis unless given `axes: LvAxes.y` or `LvAxes.both`. Zooming stops at `maxZoom` and never goes further out than the axes' own ranges, and panning stops at their edges. With an x-only pan, a vertical drag still scrolls a list the chart is in.

## Driving the view from code

The controller holds the visible ranges in data values: milliseconds on a date-time axis, indices on a category axis.

```dart
controller.xRange = (100, 200); // show part of the data
controller.yRange = (0, 50);
controller.reset();             // show it all again
controller.addListener(() => print(controller.xRange)); // follow the user
```

Give two charts the same controller to keep them in step. Moving the view through the controller rebuilds nothing and costs the same as a pan.

By default the y-axis keeps the whole data's range while x zooms. To fit y to the points in view, give the y-axis `fitVisible: true`:

```dart
LvCartesianChart(
  yAxis: const LvNumericAxis(fitVisible: true), // or LvLogAxis(fitVisible: true)
  zoomBehavior: const LvZoomBehavior(),
  panBehavior: const LvPanBehavior(),
  series: series,
)
```

The fit takes the shown series' points between the x-axis ends, and the point just past each end, so lines leaving the plot stay inside it; bar and area baselines count. It also fits a chart that follows live data to its newest points. A y range on the controller, from zooming or panning y, wins over it, and `min` and `max` still fix their ends. Sorted data is searched rather than read whole (large `LvXYColumns` through their block summary), so it stays cheap at a million points; data in any order (`sortedByX: false`) keeps its whole range.

## Keyboard

A chart with a zoom, pan, trackball or tooltip behaviour takes focus with Tab and shows a focus ring while it has keyboard focus.

| Key | Does |
| --- | --- |
| + or = | Zooms in around the centre |
| - | Zooms out |
| Arrow keys | Pan by a tenth of the plot |
| Home or 0 | Shows everything again, like `controller.reset()` |

See [Trackball and tooltip](trackball-and-tooltip.md#keyboard) for stepping through points from the keyboard.
