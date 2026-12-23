---
title: "Lumaviz: free, fast Flutter charts and gauges"
description: Lumaviz is a free, open-source Flutter chart and gauge library for large datasets. Line, area, bar, scatter and step charts over a million points, real-time streaming, sparklines, and radial and linear gauges.
---

# Free, fast Flutter charts and gauges

Lumaviz is an open-source component library for Flutter: **charts and gauges** that stay fast with a million data points. They're free under BSD-3-Clause, with no licence key and no revenue limit, and built on Flutter's widgets layer alone, so they fit any design system.

<video autoplay muted loop playsinline width="800" poster="assets/images/line-million.png" aria-label="Zooming into a chart of one million points, then panning and zooming out">
  <source src="assets/clips/zoom-pan.mp4" type="video/mp4">
</video>

```sh
flutter pub add lumaviz_charts lumaviz_core   # charts
flutter pub add lumaviz_gauges                # gauges
```

[Get started](getting-started.md){ .md-button .md-button--primary } [Open the live gallery](gallery.md){ .md-button } [Try the playground](gallery.md#playground){ .md-button }

## Why Lumaviz

**Fast with a million points.** A line chart over 1,000,000 points pans and zooms in about 2 ms a frame on a Mac and 5 to 7 ms on a Pixel 7 Pro, inside a 120 Hz frame. The chart reads your data where it is and draws about four points per pixel column, so the cost follows the chart's width, not your data's size. See [Performance](performance.md).

**No object per point.** Points stay in your own `Float64List`s or your own model objects, read through mappers. Nothing is copied into chart objects, so memory stays flat as data grows.

**Real-time data.** A ring buffer takes thousands of points a second per series and redraws once per frame. The chart follows the newest points and stops when the user zooms or pans back. See [Real-time data](charts/real-time.md).

**Free for any use.** BSD-3-Clause, the licence Flutter itself uses. No licence key, no sign-up, no limit on company size or revenue.

**Works with any design system.** The components import only `package:flutter/widgets.dart`. Optional adapters take colours and type from a [Material or Cupertino](theming.md) theme.

**Accessible.** Keyboard control, screen reader support, platform touch targets, text scaling and contrast-checked defaults. See [Accessibility](accessibility.md).

## What's included

| Package | What it is |
| --- | --- |
| [`lumaviz_charts`](charts/index.md) | Line, area, bar, scatter and step charts; numeric, log, date-time and category axes; zoom and pan; trackball and tooltip; legend; real-time streaming; LTTB downsampling; sparklines; custom renderers |
| [`lumaviz_gauges`](gauges/index.md) | Radial and linear gauges with range bands, needles, markers, bars, annotations, animation and dragging |
| `lumaviz_core` | The shared engine: scales, data sources, formatters and theme tokens |
| [`lumaviz_material`, `lumaviz_cupertino`](theming.md) | Optional adapters from a Material or Cupertino theme |

A data grid, `lumaviz_grid`, is next.

<div class="grid" markdown>

[![A line, an area and a step series with a trackball](assets/images/line-area-step.png)](charts/series.md)

[![Radial gauges: a speedometer, a thermostat and a progress ring](assets/images/radial-gauges.png)](gauges/radial-gauge.md)

[![Bars on a category axis with a tooltip](assets/images/bar.png)](charts/series.md#bar)

[![Three sensors streaming 1,000 points a second each](assets/images/live.png)](charts/real-time.md)

</div>
