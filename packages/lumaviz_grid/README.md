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
- **Changes in place:** `LvGridController` takes `rowsInserted`, `rowsRemoved`, `rowChanged` and `reset`. Rows inserted or removed above the first row on screen don't move it.
- **Theme:** `LvGridThemeData` in `lumaviz_core` (header, text styles, stripes, grid lines, dividers, padding), through `LvTheme`.

## Next

Sort, filter and group as index arrays computed off the UI isolate; content-sized rows; selection and keyboard navigation; column resize and reorder; right-to-left layout and semantics; the Material and Cupertino tokens; and the grid's benchmarks on the reference phones.
