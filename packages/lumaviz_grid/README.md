# Lumaviz Data Grid

[![Lumaviz: charts, a data grid and gauges for Flutter](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/banner.webp)](https://lumaviz.github.io/lumaviz-flutter/)

A Flutter data grid, or data table, for a million rows. Sort, filter, search, group, select, edit, page and export rows that stay in your own list.

[![pub package](https://img.shields.io/pub/v/lumaviz_grid.svg)](https://pub.dev/packages/lumaviz_grid)
[![CI](https://github.com/lumaviz/lumaviz-flutter/actions/workflows/ci.yml/badge.svg)](https://github.com/lumaviz/lumaviz-flutter/actions/workflows/ci.yml)
[![Licence: BSD-3-Clause](https://img.shields.io/badge/licence-BSD--3--Clause-blue.svg)](https://github.com/lumaviz/lumaviz-flutter/blob/main/LICENSE)

**[Live demo](https://lumaviz.github.io/lumaviz-flutter/demo/#/grid/million)** · **[Documentation](https://lumaviz.github.io/lumaviz-flutter/grid/)** · **[Catalogue](https://lumaviz.github.io/lumaviz-flutter/catalogue/#data-grid)**

## Contents

- [What it does](#what-it-does)
- [Features](#features)
- [Get started](#get-started)
- [Sort, filter and group from code](#sort-filter-and-group-from-code)
- [Edit cells](#edit-cells)
- [Useful links](#useful-links)
- [Help and feedback](#help-and-feedback)
- [Licence](#licence)

## What it does

[![Scrolling through a million rows, sorting by customer and grouping by status](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/clips/grid-scroll.gif)](https://lumaviz.github.io/lumaviz-flutter/grid/)

| [Sort, filter, search](https://lumaviz.github.io/lumaviz-flutter/grid/sort-filter-search/) | [Groups](https://lumaviz.github.io/lumaviz-flutter/grid/groups/) | [Widgets in cells](https://lumaviz.github.io/lumaviz-flutter/grid/data-and-columns/#widgets-in-cells) |
| :---: | :---: | :---: |
| [![Orders sorted by total, with filter buttons](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-sort_filter.webp)](https://lumaviz.github.io/lumaviz-flutter/grid/sort-filter-search/) | [![Orders under a header for each status](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-groups.webp)](https://lumaviz.github.io/lumaviz-flutter/grid/groups/) | [![Chips, meters and sparklines in cells](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-cell_builders.webp)](https://lumaviz.github.io/lumaviz-flutter/grid/data-and-columns/#widgets-in-cells) |
| [Pinned and frozen](https://lumaviz.github.io/lumaviz-flutter/grid/columns-and-headers/) | [Stacked headers](https://lumaviz.github.io/lumaviz-flutter/grid/columns-and-headers/#stacked-headers) | [Rows that fit their text](https://lumaviz.github.io/lumaviz-flutter/grid/columns-and-headers/#rows-that-fit-their-text) |
| [![A pinned first column and a frozen totals row](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-pinned.webp)](https://lumaviz.github.io/lumaviz-flutter/grid/columns-and-headers/) | [![Headers over quarters, halves and a year](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-stacked_headers.webp)](https://lumaviz.github.io/lumaviz-flutter/grid/columns-and-headers/#stacked-headers) | [![Reviews of different lengths](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-row_heights.webp)](https://lumaviz.github.io/lumaviz-flutter/grid/columns-and-headers/#rows-that-fit-their-text) |
| [Selection](https://lumaviz.github.io/lumaviz-flutter/grid/selection-and-keyboard/) | [Pages](https://lumaviz.github.io/lumaviz-flutter/grid/pages-and-csv/) | [Right to left](https://lumaviz.github.io/lumaviz-flutter/grid/columns-and-headers/#right-to-left) |
| [![Three selected rows with their total](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-selection.webp)](https://lumaviz.github.io/lumaviz-flutter/grid/selection-and-keyboard/) | [![A page of orders with a pager below](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-pages.webp)](https://lumaviz.github.io/lumaviz-flutter/grid/pages-and-csv/) | [![The grid mirrored](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-right_to_left.webp)](https://lumaviz.github.io/lumaviz-flutter/grid/columns-and-headers/#right-to-left) |

## Features

- **[Rows](https://lumaviz.github.io/lumaviz-flutter/grid/data-and-columns/):** your own list, or cells by index. Read in place, never copied.
- **[Columns](https://lumaviz.github.io/lumaviz-flutter/grid/columns-and-headers/):** typed values and formats; pin, resize and move them; stack headers over them.
- **[Sort, filter and search](https://lumaviz.github.io/lumaviz-flutter/grid/sort-filter-search/):** off the UI thread, so a million rows keep scrolling while they sort.
- **[Groups](https://lumaviz.github.io/lumaviz-flutter/grid/groups/):** rows under a header for each value, which collapse.
- **[Selection and keyboard](https://lumaviz.github.io/lumaviz-flutter/grid/selection-and-keyboard/):** one row or many, and every key you'd expect.
- **[Editing](https://lumaviz.github.io/lumaviz-flutter/grid/editing/):** text, number and check box editors, validation, and editors of your own.
- **[Pages and CSV](https://lumaviz.github.io/lumaviz-flutter/grid/pages-and-csv/):** a ready-made pager, and export as a stream.
- **[Theming](https://lumaviz.github.io/lumaviz-flutter/grid/theming/):** your colours, or your Material or Cupertino theme's.
- **Fast:** a fling over 1,000,000 rows and 20 columns has a 95th percentile frame of 2.1 ms on a Mac and 6.2 ms on a Pixel 7 Pro. On that phone two other targets are missed, and [the results](https://lumaviz.github.io/lumaviz-flutter/grid/performance/) say which.
- **Every platform:** Android, iOS, web, Windows, macOS and Linux.

Groups inside groups, sums for a group, a filter menu and copy and paste [aren't there yet](https://lumaviz.github.io/lumaviz-flutter/features/#not-there-yet).

## Get started

**1. Add the packages.** They need Flutter 3.47 or later.

```sh
flutter pub add lumaviz_grid lumaviz_core
```

**2. Import them.**

```dart
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';
```

**3. Give the grid your rows, and a column for each value.**

```dart
LvDataGrid<Order>(
  rows: orders, // your List<Order>, read in place
  pinnedColumns: 1,
  columns: [
    LvGridColumn<Order, String>(
      id: 'customer',
      label: 'Customer',
      value: (order) => order.customer,
    ),
    LvGridColumn<Order, double>(
      id: 'total',
      label: 'Total',
      value: (order) => order.total,
      formatter: const LvNumberFormatter(decimals: 2),
      alignment: AlignmentDirectional.centerEnd,
    ),
  ],
)
```

A tap on a header sorts. Drag a header to move its column, or its edge to resize it.

**No row objects?** `LvDataGrid.indexed` asks for each cell by its row and column, from typed lists, a server page or a database cursor. [More on data](https://lumaviz.github.io/lumaviz-flutter/grid/data-and-columns/).

## Sort, filter and group from code

Give the grid a controller:

```dart
final controller = LvGridController();

controller.sortBy('total', ascending: false);
controller.filterBy('total', const LvGridFilter.range(min: 100));
controller.search = 'lima';
controller.groupBy('status');
controller.pageSize = 50;

// After you change your list:
controller.rowsInserted(0, 1);
```

## Edit cells

A column with `onCommit` is editable. You store the value:

```dart
LvGridColumn<Order, int>(
  id: 'qty',
  label: 'Qty',
  value: (order) => order.qty,
  validate: (qty) => qty < 1 ? 'At least 1' : null,
  onCommit: (row, qty) => orders[row].qty = qty,
)
```

## Useful links

| | |
| --- | --- |
| [Live demo](https://lumaviz.github.io/lumaviz-flutter/demo/#/grid/million) | Up to a million orders, in your browser |
| [Documentation](https://lumaviz.github.io/lumaviz-flutter/grid/) | A page for each feature, with every option |
| [Performance](https://lumaviz.github.io/lumaviz-flutter/grid/performance/) | What is measured, and how |
| [API reference](https://pub.dev/documentation/lumaviz_grid/latest/) | Every class |
| [lumaviz_charts](https://pub.dev/packages/lumaviz_charts) | Charts, and sparklines for your cells |
| [lumaviz_gauges](https://pub.dev/packages/lumaviz_gauges) | Radial and linear gauges |

## Help and feedback

- Ask a question in [Discussions](https://github.com/lumaviz/lumaviz-flutter/discussions).
- Report a bug or ask for a feature in [Issues](https://github.com/lumaviz/lumaviz-flutter/issues).
- Send a fix: start with [CONTRIBUTING](https://github.com/lumaviz/lumaviz-flutter/blob/main/CONTRIBUTING.md).

## Licence

[BSD-3-Clause](https://github.com/lumaviz/lumaviz-flutter/blob/main/LICENSE), the licence Flutter itself uses. Free for any use, with no licence key and no limit on company size or revenue.
