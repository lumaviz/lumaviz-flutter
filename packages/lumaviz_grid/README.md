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
- **Pinned and frozen:** the header row stays on top, `frozenRows` rows stay under it while the others scroll, and `pinnedColumns` stay at the start while the others scroll sideways. Frozen rows are the first rows in the order shown, so a sort or a filter changes which rows they are, and while the grid is grouped a group's header row counts as one. Only as many freeze as fit in half the height below the header, so the other rows always have room; a divider marks where the frozen rows end. Taps and keys reach them like any row, a row that comes into view from the keyboard stops below them, and Page Up and Page Down move by the height of the rows that scroll.
- **Resize and reorder:** drag the end edge of a header to resize its column, and double-click or double-tap that edge to fit the column to its header and its widest cell on screen. Drag a header with a mouse, or long-press it on touch, to move its column; a line shows where it goes. Columns move within their side of `pinnedColumns`, so a drop never pins or unpins one. From the keyboard, Ctrl or ⌘ with Shift and Left or Right moves the column with focus, and Alt with Left or Right resizes it; screen readers get the same as actions on the header. The widths and the order live in `LvGridController` by column id (`columnWidths`, `setColumnWidth`, `clearColumnWidths`, `columnOrder`), so an app can save and restore them. Each column can opt out with `resizable: false` or `reorderable: false`, and `minWidth` and `maxWidth` bound what a resize gives it. A fit measures cells by their intrinsic width, so a `cellBuilder`'s widgets need to support that (a `LayoutBuilder` doesn't).
- **Stacked headers:** `headerGroups: [LvGridHeaderGroup(label: '2026', groups: [LvGridHeaderGroup(label: 'H1', columns: ['q1', 'q2']), ...])]` puts headers over groups of columns, named by id, and each level of groups adds a header row, `headerHeight` tall. A column in no group has a header as tall as all the rows. A group's columns stay together: a column moves only among its group's columns and groups, and dragging a group's header moves the whole group, as do the screen reader actions "Move group left" and "Move group right" on it. Dragging the end edge of a group's header resizes its last column, and a double-click fits that column. The pinned columns' edge splits a group with columns on both sides into two headers, as does a `columnOrder` set in code that puts other columns between a group's.
- **Sort:** a tap on a header sorts by its column: ascending, then descending, then the data's own order. The order is an `Int32List` of row indices; the app's list is never copied or reordered. Numbers, dates and booleans sort in a background isolate, as do text columns over 5,000 rows; smaller text columns sort on the UI isolate, so the order shows on the next frame. Text compares without case, ties keep the data's order, and empty values go last. `sortable: false` turns a column's sort off, and `compare` gives it its own order (run on the UI isolate).
- **Filter:** `controller.filterBy('total', LvGridFilter.range(min: 100))` keeps the rows that meet the condition, and `controller.search = 'lima 10'` keeps the rows that contain every word, without case, in their text columns. Conditions are plain data: `LvGridFilter.text` (contains, equals, starts with or ends with, on the text the column shows), `.range` for numbers and dates, `.values` for a set of values, `.blank`, and `.where` for a test of your own. Every filter must match. Text is matched on the UI isolate up to 5,000 rows and in a background isolate above that; the other conditions are tested as values are read, in chunks between frames. The rows that pass are an `Int32List` of row indices, and only those are sorted. A funnel in the header marks a filtered column, and `shownRowCount` says how many rows pass. Text columns are searched by default; `searchable: true` adds a number or date column's formatted text.
- **Group:** `controller.groupBy('region')` puts the rows that pass under a header row for each value of the column, which shows the value as the column shows it, with how many rows it holds. Groups follow the column's sort order, ascending, or descending while the grid is sorted that way by that column, and blank cells make a last group. Rows keep the grid's sort within their group. Groups start expanded: a tap on a header, Space, Enter, or Left and Right on it, collapse and expand it, as do `setGroupCollapsed`, `collapseAllGroups` and `expandAllGroups`. Values are read once, in chunks between frames, and the grouped rows are the same `Int32List` of row indices with each header as a negative entry, so collapsing a group needs no new read. Headers span the grid, stay put as it scrolls sideways, keep `rowHeight` with either row sizing, and tell screen readers the value, the count and whether the group is expanded. One level for now; `clearGroup` ungroups.
- **Content-sized rows:** with `rowSizing: LvGridRowSizing.content`, a row is as tall as its tallest cell, and at least `rowHeight`. `maxLines` lets the default text cell wrap. Heights are kept per data row, so a sort keeps them, and every lookup is O(log n): a fling over a million content-sized rows stays inside the frame budget. Columns with `sizesRow: true` (the default) set the height, even while scrolled sideways out of view, so rows don't change height as you scroll; set it to false on columns that never wrap, to save that work. Rows above the screen that grow as they come into view don't move what's on it, and a grid scrolled to the end stays at the end.
- **Selection:** pass `selection: LvGridSelectionBehavior()` to select one row at a time, or `LvGridSelectionBehavior(mode: LvGridSelectionMode.multiple)` for many: a tap selects a row, Ctrl or ⌘ with a tap adds or removes one, Shift with a tap selects a range in the order shown, and on a touch screen each tap adds or removes. The selection lives in `LvGridController` (`selectedRows`, `isSelected`, `selectRows`, `selectRange`, `setSelected`, `clearSelection`) as one bit per data row, so it follows rows through a sort, a filter, and inserts and removes, and selecting a million rows costs 125 KB. Selected rows take `selectionColor`, and screen readers hear which cells are selected.
- **Keyboard:** the grid takes focus on a tap or with Tab. Arrow keys move from cell to cell, Home and End go to the start and end of the row, Ctrl or ⌘ with them to the first and last cell, and Page Up and Page Down move a screen at a time. The cell with focus scrolls into view, with a `focusColor` ring when the keyboard is in use. Space selects the row, and Escape clears the selection; in multiple mode Space adds or removes the row, Shift with Up or Down selects a range, and Ctrl or ⌘ with A selects every row shown. Up from the first row reaches the header, where Space or Enter sorts by the column. Keys the grid doesn't use, such as Escape with nothing selected or Enter on a row, go on to the app.
- **Editing:** a column with `onCommit: (row, value) { ... }` is editable. A double-click or double-tap on a cell, Enter or F2 on the cell with focus, or typing on it opens an editor in the cell; typing puts what was typed in place of the value. Enter commits and moves down, Tab commits and moves along the row, Shift goes the other way, and Escape cancels. A tap elsewhere, focus leaving the editor, or the cell scrolling out of view commits too. The app stores the value and the grid reads the row again, as after `rowChanged`, so the sort, the filters, the groups and a content-sized row follow it; the grid never writes to the data. `String` columns get a text field, `int`, `double` and `num` columns a number field that parses what is typed, and `bool` columns a check box that Space or a tap flips; editors are one line, on `EditableText`. `validate` returns why a value is not accepted: the editor stays open, outlined in `errorColor`, with the message below the cell (in the nearest `Overlay`), read out to screen readers. `editorBuilder` builds any other editor from an `LvGridCellEdit` (the row, the value, the text typed, the error, a focus node, `commit` and `cancel`). Screen readers get an "Edit" action on editable cells.
- **Changes in place:** `LvGridController` takes `rowsInserted`, `rowsRemoved`, `rowChanged` and `reset`, and holds the sort (`sortBy`, `clearSort`) and the selection. Unsorted, rows inserted or removed above the first row on screen don't move it. Sorted or filtered, the grid sorts and filters again; until the new rows arrive, inserted rows show at the end.
- **Theme:** `LvGridThemeData` in `lumaviz_core` (header, text styles, stripes, grid lines, dividers, padding, selection, focus, group header and error colours), through `LvTheme`.

## Next

Nested groups, and group summaries such as sums, with rows frozen at the bottom for them; a filter UI; a content-sized header; cell and column selection; scrolling while a header is dragged to the grid's edge; keyboard focus on group headers, and a group's label that stays in view while the group scrolls sideways; editors of more than one line, and copying and pasting cells; right-to-left layout and semantics; the Material and Cupertino tokens; and the grid's benchmarks on the reference phones.
