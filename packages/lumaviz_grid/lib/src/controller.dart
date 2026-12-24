part of 'data_grid.dart';

/// Tells an [LvDataGrid] how the data it shows has changed.
///
/// The grid reads the app's rows in place and never diffs whole lists. After
/// changing the list (or whatever answers `cellValue`), call the method that
/// says what changed. The grid then reads the row count again and rebuilds
/// the cells on screen.
///
/// When rows are inserted or removed above the first row on screen, the grid
/// keeps that row where it is, so live data does not move what the user is
/// reading. At the very top, inserted rows come into view.
///
/// A controller drives one grid at a time.
class LvGridController extends ChangeNotifier {
  final List<_RowChange> _pending = <_RowChange>[];

  /// [count] rows were inserted, the first of them at [index].
  void rowsInserted(int index, int count) {
    assert(index >= 0 && count >= 0);
    if (count == 0) return;
    _pending.add(_RowChange(index, count));
    notifyListeners();
  }

  /// [count] rows were removed, starting at [index].
  void rowsRemoved(int index, int count) {
    assert(index >= 0 && count >= 0);
    if (count == 0) return;
    _pending.add(_RowChange(index, -count));
    notifyListeners();
  }

  /// The values in row [index] changed.
  void rowChanged(int index) {
    assert(index >= 0);
    notifyListeners();
  }

  /// Anything may have changed: the grid reads its rows again.
  void reset() {
    _pending.clear();
    notifyListeners();
  }

  /// Takes the inserts and removals since the last call, in order.
  List<_RowChange> _takePending() {
    if (_pending.isEmpty) return const <_RowChange>[];
    final List<_RowChange> changes = List<_RowChange>.of(_pending);
    _pending.clear();
    return changes;
  }
}

/// An insert (positive [count]) or a removal (negative [count]) at [index].
@immutable
final class _RowChange {
  const _RowChange(this.index, this.count);

  final int index;
  final int count;
}
