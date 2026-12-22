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
