---
title: Flutter charts for large datasets
description: Flutter line, area, bar, scatter and step charts that stay fast with a million points. Numeric, log, date-time and category axes, zoom, pan, trackball, legend, real-time data and sparklines.
---

# Charts

!!! tip "Try it live"
    Change every option of the chart and copy the code in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart).

`lumaviz_charts` draws Cartesian charts (x and y axes) for small and very large datasets. One `LvCartesianChart` holds any mix of series:

```sh
flutter pub add lumaviz_charts lumaviz_core
```

<div class="grid" markdown>

[![Line, area and step series](../assets/images/line-area-step.png)](series.md)

[![A bar chart on a category axis](../assets/images/bar.png)](series.md#bar)

[![A scatter chart of 20,000 points](../assets/images/scatter.png)](series.md#scatter)

[![A date-time axis over a year of readings](../assets/images/time-axis.png)](axes.md)

[![A log axis](../assets/images/log-axis.png)](axes.md#log-axis)

[![Sparklines in KPI rows](../assets/images/sparklines.png)](sparklines.md)

</div>

| Topic | What's there |
| --- | --- |
| [Series](series.md) | Line, step, area, bar, scatter and custom series |
| [Axes](axes.md) | Numeric, log, date-time and category axes, ticks and label formats |
| [Zoom and pan](zoom-and-pan.md) | Pinch, wheel, drag and keyboard; a controller to drive the view |
| [Trackball and tooltip](trackball-and-tooltip.md) | Reading values with a mouse, a finger or the keyboard |
| [Legend](legend.md) | Showing and hiding series |
| [Real-time data](real-time.md) | Streaming thousands of points a second into a ring buffer |
| [Large datasets](large-datasets.md) | How a million points stay fast, and how to keep them fast |
| [Sparklines](sparklines.md) | Small charts for tables, tiles and text |
| [Custom renderers](custom-renderers.md) | Drawing a series your own way |

Every chart follows the nearest `LvTheme` for colours and text, and the platform's text size. In dark mode, give it dark tokens or use an adapter: see [Theming](../theming.md).

![The same chart in a dark theme](../assets/images/line-area-step-dark.png)
