---
title: Flutter bar chart
description: Draw a Flutter bar chart, or column chart, by category, month or number, with tooltips, value labels, negative values, rounded corners and your own colours. Code to copy and every option.
image: images/bar.png
---

# Bar chart

A bar for each point, from a baseline up to its value. Use it to compare amounts.

[[sample charts/bar:chart]]

On an [`LvCategoryAxis`](axes.md#category-axis), a point's x is the index of its category: 0 for the first label, 1 for the next.

## Width

A bar fills `widthFactor` of the gap between neighbouring x values: 0.7 by default, and 1 for bars that touch. The x-axis leaves half a gap at each end, so the outer bars fit.

Bars work on a date-time axis too. With a bar a day, a gap is a day wide.

## Value labels

To write each value above its bar, let a [renderer](custom-renderers.md) draw the bars as usual and then the text:

[[sample charts/bar_labels:chart]]

[Full source, with the renderer](https://github.com/lumaviz/lumaviz-flutter/blob/main/apps/gallery/lib/samples/charts/bar_labels.dart)

## Negative values, rounded corners

Bars below the baseline point down. This renderer also rounds them and colours each by its sign:

[[sample charts/bar_negative:chart]]

[Full source, with the renderer](https://github.com/lumaviz/lumaviz-flutter/blob/main/apps/gallery/lib/samples/charts/bar_negative.dart)

## Options

[[options LvBarSeries]]

Bars side by side and stacked bars aren't built in yet.
