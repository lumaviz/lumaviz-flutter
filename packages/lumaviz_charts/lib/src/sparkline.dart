import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'render_sparkline.dart';

/// How an [LvSparkline] draws its values.
enum LvSparklineKind {
  /// A line through the points.
  line,

  /// The area between a line through the points and the baseline, with the
  /// line on top.
  area,

  /// A vertical bar from the baseline to each point.
  bar,
}

/// Which points of an [LvSparkline] get a marker.
///
/// On a line or area, a marker is a dot. On bars, the marked bar is drawn
/// in the marker's colour.
///
/// ```dart
/// const LvSparklineMarkers(last: true, high: true, low: true)
/// ```
@immutable
final class LvSparklineMarkers {
  /// Creates markers. All are off unless set.
  const LvSparklineMarkers({
    this.first = false,
    this.last = false,
    this.high = false,
    this.low = false,
    this.size = 5,
    this.color,
    this.highColor,
    this.lowColor,
  }) : assert(size > 0, 'size must be positive');

  /// Marks the first point.
  final bool first;

  /// Marks the last point.
  final bool last;

  /// Marks the highest point. Of equal highs, the first is marked.
  final bool high;

  /// Marks the lowest point. Of equal lows, the first is marked.
  final bool low;

  /// The diameter of a dot, in logical pixels.
  final double size;

  /// The colour of every marker. When null, the sparkline's colour.
  final Color? color;

  /// The colour of the high marker. When null, [color].
  final Color? highColor;

  /// The colour of the low marker. When null, [color].
  final Color? lowColor;

  /// Whether any marker is on.
  bool get any => first || last || high || low;

  @override
  bool operator ==(Object other) =>
      other is LvSparklineMarkers &&
      other.first == first &&
      other.last == last &&
      other.high == high &&
      other.low == low &&
      other.size == size &&
      other.color == color &&
      other.highColor == highColor &&
      other.lowColor == lowColor;

  @override
  int get hashCode =>
      Object.hash(first, last, high, low, size, color, highColor, lowColor);
}

/// A horizontal line across an [LvSparkline], at a fixed value or at the
/// average of the values, drawn behind them.
@immutable
final class LvSparklineReferenceLine {
  /// A line at [value]. The sparkline's y range includes it.
  const LvSparklineReferenceLine(
    double this.value, {
    this.color,
    this.width = 1,
  }) : assert(width > 0, 'width must be positive');

  /// A line at the average of the y values.
  const LvSparklineReferenceLine.average({this.color, this.width = 1})
    : value = null,
      assert(width > 0, 'width must be positive');

  /// Where the line is drawn, or null for the average.
  final double? value;

  /// The line's colour. When null, the theme's axis line colour.
  final Color? color;

  /// The stroke width.
  final double width;

  @override
  bool operator ==(Object other) =>
      other is LvSparklineReferenceLine &&
      other.value == value &&
      other.color == color &&
      other.width == width;

  @override
  int get hashCode => Object.hash(value, color, width);
}

/// A small chart with no axes, labels or grid, for table cells, KPI tiles
/// and inline text.
///
/// ![A line, an area and a bar sparkline](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-sparkline.webp)
///
/// ```dart
/// SizedBox(
///   width: 120,
///   height: 28,
///   child: LvSparkline.values(
///     prices, // a List<double>, x being the index
///     markers: const LvSparklineMarkers(last: true),
///   ),
/// )
/// ```
///
/// Points come from an [LvXYData], as in [LvSparkline.new], or from a list
/// of y values, as in [LvSparkline.values]. Either way they are read in
/// place. x must not decrease from point to point. Each pixel column keeps
/// its first, lowest, highest and last points, so drawing cost follows the
/// width, not the point count.
///
/// The sparkline fills its constraints. Along an unbounded axis it takes
/// [RenderLvSparkline.defaultSize], 100 by 24. Colour and line width come
/// from the nearest [LvTheme] unless given.
///
/// It reads every point once per data object, for the y range and the
/// markers. To show changed values, pass a new data object or list. Data
/// that reports its changes, such as an `LvSeriesController`'s, redraws
/// by itself, reading every point again each frame that it changes.
///
/// It adds no repaint boundary, so hundreds of them in a list cost no extra
/// layers. Wrap one in a `RepaintBoundary` if it changes often while its
/// surroundings don't.
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/charts/sparklines/).
///
/// {@category Charts}
class LvSparkline extends LeafRenderObjectWidget {
  /// Creates a sparkline over [data].
  const LvSparkline({
    super.key,
    required LvXYData this.data,
    this.kind = LvSparklineKind.line,
    this.color,
    this.fillColor,
    this.lineWidth,
    this.baseline = 0,
    this.yRange,
    this.markers,
    this.referenceLine,
    this.semanticLabel,
    this.formatter,
  }) : values = null,
       assert(lineWidth == null || lineWidth >= 0, 'lineWidth is negative');

  /// Creates a sparkline over y [values], x being each value's index.
  ///
  /// The list is not copied. A `Float64List` is read directly.
  const LvSparkline.values(
    List<double> this.values, {
    super.key,
    this.kind = LvSparklineKind.line,
    this.color,
    this.fillColor,
    this.lineWidth,
    this.baseline = 0,
    this.yRange,
    this.markers,
    this.referenceLine,
    this.semanticLabel,
    this.formatter,
  }) : data = null,
       assert(lineWidth == null || lineWidth >= 0, 'lineWidth is negative');

  /// The points, or null when the sparkline was made from [values].
  final LvXYData? data;

  /// The y values, or null when the sparkline was made from [data].
  final List<double>? values;

  /// Whether to draw a line, an area or bars.
  final LvSparklineKind kind;

  /// The colour of the line or bars. When null, the first colour of the
  /// theme's palette.
  final Color? color;

  /// The fill of an area. When null, [color] at 25% opacity.
  final Color? fillColor;

  /// The stroke width of a line or of the line along an area's top; 0 draws
  /// an area with no line. When null, the theme's line width.
  final double? lineWidth;

  /// The y that an area fills to and bars grow from, which the y range then
  /// includes. When null, both reach the bottom edge. A line ignores it.
  final double? baseline;

  /// The y values at the bottom and top edges. When null, the range of the
  /// data, widened to the baseline and the reference line. Give sparklines
  /// in a table the same range to compare rows.
  final (double, double)? yRange;

  /// Which points get a marker, or null for none.
  final LvSparklineMarkers? markers;

  /// A horizontal line drawn behind the values, or null for none.
  final LvSparklineReferenceLine? referenceLine;

  /// What a screen reader announces. When null, a summary such as
  /// "Sparkline, 30 points, low 12, high 48, last 41". An empty string hides
  /// the sparkline from screen readers, for when nearby text says the same.
  final String? semanticLabel;

  /// Formats the values in the default [semanticLabel]. When null, with as
  /// many decimals as the data's range needs.
  final LvFormatter<double>? formatter;

  @override
  RenderLvSparkline createRenderObject(BuildContext context) =>
      RenderLvSparkline(
        data: data,
        values: values,
        kind: kind,
        theme: LvTheme.of(context).chart,
        color: color,
        fillColor: fillColor,
        lineWidth: lineWidth,
        baseline: baseline,
        yRange: yRange,
        markers: markers,
        referenceLine: referenceLine,
        semanticLabel: semanticLabel,
        formatter: formatter,
        textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLvSparkline renderObject,
  ) {
    renderObject
      ..setPoints(data: data, values: values)
      ..kind = kind
      ..theme = LvTheme.of(context).chart
      ..color = color
      ..fillColor = fillColor
      ..lineWidth = lineWidth
      ..baseline = baseline
      ..yRange = yRange
      ..markers = markers
      ..referenceLine = referenceLine
      ..semanticLabel = semanticLabel
      ..formatter = formatter
      ..textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
  }
}
