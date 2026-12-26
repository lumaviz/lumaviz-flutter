# lumaviz_grid

A data grid for a million rows, built on Flutter's widgets layer: sort, filter, group, pinned rows and columns.

Part of [Lumaviz](https://github.com/lumaviz/lumaviz-flutter). **Not released yet**: the grid is being built in slices, and nothing is on pub.dev before 0.1.0. See the [plan](https://github.com/lumaviz/lumaviz-flutter/blob/main/docs/plan.md).

## So far

`LvDataGrid` reads the app's rows where they already live and builds widgets only for the cells on screen, so a million rows cost the same per frame as a hundred. It keeps no object per row or cell ([RFC-0001](https://github.com/lumaviz/lumaviz-flutter/blob/main/rfcs/0001-architecture.md)), on its own viewport ([ADR-0003](https://github.com/lumaviz/lumaviz-flutter/blob/main/docs/adr/0003-grid-foundation.md)).

```dart
LvDataGrid<Order>(
  rows: orders, // the app's List<Order>, read in place
  pinnedColumns: 1,
  columns: [
    LvGridColumn<Order, String>(id: 'id', label: 'Order', value: (o) => o.id),
    // A tap on a header sorts by it; LvGridController.sortBy does it in code.
    LvGridColumn<Order, double>(
      id: 'total',
      label: 'Total',
      value: (o) => o.total,
      formatter: const LvNumberFormatter(decimals: 2),
      alignment: AlignmentDirectional.centerEnd,
    ),
  ],
)
```

Data with no row objects, such as typed lists, server pages or a database cursor, uses the index form:

```dart
LvDataGrid<int>.indexed(
  rowCount: 1000000,
  columns: [
    LvGridColumn<int, double>(id: 'price', label: 'Price'),
  ],
  cellValue: (int row, int column) => prices[row],
)
```

- **Columns:** typed values, `LvFormatter`s from `lumaviz_core`, alignment, widths, and a `cellBuilder` for any cell content.
- **Pinned:** the header row stays on top, and `pinnedColumns` stay at the start while the others scroll sideways.
- **Sort:** a tap on a header sorts by its column: ascending, then descending, then the data's own order. The order is an `Int32List` of row indices; the app's list is never copied or reordered. Numbers, dates and booleans sort in a background isolate, as do text columns over 5,000 rows; smaller text columns sort on the UI isolate, so the order shows on the next frame. Text compares without case, ties keep the data's order, and empty values go last. `sortable: false` turns a column's sort off, and `compare` gives it its own order (run on the UI isolate).
- **Content-sized rows:** with `rowSizing: LvGridRowSizing.content`, a row is as tall as its tallest cell, and at least `rowHeight`. `maxLines` lets the default text cell wrap. Heights are kept per data row, so a sort keeps them, and every lookup is O(log n): a fling over a million content-sized rows stays inside the frame budget. Columns with `sizesRow: true` (the default) set the height, even while scrolled sideways out of view, so rows don't change height as you scroll; set it to false on columns that never wrap, to save that work. Rows above the screen that grow as they come into view don't move what's on it, and a grid scrolled to the end stays at the end.
- **Changes in place:** `LvGridController` takes `rowsInserted`, `rowsRemoved`, `rowChanged` and `reset`, and holds the sort (`sortBy`, `clearSort`). Unsorted, rows inserted or removed above the first row on screen don't move it. Sorted, the grid sorts again; until the new order arrives, inserted rows show at the end.
- **Theme:** `LvGridThemeData` in `lumaviz_core` (header, text styles, stripes, grid lines, dividers, padding), through `LvTheme`.

## Next

Filter and group as index arrays computed off the UI isolate; a content-sized header; selection and keyboard navigation; column resize and reorder; right-to-left layout and semantics; the Material and Cupertino tokens; and the grid's benchmarks on the reference phones.
