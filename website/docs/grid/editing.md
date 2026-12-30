---
title: Editable cells in a Flutter data grid
description: Edit cells in a Lumaviz Flutter data grid with text, number and check box editors, validation messages, and editors of your own. The grid never writes to your data.
image: grid.png
---

# Editing

A column with `onCommit` is editable:

```dart
LvGridColumn<Order, int>(
  id: 'qty',
  label: 'Qty',
  value: (Order o) => o.qty,
  validate: (int qty) => qty < 1 ? 'At least 1' : null,
  onCommit: (int row, int qty) => orders[row].qty = qty,
)
```

You store the value; the grid reads the row again, as after `rowChanged`, so the sort, the filters, the groups and a content-sized row follow it. The grid never writes to your data. `row` is the row's index in your data, which a sort doesn't change.

## Starting and ending an edit

| To | Do |
| --- | --- |
| Start | Double-click or double-tap the cell, press Enter or F2 on it, or start typing on it (what you type replaces the value) |
| Commit and move down | Enter |
| Commit and move along the row | Tab; Shift with Tab goes back |
| Cancel | Escape |
| Commit | Tap elsewhere, move focus away, or scroll the cell out of view |

## Editors

The grid picks an editor from the column's type:

- `String`: a text field;
- `int`, `double` and `num`: a number field that parses what's typed;
- `bool`: a check box that Space or a tap flips.

Editors are one line, on `EditableText`.

## Validation

`validate` returns why a value isn't accepted, or `null`. The editor stays open, outlined in the theme's `errorColor`, with the message below the cell, in the nearest `Overlay`, and read out to screen readers.

## Your own editor

`editorBuilder` builds any other editor, such as a date picker or a menu, from an `LvGridCellEdit`:

```dart
LvGridColumn<Order, String>(
  id: 'status',
  label: 'Status',
  value: (Order o) => o.status,
  onCommit: (int row, String status) => orders[row].status = status,
  editorBuilder: (BuildContext context, LvGridCellEdit<String> edit) =>
      StatusMenu(
        focusNode: edit.focusNode,
        value: edit.value,
        onChanged: (String status) {
          edit.value = status;
          edit.commit();
        },
        onDismiss: edit.cancel,
      ),
)
```

`LvGridCellEdit` holds the `row`, the `initialValue`, the `value` the editor holds, the text `typed` to start the edit, the `error` from the last refused commit, a `focusNode` for the editor, and `commit` and `cancel`.

Copying and pasting cells, and editors of more than one line, are next.
