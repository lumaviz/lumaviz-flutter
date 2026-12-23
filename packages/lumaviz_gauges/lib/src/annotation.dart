import 'package:flutter/widgets.dart';

/// A widget placed on an [LvRadialGauge] by angle and distance from the
/// centre, such as the current value under the needle.
///
/// ```dart
/// LvRadialAnnotation(angle: 180, radius: 0.4, child: Text('$speed km/h'))
/// ```
///
/// The child gets loose constraints up to the gauge's size, and its
/// [alignment] point is placed on the spot. Annotations paint above the
/// axes and below the pointers.
@immutable
final class LvRadialAnnotation {
  /// Creates an annotation.
  const LvRadialAnnotation({
    required this.child,
    this.angle = 0,
    this.radius = 0,
    this.alignment = Alignment.center,
  });

  /// What to show.
  final Widget child;

  /// The direction from the centre, in degrees clockwise from 12 o'clock.
  final double angle;

  /// The distance from the centre, as a fraction of the gauge's radius: 0 is
  /// the centre and 1 the outer edge.
  final double radius;

  /// Which point of the child sits on the spot: its centre by default.
  final Alignment alignment;

  @override
  bool operator ==(Object other) =>
      other is LvRadialAnnotation &&
      other.child == child &&
      other.angle == angle &&
      other.radius == radius &&
      other.alignment == alignment;

  @override
  int get hashCode => Object.hash(child, angle, radius, alignment);
}

/// A widget placed on an [LvLinearGauge] by value along an axis and
/// distance from its line, such as a reading above a marker.
///
/// ```dart
/// LvLinearAnnotation(value: 75, offset: -24, child: Text('Target'))
/// ```
///
/// The child gets loose constraints up to the gauge's size, and its
/// [alignment] point is placed on the spot. Annotations paint above the
/// axes and below the pointers. They take no room of their own: an
/// annotation away from the axes needs a gauge with room around them.
@immutable
final class LvLinearAnnotation {
  /// Creates an annotation.
  const LvLinearAnnotation({
    required this.child,
    required this.value,
    this.axisIndex = 0,
    this.offset = 0,
    this.alignment = Alignment.center,
  }) : assert(axisIndex >= 0, 'axisIndex must not be negative');

  /// What to show.
  final Widget child;

  /// Where along the axis the spot is. Values past the axis ends are
  /// placed at the ends.
  final double value;

  /// Which of the gauge's axes [value] is on.
  final int axisIndex;

  /// How far the spot sits inside the middle of the axis line, in logical
  /// pixels, as with a pointer's offset: positive values move it below a
  /// horizontal line and right of a vertical one, negative values the other
  /// way.
  final double offset;

  /// Which point of the child sits on the spot: its centre by default.
  final Alignment alignment;

  @override
  bool operator ==(Object other) =>
      other is LvLinearAnnotation &&
      other.child == child &&
      other.value == value &&
      other.axisIndex == axisIndex &&
      other.offset == offset &&
      other.alignment == alignment;

  @override
  int get hashCode => Object.hash(child, value, axisIndex, offset, alignment);
}
