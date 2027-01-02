---
title: Flutter data grid and table for a million rows
description: A free Flutter data grid and table widget that scrolls a million rows. Sort, filter, search, group, select, edit, pinned rows and columns, stacked headers, pages, CSV export and right-to-left layout, on Flutter's widgets layer.
image: images/grid.png
---

# Data grid

`lumaviz_grid` is a data grid, or table widget, for Flutter. `LvDataGrid` reads your rows where they already live and builds widgets only for the cells on screen, so a million rows cost the same per frame as a hundred.

```sh
flutter pub add lumaviz_grid lumaviz_core
```

[[sample grid/basic:grid]]

A tap on a header sorts by its column. Drag a header's edge to resize the column, or drag the header to move it. The arrow keys move from cell to cell.

## A million rows

The sample below holds up to a million orders in typed lists, 16 MB in all. Sort it, search it, group it, edit it.

[[sample grid/million]]

In a browser, a text sort over a million rows pauses the page for a moment: the web gives Flutter no background isolate. In a native app the sort runs off the UI thread. [Measured speeds](performance.md).

## What it does

[[cards grid/sort_filter grid/groups grid/pinned grid/stacked_headers grid/cell_builders grid/editing grid/selection grid/row_heights grid/pages grid/csv grid/right_to_left]]

## How it's built

The grid keeps no object per row or cell. A sort, a filter, a search or a grouping gives an `Int32List` of row indices; your list is never copied or reordered. Selection is one bit per row. The grid runs on its own viewport, built on Flutter's `TwoDimensionalViewport`, and imports only `package:flutter/widgets.dart`, so it fits any design system.

## The controller

The order, the filters, the grouping, the selection, the column widths and order, and the page live in an `LvGridController`. Keep one to read or change any of them from code, and to tell the grid about [rows that change](data-and-columns.md#rows-that-change):

```dart
final controller = LvGridController();

controller.sortBy('total', ascending: false);
controller.search = 'lima';
controller.rowsInserted(0, 1); // after you insert a row at the top
```

A grid without one keeps its own.

## Options of the grid

[[options LvDataGrid]]

`LvDataGrid.indexed` takes `rowCount` and `cellValue` in place of `rows`.
