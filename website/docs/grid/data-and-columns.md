---
title: Flutter data grid rows, columns and cells
description: Feed a Lumaviz Flutter data grid from your own list or an index callback. Typed columns, formats, widgets in cells, and rows that change in place.
image: images/grid.png
---

# Data and columns

## Rows from your own list

`LvDataGrid<R>` reads a `List<R>` in place. Each column reads its cells from a row with `value`:

[[sample grid/basic:grid]]

The grid reads the list and never changes it. A sort or a filter works on row numbers.

## Rows by index

Data with no row objects, such as typed lists, server pages or a database cursor, uses the index form. `cellValue` reads a cell by row and column, in the order of `columns`:

```dart
LvDataGrid<int>.indexed(
  rowCount: 1000000,
  columns: <LvGridColumn<int, Object?>>[
    const LvGridColumn<int, int>(id: 'id', label: 'Id'),
    const LvGridColumn<int, double>(id: 'price', label: 'Price'),
  ],
  cellValue: (int row, int column) => column == 0 ? row + 1 : prices[row],
)
```

The gallery's [grid page](https://lumaviz.github.io/lumaviz-flutter/demo/#/grid) works this way: a million orders in typed lists take 16 MB, with no object per row.

## Columns

An `LvGridColumn<R, V>` has a typed value `V`, and:

- `formatter`: an `LvFormatter` from `lumaviz_core`, such as `LvNumberFormatter` or `LvDateTimeFormatter`, for the text shown.
- `alignment`: where the cell's content sits, `AlignmentDirectional.centerEnd` for numbers.
- `width`, `minWidth` and `maxWidth`.
- `cellBuilder: (context, value, row) => ...` for any cell content: a chip, an icon, a [sparkline](../charts/sparklines.md).
- `maxLines` to let the default text cell wrap, with [rows that fit their text](columns-and-headers.md#rows-that-fit-their-text).
- `sortable`, `compare`, `searchable`, `resizable` and `reorderable` to opt out of or change what users can do.

## Formats

A `formatter` writes the value as text, and the column still sorts and filters by the value. `LvNumberFormatter` takes `decimals`, `prefix` and `suffix`; `LvDateTimeFormatter` takes a pattern such as `'d MMM yyyy'`. For anything else, write your own:

```dart
class YesNo implements LvFormatter<bool> {
  const YesNo();

  @override
  String format(bool value) => value ? 'Yes' : 'No';
}
```

## Widgets in cells

`cellBuilder` puts any widget in a column's cells:

[[sample grid/cell_builders:grid]]

It fills the whole cell, so add your own padding. To let a double-tap on the header's edge [fit the column](columns-and-headers.md#resize-and-move-columns), its widgets need an intrinsic width, which a `LayoutBuilder` doesn't have.

## Rows that change

Tell the controller when rows change, and the grid keeps its place, sort and filters:

```dart
orders.insert(0, order);
controller.rowsInserted(0, 1);

orders.removeRange(10, 15);
controller.rowsRemoved(10, 5);

orders[42] = updated;
controller.rowChanged(42);

controller.reset(); // after anything else
```

Unsorted, rows inserted or removed above the first row on screen don't move it.

Sorted or filtered, the grid sorts and filters again. Until the new order arrives, inserted rows show at the end.

## Options of a column

[[options LvGridColumn]]
