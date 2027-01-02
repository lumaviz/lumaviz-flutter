---
title: Flutter chart types and when to use them
description: Choose between Flutter line charts, area charts, bar charts, scatter plots, step lines and sparklines with Lumaviz, and mix them in one chart.
image: images/line-area-step.png
---

# Choosing a chart type

| You want to show | Use | Class |
| --- | --- | --- |
| A trend, or several to compare | [Line](line.md) | `LvLineSeries` |
| How much, over time | [Area](area.md) | `LvAreaSeries` |
| A value that holds until it changes, such as a price | [Step line](step.md) | `LvStepLineSeries` |
| Amounts side by side, by month or by category | [Bar](bar.md) | `LvBarSeries` |
| How two measures relate, or where points gather | [Scatter](scatter.md) | `LvScatterSeries` |
| An amount against its average or target | [Combination](combination.md) | Any of them, in one chart |
| A trend beside a number, in a tile or a table | [Sparkline](sparklines.md) | `LvSparkline` |
| Prices, error bars, or something of your own | [Your own type](custom-renderers.md) | `LvCustomSeries` |

[[cards charts/line charts/area charts/step charts/bar charts/scatter charts/combination charts/sparkline charts/lollipop]]

## What every series takes

- `data`: its points, [read in place](index.md#data).
- `name`: for the legend, the tooltip and screen readers.
- `color`: its colour. Without one, it takes the next in the theme's palette.
- `renderer`: [your own drawing](custom-renderers.md) in place of the built-in one.

## Line, area and step { #line-area-and-step }

Lines join the points, areas fill down to a baseline, and steps hold a value until the next point. See [Line](line.md), [Area](area.md) and [Step line](step.md).

## Bar

A bar for each point, from a baseline. See [Bar](bar.md).

## Scatter

A marker at each point, in any order. See [Scatter](scatter.md).

## Mixing series

Series draw in order, so later ones sit on top. They share the axes, which fit all the visible series together. See [Combination](combination.md).
