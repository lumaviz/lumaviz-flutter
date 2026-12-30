---
title: Flutter data grid and table for a million rows
description: A free Flutter data grid and table widget that scrolls a million rows. Sort, filter, search, group, select, edit, pinned rows and columns, stacked headers, pages, CSV export and right-to-left layout, on Flutter's widgets layer.
image: grid.png
---

# Data grid

!!! tip "Try it live"
    Scroll, sort, search and group a million rows in the [gallery](https://lumaviz.github.io/lumaviz-flutter/demo/#/grid).

`lumaviz_grid` is a data grid, or table widget, for Flutter. `LvDataGrid` reads your rows where they already live and builds widgets only for the cells on screen, so a million rows cost the same per frame as a hundred.

```sh
flutter pub add lumaviz_grid lumaviz_core
```

or, in `pubspec.yaml`, `lumaviz_grid: ^0.1.0`.

<video autoplay muted loop playsinline width="800" poster="../assets/images/grid.png" aria-label="Scrolling through a million rows, sorting by customer and grouping by status">
  <source src="../assets/clips/grid-scroll.mp4" type="video/mp4">
</video>

## A first grid

```dart
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

LvDataGrid<Order>(
  rows: orders, // your List<Order>, read in place
  pinnedColumns: 1,
  columns: <LvGridColumn<Order, Object?>>[
    LvGridColumn<Order, String>(
      id: 'id',
      label: 'Order',
      value: (Order o) => o.id,
    ),
    LvGridColumn<Order, String>(
      id: 'customer',
      label: 'Customer',
      width: 160,
      value: (Order o) => o.customer,
    ),
    LvGridColumn<Order, double>(
      id: 'total',
      label: 'Total',
      value: (Order o) => o.total,
      formatter: const LvNumberFormatter(decimals: 2),
      alignment: AlignmentDirectional.centerEnd,
    ),
  ],
)
```

A tap on a header sorts by its column. Drag a header's edge to resize the column, or drag the header to move it. The arrow keys move from cell to cell.

<div class="grid" markdown>

[![A million orders sorted by total, with stacked headers and a pinned column](../assets/images/grid.png)](data-and-columns.md)

[![Orders grouped by status and searched for a city](../assets/images/grid-groups.png)](groups.md)

</div>

## What's there

| Topic | What's there |
| --- | --- |
| [Data and columns](data-and-columns.md) | Your own list or an index callback; typed columns, formatters, cell builders; pinned and frozen rows and columns; stacked headers; resizing and moving columns; content-sized rows; right to left |
| [Sort, filter and search](sort-filter-search.md) | Sorting off the UI isolate, filter conditions as plain data, and search across columns |
| [Groups](groups.md) | Rows under a header for each value of a column, collapsed and expanded |
| [Selection and keyboard](selection-and-keyboard.md) | One or many rows, every key the grid takes, and screen readers |
| [Editing](editing.md) | Text, number and check box editors, validation and your own editors |
| [Pages and CSV](pages-and-csv.md) | Pages with a pager, and exporting the rows shown as CSV |
| [Theming](theming.md) | `LvGridThemeData`, and grid colours from a Material or Cupertino theme |
| [Performance](performance.md) | Benchmarks at a million rows, and how to keep your grid fast |

## How it's built

The grid keeps no object per row or cell. A sort, a filter, a search or a grouping gives an `Int32List` of row indices; your list is never copied or reordered. Selection is one bit per row. The grid runs on its own viewport, built on Flutter's `TwoDimensionalViewport`, and imports only `package:flutter/widgets.dart`, so it fits any design system.

The order, the filters, the grouping, the selection, the column widths and order, and the page live in an `LvGridController`, which also hears of rows that change in place:

```dart
final LvGridController controller = LvGridController();

controller.sortBy('total', ascending: false);
controller.search = 'lima';
controller.rowsInserted(0, 1); // after you insert a row at the top
```
