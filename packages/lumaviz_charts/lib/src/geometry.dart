import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis_layout.dart' show log10;
import 'series.dart' show LvStepMode;

// Series geometry from projected screen points: (x, y) pairs in a
// Float32List, as LvXYData.project writes them. Kept apart from the render
// object so tests can check shapes exactly.

/// A polyline through the first [n] points of [pts].
Path linePath(Float32List pts, int n) {
  final Path path = Path()..moveTo(pts[0], pts[1]);
  for (int j = 1; j < n; j++) {
    path.lineTo(pts[2 * j], pts[2 * j + 1]);
  }
  return path;
}

/// A step line through the first [n] points of [pts].
Path stepPath(Float32List pts, int n, LvStepMode mode) {
  final Path path = Path()..moveTo(pts[0], pts[1]);
  for (int j = 1; j < n; j++) {
    final double px = pts[2 * j - 2];
    final double py = pts[2 * j - 1];
    final double x = pts[2 * j];
    final double y = pts[2 * j + 1];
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

/// The closed area between a line through the first [n] points of [pts] and
/// the horizontal line at [baseY].
Path areaPath(Float32List pts, int n, double baseY) {
  final Path path = Path()..moveTo(pts[0], baseY);
  for (int j = 0; j < n; j++) {
    path.lineTo(pts[2 * j], pts[2 * j + 1]);
  }
  return path
    ..lineTo(pts[2 * n - 2], baseY)
    ..close();
}

/// Vertical bar segments from [baseY] to the first [n] points of [pts], as
/// (x, top, x, bottom) in [out], which must hold `4 * n` floats. Returns the
/// number of segments.
///
/// Drawn as lines with butt caps, a segment is a bar as wide as the stroke.
/// Points that share an x, such as a pixel column that projection reduced to
/// its first, lowest, highest and last points, merge into one segment over
/// their full range, so no two bars overlap. (One filled path of overlapping
/// rectangles stalled the raster thread at 1M points.)
int barSegments(Float32List pts, int n, double baseY, Float32List out) {
  int w = 0;
  int j = 0;
  while (j < n) {
    final double x = pts[2 * j];
    double top = baseY;
    double bottom = baseY;
    while (j < n && pts[2 * j] == x) {
      final double y = pts[2 * j + 1];
      if (y < top) top = y;
      if (y > bottom) bottom = y;
      j++;
    }
    out[w++] = x;
    out[w++] = top;
    out[w++] = x;
    out[w++] = bottom;
  }
  return w >> 2;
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
