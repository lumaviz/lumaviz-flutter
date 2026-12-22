import 'dart:typed_data';

import 'package:lumaviz_core/lumaviz_core.dart';

/// The index of the point of [data] whose x is nearest [target], measured
/// by [distance] (pixels along x), among the points with x in [lo, hi].
/// Returns -1 when there is none.
///
/// Sorted data finds it by binary search; unsorted data is scanned.
int nearestByX(
  LvXYData data,
  double target,
  double lo,
  double hi, {
  required double Function(double x) distance,
}) {
  final int n = data.length;
  if (n == 0 || !(lo <= hi)) return -1;
  if (!data.sortedByX) {
    int best = -1;
    double bestDistance = double.infinity;
    for (int i = 0; i < n; i++) {
      final double x = data.xAt(i);
      if (!(x >= lo && x <= hi)) continue;
      final double d = distance(x);
      if (d < bestDistance) {
        bestDistance = d;
        best = i;
      }
    }
    return best;
  }
  final (int first, int end) = _span(data, lo, hi);
  if (first >= end) return -1;
  // The first point at or after the target, and the one before it.
  final int after = data.lowerBoundX(target).clamp(first, end - 1);
  final int before = (after - 1).clamp(first, end - 1);
  return distance(data.xAt(before)) <= distance(data.xAt(after))
      ? before
      : after;
}

/// The index of the point of [data] with the smallest [distance], among the
/// points with x in [lo, hi], and that distance; the index is -1 when every
/// distance is infinite.
///
/// Sorted data reads only the points in that x range; unsorted data is
/// scanned.
(int, double) nearestPoint(
  LvXYData data,
  double lo,
  double hi, {
  required double Function(int i) distance,
}) {
  final int n = data.length;
  if (n == 0 || !(lo <= hi)) return (-1, double.infinity);
  int best = -1;
  double bestDistance = double.infinity;
  if (data.sortedByX) {
    final (int first, int end) = _span(data, lo, hi);
    for (int i = first; i < end; i++) {
      final double d = distance(i);
      if (d < bestDistance) {
        bestDistance = d;
        best = i;
      }
    }
  } else {
    // Most points fail the x test, so typed columns are read directly.
    final Float64List? xs = data is LvXYColumns ? data.x : null;
    for (int i = 0; i < n; i++) {
      final double x = xs == null ? data.xAt(i) : xs[i];
      if (!(x >= lo && x <= hi)) continue;
      final double d = distance(i);
      if (d < bestDistance) {
        bestDistance = d;
        best = i;
      }
    }
  }
  return (best, bestDistance);
}

/// The indices of sorted [data]'s points with x in [lo, hi]: from the first
/// to just past the last.
(int, int) _span(LvXYData data, double lo, double hi) {
  final int first = data.lowerBoundX(lo);
  int end = data.lowerBoundX(hi);
  while (end < data.length && data.xAt(end) <= hi) {
    end++;
  }
  return (first, end);
}
