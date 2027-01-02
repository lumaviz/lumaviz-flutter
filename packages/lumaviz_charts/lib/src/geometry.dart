import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis_layout.dart' show log10;
import 'series.dart' show LvStepMode;

// Series geometry from projected screen points: (x, y) pairs in a
// Float32List, as LvXYData.project writes them. Kept apart from the render
// object so tests can check shapes exactly.
//
// A point that isn't finite is a missing value (ADR-0004), and must not get
// into a path: one such coordinate makes the engine drop the whole path. The
// paths stop at it and start again at the next point.

/// Whether point [j] of [pts] is somewhere on screen, not a missing value.
bool _isPresent(Float32List pts, int j) =>
    pts[2 * j].isFinite && pts[2 * j + 1].isFinite;

/// A polyline through the first [n] points of [pts], broken at missing
/// values.
Path linePath(Float32List pts, int n) {
  final Path path = Path();
  bool drawing = false;
  for (int j = 0; j < n; j++) {
    if (!_isPresent(pts, j)) {
      drawing = false;
    } else if (drawing) {
      path.lineTo(pts[2 * j], pts[2 * j + 1]);
    } else {
      path.moveTo(pts[2 * j], pts[2 * j + 1]);
      drawing = true;
    }
  }
  return path;
}

/// The points that [linePath] and [stepPath] draw nothing for, because no
/// neighbour is there to join them to, as (x, y) pairs, or null when there
/// are none: a point alone between missing values, or a line's only point.
Float32List? lonePoints(Float32List pts, int n) {
  List<double>? lone;
  int j = 0;
  while (j < n) {
    if (!_isPresent(pts, j)) {
      j++;
      continue;
    }
    final double x = pts[2 * j];
    final double y = pts[2 * j + 1];
    // A pixel column can hold one point four times over: still one place.
    bool moves = false;
    for (j++; j < n && _isPresent(pts, j); j++) {
      if (pts[2 * j] != x || pts[2 * j + 1] != y) moves = true;
    }
    if (!moves) (lone ??= <double>[]).addAll(<double>[x, y]);
  }
  return lone == null ? null : Float32List.fromList(lone);
}

/// A step line through the first [n] points of [pts], broken at missing
/// values.
Path stepPath(Float32List pts, int n, LvStepMode mode) {
  final Path path = Path();
  bool drawing = false;
  for (int j = 0; j < n; j++) {
    if (!_isPresent(pts, j)) {
      drawing = false;
      continue;
    }
    final double x = pts[2 * j];
    final double y = pts[2 * j + 1];
    if (!drawing) {
      path.moveTo(x, y);
      drawing = true;
      continue;
    }
    final double px = pts[2 * j - 2];
    final double py = pts[2 * j - 1];
    switch (mode) {
      case LvStepMode.after:
        path.lineTo(x, py);
      case LvStepMode.before:
        path.lineTo(px, y);
      case LvStepMode.middle:
        final double m = (px + x) / 2;
        path
          ..lineTo(m, py)
          ..lineTo(m, y);
    }
    path.lineTo(x, y);
  }
  return path;
}

/// The closed areas between [linePath]'s line through the first [n] points
/// of [pts] and the horizontal line at [baseY]: one for each unbroken run.
Path areaPath(Float32List pts, int n, double baseY) {
  final Path path = Path();
  bool drawing = false;
  for (int j = 0; j <= n; j++) {
    if (j < n && _isPresent(pts, j)) {
      if (!drawing) path.moveTo(pts[2 * j], baseY);
      drawing = true;
      path.lineTo(pts[2 * j], pts[2 * j + 1]);
    } else if (drawing) {
      path
        ..lineTo(pts[2 * j - 2], baseY)
        ..close();
      drawing = false;
    }
  }
  return path;
}

/// Vertical bar segments from [baseY] to the first [n] points of [pts], as
/// (x, top, x, bottom) in [out], which must hold `4 * n` floats. Returns the
/// number of segments.
///
/// Drawn as lines with butt caps, a segment is a bar as wide as the stroke.
/// Points that share an x, such as a pixel column that projection reduced to
/// its first, lowest, highest and last points, merge into one segment over
/// their full range, so no two bars overlap. (One filled path of overlapping
/// rectangles stalled the raster thread at 1M points.) A missing value adds
/// nothing to its bar.
int barSegments(Float32List pts, int n, double baseY, Float32List out) {
  int w = 0;
  int j = 0;
  while (j < n) {
    final double x = pts[2 * j];
    double top = baseY;
    double bottom = baseY;
    while (j < n && pts[2 * j] == x) {
      final double y = pts[2 * j + 1];
      if (y < top && y.isFinite) top = y;
      if (y > bottom && y.isFinite) bottom = y;
      j++;
    }
    out[w++] = x;
    out[w++] = top;
    out[w++] = x;
    out[w++] = bottom;
  }
  return w >> 2;
}

/// The bounds of [data]'s points, leaving out values that aren't finite, or
/// null when no x is. The least y is infinity and the greatest negative
/// infinity when no y is. Reads every point again only when the data's own
/// bounds aren't finite.
LvXYBounds? finiteBounds(LvXYData data) {
  final LvXYBounds? b = data.bounds();
  if (b == null ||
      (b.minX.isFinite &&
          b.maxX.isFinite &&
          b.minY.isFinite &&
          b.maxY.isFinite)) {
    return b;
  }
  double minX = double.infinity;
  double maxX = double.negativeInfinity;
  for (int i = 0; i < data.length; i++) {
    final double x = data.xAt(i);
    if (!x.isFinite) continue;
    if (x < minX) minX = x;
    if (x > maxX) maxX = x;
  }
  if (minX > maxX) return null;
  final (double minY, double maxY) = finiteYRange(data, 0, data.length);
  return LvXYBounds(minX, maxX, minY, maxY);
}

/// The least and greatest finite y of [data] from [start] up to [end];
/// infinity and negative infinity when there is none.
(double, double) finiteYRange(LvXYData data, int start, int end) {
  double low = double.infinity;
  double high = double.negativeInfinity;
  for (int i = start; i < end; i++) {
    final double y = data.yAt(i);
    if (!y.isFinite) continue;
    if (y < low) low = y;
    if (y > high) high = y;
  }
  return (low, high);
}

/// The smallest positive gap between neighbouring x values of sorted
/// [data], or null when there is none. Reads every x.
double? smallestGap(LvXYData data) {
  double gap = double.infinity;
  double previous = data.length == 0 ? 0 : data.xAt(0);
  for (int i = 1; i < data.length; i++) {
    final double x = data.xAt(i);
    final double d = x - previous;
    if (d > 0 && d < gap) gap = d;
    previous = x;
  }
  return gap.isFinite ? gap : null;
}

/// What a [RunningSmallest] keeps.
enum SmallestOf {
  /// The smallest positive gap between neighbouring x values, as
  /// [smallestGap] finds it.
  xGap,

  /// The smallest positive gap between the log10 of neighbouring x values
  /// above zero: [smallestGap] of the data as a log x-axis reads it.
  logXGap,

  /// The smallest y above zero, as [smallestPositive] finds it.
  positiveY,
}

/// The smallest x gap or positive y of a live [LvXYRingBuffer], kept up to
/// date from one revision to the next.
///
/// The buffer only appends points at the end and drops them from the start,
/// and its counts say how many it did of each. So an update reads only the
/// points that arrived since the last one, and reads every point again only
/// when the smallest value has left the front. It keeps where the newest
/// occurrence of that value is, so evenly spaced points, whose gaps are all
/// the smallest, never need a full read.
final class RunningSmallest {
  /// Creates a tracker of [of], which reads every point the first time.
  RunningSmallest(this.of);

  /// What it keeps.
  final SmallestOf of;

  /// How many times it has read every point, for tests.
  int debugFullReads = 0;

  // The buffer's counts at the last read: the points dropped, and the
  // points ever appended. -1 before the first read.
  int _dropped = -1;
  int _total = -1;
  double _best = double.infinity;
  // The appended index (see LvXYRingBuffer.dropped) of the newest point
  // where _best occurs; for a gap, of the later point of the two.
  int _at = -1;

  /// The smallest value in [buffer] as it is now, or null when there is
  /// none. [buffer] must be the same one every time.
  double? valueIn(LvXYRingBuffer buffer) {
    final int dropped = buffer.dropped;
    final int total = dropped + buffer.length;
    // The first appended index whose value counts: a gap needs the point
    // before it still held.
    final int first = of == SmallestOf.positiveY ? dropped : dropped + 1;
    final bool firstRead = _total < 0 || dropped < _dropped || total < _total;
    if (!firstRead) {
      // The points that arrived, which may hold a newer occurrence.
      final int from = math.max(_total, first);
      if (from < total) _scan(buffer, from - dropped, dropped);
    }
    if (firstRead || (_best < double.infinity && _at < first)) {
      // The first read, or every occurrence of the smallest value has
      // left: read every point.
      _best = double.infinity;
      _at = -1;
      debugFullReads++;
      if (first < total) _scan(buffer, first - dropped, dropped);
    }
    _dropped = dropped;
    _total = total;
    return _best < double.infinity ? _best : null;
  }

  /// Takes in the points of [buffer] from index [from] on, where index i
  /// was appended (dropped + i)-th.
  void _scan(LvXYRingBuffer buffer, int from, int dropped) {
    final int n = buffer.length;
    double best = _best;
    int at = _at;
    switch (of) {
      case SmallestOf.xGap:
        double previous = buffer.xAt(from - 1);
        for (int i = from; i < n; i++) {
          final double x = buffer.xAt(i);
          final double d = x - previous;
          if (d > 0 && d <= best) {
            best = d;
            at = dropped + i;
          }
          previous = x;
        }
      case SmallestOf.logXGap:
        double previous = buffer.xAt(from - 1);
        for (int i = from; i < n; i++) {
          final double x = buffer.xAt(i);
          if (previous > 0) {
            final double d = log10(x) - log10(previous);
            if (d > 0 && d <= best) {
              best = d;
              at = dropped + i;
            }
          }
          previous = x;
        }
      case SmallestOf.positiveY:
        for (int i = from; i < n; i++) {
          final double y = buffer.yAt(i);
          if (y > 0 && y <= best) {
            best = y;
            at = dropped + i;
          }
        }
    }
    _best = best;
    _at = at;
  }
}

/// The lowest and highest y in each block of sorted data, and where they
/// are, so that min-max decimation reads about one entry per block rather
/// than every point (see [projectMinMax]).
///
/// Two levels: blocks of [block1] points, and groups of [block2] points.
/// Each entry holds the first point with the block's lowest (highest) y:
/// its index and its y. A block with no point below infinity (above minus
/// infinity), such as a run of NaN gaps, has index -1 and y infinity (minus
/// infinity), which no comparison picks. Each block also keeps its first x,
/// for finding where a pixel column ends.
///
/// The ys are kept beside the indices, and the first xs in their own list,
/// so that a pixel column reads short runs of memory: between frames a
/// phone's caches go cold, and a read that jumps into the data costs far
/// more than the arithmetic. At 1M points it takes about 1 MB, against the
/// data's 16 MB.
final class MinMaxSummary {
  /// Summarises [xs] and [ys], which must have the same length, reading
  /// each value once.
  MinMaxSummary(Float64List xs, Float64List ys)
    : assert(xs.length == ys.length, 'x and y must have the same length'),
      length = ys.length,
      _firstX = Float64List(_count(ys.length, _shift1)),
      _lowAt1 = Int32List(_count(ys.length, _shift1)),
      _highAt1 = Int32List(_count(ys.length, _shift1)),
      _low1 = Float64List(_count(ys.length, _shift1)),
      _high1 = Float64List(_count(ys.length, _shift1)),
      _lowAt2 = Int32List(_count(ys.length, _shift2)),
      _highAt2 = Int32List(_count(ys.length, _shift2)),
      _low2 = Float64List(_count(ys.length, _shift2)),
      _high2 = Float64List(_count(ys.length, _shift2)) {
    final int n = ys.length;
    for (int b = 0; b < _low1.length; b++) {
      final int from = b << _shift1;
      final int end = math.min(n, from + block1);
      int lowAt = -1;
      int highAt = -1;
      double low = double.infinity;
      double high = double.negativeInfinity;
      for (int i = from; i < end; i++) {
        final double y = ys[i];
        if (y < low) {
          low = y;
          lowAt = i;
        }
        if (y > high) {
          high = y;
          highAt = i;
        }
      }
      _firstX[b] = xs[from];
      _lowAt1[b] = lowAt;
      _highAt1[b] = highAt;
      _low1[b] = low;
      _high1[b] = high;
    }
    const int per = block2 >> _shift1;
    for (int g = 0; g < _low2.length; g++) {
      final int end = math.min(_low1.length, (g + 1) * per);
      int lowAt = -1;
      int highAt = -1;
      double low = double.infinity;
      double high = double.negativeInfinity;
      for (int b = g * per; b < end; b++) {
        if (_low1[b] < low) {
          low = _low1[b];
          lowAt = _lowAt1[b];
        }
        if (_high1[b] > high) {
          high = _high1[b];
          highAt = _highAt1[b];
        }
      }
      _lowAt2[g] = lowAt;
      _highAt2[g] = highAt;
      _low2[g] = low;
      _high2[g] = high;
    }
  }

  static int _count(int n, int shift) => (n + (1 << shift) - 1) >> shift;

  static const int _shift1 = 5;
  static const int _shift2 = 10;

  /// Points per block.
  static const int block1 = 1 << _shift1;

  /// Points per group of blocks.
  static const int block2 = 1 << _shift2;

  /// The number of points summarised.
  final int length;

  final Float64List _firstX;
  final Int32List _lowAt1;
  final Int32List _highAt1;
  final Float64List _low1;
  final Float64List _high1;
  final Int32List _lowAt2;
  final Int32List _highAt2;
  final Float64List _low2;
  final Float64List _high2;

  /// The lowest and highest of [ys] from [start] up to [end], which must be
  /// the y values summarised. Whole groups and blocks are read from the
  /// summary, and [ys] only at the ends, so a range of n points costs about
  /// n / 1024 + 64 reads. NaN values are skipped; with none left, the lowest
  /// is infinity and the highest negative infinity.
  (double, double) yRange(Float64List ys, int start, int end) {
    assert(ys.length == length, 'ys must be the values summarised');
    assert(0 <= start && start <= end && end <= length, 'range out of bounds');
    double low = double.infinity;
    double high = double.negativeInfinity;
    void scan(int from, int to) {
      for (int i = from; i < to; i++) {
        final double y = ys[i];
        if (y < low) low = y;
        if (y > high) high = y;
      }
    }

    int i = start;
    // Up to the next block, then blocks up to the next group, whole groups,
    // whole blocks and the points left.
    final int toBlock = math.min(end, ((i + block1 - 1) >> _shift1) << _shift1);
    scan(i, toBlock);
    i = toBlock;
    while (i + block1 <= end && (i & (block2 - 1)) != 0) {
      final int b = i >> _shift1;
      if (_low1[b] < low) low = _low1[b];
      if (_high1[b] > high) high = _high1[b];
      i += block1;
    }
    while (i + block2 <= end) {
      final int g = i >> _shift2;
      if (_low2[g] < low) low = _low2[g];
      if (_high2[g] > high) high = _high2[g];
      i += block2;
    }
    while (i + block1 <= end) {
      final int b = i >> _shift1;
      if (_low1[b] < low) low = _low1[b];
      if (_high1[b] > high) high = _high1[b];
      i += block1;
    }
    scan(i, end);
    return (low, high);
  }
}

/// Writes the points of sorted [data] visible in [window] to [out] as
/// `data.project(window, out)` does, and returns how many it wrote, but
/// reads whole blocks of points through [summary], which must summarise
/// `data.x` and `data.y`. Where reading every point costs no more (few
/// points per pixel column, or a y scale it can't use), it calls
/// `data.project` itself.
///
/// The points are the same. Only where two different ys in one pixel
/// column land on the same screen y can its lowest and highest points come
/// in the other order, which draws the same pixels.
///
/// [minPerColumn] is the fewest points per pixel column, on average, for
/// which the summary is used; tests set it to 0.
int projectMinMax(
  LvXYColumns data,
  MinMaxSummary summary,
  LvXYWindow window,
  Float32List out, {
  int minPerColumn = 2 * MinMaxSummary.block1,
}) {
  assert(summary.length == data.length, 'the summary is of other data');
  assert(data.sortedByX, 'min-max decimation needs data sorted by x');
  final Float64List xs = data.x;
  final Float64List ys = data.y;
  final int n = xs.length;
  // The same mapping and visible range as LvXYData.project.
  final double left = window.left;
  final double xStart = window.xStart;
  final double sx = window.width / (window.xEnd - window.xStart);
  final double bottom = window.top + window.height;
  final double yStart = window.yStart;
  final double sy = window.height / (window.yEnd - window.yStart);
  int i0 = _lowerBound(xs, n, window.xStart);
  if (i0 > 0) i0--;
  int i1 = _lowerBound(xs, n, window.xEnd);
  if (i1 < n) i1++;
  if (i1 - i0 <= 2 * window.width ||
      i1 - i0 < minPerColumn * window.width ||
      !(sx > 0 && sx.isFinite) ||
      !(sy.isFinite && sy != 0)) {
    return data.project(window, out);
  }
  // Screen y grows downwards: with a positive scale the lowest screen y is
  // the highest value.
  final bool flip = sy > 0;
  final Float64List low1 = flip ? summary._high1 : summary._low1;
  final Float64List high1 = flip ? summary._low1 : summary._high1;
  final Int32List lowAt1 = flip ? summary._highAt1 : summary._lowAt1;
  final Int32List highAt1 = flip ? summary._lowAt1 : summary._highAt1;
  final Float64List low2 = flip ? summary._high2 : summary._low2;
  final Float64List high2 = flip ? summary._low2 : summary._high2;
  final Int32List lowAt2 = flip ? summary._highAt2 : summary._lowAt2;
  final Int32List highAt2 = flip ? summary._lowAt2 : summary._highAt2;
  final Float64List firstX = summary._firstX;
  final int blocks = firstX.length;
  const int shift1 = MinMaxSummary._shift1;
  const int shift2 = MinMaxSummary._shift2;
  const int block1 = MinMaxSummary.block1;
  const int block2 = MinMaxSummary.block2;

  // One pixel column at a time, as LvXYData.project's columns: its first,
  // lowest, highest and last points, the lowest and highest in the order
  // they come, each the first of equal ones.
  int w = 0;
  int column = ((xs[i0] - xStart) * sx).floor();
  double first = bottom - (ys[i0] - yStart) * sy;
  double last = first;
  double low = first.isNaN ? double.infinity : first;
  double high = first.isNaN ? double.negativeInfinity : first;
  int lowIndex = i0;
  int highIndex = i0;
  int i = i0 + 1;
  while (true) {
    if (i < i1 && ((xs[i] - xStart) * sx).floor() == column) {
      // Where the column ends: the last block that starts in it, found
      // from the blocks' first xs, then the point in that block.
      int scan = i + 1;
      int b = (i >> shift1) + 1;
      if (b < blocks &&
          (b << shift1) < i1 &&
          ((firstX[b] - xStart) * sx).floor() == column) {
        int lo = b;
        int hi = b + 1;
        int step = 1;
        while (hi < blocks &&
            (hi << shift1) < i1 &&
            ((firstX[hi] - xStart) * sx).floor() == column) {
          lo = hi;
          step <<= 1;
          hi = lo + step;
        }
        if (hi > blocks) hi = blocks;
        while (hi - lo > 1) {
          final int mid = (lo + hi) >> 1;
          if ((mid << shift1) < i1 &&
              ((firstX[mid] - xStart) * sx).floor() == column) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        b = lo + 1;
        scan = (lo << shift1) + 1;
      }
      final int scanEnd = math.min(b << shift1, i1);
      while (scan < scanEnd && ((xs[scan] - xStart) * sx).floor() == column) {
        scan++;
      }
      final int end = scan;
      last = bottom - (ys[end - 1] - yStart) * sy;
      // The lowest and highest screen y in [i, end), each the first of
      // equal ones: points one by one up to a block edge, then whole
      // blocks and groups, then the points after the last whole block.
      int lowAt = -1;
      int highAt = -1;
      double lowY = double.infinity;
      double highY = double.negativeInfinity;
      int k = i;
      final int headEnd = math.min(end, ((k + block1 - 1) >> shift1) << shift1);
      for (; k < headEnd; k++) {
        final double y = bottom - (ys[k] - yStart) * sy;
        if (y < lowY) {
          lowY = y;
          lowAt = k;
        }
        if (y > highY) {
          highY = y;
          highAt = k;
        }
      }
      while (k + block1 <= end && (k & (block2 - 1)) != 0) {
        final int e = k >> shift1;
        final double l = bottom - (low1[e] - yStart) * sy;
        if (l < lowY) {
          lowY = l;
          lowAt = lowAt1[e];
        }
        final double h = bottom - (high1[e] - yStart) * sy;
        if (h > highY) {
          highY = h;
          highAt = highAt1[e];
        }
        k += block1;
      }
      while (k + block2 <= end) {
        final int g = k >> shift2;
        final double l = bottom - (low2[g] - yStart) * sy;
        if (l < lowY) {
          lowY = l;
          lowAt = lowAt2[g];
        }
        final double h = bottom - (high2[g] - yStart) * sy;
        if (h > highY) {
          highY = h;
          highAt = highAt2[g];
        }
        k += block2;
      }
      while (k + block1 <= end) {
        final int e = k >> shift1;
        final double l = bottom - (low1[e] - yStart) * sy;
        if (l < lowY) {
          lowY = l;
          lowAt = lowAt1[e];
        }
        final double h = bottom - (high1[e] - yStart) * sy;
        if (h > highY) {
          highY = h;
          highAt = highAt1[e];
        }
        k += block1;
      }
      for (; k < end; k++) {
        final double y = bottom - (ys[k] - yStart) * sy;
        if (y < lowY) {
          lowY = y;
          lowAt = k;
        }
        if (y > highY) {
          highY = y;
          highAt = k;
        }
      }
      if (lowAt >= 0 && lowY < low) {
        low = lowY;
        lowIndex = lowAt;
      }
      if (highAt >= 0 && highY > high) {
        high = highY;
        highIndex = highAt;
      }
      i = end;
      continue;
    }
    // The column ends: write it, then start the next at point i.
    final double x = left + column;
    if (low > high) low = high = double.nan; // every y was missing
    out[w++] = x;
    out[w++] = first;
    if (lowIndex <= highIndex) {
      out[w++] = x;
      out[w++] = low;
      out[w++] = x;
      out[w++] = high;
    } else {
      out[w++] = x;
      out[w++] = high;
      out[w++] = x;
      out[w++] = low;
    }
    out[w++] = x;
    out[w++] = last;
    if (i >= i1) break;
    column = ((xs[i] - xStart) * sx).floor();
    first = bottom - (ys[i] - yStart) * sy;
    last = first;
    low = first.isNaN ? double.infinity : first;
    high = first.isNaN ? double.negativeInfinity : first;
    lowIndex = highIndex = i;
    i++;
  }
  return w >> 1;
}

/// The first index in [0, n) whose x is at least [value], as
/// LvXYData.project finds it.
int _lowerBound(Float64List xs, int n, double value) {
  int low = 0;
  int high = n;
  while (low < high) {
    final int mid = (low + high) >> 1;
    if (xs[mid] < value) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  return low;
}

/// Projects a line's visible points onto the screen through LTTB, keeping
/// about one point per pixel column. Its index buffer follows the plot's
/// width and is reused from frame to frame.
final class LttbProjector {
  Int32List _kept = Int32List(0);

  /// Writes the points of sorted [data] that LTTB keeps in [window] to [out]
  /// as screen-space (x, y) pairs, and returns how many it wrote. One point
  /// beyond each edge is included, so the line reaches the edges. When the
  /// window holds no more points than pixel columns, every point is drawn.
  ///
  /// [out] must hold at least [LvXYWindow.capacity] floats.
  int project(LvXYData data, LvXYWindow window, Float32List out) {
    final int n = data.length;
    int i0 = data.lowerBoundX(window.xStart);
    if (i0 > 0) i0--;
    int i1 = data.lowerBoundX(window.xEnd);
    if (i1 < n) i1++;
    // A point per pixel column, and the two beyond the edges.
    final int count = window.width.ceil() + 2;
    if (i1 - i0 <= count) return data.project(window, out);
    if (_kept.length < count) _kept = Int32List(count);
    final Int32List kept = _kept;
    final int m = LvLttb.selectInto(data, count, kept, start: i0, end: i1);
    final double sx = window.width / (window.xEnd - window.xStart);
    final double sy = window.height / (window.yEnd - window.yStart);
    final double bottom = window.top + window.height;
    for (int k = 0; k < m; k++) {
      final int i = kept[k];
      out[2 * k] = window.left + (data.xAt(i) - window.xStart) * sx;
      out[2 * k + 1] = bottom - (data.yAt(i) - window.yStart) * sy;
    }
    return m;
  }
}

/// Projects scatter points onto the screen, keeping at most one point per
/// pixel. Its buffers follow the plot's area, not the point count, and are
/// reused from frame to frame.
final class ScatterProjector {
  Uint8List _seen = Uint8List(0);
  Float32List _out = Float32List(0);

  /// The points of [data] whose markers, [margin] pixels in radius, reach
  /// into [window], as screen-space (x, y) pairs.
  Float32List project(LvXYData data, LvXYWindow window, double margin) {
    final double sx = window.width / (window.xEnd - window.xStart);
    final double sy = window.height / (window.yEnd - window.yStart);
    final int cols = (window.width + 2 * margin).ceil() + 1;
    final int rows = (window.height + 2 * margin).ceil() + 1;
    final int cells = cols * rows;
    if (_seen.length < cells) {
      _seen = Uint8List(cells);
    } else {
      _seen.fillRange(0, cells, 0);
    }

    final double x0 = window.xStart - margin / sx;
    final double x1 = window.xEnd + margin / sx;
    final double y0 = window.yStart - margin / sy;
    final double y1 = window.yEnd + margin / sy;
    final int n = data.length;
    int i0 = 0;
    int i1 = n;
    if (data.sortedByX) {
      i0 = data.lowerBoundX(x0);
      i1 = data.lowerBoundX(x1);
      while (i1 < n && data.xAt(i1) <= x1) {
        i1++;
      }
    }
    // Each point kept takes a pixel of its own, so this is enough.
    final int capacity = 2 * math.min(math.max(i1 - i0, 0), cells);
    if (_out.length < capacity) _out = Float32List(capacity);

    final double left = window.left - margin;
    final double top = window.top - margin;
    final Uint8List seen = _seen;
    final Float32List out = _out;
    final double xStart = window.xStart;
    final double yEnd = window.yEnd;
    int w = 0;
    // The loop is written out twice, with no closure in it: typed columns are
    // read directly, so it runs at the same speed whatever else the app calls
    // xAt on.
    if (data case LvXYColumns(
      x: final Float64List xs,
      y: final Float64List ys,
    )) {
      for (int i = i0; i < i1; i++) {
        final double x = xs[i];
        if (!(x >= x0 && x <= x1)) continue; // also skips NaN
        final double y = ys[i];
        if (!(y >= y0 && y <= y1)) continue;
        final double px = (x - xStart) * sx + margin;
        final double py = (yEnd - y) * sy + margin;
        final int cell =
            py.floor().clamp(0, rows - 1) * cols +
            px.floor().clamp(0, cols - 1);
        if (seen[cell] != 0) continue;
        seen[cell] = 1;
        out[w++] = left + px;
        out[w++] = top + py;
      }
    } else {
      for (int i = i0; i < i1; i++) {
        final double x = data.xAt(i);
        if (!(x >= x0 && x <= x1)) continue;
        final double y = data.yAt(i);
        if (!(y >= y0 && y <= y1)) continue;
        final double px = (x - xStart) * sx + margin;
        final double py = (yEnd - y) * sy + margin;
        final int cell =
            py.floor().clamp(0, rows - 1) * cols +
            px.floor().clamp(0, cols - 1);
        if (seen[cell] != 0) continue;
        seen[cell] = 1;
        out[w++] = left + px;
        out[w++] = top + py;
      }
    }
    return Float32List.sublistView(_out, 0, w);
  }
}

/// The smallest x (or y, when [x] is false) above zero in [data], or null
/// when there is none. Sorted x is found by binary search; otherwise this
/// reads every value.
double? smallestPositive(LvXYData data, {required bool x}) {
  if (x && data.sortedByX) {
    final int i = data.lowerBoundX(double.minPositive);
    return i < data.length ? data.xAt(i) : null;
  }
  double best = double.infinity;
  for (int i = 0; i < data.length; i++) {
    final double v = x ? data.xAt(i) : data.yAt(i);
    if (v > 0 && v < best) best = v;
  }
  return best.isFinite ? best : null;
}
