part of 'data_grid.dart';

// The keys a focused LvDataGrid handles, and the intents they send. Focus
// moves from cell to cell, and from the first row up to the header.

/// Moves focus [rows] rows down and [columns] columns towards the end.
/// With [extend], the selection grows to the new row.
class _MoveIntent extends Intent {
  const _MoveIntent(this.rows, this.columns, {this.extend = false});

  final int rows;
  final int columns;
  final bool extend;
}

/// Moves focus a page of rows down ([pages] > 0) or up.
class _PageIntent extends Intent {
  const _PageIntent(this.pages);

  final int pages;
}

enum _Edge { rowStart, rowEnd, gridStart, gridEnd }

/// Moves focus to an edge of the row or of the grid.
class _EdgeIntent extends Intent {
  const _EdgeIntent(this.edge);

  final _Edge edge;
}

/// Space: selects the row with focus, or on the header sorts by its column.
class _SelectIntent extends Intent {
  const _SelectIntent();
}

/// Enter: on the header, sorts by the column with focus; on a cell of an
/// editable column, edits it.
class _ActivateIntent extends Intent {
  const _ActivateIntent();
}

/// F2: edits the cell with focus.
class _EditIntent extends Intent {
  const _EditIntent();
}

/// Moves the column with focus [by] places, on its side of the pinned
/// columns.
class _MoveColumnIntent extends Intent {
  const _MoveColumnIntent(this.by);

  final int by;
}

/// Makes the column with focus [by] pixels wider.
class _ResizeColumnIntent extends Intent {
  const _ResizeColumnIntent(this.by);

  final double by;
}

class _SelectAllIntent extends Intent {
  const _SelectAllIntent();
}

class _ClearSelectionIntent extends Intent {
  const _ClearSelectionIntent();
}

const Map<ShortcutActivator, Intent>
_gridShortcuts = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.arrowUp): _MoveIntent(-1, 0),
  SingleActivator(LogicalKeyboardKey.arrowDown): _MoveIntent(1, 0),
  SingleActivator(LogicalKeyboardKey.arrowLeft): _MoveIntent(0, -1),
  SingleActivator(LogicalKeyboardKey.arrowRight): _MoveIntent(0, 1),
  SingleActivator(LogicalKeyboardKey.arrowUp, shift: true): _MoveIntent(
    -1,
    0,
    extend: true,
  ),
  SingleActivator(LogicalKeyboardKey.arrowDown, shift: true): _MoveIntent(
    1,
    0,
    extend: true,
  ),
  SingleActivator(LogicalKeyboardKey.pageUp): _PageIntent(-1),
  SingleActivator(LogicalKeyboardKey.pageDown): _PageIntent(1),
  SingleActivator(LogicalKeyboardKey.home): _EdgeIntent(_Edge.rowStart),
  SingleActivator(LogicalKeyboardKey.end): _EdgeIntent(_Edge.rowEnd),
  SingleActivator(LogicalKeyboardKey.home, control: true): _EdgeIntent(
    _Edge.gridStart,
  ),
  SingleActivator(LogicalKeyboardKey.end, control: true): _EdgeIntent(
    _Edge.gridEnd,
  ),
  SingleActivator(LogicalKeyboardKey.home, meta: true): _EdgeIntent(
    _Edge.gridStart,
  ),
  SingleActivator(LogicalKeyboardKey.end, meta: true): _EdgeIntent(
    _Edge.gridEnd,
  ),
  SingleActivator(LogicalKeyboardKey.space): _SelectIntent(),
  SingleActivator(LogicalKeyboardKey.enter): _ActivateIntent(),
  SingleActivator(LogicalKeyboardKey.numpadEnter): _ActivateIntent(),
  SingleActivator(LogicalKeyboardKey.f2): _EditIntent(),
  SingleActivator(LogicalKeyboardKey.keyA, control: true): _SelectAllIntent(),
  SingleActivator(LogicalKeyboardKey.keyA, meta: true): _SelectAllIntent(),
  SingleActivator(LogicalKeyboardKey.escape): _ClearSelectionIntent(),
  SingleActivator(LogicalKeyboardKey.arrowLeft, control: true, shift: true):
      _MoveColumnIntent(-1),
  SingleActivator(LogicalKeyboardKey.arrowRight, control: true, shift: true):
      _MoveColumnIntent(1),
  SingleActivator(LogicalKeyboardKey.arrowLeft, meta: true, shift: true):
      _MoveColumnIntent(-1),
  SingleActivator(LogicalKeyboardKey.arrowRight, meta: true, shift: true):
      _MoveColumnIntent(1),
  SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): _ResizeColumnIntent(
    -_resizeStep,
  ),
  SingleActivator(LogicalKeyboardKey.arrowRight, alt: true):
      _ResizeColumnIntent(_resizeStep),
};

/// An action that runs [onInvoke], and leaves the key to others while
/// [enabled] says no.
class _GridAction<T extends Intent> extends Action<T> {
  _GridAction(this.onInvoke, {this._enabled});

  final void Function(T intent) onInvoke;
  final bool Function()? _enabled;

  @override
  bool isEnabled(T intent) => _enabled?.call() ?? true;

  @override
  Object? invoke(T intent) {
    onInvoke(intent);
    return null;
  }
}
