---
title: "Lumaviz: free, fast Flutter charts, data grid and gauges"
description: Lumaviz is a free, open-source Flutter library of charts, a data grid and gauges for large datasets. Line, area, bar, scatter and step charts over a million points, a data table that sorts, filters and groups a million rows, and radial and linear gauges.
hide:
  - navigation
  - toc
---

<div class="lv-hero" markdown>

# Flutter charts, data grid and gauges that stay fast

Draw a million points, scroll a million rows, stream a thousand readings a second. Free and open source under BSD-3-Clause, with no licence key, on Flutter's widgets layer, so they fit any design system.

[Get started](getting-started.md){ .md-button .md-button--primary } [Browse the catalogue](catalogue.md){ .md-button } [Open the live demo](https://lumaviz.github.io/lumaviz-flutter/demo/){ .md-button }

</div>

[[sample showcase/shop_dashboard]]

## Charts

Line, area, step, bar and scatter series in any mix, four kinds of axis, zoom, trackball, legend and live data. [All about charts](charts/index.md).

[[cards charts/line charts/area charts/bar charts/scatter charts/combination charts/candlestick charts/live charts/sparkline]]

## Data grid

Sort, filter, search, group, edit and export rows that stay in your own list. [All about the data grid](grid/index.md).

[[cards grid/million grid/groups grid/cell_builders grid/pinned]]

## Gauges

Dials, rings, sliders and levels, with pointers that animate and can be dragged. [All about gauges](gauges/index.md).

[[cards gauges/speedometer gauges/thermostat gauges/progress_ring gauges/linear_levels]]

## Why Lumaviz

**Fast with a million points.** A line chart over 1,000,000 points pans and zooms in about 2 ms a frame on a Mac and 5 to 7 ms on a Pixel 7 Pro, inside a 120 Hz frame. Every number is [measured and published](performance.md), the misses too.

**Your data stays yours.** Points and rows are read where they already live, in typed lists or your own objects. Nothing is copied into chart objects.

**Free for any use.** BSD-3-Clause, the licence Flutter itself uses. No key, no sign-up, no limit on company size or revenue.

**Any design system.** The components import only `package:flutter/widgets.dart`. Two small packages take colours and type from a [Material or Cupertino](theming.md) theme.

**For everyone.** Keyboard control, screen readers, touch targets, text scaling and right-to-left layout are [built in](accessibility.md).

## Packages

| Package | What it is |
| --- | --- |
| [`lumaviz_charts`](charts/index.md) | Charts and sparklines |
| [`lumaviz_grid`](grid/index.md) | Data grid, or data table |
| [`lumaviz_gauges`](gauges/index.md) | Radial and linear gauges |
| [`lumaviz_core`](https://pub.dev/packages/lumaviz_core) | What they share: data sources, scales, formatters and theme tokens |
| [`lumaviz_material`](theming.md#material-apps), [`lumaviz_cupertino`](theming.md#cupertino-apps) | Adapters from a Material or Cupertino theme |

See [what's there, and what isn't yet](features.md).
