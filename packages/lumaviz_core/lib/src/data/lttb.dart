part of 'xy_data.dart';

/// Largest-Triangle-Three-Buckets downsampling (Steinarsson, 2013): picks
/// the points of a line that best keep its shape when it is drawn with
/// fewer points.
///
/// The first and last points are always kept. The points between them are
/// split into `count - 2` buckets of nearly equal size, and each bucket
/// keeps one point: the one that makes the largest triangle with the point
/// kept from the bucket before and the average of the bucket after. So a
/// lone peak or dip is kept, while noise is thinned out.
///
/// It returns indices into the data, in ascending order, and never copies
/// points. Typed columns and ring buffers are read straight from their
/// lists. The data must be sorted by x.
///
/// A y that is NaN or infinite is a missing value. A bucket keeps a point
/// with a value when it has one, so a gap shorter than a bucket is bridged,
/// and one that fills a bucket is kept.
///
/// ```dart
/// final Int32List kept = LvLttb.select(data, 500);
/// for (final int i in kept) {
///   draw(data.xAt(i), data.yAt(i));
/// }
/// ```
abstract final class LvLttb {
  /// The indices of [count] points of [data] picked from index [start] up
  /// to [end] (not included; the data's length when null). When that range
  /// holds no more than [count] points, every index in it is returned.
  ///
  /// [count] must be at least 3.
  static Int32List select(LvXYData data, int count, {int start = 0, int? end}) {
    final int stop = RangeError.checkValidRange(start, end, data.length);
    _checkCount(count);
    final Int32List out = Int32List(math.min(count, stop - start));
    selectInto(data, count, out, start: start, end: stop);
    return out;
  }

  /// Like [select], but writes the indices into [out] and returns how many
  /// it wrote. Reusing [out] saves an allocation per frame.
  ///
  /// [out] must hold [count] indices, or as many as the range has points if
  /// that is fewer.
  static int selectInto(
    LvXYData data,
    int count,
    Int32List out, {
    int start = 0,
    int? end,
  }) {
    final int stop = RangeError.checkValidRange(start, end, data.length);
    _checkCount(count);
    assert(data.sortedByX, 'LTTB needs data sorted by x');
    final int n = stop - start;
    final int needed = math.min(count, n);
    if (out.length < needed) {
      throw ArgumentError.value(
        out.length,
        'out.length',
        'must be at least $needed',
      );
    }
    if (n <= count) {
      for (int i = 0; i < n; i++) {
        out[i] = start + i;
      }
      return n;
    }

    final _LttbReader r = switch (data) {
      LvXYColumns(:final Float64List x, :final Float64List y) => _TypedReader(
        x,
        y,
        0,
      ),
      final LvXYRingBuffer ring => _TypedReader(
        ring._xs,
        ring._ys,
        ring._start,
      ),
      _ => _DataReader(data),
    };
    // Bucket b holds indices [start + 1 + b * inner ~/ buckets, the same
    // for b + 1): integer bounds, so no rounding moves a point between
    // buckets. The bucket after the last is the last point alone.
    final int buckets = count - 2;
    final int inner = n - 2;
    int kept = start;
    int from = start + 1;
    out[0] = start;
    for (int b = 0; b < buckets; b++) {
      final int to = start + 1 + (b + 1) * inner ~/ buckets;
      final int nextTo = b + 1 < buckets
          ? start + 1 + (b + 2) * inner ~/ buckets
          : stop;
      r
        ..sumX = 0
        ..sumY = 0
        ..sum(to, nextTo);
      int size = nextTo - to;
      if (!r.sumY.isFinite) size = r.sumPresent(to, nextTo);
      r
        ..bx = r.sumX / size
        ..by = r.sumY / size
        ..ax = r.xAt(kept)
        ..ay = r.yAt(kept);
      // Beside a gap one end of the triangle has no y: it takes the other's.
      if (!r.by.isFinite) r.by = r.ay.isFinite ? r.ay : 0;
      if (!r.ay.isFinite) r.ay = r.by;
      r
        ..bestArea = -1
        ..bestIndex = from
        ..scan(from, to);
      // An infinite y makes the largest triangle of all.
      if (r.bestArea == double.infinity) r.scanPresent(from, to);
      kept = r.bestIndex;
      out[b + 1] = kept;
      from = to;
    }
    out[count - 1] = stop - 1;
    return count;
  }

  static void _checkCount(int count) {
    if (count < 3) {
      throw ArgumentError.value(count, 'count', 'must be at least 3');
    }
  }
}

/// Reads the points for [LvLttb], a bucket at a time. Each subclass runs the
/// per-point loops over its own storage.
sealed class _LttbReader {
  // The sum over a bucket, from sum.
  double sumX = 0;
  double sumY = 0;
  // The point kept from the bucket before (a) and the next bucket's
  // average (b), for scan.
  double ax = 0;
  double ay = 0;
  double bx = 0;
  double by = 0;
  // The best point so far, from scan. Twice the triangle's area.
  double bestArea = -1;
  int bestIndex = 0;

  double xAt(int i);
  double yAt(int i);

  /// Adds the x and y of indices [from, to) to [sumX] and [sumY].
  void sum(int from, int to);

  /// Sets [sumX] to the sum of every x in [from, to) and [sumY] to that of
  /// the finite ys, scaled up as if every point had one, and returns the
  /// number of points. [sumY] is NaN when none has a y. For the rare bucket
  /// with a missing value, so that [sum] needs no check per point.
  int sumPresent(int from, int to) {
    double sx = 0;
    double sy = 0;
    int present = 0;
    for (int i = from; i < to; i++) {
      sx += xAt(i);
      final double y = yAt(i);
      if (!y.isFinite) continue;
      sy += y;
      present++;
    }
    final int size = to - from;
    sumX = sx;
    sumY = present == 0 ? double.nan : sy / present * size;
    return size;
  }

  /// Finds the index in [from, to) whose point makes the largest triangle
  /// with a and b, updating [bestArea] and [bestIndex] when it beats them.
  void scan(int from, int to);

  /// What [scan] would find without the infinite ys, or [from] when no y is
  /// finite.
  void scanPresent(int from, int to) {
    bestArea = -1;
    bestIndex = from;
    for (int i = from; i < to; i++) {
      final double y = yAt(i);
      if (!y.isFinite) continue;
      final double area = ((ax - bx) * (y - ay) - (ax - xAt(i)) * (by - ay))
          .abs();
      if (area > bestArea) {
        bestArea = area;
        bestIndex = i;
      }
    }
  }
}

/// Two `Float64List`s, where index i sits in slot i + [offset] until the
/// storage wraps: typed columns (offset 0, never wrapping) and ring buffers.
final class _TypedReader extends _LttbReader {
  _TypedReader(this.xs, this.ys, this.offset);

  final Float64List xs;
  final Float64List ys;
  final int offset;

  int _slot(int i) {
    final int p = i + offset;
    return p < xs.length ? p : p - xs.length;
  }

  @override
  double xAt(int i) => xs[_slot(i)];

  @override
  double yAt(int i) => ys[_slot(i)];

  @override
  void sum(int from, int to) {
    final int split = xs.length - offset;
    if (from < split) _sumRun(from + offset, math.min(to, split) + offset);
    if (to > split) _sumRun(math.max(from, split) - split, to - split);
  }

  void _sumRun(int from, int to) {
    final Float64List xs = this.xs;
    final Float64List ys = this.ys;
    double sx = 0;
    double sy = 0;
    for (int i = from; i < to; i++) {
      sx += xs[i];
      sy += ys[i];
    }
    sumX += sx;
    sumY += sy;
  }

  @override
  void scan(int from, int to) {
    final int split = xs.length - offset;
    if (from < split) {
      _scanRun(from + offset, math.min(to, split) + offset, -offset);
    }
    if (to > split) {
      _scanRun(math.max(from, split) - split, to - split, split);
    }
  }

  /// Scans slots [from, to); slot i is index i + [shift].
  void _scanRun(int from, int to, int shift) {
    final Float64List xs = this.xs;
    final Float64List ys = this.ys;
    final double ax = this.ax;
    final double ay = this.ay;
    final double abx = ax - bx;
    final double bay = by - ay;
    double best = bestArea;
    int found = -1;
    for (int i = from; i < to; i++) {
      final double area = (abx * (ys[i] - ay) - (ax - xs[i]) * bay).abs();
      if (area > best) {
        best = area;
        found = i;
      }
    }
    if (found >= 0) {
      bestArea = best;
      bestIndex = found + shift;
    }
  }
}

/// Any other data, read through xAt and yAt.
final class _DataReader extends _LttbReader {
  _DataReader(this.data);

  final LvXYData data;

  @override
  double xAt(int i) => data.xAt(i);

  @override
  double yAt(int i) => data.yAt(i);

  @override
  void sum(int from, int to) {
    double sx = 0;
    double sy = 0;
    for (int i = from; i < to; i++) {
      sx += data.xAt(i);
      sy += data.yAt(i);
    }
    sumX += sx;
    sumY += sy;
  }

  @override
  void scan(int from, int to) {
    final double ax = this.ax;
    final double ay = this.ay;
    final double abx = ax - bx;
    final double bay = by - ay;
    double best = bestArea;
    int found = -1;
    for (int i = from; i < to; i++) {
      final double area = (abx * (data.yAt(i) - ay) - (ax - data.xAt(i)) * bay)
          .abs();
      if (area > best) {
        best = area;
        found = i;
      }
    }
    if (found >= 0) {
      bestArea = best;
      bestIndex = found;
    }
  }
}
