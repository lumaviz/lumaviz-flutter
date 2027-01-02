import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis.dart';
import 'pointer.dart';
import 'render_layer.dart' show layoutLabel;

// Layout maths shared by the gauge's face, its pointers and its annotations.
// Angles are in degrees clockwise from 12 o'clock, as in the public API;
// only drawing converts them to the canvas's radians.

/// [degrees] (clockwise from 12 o'clock) as radians clockwise from 3
/// o'clock, the canvas's convention.
double canvasRadians(double degrees) => (degrees - 90) * math.pi / 180;

/// [degrees] in radians.
double radians(double degrees) => degrees * math.pi / 180;

/// The unit vector pointing at [degrees], in screen coordinates (y down).
Offset direction(double degrees) {
  final double r = radians(degrees);
  return Offset(math.sin(r), -math.cos(r));
}

/// The angle that [vector] points at, in degrees from -180 to 180.
double angleOf(Offset vector) =>
    math.atan2(vector.dx, -vector.dy) * 180 / math.pi;

/// The values along a gauge axis: its range, round major ticks, minor ticks
/// between them, and how labels and screen readers show values.
///
/// Shared by both gauges; the arc and linear scales add where values go.
base class GaugeScale {
  /// Resolves the values of an axis from [min] to [max] with about
  /// [tickCount] major ticks and [minorTickCount] minor ticks between two
  /// major ones. With [dropEndTick], a last tick on [max] is left out
  /// when the first one is on [min], as where a full circle's ends meet.
  GaugeScale({
    required this.min,
    required this.max,
    required int tickCount,
    required this.minorTickCount,
    required this.formatter,
    bool dropEndTick = false,
  }) : step = LvTicks.step(min, max, count: math.max(1, tickCount)),
       ticks = _majorTicks(min, max, tickCount, dropEndTick) {
    minorTicks = _minorTicks(min, max, tickCount, minorTickCount, step);
    format = formatter?.format ?? LvNumberFormatter.forStep(step).format;
  }

  /// The value at the start of the axis.
  final double min;

  /// The value at the end of the axis.
  final double max;

  /// How many minor ticks sit between two major ticks.
  final int minorTickCount;

  /// The axis's own formatter, if it has one.
  final LvFormatter<double>? formatter;

  /// The distance between major ticks.
  final double step;

  /// The major tick values.
  final List<double> ticks;

  /// The minor tick values, between and around the major ones.
  late final List<double> minorTicks;

  /// Formats a value as the labels do.
  late final String Function(double value) format;

  /// The distance between minor ticks (the major step when there are none):
  /// how far an arrow key moves a pointer without its own step.
  double get minorStep => step / (minorTickCount + 1);

  /// [value] clamped to the axis, or [min] when it is NaN: Dart's own clamp
  /// takes NaN for the largest number there is, and would return [max].
  double clamp(double value) => value.isNaN ? min : value.clamp(min, max);

  /// How far along the axis [value] is, from 0 to 1, clamped as [clamp]
  /// does.
  double fractionOf(double value) => (clamp(value) - min) / (max - min);

  /// The value [fraction] of the way along the axis.
  double valueAt(double fraction) =>
      min + fraction.clamp(0.0, 1.0) * (max - min);

  static List<double> _majorTicks(
    double min,
    double max,
    int tickCount,
    bool dropEndTick,
  ) {
    if (tickCount == 0) return const <double>[];
    final List<double> ticks = LvTicks.linear(min, max, count: tickCount);
    if (dropEndTick &&
        ticks.length > 1 &&
        ticks.first == min &&
        ticks.last == max) {
      return ticks.sublist(0, ticks.length - 1);
    }
    return ticks;
  }

  static List<double> _minorTicks(
    double min,
    double max,
    int tickCount,
    int n,
    double step,
  ) {
    if (n == 0 || tickCount == 0) return const <double>[];
    final double minor = step / (n + 1);
    final int first = (min / minor - 1e-9).ceil();
    final int last = (max / minor + 1e-9).floor();
    return <double>[
      for (int k = first; k <= last; k++)
        if (k % (n + 1) != 0) k * minor,
    ];
  }
}

/// An [LvArcAxis] resolved for drawing: how values map to angles, and its
/// ticks and labels.
final class ArcScale extends GaugeScale {
  /// Resolves [axis].
  ArcScale(this.axis)
    : _map = LvLinearScale(
        domain: (axis.min, axis.max),
        range: (axis.startAngle, axis.startAngle + axis.sweepAngle),
        clamp: true,
      ),
      super(
        min: axis.min,
        max: axis.max,
        tickCount: axis.tickCount,
        minorTickCount: axis.minorTickCount,
        formatter: axis.formatter,
        // On a full circle the maximum lands on the minimum.
        dropEndTick: axis.sweepAngle.abs() == 360,
      );

  /// The axis this resolves.
  final LvArcAxis axis;

  final LvLinearScale _map;

  /// The angle of [value], clamped to the axis.
  double angleOf(double value) => _map.map(value);
}

/// Where a radial gauge sits in its box: its centre, and its radius in
/// logical pixels.
final class RadialFrame {
  /// Creates a frame.
  const RadialFrame(this.center, this.radius);

  /// The width a gauge takes when nothing bounds it.
  static const double defaultWidth = 240;

  /// Room kept around the centre, as a fraction of the radius, for a
  /// needle's hub on a half-circle gauge.
  static const double hubMargin = 0.1;

  /// The gauge's centre.
  final Offset center;

  /// The radius that an axis with a radius of 1 has.
  final double radius;

  /// The point [distance] logical pixels from the centre towards [degrees].
  Offset point(double degrees, double distance) =>
      center + direction(degrees) * distance;

  /// The largest frame whose axes fit in [size], centred.
  ///
  /// [pads] says how far, in logical pixels, each axis's bands and pointers
  /// reach outside its line, so that they fit too.
  static RadialFrame fit(Size size, List<LvArcAxis> axes, List<double> pads) {
    final Rect bounds = unitBounds(axes);
    final double scale = math.min(
      size.width / bounds.width,
      size.height / bounds.height,
    );
    final double outer = axes.fold(
      0,
      (double r, LvArcAxis a) => math.max(r, a.radius),
    );
    double radius = scale;
    for (int i = 0; i < axes.length; i++) {
      radius = math.min(radius, (outer * scale - pads[i]) / axes[i].radius);
    }
    return RadialFrame(
      Offset(
        (size.width - bounds.width * scale) / 2 - bounds.left * scale,
        (size.height - bounds.height * scale) / 2 - bounds.top * scale,
      ),
      math.max(0, radius),
    );
  }

  /// The size a gauge takes within [constraints]: all of it when bounded,
  /// and otherwise the shape of its arcs, so that a half circle is about
  /// twice as wide as it is tall.
  static Size sizeFor(BoxConstraints constraints, List<LvArcAxis> axes) {
    final Rect bounds = unitBounds(axes);
    final double aspect = bounds.width / bounds.height;
    final Size size;
    if (constraints.hasBoundedWidth && constraints.hasBoundedHeight) {
      size = constraints.biggest;
    } else if (constraints.hasBoundedWidth) {
      size = Size(constraints.maxWidth, constraints.maxWidth / aspect);
    } else if (constraints.hasBoundedHeight) {
      size = Size(constraints.maxHeight * aspect, constraints.maxHeight);
    } else {
      size = Size(defaultWidth, defaultWidth / aspect);
    }
    return constraints.constrain(size);
  }

  /// The box around the axes' arcs and the hub, for a radius of 1.
  static Rect unitBounds(List<LvArcAxis> axes) {
    double left = -hubMargin, top = -hubMargin;
    double right = hubMargin, bottom = hubMargin;
    void include(double degrees, double radius) {
      final Offset p = direction(degrees) * radius;
      left = math.min(left, p.dx);
      top = math.min(top, p.dy);
      right = math.max(right, p.dx);
      bottom = math.max(bottom, p.dy);
    }

    for (final LvArcAxis axis in axes) {
      final double start = axis.startAngle;
      final double end = start + axis.sweepAngle;
      include(start, axis.radius);
      include(end, axis.radius);
      // The arc's extreme points lie at the quarter turns it passes.
      final double low = math.min(start, end);
      final double high = math.max(start, end);
      for (int k = (low / 90).ceil(); k * 90 <= high; k++) {
        include(k * 90.0, axis.radius);
      }
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }
}

/// How far each axis's bands, bars and markers reach outside its line, in
/// logical pixels, given the theme's [lineWidth] for axes without their own.
List<double> outerPads(
  List<LvArcAxis> axes,
  List<LvPointer> pointers,
  double lineWidth,
) {
  final List<double> pads = List<double>.filled(axes.length, 0);
  void reach(int axis, double width, double offset) {
    final double line = axes[axis].lineWidth ?? lineWidth;
    pads[axis] = math.max(pads[axis], width / 2 - line / 2 - offset);
  }

  for (int i = 0; i < axes.length; i++) {
    final double line = axes[i].lineWidth ?? lineWidth;
    for (final LvRangeBand band in axes[i].ranges) {
      reach(i, band.thickness ?? line, band.offset);
    }
  }
  for (final LvPointer p in pointers) {
    final double line = axes[p.axisIndex].lineWidth ?? lineWidth;
    switch (p) {
      case LvGaugeBar(:final double? thickness, :final double offset):
        reach(p.axisIndex, thickness ?? line, offset);
      case LvGaugeMarker(:final double size, :final double offset):
        reach(p.axisIndex, size, offset);
      case LvGaugeNeedle():
        break;
    }
  }
  return pads;
}

/// Where [pointer] is grabbed and ringed when it shows [value] on the axis
/// of [scale], and the radius of that spot: a needle's tip, a marker's
/// centre, or a bar's end. [lineWidth] is the theme's axis line width.
(Offset, double) radialHandle(
  RadialFrame frame,
  ArcScale scale,
  LvPointer pointer,
  double value,
  double lineWidth,
) {
  final LvArcAxis axis = scale.axis;
  final double angle = scale.angleOf(value);
  final double line = axis.lineWidth ?? lineWidth;
  final double track = axis.radius * frame.radius - line / 2;
  return switch (pointer) {
    LvGaugeNeedle(:final double length, :final double width) => (
      frame.point(angle, length * axis.radius * frame.radius),
      math.max(width, 6),
    ),
    LvGaugeMarker(:final double offset, :final double size) => (
      frame.point(angle, track - offset),
      size / 2,
    ),
    LvGaugeBar(:final double offset, :final double? thickness) => (
      frame.point(angle, track - offset),
      (thickness ?? line) / 2,
    ),
  };
}

/// How far ticks [length] long reach past an arc axis's line, inwards and
/// outwards, at [position].
(double, double) arcTickReach(LvGaugeTickPosition position, double length) =>
    switch (position) {
      LvGaugeTickPosition.inside => (length, 0),
      LvGaugeTickPosition.outside => (0, length),
      LvGaugeTickPosition.cross => (length / 2, length / 2),
    };

/// For each of [axes] whose labels sit outside its line, how far out the
/// labels reach from where they start: the largest extent of a label in the
/// direction it sits in. 0 for an axis with its labels inside or hidden.
List<double> measureOutsideLabels(
  List<LvArcAxis> axes,
  TextStyle labelStyle,
  TextScaler textScaler,
  TextDirection textDirection,
) => <double>[
  for (final LvArcAxis axis in axes)
    if (!axis.showLabels || axis.labelPosition != LvGaugeLabelPosition.outside)
      0
    else
      _outsideReach(
        ArcScale(axis),
        labelStyle.merge(axis.labelStyle),
        textScaler,
        textDirection,
      ),
];

double _outsideReach(
  ArcScale scale,
  TextStyle style,
  TextScaler textScaler,
  TextDirection textDirection,
) {
  double reach = 0;
  for (final double tick in scale.ticks) {
    final TextPainter painter = layoutLabel(
      scale.format(tick),
      style,
      textDirection,
      textScaler,
    );
    final Offset dir = direction(scale.angleOf(tick));
    reach = math.max(
      reach,
      dir.dx.abs() * painter.width + dir.dy.abs() * painter.height,
    );
    painter.dispose();
  }
  return reach;
}

/// How far each axis's ticks and labels reach outside its line, in logical
/// pixels, given how far its outside [labels] reach
/// ([measureOutsideLabels]).
List<double> tickPads(
  List<LvArcAxis> axes,
  LvGaugeThemeData theme,
  List<double> labels,
) => <double>[
  for (int i = 0; i < axes.length; i++) _tickPad(axes[i], theme, labels[i]),
];

double _tickPad(LvArcAxis axis, LvGaugeThemeData theme, double labels) {
  final bool ticks = axis.showTicks && axis.tickCount > 0;
  final double out = ticks
      ? arcTickReach(axis.tickPosition, theme.tickLength).$2
      : 0;
  return labels > 0 ? out + theme.labelGap + labels : out;
}

/// Follows a drag around an axis's arc, turning the finger's angle into a
/// fraction of the axis.
///
/// The finger's angle is tracked continuously, so the value never jumps
/// across the gap between the axis ends (or across the seam of a full
/// circle). Past an end, the value stays there until the finger comes back
/// the way it went.
final class ArcDrag {
  /// Starts a drag on an axis from [startAngle] turning [sweepAngle]
  /// degrees, with the finger at [fingerAngle].
  ArcDrag(this.startAngle, this.sweepAngle, double fingerAngle) {
    final double offset = _offset(fingerAngle);
    final double sweep = sweepAngle.abs();
    // In the gap, start from the nearer end.
    _travel = offset > sweep && 360 - offset < offset - sweep
        ? offset - 360
        : offset;
  }

  /// Where the axis starts, in degrees.
  final double startAngle;

  /// How far the axis turns, in degrees; negative is anticlockwise.
  final double sweepAngle;

  // How far the finger has turned from the axis start, along the axis's
  // direction, without wrapping.
  late double _travel;

  /// How far along the axis the value is, from 0 to 1.
  double get fraction => (_travel / sweepAngle.abs()).clamp(0.0, 1.0);

  /// Moves the finger to [fingerAngle].
  void update(double fingerAngle) {
    final double sweep = sweepAngle.abs();
    final double delta = (_offset(fingerAngle) - _travel % 360 + 180) % 360;
    _travel += delta - 180;
    // A full turn past an end changes nothing, so forget it: the finger
    // only has to come back to the end, not unwind every turn.
    if (_travel > sweep + 360) _travel -= 360;
    if (_travel < -360) _travel += 360;
  }

  double _offset(double angle) =>
      ((angle - startAngle) * sweepAngle.sign) % 360;
}

/// Whether [a] and [b] are the same value, or both NaN: no value. NaN never
/// equals itself, so without this a gauge with no value would animate and
/// paint again on every rebuild.
bool sameValue(double a, double b) => a == b || (a.isNaN && b.isNaN);

/// Whether [a] and [b] hold the same values, as [sameValue] compares them.
bool sameValues(List<double> a, List<double> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (!sameValue(a[i], b[i])) return false;
  }
  return true;
}

/// [value] clamped to [min] and [max], and snapped to [step] counted from
/// [min] when given.
double snapToStep(double value, double min, double max, double? step) {
  double v = value.clamp(min, max);
  if (step == null) return v;
  v = min + ((v - min) / step).round() * step;
  return _tidy(v.clamp(min, max), step, min);
}

/// The next multiple of [step] (counted from [origin]) after [value] in
/// [direction] (1 or -1), clamped to [min] and [max].
double stepFrom(
  double value,
  int direction,
  double step,
  double origin,
  double min,
  double max,
) {
  final double steps = (value - origin) / step;
  // A value a hair off a step counts as on it.
  final int k = direction > 0
      ? (steps + 1e-9).floor() + 1
      : (steps - 1e-9).ceil() - 1;
  return _tidy((origin + k * step).clamp(min, max), step, origin);
}

/// [value] without the floating-point noise that stepping leaves: 0.3, not
/// 0.30000000000000004.
double _tidy(double value, double step, double origin) {
  final int decimals = math.max(
    LvNumberFormatter.decimalsFor(step),
    LvNumberFormatter.decimalsFor(origin.abs()),
  );
  return double.parse(value.toStringAsFixed(decimals));
}
