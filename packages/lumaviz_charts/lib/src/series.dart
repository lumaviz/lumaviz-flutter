import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// A series drawn in an [LvCartesianChart].
///
/// Series hold no copy of their points: [data] reads them where the app
/// keeps them (RFC-0001). Two series are equal when they read the same data
/// object with the same options, so rebuilding a chart with an equal series
/// costs nothing.
///
/// The series types are [LvLineSeries], [LvStepLineSeries], [LvAreaSeries],
/// [LvBarSeries] and [LvScatterSeries]. Custom series arrive with the
/// renderer API.
@immutable
sealed class LvCartesianSeries {
  const LvCartesianSeries({required this.data, this.name, this.color});

  /// The points, read in place.
  final LvXYData data;

  /// A name for legends, tooltips and screen readers.
  final String? name;

  /// The series colour. When null, the series takes the colour of its place
  /// in the theme's palette.
  final Color? color;

  bool _sameAs(LvCartesianSeries other) =>
      identical(other.data, data) && other.name == name && other.color == color;

  int get _baseHash =>
      Object.hash(runtimeType, identityHashCode(data), name, color);
}

/// How a line or area series draws more points than the plot has pixel
/// columns.
enum LvDownsampling {
  /// Each pixel column keeps its first, lowest, highest and last points. The
  /// line looks exactly as if every point were drawn, at up to four points
  /// per column. The default.
  minMax,

  /// Largest-Triangle-Three-Buckets ([LvLttb]): about one point per pixel
  /// column, picked to keep the line's shape. The line is smoother through
  /// noise and lone peaks stay, but a narrow spike next to others can be
  /// lost.
  lttb,
}

/// A line through the points of [data], in order of x.
///
/// ```dart
/// LvLineSeries(
///   name: 'Revenue',
///   data: LvXYMapped<Sale>(sales, x: (Sale s) => s.day, y: (Sale s) => s.total),
/// )
/// ```
///
/// [data] must be sorted by x.
final class LvLineSeries extends LvCartesianSeries {
  /// Creates a line series.
  const LvLineSeries({
    required super.data,
    super.name,
    super.color,
    this.width,
    this.downsampling = LvDownsampling.minMax,
  }) : assert(width == null || width > 0, 'width must be positive');

  /// The stroke width. When null, the theme's line width.
  final double? width;

  /// How the line is thinned where points are denser than pixel columns.
  final LvDownsampling downsampling;

  @override
  bool operator ==(Object other) =>
      other is LvLineSeries &&
      _sameAs(other) &&
      other.width == width &&
      other.downsampling == downsampling;

  @override
  int get hashCode => Object.hash(_baseHash, width, downsampling);
}

/// Where a step line changes level between two points.
enum LvStepMode {
  /// Steps at each point: a value holds until the next point, like a price
  /// that stays until it changes.
  after,

  /// Steps at the previous point: a value applies up to its own x.
  before,

  /// Steps halfway between points: a value applies around its x.
  middle,
}

/// A line that moves in horizontal and vertical steps between points.
///
/// [data] must be sorted by x.
final class LvStepLineSeries extends LvCartesianSeries {
  /// Creates a step line series.
  const LvStepLineSeries({
    required super.data,
    super.name,
    super.color,
    this.width,
    this.mode = LvStepMode.after,
  }) : assert(width == null || width > 0, 'width must be positive');

  /// The stroke width. When null, the theme's line width.
  final double? width;

  /// Where the line changes level.
  final LvStepMode mode;

  @override
  bool operator ==(Object other) =>
      other is LvStepLineSeries &&
      _sameAs(other) &&
      other.width == width &&
      other.mode == mode;

  @override
  int get hashCode => Object.hash(_baseHash, width, mode);
}

/// The area between a line through the points and a [baseline].
///
/// An axis that follows the data includes the baseline. [data] must be
/// sorted by x.
final class LvAreaSeries extends LvCartesianSeries {
  /// Creates an area series.
  const LvAreaSeries({
    required super.data,
    super.name,
    super.color,
    this.fillColor,
    this.lineWidth,
    this.baseline = 0,
    this.downsampling = LvDownsampling.minMax,
  }) : assert(lineWidth == null || lineWidth >= 0, 'lineWidth is negative');

  /// The fill. When null, the series colour at 25% opacity.
  final Color? fillColor;

  /// The width of the line along the top; 0 draws no line. When null, the
  /// theme's line width.
  final double? lineWidth;

  /// The y the area reaches down (or up) to.
  final double baseline;

  /// How the outline is thinned where points are denser than pixel columns.
  final LvDownsampling downsampling;

  @override
  bool operator ==(Object other) =>
      other is LvAreaSeries &&
      _sameAs(other) &&
      other.fillColor == fillColor &&
      other.lineWidth == lineWidth &&
      other.baseline == baseline &&
      other.downsampling == downsampling;

  @override
  int get hashCode =>
      Object.hash(_baseHash, fillColor, lineWidth, baseline, downsampling);
}

/// A vertical bar from a [baseline] to each point.
///
/// Bars are [widthFactor] of the smallest gap between neighbouring x values
/// wide, and at least one pixel. An axis that follows the data includes the
/// baseline and half a gap beyond the first and last bars. Where bars are
/// narrower than a pixel, each pixel column shows the full range of its
/// bars. [data] must be sorted by x.
final class LvBarSeries extends LvCartesianSeries {
  /// Creates a bar series.
  const LvBarSeries({
    required super.data,
    super.name,
    super.color,
    this.widthFactor = 0.7,
    this.baseline = 0,
  }) : assert(
         widthFactor > 0 && widthFactor <= 1,
         'widthFactor must be above 0 and at most 1',
       );

  /// The share of the gap between neighbouring x values that a bar fills.
  final double widthFactor;

  /// The y bars start from. Bars below it point down.
  final double baseline;

  @override
  bool operator ==(Object other) =>
      other is LvBarSeries &&
      _sameAs(other) &&
      other.widthFactor == widthFactor &&
      other.baseline == baseline;

  @override
  int get hashCode => Object.hash(_baseHash, widthFactor, baseline);
}

/// The shape of a scatter marker.
enum LvMarkerShape {
  /// A filled circle.
  circle,

  /// A filled square.
  square,
}

/// A marker at each point.
///
/// [data] may be in any order (`sortedByX: false`). Where several points
/// fall on the same pixel, one marker is drawn there, so drawing cost
/// follows the plot's area rather than the point count.
final class LvScatterSeries extends LvCartesianSeries {
  /// Creates a scatter series.
  const LvScatterSeries({
    required super.data,
    super.name,
    super.color,
    this.size = 6,
    this.shape = LvMarkerShape.circle,
  }) : assert(size > 0, 'size must be positive');

  /// The marker's diameter or side, in logical pixels.
  final double size;

  /// The marker's shape.
  final LvMarkerShape shape;

  @override
  bool operator ==(Object other) =>
      other is LvScatterSeries &&
      _sameAs(other) &&
      other.size == size &&
      other.shape == shape;

  @override
  int get hashCode => Object.hash(_baseHash, size, shape);
}
