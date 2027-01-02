import 'package:flutter/widgets.dart';

import 'geometry.dart' show sameValue;

/// Paints a pointer in place of its built-in shape.
///
/// The canvas is turned so that the pointer always looks the same: −y
/// points outwards (away from the centre of a radial gauge, up on a
/// horizontal linear gauge and left on a vertical one), so towards the axis
/// line from a pointer inside it, and +x points the way values increase. For an [LvGaugeMarker] the origin is the
/// marker's centre and [size] is `size × size`. For an [LvGaugeNeedle] the
/// origin is the gauge's centre and [size] is the needle's width and length,
/// so the tip is at `(0, -size.height)`.
///
/// ```dart
/// void star(Canvas canvas, Size size, Color color) {
///   canvas.drawCircle(Offset.zero, size.width / 2, Paint()..color = color);
/// }
/// ```
typedef LvPointerPainter = void Function(Canvas canvas, Size size, Color color);

/// Paints an [LvGaugeBar] in place of its built-in stroke.
///
/// [path] runs along the middle of the bar, from its origin to its value:
/// an arc on a radial gauge, and a straight line on a linear one. The
/// built-in bar strokes it [thickness] wide in [color], with the bar's
/// [LvGaugeBar.strokeCap]. A painter can stroke it with a gradient, cut it
/// into segments with [Path.computeMetrics], or draw something else along
/// it. It is called only while the bar has a length.
///
/// ```dart
/// void dashed(Canvas canvas, Path path, double thickness, Color color) {
///   final Paint paint = Paint()
///     ..style = PaintingStyle.stroke
///     ..strokeWidth = thickness
///     ..color = color;
///   for (final PathMetric metric in path.computeMetrics()) {
///     for (double d = 0; d < metric.length; d += 12) {
///       canvas.drawPath(metric.extractPath(d, d + 8), paint);
///     }
///   }
/// }
/// ```
typedef LvGaugeBarPainter = void Function(
  Canvas canvas,
  Path path,
  double thickness,
  Color color,
);

/// Shows a value on a gauge axis: an [LvGaugeNeedle], [LvGaugeMarker] or
/// [LvGaugeBar].
///
/// Pointers animate to a new [value] (see [LvRadialGauge.animationDuration]
/// and [LvLinearGauge.animationDuration]). A [draggable] pointer can also be
/// moved by the user, with a finger, the mouse, the arrow keys or a screen
/// reader, and reports the new value through [onChanged]. The gauge
/// does not change [value] itself: rebuild it with the reported value, as
/// with a slider.
@immutable
sealed class LvPointer {
  const LvPointer({
    required this.value,
    this.axisIndex = 0,
    this.color,
    this.draggable = false,
    this.step,
    this.onChanged,
    this.semanticLabel,
  }) : assert(axisIndex >= 0, 'axisIndex must not be negative'),
       assert(step == null || step > 0, 'step must be positive');

  /// The value shown, on the axis at [axisIndex]. Values past the axis ends
  /// are drawn at the ends.
  ///
  /// [double.nan] means there is no value, such as a sensor that is
  /// offline. The pointer isn't drawn, a screen reader hears no value for
  /// it, and it can't be dragged; the keyboard moves a [draggable] one from
  /// the axis's minimum. The next value shows at once, without animation.
  final double value;

  /// Which of the gauge's axes the value is on.
  final int axisIndex;

  /// The pointer's colour. When null, it comes from the theme:
  /// [LvGaugeThemeData.pointerColor] for needles and markers, and
  /// [LvGaugeThemeData.barColor] for bars.
  final Color? color;

  /// Whether the user can move the pointer. Off by default.
  ///
  /// A touch grabs a draggable pointer anywhere within the platform's
  /// minimum touch target around it: 48 logical pixels on Android, 44 on
  /// iOS and 24 on desktop, however small the pointer is drawn.
  final bool draggable;

  /// The interval that values set by the user snap to, counted from the
  /// axis's minimum. When null, a drag gives any value, and the arrow keys
  /// move one minor tick at a time.
  final double? step;

  /// Called with the new value, already clamped to the axis and snapped to
  /// [step], when the user moves a [draggable] pointer.
  final ValueChanged<double>? onChanged;

  /// What a screen reader calls this pointer, such as "Speed". A draggable
  /// pointer without one takes the gauge's label.
  final String? semanticLabel;

  bool _sameAs(LvPointer other) =>
      sameValue(other.value, value) &&
      other.axisIndex == axisIndex &&
      other.color == color &&
      other.draggable == draggable &&
      other.step == step &&
      other.onChanged == onChanged &&
      other.semanticLabel == semanticLabel;

  int get _hash => Object.hash(
    value,
    axisIndex,
    color,
    draggable,
    step,
    onChanged,
    semanticLabel,
  );
}

/// A needle from the gauge's centre towards the value, with a round hub.
///
/// ![A needle with its hub](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-speedometer.webp)
///
/// Needles are for radial gauges. An [LvLinearGauge] reports one as an
/// error in debug builds, and leaves it out in release builds.
///
/// ```dart
/// LvGaugeNeedle(value: speed)
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/gauges/pointers/).
///
/// {@category Pointers}
final class LvGaugeNeedle extends LvPointer {
  /// Creates a needle.
  const LvGaugeNeedle({
    required super.value,
    super.axisIndex,
    super.color,
    super.draggable,
    super.step,
    super.onChanged,
    super.semanticLabel,
    this.length = 0.75,
    this.width = 4,
    this.tailLength = 0,
    this.hubRadius = 6,
    this.painter,
  }) : assert(length > 0, 'length must be positive'),
       assert(width >= 0, 'width must not be negative'),
       assert(tailLength >= 0, 'tailLength must not be negative'),
       assert(hubRadius >= 0, 'hubRadius must not be negative');

  /// How far the tip reaches, as a fraction of the axis's radius.
  final double length;

  /// The needle's width at its base, in logical pixels. It narrows to a
  /// point at the tip.
  final double width;

  /// How far the needle reaches back past the centre, as a fraction of the
  /// axis's radius.
  final double tailLength;

  /// The radius of the hub at the centre, in logical pixels. 0 hides it.
  final double hubRadius;

  /// Paints the needle in place of the built-in one, hub included.
  final LvPointerPainter? painter;

  @override
  bool operator ==(Object other) =>
      other is LvGaugeNeedle &&
      _sameAs(other) &&
      other.length == length &&
      other.width == width &&
      other.tailLength == tailLength &&
      other.hubRadius == hubRadius &&
      other.painter == painter;

  @override
  int get hashCode =>
      Object.hash(_hash, length, width, tailLength, hubRadius, painter);
}

/// The built-in shapes of an [LvGaugeMarker].
enum LvGaugeMarkerShape {
  /// A circle: a good handle for a draggable marker.
  circle,

  /// A square.
  square,

  /// A square standing on a corner.
  diamond,

  /// A triangle pointing at the axis line.
  triangle,
}

/// A small shape at the value, on the axis line by default.
///
/// ![Two round markers that can be dragged](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-slider.webp)
///
/// ```dart
/// LvGaugeMarker(value: target, shape: LvGaugeMarkerShape.triangle, offset: 14)
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/gauges/pointers/).
///
/// {@category Pointers}
final class LvGaugeMarker extends LvPointer {
  /// Creates a marker.
  const LvGaugeMarker({
    required super.value,
    super.axisIndex,
    super.color,
    super.draggable,
    super.step,
    super.onChanged,
    super.semanticLabel,
    this.shape = LvGaugeMarkerShape.circle,
    this.size = 16,
    this.offset = 0,
    this.painter,
  }) : assert(size > 0, 'size must be positive');

  /// The built-in shape.
  final LvGaugeMarkerShape shape;

  /// The width and height of the shape, in logical pixels.
  final double size;

  /// How far the marker's centre sits inside the axis line's middle, in
  /// logical pixels. Negative values move it outwards. On a linear gauge,
  /// inside is below a horizontal line and right of a vertical one.
  final double offset;

  /// Paints the marker in place of [shape].
  final LvPointerPainter? painter;

  @override
  bool operator ==(Object other) =>
      other is LvGaugeMarker &&
      _sameAs(other) &&
      other.shape == shape &&
      other.size == size &&
      other.offset == offset &&
      other.painter == painter;

  @override
  int get hashCode => Object.hash(_hash, shape, size, offset, painter);
}

/// A bar along the axis line from [origin] to the value: a progress arc on a
/// radial gauge, and a progress bar on a linear one.
///
/// ![Three round-ended bars, one on each axis](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-progress_ring.webp)
///
/// ```dart
/// LvGaugeBar(value: progress, strokeCap: StrokeCap.round)
/// LvGaugeBar(value: change, origin: 0) // grows either way from 0
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/gauges/pointers/).
///
/// {@category Pointers}
final class LvGaugeBar extends LvPointer {
  /// Creates a bar.
  const LvGaugeBar({
    required super.value,
    super.axisIndex,
    super.color,
    super.draggable,
    super.step,
    super.onChanged,
    super.semanticLabel,
    this.origin,
    this.thickness,
    this.offset = 0,
    this.strokeCap = StrokeCap.butt,
    this.painter,
  });

  /// The value the bar starts from. When null, the axis's minimum.
  final double? origin;

  /// How wide the bar is across the axis, in logical pixels. When null, as
  /// wide as the axis line.
  final double? thickness;

  /// How far the bar's middle sits inside the axis line's middle, in logical
  /// pixels. Negative values move it outwards. On a linear gauge, inside is
  /// below a horizontal line and right of a vertical one.
  final double offset;

  /// How the bar's ends are drawn. [StrokeCap.round] reaches half the
  /// thickness past each end, and the gauge leaves room for it.
  final StrokeCap strokeCap;

  /// Paints the bar in place of the built-in stroke.
  final LvGaugeBarPainter? painter;

  @override
  bool operator ==(Object other) =>
      other is LvGaugeBar &&
      _sameAs(other) &&
      other.origin == origin &&
      other.thickness == thickness &&
      other.offset == offset &&
      other.strokeCap == strokeCap &&
      other.painter == painter;

  @override
  int get hashCode =>
      Object.hash(_hash, origin, thickness, offset, strokeCap, painter);
}
