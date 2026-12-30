---
title: Flutter data grid columns, rows and layout
description: Feed a Lumaviz Flutter data grid from your own list or an index callback. Typed columns, formatters, cell builders, pinned columns, frozen rows, stacked headers, resizable and movable columns, content-sized rows and right-to-left layout.
image: grid.png
---

# Data and columns

## Rows from your own list

`LvDataGrid<R>` reads a `List<R>` in place. Each column reads its cells from a row with `value`:

```dart
LvDataGrid<Order>(
  rows: orders,
  columns: <LvGridColumn<Order, Object?>>[
    LvGridColumn<Order, String>(id: 'customer', label: 'Customer', value: (Order o) => o.customer),
    LvGridColumn<Order, DateTime>(
      id: 'date',
      label: 'Ordered',
      value: (Order o) => o.date,
      formatter: const LvDateTimeFormatter('d MMM yyyy'),
    ),
  ],
)
```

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
- `maxLines` to let the default text cell wrap, with [content-sized rows](#content-sized-rows).
- `sortable`, `compare`, `searchable`, `resizable` and `reorderable` to opt out of or change what users can do.

## Pinned columns and frozen rows

The header row stays on top. `pinnedColumns: 1` keeps the first column at the start while the others scroll sideways, and `frozenRows: 2` keeps the first two rows under the header while the others scroll.

Frozen rows are the first rows in the order shown, so a sort or a filter changes which rows they are. Only as many freeze as fit in half the height below the header, so the other rows always have room. A divider marks where pinned columns and frozen rows end.

## Stacked headers

`headerGroups` puts headers over groups of columns, named by id. Each level of groups adds a header row:

```dart
headerGroups: const <LvGridHeaderGroup>[
  LvGridHeaderGroup(label: '2026', groups: <LvGridHeaderGroup>[
    LvGridHeaderGroup(label: 'H1', columns: <String>['q1', 'q2']),
    LvGridHeaderGroup(label: 'H2', columns: <String>['q3', 'q4']),
  ]),
],
```

A group's columns stay together: a column moves only among its group's columns, and dragging a group's header moves the whole group.

## Resizing and moving columns

Drag the end edge of a header to resize its column. Double-click or double-tap that edge to fit the column to its header and its widest cell on screen. Drag a header with a mouse, or long-press it on touch, to move its column; a line shows where it goes. Columns move within their side of `pinnedColumns`.

From the keyboard, Ctrl or ⌘ with Shift and Left or Right moves the column with focus, and Alt with Left or Right resizes it. Screen readers get the same as actions on the header.

The widths and the order live in the controller by column id, so you can save and restore them:

```dart
final Map<String, double> widths = controller.columnWidths;
final List<String>? order = controller.columnOrder;
// later
widths.forEach(controller.setColumnWidth);
controller.columnOrder = order;
```

## Content-sized rows

With `rowSizing: LvGridRowSizing.content`, a row is as tall as its tallest cell, and at least `rowHeight`. Heights are kept per data row, so a sort keeps them, and every lookup is O(log n), so a fling over a million content-sized rows stays inside the frame budget.

Columns with `sizesRow: true`, the default, set the height even while scrolled out of view, so rows don't change height as you scroll. Set it to `false` on columns that never wrap, to save that work.

## Right to left

Under a right-to-left `Directionality`, the grid mirrors: columns run from the right, pinned columns sit on the right edge, and horizontal scrolling starts from the right. Header groups, resize handles, the drop line, the sort arrow, group headers and the focus ring all mirror with it. Left and Right follow the screen, and screen readers read the cells in reading order.

![The grid right to left, in a dark theme](../assets/images/grid-rtl-dark.png)

`horizontalController`'s offset counts from the start edge, the right one in this case, as a horizontal `ListView`'s does.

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
