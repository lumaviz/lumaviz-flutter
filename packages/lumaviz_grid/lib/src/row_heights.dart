part of 'data_grid.dart';

/// How tall an [LvDataGrid]'s data rows are.
enum LvGridRowSizing {
  /// Every row is [LvDataGrid.rowHeight] tall. Row geometry is arithmetic,
  /// and nothing is kept per row.
  fixed,

  /// A row is as tall as the tallest of its cells in the columns that size
  /// rows ([LvGridColumn.sizesRow]), and at least [LvDataGrid.rowHeight].
  /// Rows not yet laid out count as [LvDataGrid.rowHeight] until they are.
  content,
}

/// The heights of content-sized rows: kept by data row, so a sort or a
/// filter keeps them, with a Fenwick tree over display positions for
/// offsets.
///
/// Every query a layout pass makes is O(log n). At 1M rows this keeps 4 MB
/// of heights (`Float32List`: a row's height is exact to well under a pixel)
/// and 8 MB of tree (`Float64List`: its sums reach tens of millions of
/// pixels, where 32-bit floats are 4 px apart), plus 4 MB for the reverse
/// order once a sorted row changes. The tree is rebuilt in O(n) when the
/// rows or their order change.
final class _RowHeights {
  /// Measured heights by data row; 0 for a row not measured yet.
  Float32List _byRow = Float32List(0);

  /// The Fenwick tree over display positions, 1-based.
  Float64List _tree = Float64List(1);
  int _count = 0;
  int _topBit = 0;
  double _total = 0;
  double _least = 0;
  Int32List? _order;

  /// The display position of each data row, -1 for a row a filter hides;
  /// built when first needed.
  Int32List? _positionOf;
  bool _dirty = true;

  /// Goes up whenever heights are forgotten or rows come and go, so the
  /// viewport knows to lay out again.
  int version = 0;

  /// How many rows are shown.
  int get count => _count;

  /// The height of every row together.
  double get total => _total;

  /// Forgets every measured height, so each row is measured again.
  void forgetAll() {
    _byRow.fillRange(0, _byRow.length, 0);
    _dirty = true;
    version++;
  }

  /// Forgets the height of data row [row], so it is measured again.
  void forget(int row) {
    if (row < 0 || row >= _byRow.length || _byRow[row] == 0) return;
    _byRow[row] = 0;
    version++;
    if (_dirty) return;
    final int position = _positionFor(row);
    if (position < 0 || position >= _count) return;
    _add(position, _least - heightAt(position));
  }

  /// [count] data rows were inserted at [index]; they are not measured yet.
  void rowsInserted(int index, int count) {
    final int length = _byRow.length;
    if (index > length) return;
    final Float32List next = Float32List(length + count);
    next.setRange(0, index, _byRow);
    next.setRange(index + count, length + count, _byRow, index);
    _byRow = next;
    _dirty = true;
    version++;
  }

  /// [count] data rows were removed at [index].
  void rowsRemoved(int index, int count) {
    final int length = _byRow.length;
    if (index >= length) return;
    final int end = math.min(length, index + count);
    final Float32List next = Float32List(length - (end - index));
    next.setRange(0, index, _byRow);
    next.setRange(index, next.length, _byRow, end);
    _byRow = next;
    _dirty = true;
    version++;
  }

  /// Brings the tree up to date with the [rows] data rows, shown in [order]
  /// (all of them in data order when `null`), each at least [least] tall.
  /// Cheap when nothing changed.
  void sync(int rows, Int32List? order, double least) {
    final int count = order?.length ?? rows;
    if (!_dirty &&
        count == _count &&
        rows == _byRow.length &&
        identical(order, _order) &&
        least == _least) {
      return;
    }
    if (_byRow.length != rows) {
      // Rows came or went without a word to the controller: keep what
      // still lines up.
      final Float32List next = Float32List(rows);
      next.setRange(0, math.min(rows, _byRow.length), _byRow);
      _byRow = next;
    }
    _count = count;
    _order = order;
    _positionOf = null;
    _least = least;
    if (_tree.length != count + 1) {
      _tree = Float64List(count + 1);
    } else {
      _tree.fillRange(0, _tree.length, 0);
    }
    double total = 0;
    for (int i = 1; i <= count; i++) {
      final double h = _heightOf(order == null ? i - 1 : order[i - 1]);
      total += h;
      _tree[i] += h;
      final int parent = i + (i & -i);
      if (parent <= count) _tree[parent] += _tree[i];
    }
    _total = total;
    int bit = 1;
    while (bit * 2 <= count) {
      bit *= 2;
    }
    _topBit = count == 0 ? 0 : bit;
    _dirty = false;
  }

  /// The data row's measured height, or [_least]. A group's header row
  /// (a negative entry) is always [_least] tall.
  double _heightOf(int row) {
    if (row < 0) return _least;
    final double h = _byRow[row];
    return h > _least ? h : _least;
  }

  int _positionFor(int row) {
    final Int32List? order = _order;
    if (order == null) return row;
    return (_positionOf ??= _reverse(order, _byRow.length))[row];
  }

  static Int32List _reverse(Int32List order, int rows) {
    final Int32List out = Int32List(rows)..fillRange(0, rows, -1);
    for (int i = 0; i < order.length; i++) {
      if (order[i] >= 0) out[order[i]] = i;
    }
    return out;
  }

  /// Top of the row at display [position], from the top of the first row.
  double offsetOf(int position) {
    double sum = 0;
    for (int i = position; i > 0; i -= i & -i) {
      sum += _tree[i];
    }
    return sum;
  }

  /// The height of the row at display [position], as the tree has it.
  double heightAt(int position) => offsetOf(position + 1) - offsetOf(position);

  /// The display position of the row that holds [offset], clamped to the
  /// rows.
  int positionAt(double offset) {
    if (_count == 0 || offset <= 0) return 0;
    if (offset >= _total) return _count - 1;
    int pos = 0;
    double remaining = offset;
    for (int step = _topBit; step > 0; step >>= 1) {
      final int next = pos + step;
      if (next <= _count && _tree[next] <= remaining) {
        pos = next;
        remaining -= _tree[next];
      }
    }
    return pos < _count ? pos : _count - 1;
  }

  /// Records the measured [height] of the row at display [position], and
  /// returns how much taller it got.
  double setHeight(int position, double height) {
    final int row = _order == null ? position : _order![position];
    if (row < 0) return 0; // a group's header row keeps its height
    final double before = heightAt(position);
    _byRow[row] = height;
    final double delta = (height > _least ? height : _least) - before;
    if (delta != 0) _add(position, delta);
    return delta;
  }

  void _add(int position, double delta) {
    if (delta == 0) return;
    for (int i = position + 1; i <= _count; i += i & -i) {
      _tree[i] += delta;
    }
    _total += delta;
  }
}
