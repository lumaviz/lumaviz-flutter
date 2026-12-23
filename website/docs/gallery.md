---
title: Live gallery of Flutter charts and gauges
description: Try Lumaviz Flutter charts and gauges in your browser. Zoom into a million points, stream live data, drag gauge pointers, and change every option in the playground, with the code to copy.
---

# Live gallery

The gallery app runs in your browser: zoom and pan over a million points, watch live data stream in, drag gauge pointers, and switch between light and dark.

[Open the gallery full screen](../demo/){ .md-button .md-button--primary }

<iframe src="../demo/" title="Lumaviz gallery" width="100%" height="720" style="border: 1px solid var(--md-default-fg-color--lightest); border-radius: 6px;" loading="lazy"></iframe>

## Playground

The gallery's **Playground** page holds every component with every option: pick a chart, a sparkline or a gauge, change its series, axes, interactions, pointers and theme with the controls, and copy the Dart code it writes. The code names only the options you changed.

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

The gallery's source is in [`apps/gallery`](https://github.com/lumaviz/lumaviz-flutter/tree/main/apps/gallery). To run it locally:

```sh
git clone https://github.com/lumaviz/lumaviz-flutter
cd lumaviz-flutter/apps/gallery
flutter run -d chrome
```
