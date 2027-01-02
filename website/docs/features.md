---
title: Features of the Lumaviz Flutter charts, data grid and gauges
description: What Lumaviz has and what it doesn't have yet. Chart types, axes, interaction, data grid features, gauges, theming, accessibility and platforms.
---

# Features

Every line links to the page that explains it. What's missing is [listed too](#not-there-yet).

## Charts

| | |
| --- | --- |
| Chart types | [Line](charts/line.md), [area](charts/area.md), [step line](charts/step.md), [bar](charts/bar.md), [scatter](charts/scatter.md), any [mix of them](charts/combination.md), [sparklines](charts/sparklines.md) |
| Your own types | [Candlestick, lollipop, dashed, gradient](charts/custom-renderers.md) and anything else you can draw on a canvas |
| Axes | [Numeric, logarithmic, date-time and category](charts/axes.md), [titles](charts/axes.md#axis-titles), your own label formats, fixed or fitted ranges |
| Interaction | [Zoom and pan](charts/zoom-and-pan.md) by pinch, wheel, trackpad, drag and keyboard; [trackball and tooltip](charts/trackball-and-tooltip.md); a [legend](charts/legend.md) that hides series; charts that move together |
| Data | Typed lists, your own objects, or values by index, [read in place](charts/index.md#data); [gaps](charts/series.md#missing-values) where a value is missing; [live streams](charts/real-time.md) in a ring buffer |
| Large data | [A million points](charts/large-datasets.md) inside a 120 Hz frame; exact per-pixel thinning, or LTTB |

## Data grid

| | |
| --- | --- |
| Rows | [Your own list, or cells by index](grid/data-and-columns.md); rows [as tall as their text](grid/columns-and-headers.md#rows-that-fit-their-text); rows that [change in place](grid/data-and-columns.md#rows-that-change) |
| Columns | Typed values, formats, [any widget in a cell](grid/data-and-columns.md#widgets-in-cells); [pinned](grid/columns-and-headers.md#pinned-columns-and-frozen-rows), [resized and moved](grid/columns-and-headers.md#resize-and-move-columns) |
| Headers | [Stacked](grid/columns-and-headers.md#stacked-headers) over groups of columns, in any number of levels |
| Finding rows | [Sort, filter and search](grid/sort-filter-search.md), off the UI thread; [groups](grid/groups.md) that collapse |
| Working with rows | [Selection](grid/selection-and-keyboard.md) by touch, mouse and keys; [editing](grid/editing.md) with validation and your own editors |
| Output | [Pages](grid/pages-and-csv.md) with a pager, and [CSV export](grid/pages-and-csv.md#csv-export) as a stream |

## Gauges

| | |
| --- | --- |
| Kinds | [Radial](gauges/radial-gauge.md), from a short arc to a full circle, and [linear](gauges/linear-gauge.md), across or up |
| Scales | Several axes on one gauge, ticks on round values, coloured bands, your own label formats |
| Pointers | [Needles, markers and bars](gauges/pointers.md), animated, draggable, or painted by you |
| Annotations | Any widget, at an angle or a value |

## Everywhere

| | |
| --- | --- |
| Platforms | Android, iOS, web, Windows, macOS and Linux, on Flutter 3.47 and later |
| Theming | [One theme for every component](theming.md), dark mode, and adapters for Material and Cupertino |
| Accessibility | [Keyboard, screen readers, touch targets, text size, reduced motion](accessibility.md) |
| Languages | Right-to-left layout, and [formatters](charts/axes.md#label-formats) you can back with `intl` |

## Not there yet

- **Charts:** pie and donut charts, grouped and stacked bars, curved lines, bubbles sized by a value, a second y-axis, and shaded bands or notes on the plot. Some you can draw today with a [renderer](charts/custom-renderers.md).
- **Data grid:** groups inside groups, sums for a group, a filter menu in the header, selecting cells or columns, copy and paste, and Excel or PDF export.
- **Other components:** no calendar, map or tree map.

Missing something you need? [Open an issue](https://github.com/lumaviz/lumaviz-flutter/issues) and say what for.
