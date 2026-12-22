/// A scale that maps a continuous domain onto a range of positions, usually
/// pixels along an axis, and back.
///
/// Domains and ranges are `(start, end)` records. Either may run backwards,
/// for example a range of `(height, 0)` for a y-axis that grows upwards.
abstract interface class LvContinuousScale<D> {
  /// The values the scale accepts, from start to end.
  (D, D) get domain;

  /// The positions [domain] maps onto, from start to end.
  (double, double) get range;

  /// The position of [value].
  double map(D value);

  /// The value at [position]; the inverse of [map].
  D invert(double position);

  /// Round values spread over [domain], about [count] of them, for axis
  /// ticks and grid lines. They run in the same direction as [domain].
  List<D> ticks({int count = 10});
}
