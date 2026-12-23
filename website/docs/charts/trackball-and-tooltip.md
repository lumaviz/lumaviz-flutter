---
title: Flutter chart trackball and tooltip
description: Show every series' value under the pointer with a trackball, or one point's value with a tooltip, in Flutter charts with Lumaviz. Works with mouse, touch, keyboard and screen readers.
image: line-area-step.png
---

# Trackball and tooltip

!!! tip "Try it live"
    Change every option of the trackball and tooltip and copy the code in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart).

<video autoplay muted loop playsinline width="800" poster="../../assets/images/line-area-step.png" aria-label="A trackball moving across a line, an area and a step series">
  <source src="../../assets/clips/trackball.mp4" type="video/mp4">
</video>

```dart
LvCartesianChart(
  trackballBehavior: const LvTrackballBehavior(),
  tooltipBehavior: const LvTooltipBehavior(),
  series: series,
)
```

| Behaviour | Shows | Mouse | Touch |
| --- | --- | --- | --- |
| `LvTrackballBehavior` | A vertical line through the nearest x, a marker on each series, and every series' value there | Hover | Long press, then move; lifting hides it |
| `LvTooltipBehavior` | The point nearest the pointer, within `hitRadius` (24 px; bars count from their edges) | Hover | Tap; a tap elsewhere hides it |

With both, hovering shows the trackball and tapping shows the tooltip. Values are formatted for their axis, more precisely than its labels: "45.7" where the labels say "40" and "50", and the full date and time on a date-time axis. A shown tooltip stays on its point as the chart zooms and pans, and screen readers announce it.

## Your own box

`builder:` replaces the box. It gets an `LvChartHit`: the points (each an `LvHitPoint` with its series, index, `x`, `y`, formatted `xText` and `yText`, position and colour), the formatted x, and where to point.

```dart
LvTooltipBehavior(
  builder: (BuildContext context, LvChartHit hit) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF111827),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(hit.xText, style: const TextStyle(color: Color(0xFFFFFFFF))),
          for (final LvHitPoint p in hit.points)
            Text(
              '${p.series.name}: ${p.yText}',
              style: TextStyle(color: p.color),
            ),
        ],
      ),
    ),
  ),
)
```

To keep the default box and add to it, return `LvChartTooltip(hit: hit)` inside your own widgets.

Colours and text come from the theme's `tooltipColor`, `tooltipTextStyle` and `trackballLineColor`.

## Keyboard

With a trackball or tooltip, a focused chart steps through the points:

| Key | Does |
| --- | --- |
| Left, Right | Step to the previous or next point; screen readers hear each one |
| Shift + Left, Right | Pan instead |
| Escape | Hide the trackball or tooltip |

The first step starts from the point nearest the centre, or from the point already shown.

## Cost

The line, markers and box are drawn on a layer above the chart, so moving the pointer never repaints the series. Finding the points is a binary search on sorted data. Unsorted data (`sortedByX: false`) is scanned in full on every move: about 3 ms at a million points on a Mac.
