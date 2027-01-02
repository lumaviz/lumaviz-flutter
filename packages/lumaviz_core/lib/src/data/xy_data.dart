import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

part 'lttb.dart';
part 'ring_buffer.dart';
part 'series_controller.dart';

/// The bounding box of a series' points.
@immutable
final class LvXYBounds {
  /// Creates bounds.
  const LvXYBounds(this.minX, this.maxX, this.minY, this.maxY);

  /// The smallest x.
  final double minX;

  /// The largest x.
  final double maxX;

  /// The smallest y.
  final double minY;

  /// The largest y.
  final double maxY;

  /// The smallest bounds holding both this and [other].
  LvXYBounds union(LvXYBounds other) => LvXYBounds(
    math.min(minX, other.minX),
    math.max(maxX, other.maxX),
    math.min(minY, other.minY),
    math.max(maxY, other.maxY),
  );

  @override
  bool operator ==(Object other) =>
      other is LvXYBounds &&
      other.minX == minX &&
      other.maxX == maxX &&
      other.minY == minY &&
      other.maxY == maxY;

  @override
  int get hashCode => Object.hash(minX, maxX, minY, maxY);

  @override
  String toString() => 'LvXYBounds(x: $minX..$maxX, y: $minY..$maxY)';
}

/// Where a series is drawn: the visible data window and the screen rectangle
/// it maps onto. y grows upwards on screen, so [yStart] maps to the bottom
/// edge (`top + height`) and [yEnd] to [top].
@immutable
final class LvXYWindow {
  /// Creates a window.
  const LvXYWindow({
    required this.xStart,
    required this.xEnd,
    required this.yStart,
    required this.yEnd,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  /// The x value at the left edge.
  final double xStart;

  /// The x value at the right edge.
  final double xEnd;

  /// The y value at the bottom edge.
  final double yStart;

  /// The y value at the top edge.
  final double yEnd;

  /// The left edge on screen.
  final double left;

  /// The top edge on screen.
  final double top;

  /// The width on screen.
  final double width;

  /// The height on screen.
  final double height;

  /// The number of floats [LvXYData.project] may write for this window.
  int get capacity => (width.ceil() + 4) * 8;

  @override
  bool operator ==(Object other) =>
      other is LvXYWindow &&
      other.xStart == xStart &&
      other.xEnd == xEnd &&
      other.yStart == yStart &&
      other.yEnd == yEnd &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode =>
      Object.hash(xStart, xEnd, yStart, yEnd, left, top, width, height);
}

/// The points of an x/y series, read where the app keeps them. Lumaviz never
/// copies them or makes an object per point (RFC-0001).
///
/// Four forms:
///
/// * [LvXYColumns]: two `Float64List`s, the fastest form for large data;
/// * [LvXYMapped]: the app's own `List<T>`, read through mapper functions;
/// * [LvXYIndexed]: callbacks by index, for data with no list at all;
/// * [LvXYRingBuffer]: the newest points of a live stream, kept and filled
///   by an [LvSeriesController].
///
/// By default x must not decrease from one point to the next, which lets
/// [project] and [lowerBoundX] find the visible points by binary search. This
/// is checked in debug builds when the data is created. Data in no particular
/// order, such as a scatter plot's, passes `sortedByX: false`; only series
/// that draw each point on its own (scatter) accept it.
sealed class LvXYData {
  const LvXYData({this.sortedByX = true});

  /// Whether x never decreases from one point to the next.
  final bool sortedByX;

  /// The number of points.
  int get length;

  /// The x of point [i].
  double xAt(int i);

  /// The y of point [i].
  double yAt(int i);

  /// A count that goes up whenever the points change. Readers that cache
  /// facts about the points, such as their [bounds], keep them while the
  /// data object and its revision stay the same.
  ///
  /// It is always 0 for data that Lumaviz is not told about changes to:
  /// [LvXYColumns], [LvXYMapped] and [LvXYIndexed].
  int get revision => 0;

  /// Notifies its listeners after the points change, at most once a frame,
  /// or null for data that never says. Charts listen to it to redraw.
  ///
  /// An [LvXYRingBuffer] returns the [LvSeriesController] that fills it.
  Listenable? get changes => null;

  /// The bounds of all points, or null when there are none. This reads every
  /// point (an [LvXYRingBuffer] keeps them up to date instead), so cache the
  /// result while the data and its [revision] stay the same.
  LvXYBounds? bounds() {
    final int n = length;
    if (n == 0) return null;
    double minY = double.infinity;
    double maxY = double.negativeInfinity;
    for (int i = 0; i < n; i++) {
      final double y = yAt(i);
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
    if (sortedByX) return LvXYBounds(xAt(0), xAt(n - 1), minY, maxY);
    double minX = double.infinity;
    double maxX = double.negativeInfinity;
    for (int i = 0; i < n; i++) {
      final double x = xAt(i);
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
    }
    return LvXYBounds(minX, maxX, minY, maxY);
  }

  /// The index of the first point whose x is at least [value], or [length]
  /// when there is none. Needs [sortedByX].
  int lowerBoundX(double value) {
    assert(sortedByX, 'lowerBoundX needs data sorted by x');
    return _lowerBound(length, xAt, value);
  }

  /// Writes the points visible in [window] to [out] as screen-space (x, y)
  /// pairs, ready to draw as one polyline, and returns how many points it
  /// wrote. [out] must hold at least [LvXYWindow.capacity] floats.
  ///
  /// One point beyond each edge is included, so the line reaches the edges.
  /// When the window holds more than two points per pixel column, each column
  /// is reduced to its first, lowest, highest and last points, which keeps
  /// the line's shape exactly at that width (min-max decimation).
  ///
  /// A y that is NaN is a missing value: its point is written with a NaN y,
  /// for the caller to break the line at. A reduced column takes its lowest
  /// and highest points from the rest, and is all NaN when there are none.
  ///
  /// Needs [sortedByX].
  int project(LvXYWindow window, Float32List out);

  bool _debugCheckProject() {
    if (!sortedByX) {
      throw StateError(
        'project needs data sorted by x; this data was created with '
        'sortedByX: false.',
      );
    }
    return true;
  }

  bool _debugCheckSorted() {
    for (int i = 1; i < length; i++) {
      if (xAt(i) < xAt(i - 1)) {
        throw ArgumentError(
          'x decreases at point $i: ${xAt(i)} after '
          '${xAt(i - 1)}. Sort the data by x.',
        );
      }
    }
    return true;
  }
}

/// Points held in two typed columns. Neither list is copied.
///
/// Readers keep facts about the points, such as their [bounds], while the
/// object stays the same (its [revision] is always 0). After changing
/// values in the lists, make a new [LvXYColumns] over them.
final class LvXYColumns extends LvXYData {
  /// Creates columns. [x] and [y] must have the same length.
  LvXYColumns({required this.x, required this.y, super.sortedByX})
    : assert(x.length == y.length, 'x and y must have the same length') {
    assert(!sortedByX || _debugCheckSorted());
  }

  /// The x of each point.
  final Float64List x;

  /// The y of each point.
  final Float64List y;

  @override
  int get length => x.length;

  @override
  double xAt(int i) => x[i];

  @override
  double yAt(int i) => y[i];

  @override
  int project(LvXYWindow window, Float32List out) {
    assert(_debugCheckProject());
    final Float64List xs = x;
    final Float64List ys = y;
    final _Projection p = _Projection(window);
    int i0 = _lowerBound(length, (int i) => xs[i], window.xStart);
    if (i0 > 0) i0--;
    int i1 = _lowerBound(length, (int i) => xs[i], window.xEnd);
    if (i1 < length) i1++;
    if (i0 >= i1) return 0;
    if (i1 - i0 <= 2 * window.width) {
      int w = 0;
      for (int i = i0; i < i1; i++) {
        out[w++] = p.sx(xs[i]);
        out[w++] = p.sy(ys[i]);
      }
      return w >> 1;
    }
    final _Column column = _Column(out, p.left)
      ..start(p.column(xs[i0]), i0, p.sy(ys[i0]));
    for (int i = i0 + 1; i < i1; i++) {
      column.add(p.column(xs[i]), i, p.sy(ys[i]));
    }
    return column.finish();
  }
}

/// Points read from the app's own list through [x] and [y]. Neither the list
/// nor its items are copied.
final class LvXYMapped<T> extends LvXYData {
  /// Creates mapped data over [data].
  LvXYMapped(this.data, {required this.x, required this.y, super.sortedByX}) {
    assert(!sortedByX || _debugCheckSorted());
  }

  /// The app's items.
  final List<T> data;

  /// Reads an item's x.
  final double Function(T item) x;

  /// Reads an item's y.
  final double Function(T item) y;

  @override
  int get length => data.length;

  @override
  double xAt(int i) => x(data[i]);

  @override
  double yAt(int i) => y(data[i]);

  @override
  int project(LvXYWindow window, Float32List out) {
    assert(_debugCheckProject());
    final List<T> items = data;
    final _Projection p = _Projection(window);
    int i0 = _lowerBound(length, (int i) => x(items[i]), window.xStart);
    if (i0 > 0) i0--;
    int i1 = _lowerBound(length, (int i) => x(items[i]), window.xEnd);
    if (i1 < length) i1++;
    if (i0 >= i1) return 0;
    if (i1 - i0 <= 2 * window.width) {
      int w = 0;
      for (int i = i0; i < i1; i++) {
        final T item = items[i];
        out[w++] = p.sx(x(item));
        out[w++] = p.sy(y(item));
      }
      return w >> 1;
    }
    final T first = items[i0];
    final _Column column = _Column(out, p.left)
      ..start(p.column(x(first)), i0, p.sy(y(first)));
    for (int i = i0 + 1; i < i1; i++) {
      final T item = items[i];
      column.add(p.column(x(item)), i, p.sy(y(item)));
    }
    return column.finish();
  }
}

/// Points read by index through callbacks: for data that lives in no list,
/// such as a computed function or a paged store.
final class LvXYIndexed extends LvXYData {
  /// Creates indexed data with [length] points.
  LvXYIndexed({
    required int length,
    required this.x,
    required this.y,
    super.sortedByX,
  }) : assert(length >= 0, 'length must not be negative'),
       _length = length {
    assert(!sortedByX || _debugCheckSorted());
  }

  final int _length;

  /// Returns the x of point i.
  final double Function(int i) x;

  /// Returns the y of point i.
  final double Function(int i) y;

  @override
  int get length => _length;

  @override
  double xAt(int i) => x(i);

  @override
  double yAt(int i) => y(i);

  @override
  int project(LvXYWindow window, Float32List out) {
    assert(_debugCheckProject());
    final _Projection p = _Projection(window);
    int i0 = _lowerBound(length, x, window.xStart);
    if (i0 > 0) i0--;
    int i1 = _lowerBound(length, x, window.xEnd);
    if (i1 < length) i1++;
    if (i0 >= i1) return 0;
    if (i1 - i0 <= 2 * window.width) {
      int w = 0;
      for (int i = i0; i < i1; i++) {
        out[w++] = p.sx(x(i));
        out[w++] = p.sy(y(i));
      }
      return w >> 1;
    }
    final _Column column = _Column(out, p.left)
      ..start(p.column(x(i0)), i0, p.sy(y(i0)));
    for (int i = i0 + 1; i < i1; i++) {
      column.add(p.column(x(i)), i, p.sy(y(i)));
    }
    return column.finish();
  }
}

/// First index in `[0, length)` whose x is >= [value].
int _lowerBound(int length, double Function(int i) xAt, double value) {
  int low = 0;
  int high = length;
  while (low < high) {
    final int mid = (low + high) >> 1;
    if (xAt(mid) < value) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  return low;
}

/// Maps data values onto the screen for one window.
final class _Projection {
  _Projection(LvXYWindow w)
    : left = w.left,
      _xStart = w.xStart,
      _sx = w.width / (w.xEnd - w.xStart),
      _bottom = w.top + w.height,
      _yStart = w.yStart,
      _sy = w.height / (w.yEnd - w.yStart);

  final double left;
  final double _xStart;
  final double _sx;
  final double _bottom;
  final double _yStart;
  final double _sy;

  double sx(double x) => left + (x - _xStart) * _sx;
  double sy(double y) => _bottom - (y - _yStart) * _sy;

  /// The pixel column of x, counted from the window's left edge.
  int column(double x) => ((x - _xStart) * _sx).floor();
}

/// Reduces one pixel column at a time to first, min, max and last.
final class _Column {
  _Column(this._out, this._left);

  final Float32List _out;
  final double _left;
  int _w = 0;
  int _column = 0;
  double _first = 0;
  double _last = 0;
  double _low = 0;
  double _high = 0;
  int _lowIndex = 0;
  int _highIndex = 0;

  void start(int column, int index, double y) {
    _column = column;
    _first = _last = y;
    if (y.isNaN) {
      // Nothing yet: any number is lower than one and higher than the other.
      _low = double.infinity;
      _high = double.negativeInfinity;
    } else {
      _low = _high = y;
    }
    _lowIndex = _highIndex = index;
  }

  void add(int column, int index, double y) {
    if (column != _column) {
      _flush();
      start(column, index, y);
      return;
    }
    _last = y;
    // Screen y grows downwards, so "low" here is the smallest screen y.
    if (y < _low) {
      _low = y;
      _lowIndex = index;
    }
    if (y > _high) {
      _high = y;
      _highIndex = index;
    }
  }

  void _flush() {
    final double x = _left + _column;
    if (_low > _high) _low = _high = double.nan; // every y was missing
    _put(x, _first);
    if (_lowIndex <= _highIndex) {
      _put(x, _low);
      _put(x, _high);
    } else {
      _put(x, _high);
      _put(x, _low);
    }
    _put(x, _last);
  }

  void _put(double x, double y) {
    _out[_w++] = x;
    _out[_w++] = y;
  }

  /// Writes the last column and returns the number of points written.
  int finish() {
    _flush();
    return _w >> 1;
  }
}
