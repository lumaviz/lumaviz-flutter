---
title: Selection, keyboard and screen readers in a Flutter data grid
description: Select one or many rows in a Lumaviz Flutter data grid with taps, Ctrl, Shift and the keyboard. Every key the grid takes, and how screen readers read it.
image: grid.png
---

# Selection and keyboard

## Selection

```dart
LvDataGrid<Order>(
  rows: orders,
  columns: columns,
  controller: controller,
  selection: const LvGridSelectionBehavior(mode: LvGridSelectionMode.multiple),
)
```

`LvGridSelectionBehavior()` selects one row at a time. With `LvGridSelectionMode.multiple`:

- a tap selects a row;
- Ctrl or ⌘ with a tap adds or removes one;
- Shift with a tap selects a range, in the order shown;
- on a touch screen, each tap adds or removes.

The selection lives in the controller as one bit per data row, so it follows rows through a sort, a filter, and inserts and removes. Selecting a million rows costs 125 KB.

```dart
controller.selectRows(<int>[0, 1, 2]);
controller.selectRange(10, 20);
controller.setSelected(5, false);
final Iterable<int> rows = controller.selectedRows;
final int count = controller.selectedCount;
controller.clearSelection();
```

Selected rows take the theme's `selectionColor`.

## Keyboard

The grid takes focus on a tap or with Tab.

| Keys | Do |
| --- | --- |
| Arrow keys | Move from cell to cell |
| Home, End | Go to the start or end of the row |
| Ctrl or ⌘ with Home, End | Go to the first or last cell |
| Page Up, Page Down | Move a screen at a time |
| Space | Select the row; in multiple mode, add or remove it |
| Shift with Up, Down | Select a range, in multiple mode |
| Ctrl or ⌘ with A | Select every row shown (on the page, while paged) |
| Escape | Clear the selection |
| Up from the first row | Reach the header, where Space or Enter sorts |
| Ctrl or ⌘ with Shift, Left or Right | Move the column with focus |
| Alt with Left or Right | Resize the column with focus |
| Enter or F2 | Edit the cell, if its column is [editable](editing.md) |

The cell with focus scrolls into view, with a ring in the theme's `focusColor` while the keyboard is in use. Right to left, Left and Right follow the screen. Keys the grid doesn't use, such as Escape with nothing selected, go on to your app.

## Screen readers

Screen readers read the cells in reading order, right to left too, and hear which cells are selected. Headers say whether they're sorted, which way, and filtered, and carry "Move column left" and "Move column right" actions; group headers say their value, their count and whether they're expanded. Editable cells carry an "Edit" action.

See [Accessibility](../accessibility.md) for the rest of Lumaviz.
