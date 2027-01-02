---
title: Flutter charts and gauges FAQ
description: Answers about Lumaviz Flutter charts and gauges. Licence and commercial use, how many points a Flutter chart can handle, real-time charts, platforms, Material and Cupertino, and what's coming.
---

# FAQ

## Is Lumaviz free for commercial use?

Yes. Every package is BSD-3-Clause, the same licence as Flutter. There's no licence key, no registration, and no limit on company size, revenue or number of developers.

## How many points can a Flutter chart handle?

A Lumaviz line chart pans and zooms over 1,000,000 points in 5 to 7 ms a frame on a Pixel 7 Pro, and about 2 ms on a Mac. Drawing cost follows the chart's width rather than the number of points, because each pixel column keeps only its first, lowest, highest and last points. See [Performance](performance.md).

## Can I build a real-time chart in Flutter?

Yes. Append points to an `LvSeriesController`, a fixed-size ring buffer, and the chart redraws once per frame and follows the newest data. Five series at 1,000 points a second each take 5.5 ms a frame on a Pixel 7 Pro. See [Real-time data](charts/real-time.md).

## What happens to missing or null values?

Pass `double.nan` for a point without a value. A line or area leaves a gap there, a bar is left out, and the axes fit the values that are there. A gauge pointer without a value isn't drawn. See [Missing values](charts/series.md#missing-values).

## Which chart types are there?

Line, step line, area, bar and scatter series, which can be mixed in one chart, plus sparklines and custom series that you draw yourself. Axes can be numeric, logarithmic, date-time or category. See [Choosing a chart type](charts/series.md). Pie charts, and grouped or stacked bars, aren't there yet; [Features](features.md#not-there-yet) lists what's missing.

## Are there gauges?

Yes: radial gauges (dials, speedometers, progress rings) and linear gauges (horizontal or vertical), with range bands, needles, markers, bars, annotations, animation and dragging. See [Gauges](gauges/index.md).

## Which platforms are supported?

Android, iOS, web, Windows, macOS and Linux, on Flutter 3.47 and later.

## Do I need Material or Cupertino?

No. The components import only `package:flutter/widgets.dart`, so they work in any app. The optional `lumaviz_material` and `lumaviz_cupertino` packages take colours and text styles from your Material or Cupertino theme. See [Theming](theming.md).

## Does my data have to be copied into chart objects?

No. Charts read typed lists (`Float64List`) or your own objects through mappers, in place. Nothing is copied and no object is made per point.

## Is there a data grid or table?

Yes: [`lumaviz_grid`](grid/index.md). `LvDataGrid` is a Flutter data table for a million rows. It sorts, filters, searches and groups them, selects and edits them, pins rows and columns, shows pages, exports CSV and lays out right to left. It reads your own list or an index callback in place and keeps no object per row or cell.

## How many rows can a Flutter table handle?

A million rows and more. The grid builds widgets only for the cells on screen, so scrolling costs the same at a million rows as at a hundred: a fling over 1,000,000 rows × 20 columns takes about 2.5 ms a frame on a Mac. See [the grid's performance](grid/performance.md).

## How do I report a bug or ask for a feature?

Open an issue on [GitHub](https://github.com/lumaviz/lumaviz-flutter/issues). Contributions are welcome; see the contributing guide in the repository.
