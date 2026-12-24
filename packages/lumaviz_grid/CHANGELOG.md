## Unreleased

- `LvDataGrid` on its own `TwoDimensionalViewport` (ADR-0003): the app's `List<R>` read in place, or `LvDataGrid.indexed` with a `cellValue` callback; widgets only for the cells in view and the cache area; fixed row heights.
- `LvGridColumn<R, V>`: typed values, formatters, alignment, width and `cellBuilder`.
- A pinned header row and `pinnedColumns` leading columns. Taps go to the pinned cell or header, never to a cell scrolled under it.
- `LvGridController`: `rowsInserted`, `rowsRemoved`, `rowChanged` and `reset`. Rows inserted or removed above the first row on screen keep it in place.
- Row stripes, grid lines and dividers from `LvGridThemeData`.
- Sort: a header tap sorts ascending, descending, then not; `LvGridController.sortBy`, `clearSort` and `sort` (`LvGridSort`). The order is an `Int32List` computed in a background isolate for numbers, dates and booleans and for text over 5,000 rows; text compares without case, ties keep the data order, nulls go last. `LvGridColumn.sortable` and `compare`. The header shows an arrow and tells screen readers the sort.

## 0.1.0-dev.1

- Package scaffold; no public API yet.
