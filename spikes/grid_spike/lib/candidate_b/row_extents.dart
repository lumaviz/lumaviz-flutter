import 'dart:typed_data';

/// Row geometry for candidate B. Every query is O(1) or O(log n), so nothing
/// walks all rows during layout.
abstract class RowExtents {
  int get count;

  /// Sum of all row extents.
  double get total;

  /// Whether rows size to their content (measured during layout).
  bool get measuresContent;

  /// Top of [row], measured from the top of row 0.
  double offsetOf(int row);

  double extentOf(int row);

  /// The row that contains [offset], clamped to `[0, count - 1]`.
  int rowAt(double offset);

  /// Sets the extent of [row] and returns the change.
  double setExtent(int row, double extent);
}

/// Every row has the same extent.
class FixedRowExtents implements RowExtents {
  FixedRowExtents(this.count, this.extent);

  @override
  final int count;
  final double extent;

  @override
  double get total => count * extent;

  @override
  bool get measuresContent => false;

  @override
  double offsetOf(int row) => row * extent;

  @override
  double extentOf(int row) => extent;

  @override
  int rowAt(double offset) {
    if (count == 0 || offset <= 0) return 0;
    final int row = offset ~/ extent;
    return row < count ? row : count - 1;
  }

  @override
  double setExtent(int row, double extent) => 0;
}

/// Rows start at an estimate and take their measured extent once laid out.
/// Offsets live in a Fenwick tree over a `Float64List`: about 16 MB for
/// 1M rows, with O(log n) updates, offsets and lookups.
class MeasuredRowExtents implements RowExtents {
  MeasuredRowExtents(this.count, double estimate)
    : _extents = Float64List(count)..fillRange(0, count, estimate),
      _tree = Float64List(count + 1),
      _total = count * estimate,
      _topBit = _highestPowerOfTwo(count) {
    // Linear-time build: each node adds itself to its parent.
    for (int i = 1; i <= count; i++) {
      _tree[i] += _extents[i - 1];
      final int parent = i + (i & -i);
      if (parent <= count) _tree[parent] += _tree[i];
    }
  }

  @override
  final int count;
  final Float64List _extents;
  final Float64List _tree;
  double _total;
  final int _topBit;

  static int _highestPowerOfTwo(int n) {
    int bit = 1;
    while (bit * 2 <= n) {
      bit *= 2;
    }
    return bit;
  }

  @override
  double get total => _total;

  @override
  bool get measuresContent => true;

  @override
  double offsetOf(int row) {
    double sum = 0;
    for (int i = row; i > 0; i -= i & -i) {
      sum += _tree[i];
    }
    return sum;
  }

  @override
  double extentOf(int row) => _extents[row];

  @override
  int rowAt(double offset) {
    if (count == 0 || offset <= 0) return 0;
    if (offset >= _total) return count - 1;
    // Largest `pos` with offsetOf(pos) <= offset; row `pos` contains offset.
    int pos = 0;
    double remaining = offset;
    for (int step = _topBit; step > 0; step >>= 1) {
      final int next = pos + step;
      if (next <= count && _tree[next] <= remaining) {
        pos = next;
        remaining -= _tree[next];
      }
    }
    return pos < count ? pos : count - 1;
  }

  @override
  double setExtent(int row, double extent) {
    final double delta = extent - _extents[row];
    if (delta == 0) return 0;
    _extents[row] = extent;
    for (int i = row + 1; i <= count; i += i & -i) {
      _tree[i] += delta;
    }
    _total += delta;
    return delta;
  }
}
