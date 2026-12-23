import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis.dart';
import 'geometry.dart';
import 'pointer.dart';
import 'render_layer.dart' show layoutLabel;

// Layout maths for the linear gauge. Positions along an axis line are
// "main" coordinates (x on a horizontal gauge, y on a vertical one), and
// positions across it are "cross" coordinates. Cross offsets from a line's
// middle grow towards the inside: down on a horizontal gauge, right on a
// vertical one, as a pointer's positive offset does.

/// Whether values on [axis] grow towards the left or top of the screen.
///
/// A horizontal axis runs left to right, or right to left in right-to-left
/// text; a vertical axis runs bottom to top. [LvLinearAxis.inverted]
/// reverses either.
bool isReversed(
  LvLinearAxis axis,
  Axis orientation,
  TextDirection textDirection,
) => orientation == Axis.horizontal
    ? (textDirection == TextDirection.rtl) != axis.inverted
    : !axis.inverted;

/// An [LvLinearAxis] resolved for drawing: its ticks and labels, and which
/// way its values run on screen.
final class LinearAxisScale extends GaugeScale {
  /// Resolves [axis], whose values grow towards the left or top of the
  /// screen when [reversed].
  LinearAxisScale(this.axis, {required this.reversed})
    : super(
        min: axis.min,
        max: axis.max,
        tickCount: axis.tickCount,
        minorTickCount: axis.minorTickCount,
        formatter: axis.formatter,
      );

  /// The axis this resolves.
  final LvLinearAxis axis;

  /// Whether values grow towards the left or top of the screen.
  final bool reversed;
}

/// Where a linear gauge's axis lines sit in its box.
final class LinearFrame {
  /// Creates a frame.
  const LinearFrame(this.orientation, this.start, this.end, this.lines);

  /// Whether the lines run across or up and down.
  final Axis orientation;

  /// The main coordinate of the lines' left or top ends.
  final double start;

  /// The main coordinate of the lines' right or bottom ends.
  final double end;

  /// The cross coordinate of the middle of each axis's line.
  final List<double> lines;

  /// How long the lines are.
  double get length => end - start;

  /// The main coordinate [fraction] of the way along an axis whose values
  /// grow towards the left or top when [reversed].
  double along(double fraction, bool reversed) =>
      reversed ? end - fraction * length : start + fraction * length;

  /// How far along an axis the main coordinate of [position] is, from 0 to
  /// 1, clamped.
  double fractionAt(Offset position, bool reversed) {
    if (length <= 0) return 0;
    final double main = orientation == Axis.horizontal
        ? position.dx
        : position.dy;
    final double f = ((main - start) / length).clamp(0.0, 1.0);
    return reversed ? 1 - f : f;
  }

  /// The point at [main] along the lines and [cross] across them.
  Offset point(double main, double cross) => orientation == Axis.horizontal
      ? Offset(main, cross)
      : Offset(cross, main);
}

/// How much room each axis of a linear gauge takes across its line, and
/// how far the lines stay from the gauge's ends.
///
/// None of it depends on the gauge's size, so the gauge works it out once
/// per configuration, and its face, pointer layer and annotations all fit
/// the same [frame] to a size.
final class LinearMetrics {
  /// Creates a layout.
  const LinearMetrics({
    required this.orientation,
    required this.lanes,
    required this.endPad,
    required this.spacing,
  });

  /// The length a gauge takes when nothing bounds it.
  static const double defaultLength = 240;

  /// Whether the lines run across or up and down.
  final Axis orientation;

  /// For each axis, how far what it draws reaches outside and inside the
  /// middle of its line.
  final List<({double outside, double inside})> lanes;

  /// How far the lines stay from each end of the gauge, so that end labels,
  /// markers and round bar ends fit.
  final double endPad;

  /// The space between two axes' lanes.
  final double spacing;

  /// How thick the axes are together, across their lines.
  double get thickness {
    double total = spacing * math.max(0, lanes.length - 1);
    for (final ({double outside, double inside}) lane in lanes) {
      total += lane.outside + lane.inside;
    }
    return total;
  }

  /// The size a gauge takes within [constraints]: as long as they allow
  /// along its lines ([defaultLength] when unbounded), and as thick as its
  /// axes across them.
  Size sizeFor(BoxConstraints constraints) {
    if (orientation == Axis.horizontal) {
      return constraints.constrain(
        Size(
          constraints.hasBoundedWidth ? constraints.maxWidth : defaultLength,
          thickness,
        ),
      );
    }
    return constraints.constrain(
      Size(
        thickness,
        constraints.hasBoundedHeight ? constraints.maxHeight : defaultLength,
      ),
    );
  }

  /// Where the lines sit in a box of [size]: [endPad] in from each end, and
  /// stacked in order, centred across the box.
  LinearFrame frame(Size size) {
    final bool horizontal = orientation == Axis.horizontal;
    final double main = horizontal ? size.width : size.height;
    final double cross = horizontal ? size.height : size.width;
    final double pad = math.min(endPad, main / 2);
    double at = (cross - thickness) / 2;
    final List<double> lines = <double>[];
    for (final ({double outside, double inside}) lane in lanes) {
      at += lane.outside;
      lines.add(at);
      at += lane.inside + spacing;
    }
    return LinearFrame(orientation, pad, main - pad, lines);
  }

  @override
  bool operator ==(Object other) =>
      other is LinearMetrics &&
      other.orientation == orientation &&
      listEquals(other.lanes, lanes) &&
      other.endPad == endPad &&
      other.spacing == spacing;

  @override
  int get hashCode =>
      Object.hash(orientation, Object.hashAll(lanes), endPad, spacing);
}

/// Where [pointer], on the axis at [axisIndex] resolved by [scale], is
/// grabbed and ringed when it shows [value], and the radius of that spot: a
/// marker's centre or a bar's end. [lineWidth] is the theme's axis line
/// width. Needles, which linear gauges leave out, get the spot on the line.
(Offset, double) linearHandle(
  LinearFrame frame,
  LinearAxisScale scale,
  int axisIndex,
  LvPointer pointer,
  double value,
  double lineWidth,
) {
  final double main = frame.along(scale.fractionOf(value), scale.reversed);
  final double cross = frame.lines[axisIndex];
  return switch (pointer) {
    LvGaugeMarker(:final double offset, :final double size) => (
      frame.point(main, cross + offset),
      size / 2,
    ),
    LvGaugeBar(:final double offset, :final double? thickness) => (
      frame.point(main, cross + offset),
      (thickness ?? lineWidthOf(scale.axis, lineWidth)) / 2,
    ),
    LvGaugeNeedle() => (frame.point(main, cross), 0.0),
  };
}

/// The room an axis's labels need: [across] its line (the tallest label on
/// a horizontal axis, the widest on a vertical one), and [along] it past
/// the line's ends (half the larger of the end labels).
typedef LabelRoom = ({double across, double along});

/// Measures the labels of each of [axes], as the face will lay them out.
List<LabelRoom> measureLabels(
  List<LvLinearAxis> axes,
  Axis orientation,
  TextStyle labelStyle,
  TextScaler textScaler,
  TextDirection textDirection,
) {
  final bool horizontal = orientation == Axis.horizontal;
  return <LabelRoom>[
    for (final LvLinearAxis axis in axes)
      if (!axis.showLabels)
        (across: 0.0, along: 0.0)
      else
        _measure(
          LinearAxisScale(axis, reversed: false),
          labelStyle.merge(axis.labelStyle),
          textScaler,
          textDirection,
          horizontal,
        ),
  ];
}

LabelRoom _measure(
  LinearAxisScale scale,
  TextStyle style,
  TextScaler textScaler,
  TextDirection textDirection,
  bool horizontal,
) {
  double across = 0;
  double along = 0;
  final List<double> ticks = scale.ticks;
  for (int i = 0; i < ticks.length; i++) {
    final TextPainter painter = layoutLabel(
      scale.format(ticks[i]),
      style,
      textDirection,
      textScaler,
    );
    across = math.max(across, horizontal ? painter.height : painter.width);
    if (i == 0 || i == ticks.length - 1) {
      along = math.max(
        along,
        (horizontal ? painter.width : painter.height) / 2,
      );
    }
    painter.dispose();
  }
  return (across: across, along: along);
}

/// The width of [axis]'s line, given the theme's [lineWidth].
double lineWidthOf(LvLinearAxis axis, double lineWidth) =>
    axis.lineWidth ?? lineWidth;

/// Where ticks [length] long start and end across a line [line] wide, as
/// cross offsets from its middle.
(double, double) tickSpan(
  LvGaugeTickPosition position,
  double line,
  double length,
) {
  final double h = line / 2;
  return switch (position) {
    LvGaugeTickPosition.inside => (h, h + length),
    LvGaugeTickPosition.outside => (-h - length, -h),
    LvGaugeTickPosition.cross => (-h - length / 2, h + length / 2),
  };
}

/// How far from the middle of [axis]'s line, [line] wide, its labels'
/// near edges are: past the line, any major ticks on their side, and the
/// theme's label gap. [ticks] says whether the axis draws ticks.
double labelStart(
  LvLinearAxis axis,
  double line,
  LvGaugeThemeData theme,
  bool ticks,
) {
  double reach = 0;
  if (ticks) {
    final bool inside = axis.labelPosition == LvGaugeLabelPosition.inside;
    reach = switch (axis.tickPosition) {
      LvGaugeTickPosition.cross => theme.tickLength / 2,
      LvGaugeTickPosition.inside => inside ? theme.tickLength : 0,
      LvGaugeTickPosition.outside => inside ? 0 : theme.tickLength,
    };
  }
  return line / 2 + reach + theme.labelGap;
}

/// What each axis of a linear gauge reaches across its line, gathered.
final class _Lane {
  _Lane(double half) : outside = half, inside = half;

  double outside;
  double inside;

  /// Takes in something from cross offset [near] to [far], [near] ≤ [far].
  void reach(double near, double far) {
    outside = math.max(outside, -near);
    inside = math.max(inside, far);
  }

  /// Takes in something [width] wide centred [offset] inside the line.
  void band(double width, double offset) =>
      reach(offset - width / 2, offset + width / 2);
}

/// Lays out [axes] and [pointers] of a linear gauge across and along its
/// lines, given the room their [labels] need.
LinearMetrics layoutLinear({
  required List<LvLinearAxis> axes,
  required List<LvPointer> pointers,
  required LvGaugeThemeData theme,
  required List<LabelRoom> labels,
  required Axis orientation,
  required double spacing,
}) {
  final List<_Lane> lanes = <_Lane>[];
  double endPad = 0;
  for (int i = 0; i < axes.length; i++) {
    final LvLinearAxis axis = axes[i];
    final double line = lineWidthOf(axis, theme.axisLineWidth);
    final _Lane lane = _Lane(line / 2);
    final GaugeScale scale = LinearAxisScale(axis, reversed: false);
    final bool ticks = axis.showTicks && scale.ticks.isNotEmpty;
    if (ticks) {
      final (double a, double b) = tickSpan(
        axis.tickPosition,
        line,
        theme.tickLength,
      );
      lane.reach(a, b);
      if (scale.minorTicks.isNotEmpty) {
        final (double c, double d) = tickSpan(
          axis.tickPosition,
          line,
          theme.minorTickLength,
        );
        lane.reach(c, d);
      }
    }
    final LabelRoom room = labels[i];
    if (room.across > 0) {
      final double start = labelStart(axis, line, theme, ticks);
      if (axis.labelPosition == LvGaugeLabelPosition.inside) {
        lane.reach(start, start + room.across);
      } else {
        lane.reach(-start - room.across, -start);
      }
      endPad = math.max(endPad, room.along);
    }
    for (final LvRangeBand band in axis.ranges) {
      lane.band(band.thickness ?? line, band.offset);
    }
    lanes.add(lane);
  }
  for (final LvPointer p in pointers) {
    final double line = lineWidthOf(axes[p.axisIndex], theme.axisLineWidth);
    switch (p) {
      case LvGaugeBar(:final double? thickness, :final double offset):
        final double width = thickness ?? line;
        lanes[p.axisIndex].band(width, offset);
        if (p.strokeCap != StrokeCap.butt) {
          endPad = math.max(endPad, width / 2);
        }
      case LvGaugeMarker(:final double size, :final double offset):
        lanes[p.axisIndex].band(size, offset);
        endPad = math.max(endPad, size / 2);
      case LvGaugeNeedle():
        break;
    }
  }
  return LinearMetrics(
    orientation: orientation,
    lanes: <({double outside, double inside})>[
      for (final _Lane lane in lanes)
        (outside: lane.outside, inside: lane.inside),
    ],
    endPad: endPad,
    spacing: spacing,
  );
}
