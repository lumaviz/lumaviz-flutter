part of 'xy_data.dart';

/// The newest points of a live series, in a ring buffer of fixed [capacity]
/// over two `Float64List`s.
///
/// An [LvSeriesController] makes it and appends to it; read it like any
/// other [LvXYData]. Index 0 is the oldest point held, and `length - 1` the
/// newest. Once the buffer is full, each new point drops the oldest, so its
/// memory stays at 16 bytes per point of capacity however long the stream
/// runs.
///
/// x must not decrease from one point to the next, as for any sorted data;
/// debug builds check each append. [bounds] is kept up to date as points
/// arrive: it costs about `2 * sqrt(capacity)` steps rather than a read of
/// every point. [revision] goes up with every change, and [changes] is the
/// controller, which notifies once per frame.
final class LvXYRingBuffer extends LvXYData {
  LvXYRingBuffer._(this._owner, int capacity)
    : _xs = Float64List(capacity),
      _ys = Float64List(capacity),
      _shift = _shiftFor(capacity),
      _low = Float64List(((capacity - 1) >> _shiftFor(capacity)) + 1),
      _high = Float64List(((capacity - 1) >> _shiftFor(capacity)) + 1);

  // Blocks of at least 64 slots, and about the square root of the capacity.
  static int _shiftFor(int capacity) => math.max(6, capacity.bitLength >> 1);

  final LvSeriesController _owner;
  final Float64List _xs;
  final Float64List _ys;

  // The storage is split into blocks of 2^_shift slots. For each block,
  // _low and _high hold the lowest and highest y written since the write
  // position last entered it. So every block the write position has left
  // is summed up exactly, and bounds reads one summary per block plus, once
  // the buffer is full, the oldest points still in the block being written.
  final int _shift;
  final Float64List _low;
  final Float64List _high;

  // The slot of index 0, and how many points are held. Until the buffer is
  // full, _start stays 0.
  int _start = 0;
  int _length = 0;
  int _revision = 0;
  int _dropped = 0;

  /// The most points held.
  int get capacity => _xs.length;

  @override
  int get length => _length;

  @override
  int get revision => _revision;

  /// The [LvSeriesController] that fills this buffer.
  @override
  Listenable get changes => _owner;

  /// How many points have left the front of the buffer since it was made:
  /// the oldest ones, dropped as new points arrived once it was full, and
  /// every point a clear removed.
  ///
  /// So `dropped + length` counts every point ever appended, and the point
  /// appended k-th (counting from 0) sits at index `k - dropped` while it
  /// is held.
  int get dropped => _dropped;

  /// The storage slot of index [i].
  int _slot(int i) {
    IndexError.check(i, _length, indexable: this, name: 'i');
    final int p = _start + i;
    return p < _xs.length ? p : p - _xs.length;
  }

  @override
  double xAt(int i) => _xs[_slot(i)];

  @override
  double yAt(int i) => _ys[_slot(i)];

  @override
  int lowerBoundX(double value) {
    final Float64List xs = _xs;
    final int cap = xs.length;
    final int start = _start;
    int low = 0;
    int high = _length;
    while (low < high) {
      final int mid = (low + high) >> 1;
      final int p = start + mid;
      if (xs[p < cap ? p : p - cap] < value) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  /// The bounds of all points, or null when there are none. Kept up to
  /// date as points arrive, this takes about `2 * sqrt(capacity)` steps
  /// rather than a read of every point.
  @override
  LvXYBounds? bounds() {
    final int n = _length;
    if (n == 0) return null;
    final Float64List low = _low;
    final Float64List high = _high;
    final int cap = _xs.length;
    final bool full = n == cap;
    int head = _start + n;
    if (head >= cap) head -= cap;
    final int headBlock = head >> _shift;
    final int headStart = headBlock << _shift;
    double minY = double.infinity;
    double maxY = double.negativeInfinity;
    // The blocks the write position has left: every other block once the
    // buffer is full, and the ones before it until then.
    final int done = full ? low.length : headBlock;
    for (int b = 0; b < done; b++) {
      if (b == headBlock) continue;
      if (low[b] < minY) minY = low[b];
      if (high[b] > maxY) maxY = high[b];
    }
    // The newest points, in the block being written.
    if (head > headStart) {
      if (low[headBlock] < minY) minY = low[headBlock];
      if (high[headBlock] > maxY) maxY = high[headBlock];
    }
    // The oldest points, in the rest of that block.
    if (full) {
      final Float64List ys = _ys;
      final int end = math.min(headStart + (1 << _shift), cap);
      for (int i = head; i < end; i++) {
        final double y = ys[i];
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
    return LvXYBounds(xAt(0), xAt(n - 1), minY, maxY);
  }

  // Index i sits in slot i + _start before the storage wraps, and in slot
  // i - split after it, where split is capacity - _start. So any run of
  // indices is at most two straight runs of slots, and each loop below reads
  // the typed lists directly.

  @override
  int project(LvXYWindow window, Float32List out) {
    final _Projection p = _Projection(window);
    final int n = _length;
    int i0 = lowerBoundX(window.xStart);
    if (i0 > 0) i0--;
    int i1 = lowerBoundX(window.xEnd);
    if (i1 < n) i1++;
    if (i0 >= i1) return 0;
    final int start = _start;
    final int split = _xs.length - start;
    if (i1 - i0 <= 2 * window.width) {
      int w = 0;
      if (i0 < split) {
        w = _writeRun(p, out, w, i0 + start, math.min(i1, split) + start);
      }
      if (i1 > split) {
        w = _writeRun(p, out, w, math.max(i0, split) - split, i1 - split);
      }
      return w >> 1;
    }
    final int first = _slot(i0);
    final _Column column = _Column(out, p.left)
      ..start(p.column(_xs[first]), i0, p.sy(_ys[first]));
    final int from = i0 + 1;
    if (from < split) {
      _columnRun(p, column, from + start, math.min(i1, split) + start, -start);
    }
    if (i1 > split) {
      _columnRun(p, column, math.max(from, split) - split, i1 - split, split);
    }
    return column.finish();
  }

  /// Writes slots [from, to) to [out] from position [w], and returns the
  /// position after them.
  int _writeRun(_Projection p, Float32List out, int w, int from, int to) {
    final Float64List xs = _xs;
    final Float64List ys = _ys;
    int at = w;
    for (int i = from; i < to; i++) {
      out[at++] = p.sx(xs[i]);
      out[at++] = p.sy(ys[i]);
    }
    return at;
  }

  /// Adds slots [from, to) to [column]; slot i is index i + [shift].
  void _columnRun(_Projection p, _Column column, int from, int to, int shift) {
    final Float64List xs = _xs;
    final Float64List ys = _ys;
    for (int i = from; i < to; i++) {
      column.add(p.column(xs[i]), i + shift, p.sy(ys[i]));
    }
  }

  void _add(double x, double y) {
    assert(_debugCheckAppend(x));
    final int cap = _xs.length;
    int head = _start + _length;
    if (head >= cap) head -= cap;
    _xs[head] = x;
    _ys[head] = y;
    _summarise(head, head + 1);
    if (_length == cap) {
      // The new point took the oldest one's slot.
      _start = head + 1 == cap ? 0 : head + 1;
      _dropped++;
    } else {
      _length++;
    }
    _revision++;
  }

  void _addAll(List<double> xs, List<double> ys) {
    final int k = xs.length;
    assert(_debugCheckAppendAll(xs));
    final int cap = _xs.length;
    if (k >= cap) {
      // Only the newest capacity points stay.
      _xs.setRange(0, cap, xs, k - cap);
      _ys.setRange(0, cap, ys, k - cap);
      _summarise(0, cap);
      _dropped += _length + k - cap;
      _start = 0;
      _length = cap;
    } else {
      int head = _start + _length;
      if (head >= cap) head -= cap;
      final int first = math.min(k, cap - head);
      _xs.setRange(head, head + first, xs);
      _ys.setRange(head, head + first, ys);
      _summarise(head, head + first);
      if (first < k) {
        _xs.setRange(0, k - first, xs, first);
        _ys.setRange(0, k - first, ys, first);
        _summarise(0, k - first);
      }
      final int over = math.max(0, _length + k - cap);
      _length += k - over;
      _start = (_start + over) % cap;
      _dropped += over;
    }
    _revision++;
  }

  void _clear() {
    _dropped += _length;
    _length = 0;
    _start = 0;
    _revision++;
  }

  /// Updates the block summaries for slots [from, to), just written in
  /// order.
  void _summarise(int from, int to) {
    final Float64List ys = _ys;
    final Float64List low = _low;
    final Float64List high = _high;
    final int shift = _shift;
    final int mask = (1 << shift) - 1;
    for (int i = from; i < to; i++) {
      final int b = i >> shift;
      if (i & mask == 0) {
        low[b] = double.infinity;
        high[b] = double.negativeInfinity;
      }
      final double y = ys[i];
      if (y < low[b]) low[b] = y;
      if (y > high[b]) high[b] = y;
    }
  }

  bool _debugCheckAppend(double x) {
    if (_length > 0) {
      final double last = xAt(_length - 1);
      if (x < last) {
        throw ArgumentError(
          'x decreases: $x after $last. Append points in order of x.',
        );
      }
    }
    return true;
  }

  bool _debugCheckAppendAll(List<double> xs) {
    for (int i = 0; i < xs.length; i++) {
      final double previous = i == 0
          ? (_length == 0 ? double.negativeInfinity : xAt(_length - 1))
          : xs[i - 1];
      if (xs[i] < previous) {
        throw ArgumentError(
          'x decreases at point $i of the batch: ${xs[i]} after $previous. '
          'Append points in order of x.',
        );
      }
    }
    return true;
  }
}
