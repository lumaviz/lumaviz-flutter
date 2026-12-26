part of 'data_grid.dart';

/// The column an [LvDataGrid] is sorted by, and in which direction.
@immutable
final class LvGridSort {
  /// Sorts by the column whose [LvGridColumn.id] is [columnId].
  const LvGridSort(this.columnId, {this.ascending = true});

  /// The [LvGridColumn.id] of the column the rows are sorted by.
  final String columnId;

  /// Smallest first when true; largest first when false.
  final bool ascending;

  @override
  bool operator ==(Object other) =>
      other is LvGridSort &&
      other.columnId == columnId &&
      other.ascending == ascending;

  @override
  int get hashCode => Object.hash(columnId, ascending);

  @override
  String toString() =>
      'LvGridSort($columnId, ${ascending ? 'ascending' : 'descending'})';
}

/// The state of an [LvDataGrid] that the app can read and drive: the sort,
/// the selected rows, and how the data it shows has changed.
///
/// **Sort.** [sortBy] and [clearSort] set the order; a tap on a sortable
/// header goes from ascending to descending to no sort. The grid computes
/// the new order as an index array, off the UI isolate for numbers and
/// dates and for large string columns, and keeps the app's list as it is.
///
/// **Selection.** [selectedRows] holds data rows, so a sort keeps them.
/// The grid selects through taps and keys when it has an
/// [LvGridSelectionBehavior]; [selectRows], [selectRange], [setSelected]
/// and [clearSelection] do it in code, with or without one. Rows inserted
/// or removed move the selection with them, and [reset] clears it.
///
/// **Changes.** The grid reads the app's rows in place and never diffs
/// whole lists. After changing the list (or whatever answers `cellValue`),
/// call the method that says what changed. The grid then reads the row
/// count again and rebuilds the cells on screen. While unsorted, rows
/// inserted or removed above the first row on screen keep that row where it
/// is, so live data does not move what the user is reading; at the very
/// top, inserted rows come into view. While sorted, the grid sorts again.
///
/// A controller drives one grid at a time. Without one, the grid keeps its
/// own.
class LvGridController extends ChangeNotifier {
  /// Creates a controller, sorted by [sort] if given.
  LvGridController({this._sort});

  final List<_RowChange> _pending = <_RowChange>[];
  final _RowBits _selected = _RowBits();

  /// The current sort, or `null` for the data's own order.
  LvGridSort? get sort => _sort;
  LvGridSort? _sort;

  /// Sorts the rows by the column [columnId].
  void sortBy(String columnId, {bool ascending = true}) {
    final LvGridSort next = LvGridSort(columnId, ascending: ascending);
    if (next == _sort) return;
    _sort = next;
    notifyListeners();
  }

  /// Shows the rows in the data's own order.
  void clearSort() {
    if (_sort == null) return;
    _sort = null;
    notifyListeners();
  }

  /// Whether data row [row] is selected.
  bool isSelected(int row) => _selected[row];

  /// The selected data rows, in ascending order.
  Iterable<int> get selectedRows => _selected.rows;

  /// How many rows are selected.
  int get selectedCount => _selected.count;

  /// Selects exactly [rows], data rows, and deselects the rest.
  void selectRows(Iterable<int> rows) {
    _selected.clear();
    for (final int row in rows) {
      _selected.set(row, true);
    }
    notifyListeners();
  }

  /// Selects exactly data rows [start] (inclusive) to [end] (exclusive),
  /// such as every row with `selectRange(0, rows.length)`.
  void selectRange(int start, int end) {
    assert(start >= 0 && end >= start);
    _selected
      ..clear()
      ..addRange(start, end);
    notifyListeners();
  }

  /// Selects or deselects data row [row], and leaves the others as they are.
  void setSelected(int row, bool selected) {
    assert(row >= 0);
    if (_selected.set(row, selected)) notifyListeners();
  }

  /// Deselects every row.
  void clearSelection() {
    if (_selected.clear()) notifyListeners();
  }

  /// [count] rows were inserted, the first of them at [index].
  void rowsInserted(int index, int count) {
    assert(index >= 0 && count >= 0);
    if (count == 0) return;
    _selected.insert(index, count);
    _pending.add(_RowChange(_ChangeKind.insert, index, count));
    notifyListeners();
  }

  /// [count] rows were removed, starting at [index].
  void rowsRemoved(int index, int count) {
    assert(index >= 0 && count >= 0);
    if (count == 0) return;
    _selected.remove(index, count);
    _pending.add(_RowChange(_ChangeKind.remove, index, count));
    notifyListeners();
  }

  /// The values in row [index] changed.
  void rowChanged(int index) {
    assert(index >= 0);
    _pending.add(_RowChange(_ChangeKind.change, index, 1));
    notifyListeners();
  }

  /// Anything may have changed: the grid reads its rows again, and the
  /// selection is cleared.
  void reset() {
    _selected.clear();
    _pending
      ..clear()
      ..add(const _RowChange(_ChangeKind.reset, 0, 0));
    notifyListeners();
  }

  /// Takes the changes since the last call, in order.
  List<_RowChange> _takePending() {
    if (_pending.isEmpty) return const <_RowChange>[];
    final List<_RowChange> changes = List<_RowChange>.of(_pending);
    _pending.clear();
    return changes;
  }
}

enum _ChangeKind { insert, remove, change, reset }

/// One change to the rows: [count] rows at [index].
@immutable
final class _RowChange {
  const _RowChange(this.kind, this.index, this.count);

  final _ChangeKind kind;
  final int index;
  final int count;
}
