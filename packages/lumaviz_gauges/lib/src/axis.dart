import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// A coloured band over a range of values along a gauge axis, such as a
/// warning zone from 80 to 100.
///
/// ![Four bands along a half circle](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-half_circle.webp)
///
/// By default a band lies on the axis line and is just as wide, so it
/// colours that part of the line. [thickness] and [offset] move it off the
/// line. Bands describe values, not shapes, so a linear gauge can use them
/// too.
///
/// ```dart
/// const LvRangeBand(from: 80, to: 100, color: Color(0xFFD55E00))
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/).
///
/// {@category Axes}
@immutable
final class LvRangeBand {
  /// Creates a band from [from] to [to], in axis values.
  const LvRangeBand({
    required this.from,
    required this.to,
    this.color,
    this.thickness,
    this.offset = 0,
  });

  /// The value where the band starts. Values past the axis ends are clamped.
  final double from;

  /// The value where the band ends.
  final double to;

  /// The band's colour. When null, the theme's
  /// [LvGaugeThemeData.rangeColors] are used in order.
  final Color? color;

  /// How wide the band is across the axis, in logical pixels. When null, as
  /// wide as the axis line.
  final double? thickness;

  /// How far the band's middle sits inside the axis line's middle, in
  /// logical pixels. Negative values move it outwards. On a linear gauge,
  /// inside is below a horizontal line and right of a vertical one.
  final double offset;

  @override
  bool operator ==(Object other) =>
      other is LvRangeBand &&
      other.from == from &&
      other.to == to &&
      other.color == color &&
      other.thickness == thickness &&
      other.offset == offset;

  @override
  int get hashCode => Object.hash(from, to, color, thickness, offset);
}

/// An axis drawn along an arc of an [LvRadialGauge]: a line, ticks, labels
/// and range bands.
///
/// ![Two axes on one dial](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-two_scales.webp)
///
/// Angles are in degrees, clockwise from 12 o'clock. The default axis runs
/// from 0 to 100 over 270°, leaving a gap at the bottom:
///
/// ```dart
/// const LvArcAxis(); // 0 to 100, from -135° to 135°
/// const LvArcAxis(startAngle: -90, sweepAngle: 180); // a half circle
/// const LvArcAxis(min: 0, max: 60, radius: 0.6); // a smaller inner axis
/// ```
///
/// Ticks fall on round values, as on a chart axis: steps of 1, 2 or 5 times
/// a power of ten, about [tickCount] of them. Ticks and labels sit inside
/// the axis line unless [tickPosition] and [labelPosition] put them
/// outside it, where the gauge leaves room for them.
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/#arc-axes).
///
/// {@category Axes}
@immutable
final class LvArcAxis {
  /// Creates an arc axis.
  const LvArcAxis({
    this.min = 0,
    this.max = 100,
    this.startAngle = -135,
    this.sweepAngle = 270,
    this.radius = 1,
    this.tickCount = 10,
    this.minorTickCount = 4,
    this.formatter,
    this.showAxisLine = true,
    this.showTicks = true,
    this.showLabels = true,
    this.tickPosition = LvGaugeTickPosition.inside,
    this.labelPosition = LvGaugeLabelPosition.inside,
    this.lineColor,
    this.lineWidth,
    this.labelStyle,
    this.ranges = const <LvRangeBand>[],
  }) : assert(min < max, 'min must be below max'),
       assert(
         sweepAngle != 0 && sweepAngle >= -360 && sweepAngle <= 360,
         'sweepAngle runs from -360 to 360, and is not 0',
       ),
       assert(radius > 0, 'radius must be positive'),
       assert(tickCount >= 0, 'tickCount must not be negative'),
       assert(minorTickCount >= 0, 'minorTickCount must not be negative');

  /// The value at the start of the axis.
  final double min;

  /// The value at the end of the axis.
  final double max;

  /// Where the axis starts, in degrees clockwise from 12 o'clock.
  final double startAngle;

  /// How far the axis turns from [startAngle], in degrees. Positive values
  /// turn clockwise and negative values anticlockwise. 360 makes a full
  /// circle, where the last label would land on the first and is left out.
  final double sweepAngle;

  /// Where the outer edge of the axis line sits, as a fraction of the
  /// gauge's radius: 1 is the outer edge of the gauge.
  final double radius;

  /// About how many major ticks to show; see [LvTicks.linear]. 0 shows none.
  final int tickCount;

  /// How many minor ticks to show between two major ticks.
  final int minorTickCount;

  /// Formats tick labels and the values screen readers announce. When null,
  /// labels get just enough decimals for the tick step.
  final LvFormatter<double>? formatter;

  /// Whether to draw the axis line.
  final bool showAxisLine;

  /// Whether to draw major and minor ticks.
  final bool showTicks;

  /// Whether to draw tick labels. Labels that would overlap are thinned to
  /// every second, third … label.
  final bool showLabels;

  /// Where ticks sit against the axis line: inside it, towards the centre
  /// (the default), outside it, or across it.
  final LvGaugeTickPosition tickPosition;

  /// Which side of the axis line labels sit on: inside, towards the centre
  /// (the default), or outside.
  final LvGaugeLabelPosition labelPosition;

  /// The axis line's colour. When null, [LvGaugeThemeData.axisLineColor].
  final Color? lineColor;

  /// The axis line's width, which range bands and bars on this axis take by
  /// default. When null, [LvGaugeThemeData.axisLineWidth].
  final double? lineWidth;

  /// Merged over [LvGaugeThemeData.labelStyle] for this axis's labels.
  final TextStyle? labelStyle;

  /// Coloured bands along the axis, drawn in order.
  final List<LvRangeBand> ranges;

  @override
  bool operator ==(Object other) =>
      other is LvArcAxis &&
      other.min == min &&
      other.max == max &&
      other.startAngle == startAngle &&
      other.sweepAngle == sweepAngle &&
      other.radius == radius &&
      other.tickCount == tickCount &&
      other.minorTickCount == minorTickCount &&
      other.formatter == formatter &&
      other.showAxisLine == showAxisLine &&
      other.showTicks == showTicks &&
      other.showLabels == showLabels &&
      other.tickPosition == tickPosition &&
      other.labelPosition == labelPosition &&
      other.lineColor == lineColor &&
      other.lineWidth == lineWidth &&
      other.labelStyle == labelStyle &&
      listEquals(other.ranges, ranges);

  @override
  int get hashCode => Object.hash(
    min,
    max,
    startAngle,
    sweepAngle,
    radius,
    tickCount,
    minorTickCount,
    formatter,
    showAxisLine,
    showTicks,
    showLabels,
    tickPosition,
    labelPosition,
    lineColor,
    lineWidth,
    labelStyle,
    Object.hashAll(ranges),
  );
}

/// Where the ticks of an [LvArcAxis] or [LvLinearAxis] sit, against its axis
/// line.
///
/// Inside is the side that a positive pointer or band `offset` moves to:
/// towards the centre of an [LvRadialGauge], below a horizontal
/// [LvLinearGauge]'s line and right of a vertical one's.
enum LvGaugeTickPosition {
  /// Ticks start at the line's inside edge and reach away from it.
  inside,

  /// Ticks start at the line's outside edge and reach away from it.
  outside,

  /// Ticks cross the line, centred on it, and reach half their length past
  /// each edge.
  cross,
}

/// Which side of its axis line the labels of an [LvArcAxis] or
/// [LvLinearAxis] sit on.
///
/// Inside is the side that a positive pointer or band `offset` moves to:
/// towards the centre of an [LvRadialGauge], below a horizontal
/// [LvLinearGauge]'s line and right of a vertical one's.
enum LvGaugeLabelPosition {
  /// Labels sit on the inside, past any ticks there.
  inside,

  /// Labels sit on the outside, past any ticks there.
  outside,
}

/// An axis drawn along a straight line of an [LvLinearGauge]: a line, ticks,
/// labels and range bands.
///
/// ![Two axes, one each side of a thermometer](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-thermometer.webp)
///
/// The gauge sets the line's direction. A horizontal axis runs from left to
/// right, or from right to left when the ambient [Directionality] is
/// right-to-left, and a vertical axis runs from bottom to top. [inverted]
/// reverses either.
///
/// ```dart
/// const LvLinearAxis(); // 0 to 100, ticks and labels inside
/// const LvLinearAxis(min: -20, max: 40, labelPosition: LvGaugeLabelPosition.outside)
/// const LvLinearAxis(max: 10, inverted: true); // a depth gauge, top down
/// ```
///
/// Ticks fall on round values, as on a chart axis: steps of 1, 2 or 5 times
/// a power of ten, about [tickCount] of them.
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/gauges/linear-gauge/#linear-axes).
///
/// {@category Axes}
@immutable
final class LvLinearAxis {
  /// Creates a linear axis.
  const LvLinearAxis({
    this.min = 0,
    this.max = 100,
    this.inverted = false,
    this.tickCount = 10,
    this.minorTickCount = 4,
    this.formatter,
    this.showAxisLine = true,
    this.showTicks = true,
    this.showLabels = true,
    this.tickPosition = LvGaugeTickPosition.inside,
    this.labelPosition = LvGaugeLabelPosition.inside,
    this.lineColor,
    this.lineWidth,
    this.labelStyle,
    this.ranges = const <LvRangeBand>[],
  }) : assert(min < max, 'min must be below max'),
       assert(tickCount >= 0, 'tickCount must not be negative'),
       assert(minorTickCount >= 0, 'minorTickCount must not be negative'),
       assert(lineWidth == null || lineWidth >= 0, 'lineWidth is negative');

  /// The value at the start of the axis.
  final double min;

  /// The value at the end of the axis.
  final double max;

  /// Whether values grow the other way: from right to left (left to right
  /// in right-to-left text) on a horizontal gauge, and from top to bottom
  /// on a vertical one.
  final bool inverted;

  /// About how many major ticks to show; see [LvTicks.linear]. 0 shows none.
  final int tickCount;

  /// How many minor ticks to show between two major ticks.
  final int minorTickCount;

  /// Formats tick labels and the values screen readers announce. When null,
  /// labels get just enough decimals for the tick step.
  final LvFormatter<double>? formatter;

  /// Whether to draw the axis line. A hidden line keeps its room: bands and
  /// bars still sit there, and ticks start at its edges.
  final bool showAxisLine;

  /// Whether to draw major and minor ticks.
  final bool showTicks;

  /// Whether to draw tick labels. Labels that would overlap are thinned to
  /// every second, third … label.
  final bool showLabels;

  /// Where ticks sit against the axis line.
  final LvGaugeTickPosition tickPosition;

  /// Which side of the axis line labels sit on.
  final LvGaugeLabelPosition labelPosition;

  /// The axis line's colour. When null, [LvGaugeThemeData.axisLineColor].
  final Color? lineColor;

  /// The axis line's width, which range bands and bars on this axis take by
  /// default. When null, [LvGaugeThemeData.axisLineWidth].
  final double? lineWidth;

  /// Merged over [LvGaugeThemeData.labelStyle] for this axis's labels.
  final TextStyle? labelStyle;

  /// Coloured bands along the axis, drawn in order.
  final List<LvRangeBand> ranges;

  @override
  bool operator ==(Object other) =>
      other is LvLinearAxis &&
      other.min == min &&
      other.max == max &&
      other.inverted == inverted &&
      other.tickCount == tickCount &&
      other.minorTickCount == minorTickCount &&
      other.formatter == formatter &&
      other.showAxisLine == showAxisLine &&
      other.showTicks == showTicks &&
      other.showLabels == showLabels &&
      other.tickPosition == tickPosition &&
      other.labelPosition == labelPosition &&
      other.lineColor == lineColor &&
      other.lineWidth == lineWidth &&
      other.labelStyle == labelStyle &&
      listEquals(other.ranges, ranges);

  @override
  int get hashCode => Object.hash(
    min,
    max,
    inverted,
    tickCount,
    minorTickCount,
    formatter,
    showAxisLine,
    showTicks,
    showLabels,
    tickPosition,
    labelPosition,
    lineColor,
    lineWidth,
    labelStyle,
    Object.hashAll(ranges),
  );
}
