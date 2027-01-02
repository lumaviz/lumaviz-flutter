---
title: Flutter data grid with pinned columns, frozen rows and stacked headers
description: Pin columns, freeze rows, stack headers over groups of columns, resize and move columns, size rows to their text and lay the grid out right to left with the Lumaviz Flutter data grid.
image: images/grid.png
---

# Column layout and headers

## Pinned columns and frozen rows

`pinnedColumns: 1` keeps the first column in place while the others scroll sideways. `frozenRows: 1` keeps the first row under the header while the others scroll. The header row always stays on top.

[[sample grid/pinned:grid]]

Frozen rows are the first rows in the order shown, so a sort or a filter changes which ones they are, and in a grouped grid a group's header counts as one. Only as many freeze as fit in half the height below the header, so the other rows always have room. A divider marks where pinned columns and frozen rows end.

## Stacked headers

`headerGroups` puts headers over groups of columns, named by id. Each level of groups adds a header row, `headerHeight` tall:

[[sample grid/stacked_headers:grid]]

- A column in no group has a header as tall as all the rows.
- A group's columns stay together: a column moves only within its group, and dragging a group's header moves the whole group.
- Dragging the end edge of a group's header resizes its last column.
- A group with both pinned and scrolling columns shows as two headers, one on each side.

## Resize and move columns

| To | Mouse or touch | Keyboard |
| --- | --- | --- |
| Resize a column | Drag the end edge of its header | Alt with Left or Right |
| Fit it to what's on screen | Double-click or double-tap that edge | |
| Move it | Drag its header, or long-press and drag on touch | Ctrl or ⌘, Shift, and Left or Right |

A line shows where a moved column will land. Columns move within their side of `pinnedColumns`, so a drop never pins or unpins one. Screen readers get the same as actions on the header.

Each column can opt out with `resizable: false` or `reorderable: false`, and `minWidth` and `maxWidth` limit a resize.

### Save and restore the layout

The widths and the order live in the controller by column id:

```dart
final widths = controller.columnWidths;
final order = controller.columnOrder;
// later
widths.forEach(controller.setColumnWidth);
controller.columnOrder = order;
```

`controller.clearColumnWidths()` goes back to the columns' own widths.

## Rows that fit their text

With `rowSizing: LvGridRowSizing.content`, a row is as tall as its tallest cell, and at least `rowHeight`:

[[sample grid/row_heights:grid]]

Heights are kept per row of your data, so a sort keeps them. Columns with `sizesRow: true`, the default, set the height even while scrolled out of view, so rows don't change height as you scroll sideways. Turn it off on columns that never wrap, to save that work.

Rows above the screen that grow as they come into view don't move what's on it. A fling over a million of these rows takes 3 ms a frame on a Mac and 9.5 ms on a Pixel 7 Pro, which is more than a frame at 120 Hz.

## Right to left

Under a right-to-left `Directionality`, which an app in Arabic or Hebrew already has, the whole grid mirrors:

[[sample grid/right_to_left:grid]]

Columns run from the right, pinned columns sit on the right edge, and sideways scrolling starts there. Header groups, resize handles, the sort arrow and the focus ring mirror too. Left and Right follow the screen, and screen readers read the cells in reading order.

`horizontalController`'s offset counts from the start edge, the right one here, as a horizontal `ListView`'s does.

## Options of a header group

[[options LvGridHeaderGroup]]
