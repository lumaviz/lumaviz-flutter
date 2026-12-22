import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// A series drawn in an [LvCartesianChart].
///
/// Series hold no copy of their points: [data] reads them where the app
/// keeps them (RFC-0001).
@immutable
abstract base class LvCartesianSeries {
  /// Creates a series.
  const LvCartesianSeries({required this.data, this.name});

  /// The points, read in place.
  final LvXYData data;

  /// A name for legends, tooltips and screen readers.
  final String? name;
}

/// A line through the points of [data], in order of x.
///
/// ```dart
/// LvLineSeries(
///   name: 'Revenue',
///   data: LvXYMapped<Sale>(sales, x: (Sale s) => s.day, y: (Sale s) => s.total),
/// )
/// ```
final class LvLineSeries extends LvCartesianSeries {
  /// Creates a line series.
  const LvLineSeries({required super.data, super.name, this.color, this.width})
    : assert(width == null || width > 0, 'width must be positive');

  /// The line colour. When null, the series takes the next colour of the
  /// theme's palette.
  final Color? color;

  /// The stroke width. When null, the theme's line width.
  final double? width;

  @override
  bool operator ==(Object other) =>
      other is LvLineSeries &&
      identical(other.data, data) &&
      other.name == name &&
      other.color == color &&
      other.width == width;

  @override
  int get hashCode => Object.hash(identityHashCode(data), name, color, width);
}
