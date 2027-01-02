part of 'render_cartesian_chart.dart';

/// Paints a series of an [LvCartesianChart] its own way.
///
/// ![Lollipops drawn by a renderer](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-lollipop.webp)
///
/// Give one to any series as its `renderer` to change how a built-in type
/// draws, such as dashes, a gradient or labels on the points, or to an
/// [LvCustomSeries] for a kind of chart the built-in types don't cover.
///
/// ```dart
/// class DotRenderer extends LvSeriesRenderer {
///   const DotRenderer({this.radius = 3});
///
///   final double radius;
///
///   @override
///   void paint(Canvas canvas, LvSeriesPaintContext context) {
///     final Paint paint = Paint()..color = context.color;
///     final LvXYData data = context.data;
///     for (int i = context.visibleStart; i < context.visibleEnd; i++) {
///       final Offset at = Offset(
///         context.mapX(data.xAt(i)),
///         context.mapY(data.yAt(i)),
///       );
///       canvas.drawCircle(at, radius, paint);
///     }
///   }
///
///   @override
///   bool operator ==(Object other) =>
///       other is DotRenderer && other.radius == radius;
///
///   @override
///   int get hashCode => radius.hashCode;
/// }
/// ```
///
/// **Large data.** [paint] runs on every frame the chart paints: while it
/// zooms, pans or takes in live data. Read only the visible points, from
/// [LvSeriesPaintContext.visibleStart] to [LvSeriesPaintContext.visibleEnd]
/// (found by binary search), or let [LvSeriesPaintContext.project] reduce
/// them to at most four per pixel column as the built-in line does. Then
/// drawing costs about as much at a million points as at a thousand. In
/// loops over many points, read [LvXYColumns]' typed lists directly, and
/// don't use closures that capture a local variable the loop changes.
///
/// **Equality.** A renderer is part of its series' equality, so a chart
/// rebuilt with an equal series doesn't lay out or paint again. Make a
/// renderer immutable with a `const` constructor, and give it `==` and
/// `hashCode` over its fields when it has any. Otherwise renderers compare
/// by identity: keep the same instance across builds, or every build
/// repaints the chart. Draw changed looks with a new, unequal renderer.
///
/// **What stays the series'.** A renderer only paints. The axes fit the
/// series' points as for its type (with a bar's padding and an area's
/// baseline), the trackball and tooltip find the points where its data puts
/// them, and the legend shows the type's swatch unless [paintSwatch] paints
/// one. To draw beyond the points, such as error bars, give the axes a
/// `min` and `max` that leave room.
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/charts/custom-renderers/).
///
/// {@category Series}
abstract class LvSeriesRenderer {
  /// Lets subclasses be `const`.
  const LvSeriesRenderer();

  /// Paints the series onto [canvas], in the chart's local coordinates.
  ///
  /// The canvas is clipped to [LvSeriesPaintContext.plotRect], and saved
  /// before and restored after the call, so transforms and clips stay
  /// inside it. Pair each `save` with a `restore`: debug builds check.
  /// Series are painted in list order, so later ones draw on top. Hidden
  /// series aren't painted.
  void paint(Canvas canvas, LvSeriesPaintContext context);

  /// Paints the series' legend swatch into a box of [size] at the canvas
  /// origin, in [color], and returns true; or returns false, as it does by
  /// default, to keep the swatch of the series type. That is a line, area,
  /// bar or marker for the built-in types, and a filled square for an
  /// [LvCustomSeries].
  bool paintSwatch(Canvas canvas, Size size, Color color) => false;
}

/// What an [LvSeriesRenderer] draws with: the series and its resolved
/// colour, the plot and its visible ranges, a projection from values to
/// pixels, and the visible points.
///
/// The chart makes one for each series with a renderer, each time it
/// paints. It is valid only during [LvSeriesRenderer.paint].
final class LvSeriesPaintContext {
  LvSeriesPaintContext._(
    this._chart,
    this.seriesIndex,
    this.series,
    this.color,
    this.window,
  ) : _logX = _chart._x.log,
      _logY = _chart._y.log,
      _left = window.left,
      _xFrom = window.xStart,
      _sx = window.width / (window.xEnd - window.xStart),
      _bottom = window.top + window.height,
      _yFrom = window.yStart,
      _sy = window.height / (window.yEnd - window.yStart);

  final RenderLvCartesianChart _chart;
  final bool _logX;
  final bool _logY;
  final double _left;
  final double _xFrom;
  final double _sx;
  final double _bottom;
  final double _yFrom;
  final double _sy;

  /// The series' position in the chart's list.
  final int seriesIndex;

  /// The series being painted, with its options.
  final LvCartesianSeries series;

  /// The series' points: [LvCartesianSeries.data], in data values.
  LvXYData get data => series.data;

  /// The series' colour: its own, or its place in the theme's palette.
  final Color color;

  /// The chart tokens, such as [LvChartThemeData.lineWidth].
  LvChartThemeData get theme => _chart._theme;

  /// The direction of text, for a renderer that draws labels.
  TextDirection get textDirection => _chart._textDirection;

  /// Scales text with the platform's text size setting, for a renderer that
  /// draws labels.
  TextScaler get textScaler => _chart._textScaler;

  /// The plot area, inside the tick labels, in local coordinates. The canvas
  /// is clipped to it.
  Rect get plotRect => _chart._plot;

  /// The visible x range, in data values: the values at the plot's left and
  /// right edges. It follows zooming, panning and [LvFollowBehavior].
  (double, double) get xRange => (_chart._x.start, _chart._x.end);

  /// The visible y range, in data values: the values at the plot's bottom
  /// and top edges.
  (double, double) get yRange => (_chart._y.start, _chart._y.end);

  /// Whether the x-axis is logarithmic. [window]'s x values are then log10
  /// of the data's.
  bool get logX => _logX;

  /// Whether the y-axis is logarithmic. [window]'s y values are then log10
  /// of the data's.
  bool get logY => _logY;

  /// The visible ranges and the plot, in the form `lumaviz_core`'s
  /// [LvXYData.project] takes. On a linear axis its values are data values;
  /// on a log axis they are log10 of them. A loop over many points can
  /// project with it directly: `window.left + (x - window.xStart) *
  /// window.width / (window.xEnd - window.xStart)`.
  final LvXYWindow window;

  /// The x position, in local coordinates, of the data value [x]. On a log
  /// axis, values at or below zero map to negative infinity.
  double mapX(double x) => _left + ((_logX ? log10(x) : x) - _xFrom) * _sx;

  /// The y position, in local coordinates, of the data value [y]. On a log
  /// axis, values at or below zero map to positive infinity, below the plot.
  double mapY(double y) => _bottom - ((_logY ? log10(y) : y) - _yFrom) * _sy;

  /// The index of the first point to draw: the last point before the
  /// visible x range, or the first inside it. Found by binary search on
  /// data sorted by x; 0 for data in any order.
  ///
  /// On a log x-axis, points at or below zero are skipped.
  int get visibleStart => _visible.$1;

  /// One past the index of the last point to draw: the first point after
  /// the visible x range, or the last inside it. Found by binary search on
  /// data sorted by x; the data's length for data in any order.
  ///
  /// With [visibleStart], this takes in one point beyond each edge, so a
  /// line drawn through them reaches the plot's edges. Markers at those two
  /// points lie outside the plot and are clipped.
  int get visibleEnd => _visible.$2;

  late final (int, int) _visible = _findVisible();

  (int, int) _findVisible() {
    final LvXYData data = series.data;
    final int n = data.length;
    if (!data.sortedByX) return (0, n);
    final (double lo, double hi) = _chart._visibleX;
    final int first = _logX ? data.lowerBoundX(double.minPositive) : 0;
    int start = data.lowerBoundX(lo);
    if (start > first) start--;
    int end = _upperBoundX(data, hi);
    if (end < n) end++;
    return (start, math.max(start, end));
  }

  /// The smallest distance between neighbouring x values, in logical pixels
  /// at the current zoom, or one x unit's width when the data has fewer than
  /// two distinct x values. A bar series' bars are its `widthFactor` of
  /// this wide. For data sorted by x.
  ///
  /// The first call reads every point; the chart keeps the result while the
  /// data and its [LvXYData.revision] stay the same.
  double get smallestXGap => (_chart._viewGap(series.data) ?? 1) * _sx;

  /// The visible points projected onto the plot, as (x, y) pairs in local
  /// coordinates, ready to draw as one polyline.
  ///
  /// This is what the built-in line series draws. One point beyond each
  /// edge is included. Where points are denser than pixel columns, each
  /// column keeps its first, lowest, highest and last points
  /// ([LvDownsampling.minMax]), or about one point picked by LTTB
  /// ([LvDownsampling.lttb]), so the list holds at most about four points
  /// per pixel column, however many points the data has. On a log y-axis,
  /// points at or below zero are placed a plot's height below the plot.
  ///
  /// A missing value (a NaN or infinite y) comes through as a y that isn't
  /// finite. Start a new line after it: one such coordinate in a [Path] can
  /// make the whole path vanish.
  ///
  /// The list is a view of a buffer the chart reuses, valid until the next
  /// call: copy it to keep it. Needs data sorted by x.
  Float32List project({LvDownsampling downsampling = LvDownsampling.minMax}) {
    if (!series.data.sortedByX) {
      throw StateError(
        'project needs data sorted by x; this data was created with '
        'sortedByX: false. Read the points from visibleStart to visibleEnd '
        'instead.',
      );
    }
    return _chart._projectFor(seriesIndex, series.data, window, downsampling);
  }

  /// Paints the series as its type does without a renderer, for a renderer
  /// that draws on top of or beneath that drawing. Does nothing for an
  /// [LvCustomSeries].
  void paintDefault(Canvas canvas) =>
      _chart._paintBuiltIn(canvas, seriesIndex, series, color, window);
}

/// The index of the first point of sorted [data] whose x is above [value],
/// or the data's length when there is none.
int _upperBoundX(LvXYData data, double value) {
  int low = 0;
  int high = data.length;
  while (low < high) {
    final int mid = (low + high) >> 1;
    if (data.xAt(mid) <= value) {
      low = mid + 1;
    } else {
      high = mid;
    }
  }
  return low;
}
