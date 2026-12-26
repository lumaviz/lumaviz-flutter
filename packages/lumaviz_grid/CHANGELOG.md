## Unreleased

- `LvDataGrid` on its own `TwoDimensionalViewport` (ADR-0003): the app's `List<R>` read in place, or `LvDataGrid.indexed` with a `cellValue` callback; widgets only for the cells in view and the cache area; fixed row heights.
- `LvGridColumn<R, V>`: typed values, formatters, alignment, width and `cellBuilder`.
- A pinned header row and `pinnedColumns` leading columns. Taps go to the pinned cell or header, never to a cell scrolled under it.
- `LvGridController`: `rowsInserted`, `rowsRemoved`, `rowChanged` and `reset`. Rows inserted or removed above the first row on screen keep it in place.
- Row stripes, grid lines and dividers from `LvGridThemeData`.
- Content-sized rows: `LvDataGrid.rowSizing` (`LvGridRowSizing.fixed` or `.content`), `LvGridColumn.maxLines` for wrapping text and `LvGridColumn.sizesRow`. Heights are kept by data row (a `Float32List`) with a Fenwick tree for offsets (a `Float64List`), so a sort keeps them and lookups are O(log n). Measuring columns are built out of view too, so rows keep their height as the grid scrolls sideways. Rows that grow above the screen don't move it; a grid at its end stays there. Rows inserted or removed above the first row on screen keep it in place with either sizing.
- Selection and keyboard: `LvDataGrid.selection` takes an `LvGridSelectionBehavior` with `LvGridSelectionMode.single` or `.multiple`; taps select, Ctrl/⌘ and Shift add and extend, touch taps add or remove. `LvGridController` holds the selection as a bitset by data row (`selectedRows`, `selectedCount`, `isSelected`, `selectRows`, `selectRange`, `setSelected`, `clearSelection`); it follows inserts, removes and sorts, and `reset` clears it. The grid is focusable: arrows, Home/End, Ctrl/⌘+Home/End and Page Up/Down move a focused cell that scrolls into view, with a ring for keyboard users; Space, Shift+arrows, Ctrl/⌘+A and Escape select; on the header, Space or Enter sorts. Cells report `selected` to screen readers.
- Sort: a header tap sorts ascending, descending, then not; `LvGridController.sortBy`, `clearSort` and `sort` (`LvGridSort`). The order is an `Int32List` computed in a background isolate for numbers, dates and booleans and for text over 5,000 rows; text compares without case, ties keep the data order, nulls go last. `LvGridColumn.sortable` and `compare`. The header shows an arrow and tells screen readers the sort.

## 0.1.0-dev.1

- Package scaffold; no public API yet.
