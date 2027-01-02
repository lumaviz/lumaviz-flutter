---
title: Live demo of Flutter charts, data grid and gauges
description: Try Lumaviz Flutter charts, data grid and gauges in your browser. Zoom into a million points, stream live data, sort and group a million rows, drag gauge pointers, and change every option in the playground.
---

# Live demo and playground

The demo app runs every component in your browser. Each sample has its own page with its code beside it and a link you can share, and the search finds them by name. There are two whole screens too: a [shop dashboard](https://lumaviz.github.io/lumaviz-flutter/demo/#/showcase/shop_dashboard) and a [plant monitor](https://lumaviz.github.io/lumaviz-flutter/demo/#/showcase/plant_monitor) with live data.

[Open the demo full screen](../demo/){ .md-button .md-button--primary }

<iframe src="../demo/" title="Lumaviz demo" width="100%" height="720" style="border: 1px solid var(--md-default-fg-color--lightest); border-radius: 6px;" loading="lazy"></iframe>

## Data grid

**A million rows** shows orders in a grid, 100,000 to start, with buttons for 10,000 and 1,000,000. Sort by any column, search, group by status, select rows, edit quantities, turn on pages, switch to right to left, and export the rows as CSV. [Open it directly](https://lumaviz.github.io/lumaviz-flutter/demo/#/grid/million).

In a browser, a text sort over a million rows pauses the page for a moment: the web gives Flutter no background isolate. In a native app the sort runs off the UI thread.

## Playground

The **Playground** holds charts, sparklines and gauges with every option: pick a chart, a sparkline or a gauge, change its series, axes, interactions, pointers and theme with the controls, and copy the Dart code it writes. The code names only the options you changed.

[![The playground: a chart, its controls and the code it writes](assets/images/playground.png)](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart)

Open it on one component:

| Component | Playground |
| --- | --- |
| Cartesian chart | [Chart](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart) |
| Sparkline | [Sparkline](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/sparkline) |
| Radial gauge | [Radial gauge](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/radial-gauge) |
| Linear gauge | [Linear gauge](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/linear-gauge) |

The sliders in its controls are Lumaviz linear gauges with a draggable marker, so they take drags, the arrow keys and screen readers too.

## Source

The demo's source is in [`apps/gallery`](https://github.com/lumaviz/lumaviz-flutter/tree/main/apps/gallery). To run it locally:

```sh
git clone https://github.com/lumaviz/lumaviz-flutter
cd lumaviz-flutter/apps/gallery
flutter run -d chrome
```
