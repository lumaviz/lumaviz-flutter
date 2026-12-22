import 'dart:typed_data';
import 'dart:ui';

import 'series.dart';

/// Min-max decimation: the technique `lumaviz_charts` plans (see
/// `docs/plan.md`, "Techniques"), prototyped here to answer RFC-0001's first
/// open question: can a mapped `List<T>` be read in place every frame, or does
/// it need a cached copy?
///
/// Both functions write a screen-space polyline into `out` as (x, y) pairs and
/// return the number of points. A point just outside each end of the range is
/// included, so the line runs to the edges. When the range holds more points
/// than two per pixel column, each column is reduced to at most four points:
/// first, min and max (in the order they occur) and last. `out` must hold at
/// least [decimatedCapacity] floats.
///
/// The two functions are the same loop over different storage, kept separate
/// so each compiles to direct reads: typed columns, or the app's objects
/// through its mapper functions.
int decimatedCapacity(Size size) => (size.width.ceil() + 4) * 8;

int _lowerBoundColumns(Float64List xs, double value) {
  int low = 0;
  int high = xs.length;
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

int _lowerBoundMapped<T>(List<T> data, double Function(T) x, double value) {
  int low = 0;
  int high = data.length;
  while (low < high) {
    final int mid = (low + high) >> 1;
    if (x(data[mid]) < value) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  return low;
}

/// Collects one pixel column and writes it out.
class _Column {
  int column = 0;
  double first = 0;
  double last = 0;
  double low = 0;
  double high = 0;
  int lowIndex = 0;
  int highIndex = 0;

  void start(int c, int index, double y) {
    column = c;
    first = last = low = high = y;
    lowIndex = highIndex = index;
  }

  void add(int index, double y) {
    last = y;
    if (y < low) {
      low = y;
      lowIndex = index;
    }
    if (y > high) {
      high = y;
      highIndex = index;
    }
  }

  /// Writes this column's points (already in screen space for y) and
  /// returns the new write position.
  int flush(Float32List out, int w) {
    final double x = column.toDouble();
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
    return w;
  }
}

int decimateColumns(
  Float64List xs,
  Float64List ys,
  XRange range,
  double minY,
  double maxY,
  Size size,
  Float32List out,
) {
  final int n = xs.length;
  if (n == 0) return 0;
  int i0 = _lowerBoundColumns(xs, range.start);
  if (i0 > 0) i0--;
  int i1 = _lowerBoundColumns(xs, range.end);
  if (i1 < n) i1++;
  final double sx = size.width / range.span;
  final double sy = size.height / (maxY - minY);
  final double height = size.height;
  final double start = range.start;
  int w = 0;
  if (i1 - i0 <= 2 * size.width) {
    for (int i = i0; i < i1; i++) {
      out[w++] = (xs[i] - start) * sx;
      out[w++] = height - (ys[i] - minY) * sy;
    }
    return w >> 1;
  }
  final _Column col = _Column()
    ..start(((xs[i0] - start) * sx).floor(), i0, height - (ys[i0] - minY) * sy);
  for (int i = i0 + 1; i < i1; i++) {
    final int c = ((xs[i] - start) * sx).floor();
    final double y = height - (ys[i] - minY) * sy;
    if (c != col.column) {
      w = col.flush(out, w);
      col.start(c, i, y);
    } else {
      col.add(i, y);
    }
  }
  w = col.flush(out, w);
  return w >> 1;
}

int decimateMapped<T>(
  List<T> data,
  double Function(T) x,
  double Function(T) y,
  XRange range,
  double minY,
  double maxY,
  Size size,
  Float32List out,
) {
  final int n = data.length;
  if (n == 0) return 0;
  int i0 = _lowerBoundMapped(data, x, range.start);
  if (i0 > 0) i0--;
  int i1 = _lowerBoundMapped(data, x, range.end);
  if (i1 < n) i1++;
  final double sx = size.width / range.span;
  final double sy = size.height / (maxY - minY);
  final double height = size.height;
  final double start = range.start;
  int w = 0;
  if (i1 - i0 <= 2 * size.width) {
    for (int i = i0; i < i1; i++) {
      final T item = data[i];
      out[w++] = (x(item) - start) * sx;
      out[w++] = height - (y(item) - minY) * sy;
    }
    return w >> 1;
  }
  final T firstItem = data[i0];
  final _Column col = _Column()
    ..start(
      ((x(firstItem) - start) * sx).floor(),
      i0,
      height - (y(firstItem) - minY) * sy,
    );
  for (int i = i0 + 1; i < i1; i++) {
    final T item = data[i];
    final int c = ((x(item) - start) * sx).floor();
    final double v = height - (y(item) - minY) * sy;
    if (c != col.column) {
      w = col.flush(out, w);
      col.start(c, i, v);
    } else {
      col.add(i, v);
    }
  }
  w = col.flush(out, w);
  return w >> 1;
}
