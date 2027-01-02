import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'series.dart';

/// Which axes a gesture acts on.
enum LvAxes {
  /// The x-axis only.
  x,

  /// The y-axis only.
  y,

  /// Both axes.
  both;

  /// Whether this includes the x-axis.
  bool get hasX => this != y;

  /// Whether this includes the y-axis.
  bool get hasY => this != x;
}

/// Holds what an [LvCartesianChart] shows: the visible range of each axis,
/// and which series are hidden.
///
/// ![Two charts that share a controller](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-synced.webp)
///
/// A range is in data values (milliseconds since the epoch on a time axis,
/// category indices on a category axis). Null means the axis decides, as
/// it does with no controller; on a chart with an [LvFollowBehavior], a
/// null x range follows the newest data. Zoom and pan gestures write here,
/// and so do legend taps. An app can set the state itself, listen for
/// changes, or give two charts the same controller so they zoom together.
///
/// ```dart
/// final LvChartController controller = LvChartController();
/// controller.xRange = (100, 200); // show x from 100 to 200
/// controller.reset(); // back to the whole data
/// controller.toggleSeries(1); // hide the second series
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/charts/zoom-and-pan/#drive-the-view-from-code).
///
/// {@category Interaction}
class LvChartController extends ChangeNotifier {
  /// Creates a controller, optionally starting zoomed in or with some series
  /// hidden.
  LvChartController({
    this._xRange,
    this._yRange,
    Iterable<int> hiddenSeries = const <int>[],
  }) : _hidden = <int>{...hiddenSeries};

  /// The visible x range, or null when the x-axis decides.
  (double, double)? get xRange => _xRange;
  (double, double)? _xRange;
  set xRange((double, double)? value) {
    assert(value == null || value.$1 != value.$2, 'a range needs a length');
    if (value == _xRange) return;
    _xRange = value;
    notifyListeners();
  }

  /// The visible y range, or null when the y-axis decides.
  (double, double)? get yRange => _yRange;
  (double, double)? _yRange;
  set yRange((double, double)? value) {
    assert(value == null || value.$1 != value.$2, 'a range needs a length');
    if (value == _yRange) return;
    _yRange = value;
    notifyListeners();
  }

  /// Whether either range is set.
  bool get isZoomed => _xRange != null || _yRange != null;

  /// Sets both ranges at once, notifying listeners once.
  void setRanges({(double, double)? x, (double, double)? y}) {
    if (x == _xRange && y == _yRange) return;
    _xRange = x;
    _yRange = y;
    notifyListeners();
  }

  /// Shows the axes' own ranges again.
  void reset() => setRanges();

  /// The positions, in the chart's series list, of the hidden series.
  Set<int> get hiddenSeries => Set<int>.unmodifiable(_hidden);
  final Set<int> _hidden;

  /// Whether the series at [index] is hidden.
  bool isSeriesHidden(int index) => _hidden.contains(index);

  /// Hides or shows the series at [index]. Hidden series are not drawn,
  /// leave the axes' ranges, and have no trackball or tooltip.
  void setSeriesHidden(int index, {required bool hidden}) {
    if (hidden ? _hidden.add(index) : _hidden.remove(index)) notifyListeners();
  }

  /// Hides the series at [index] if it shows, and shows it if it is hidden.
  void toggleSeries(int index) =>
      setSeriesHidden(index, hidden: !isSeriesHidden(index));

  /// Shows every series.
  void showAllSeries() {
    if (_hidden.isEmpty) return;
    _hidden.clear();
    notifyListeners();
  }
}

/// Lets the user zoom an [LvCartesianChart]: with a pinch on a touch screen
/// or trackpad, and with the mouse wheel around the pointer.
///
/// ![A chart of a million points](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-zoom_pan.webp)
///
/// Zooming never goes further out than the axes' own ranges; zooming all
/// the way out returns the chart to them. Screen readers can zoom too, with
/// the increase and decrease actions, and so can the + and - keys on a
/// focused chart.
///
/// ```dart
/// LvCartesianChart(
///   zoomBehavior: const LvZoomBehavior(),
///   panBehavior: const LvPanBehavior(),
///   series: series,
/// )
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/charts/zoom-and-pan/).
///
/// {@category Interaction}
@immutable
final class LvZoomBehavior {
  /// Creates a zoom behaviour.
  const LvZoomBehavior({
    this.axes = LvAxes.x,
    this.pinch = true,
    this.mouseWheel = true,
    this.maxZoom = 1e6,
  }) : assert(maxZoom >= 1, 'maxZoom must be at least 1');

  /// The axes that zoom.
  final LvAxes axes;

  /// Whether a pinch zooms.
  final bool pinch;

  /// Whether the mouse wheel zooms, around the pointer.
  final bool mouseWheel;

  /// How far in the user can zoom: the axis's own range divided by the
  /// visible range, at most.
  final double maxZoom;

  @override
  bool operator ==(Object other) =>
      other is LvZoomBehavior &&
      other.axes == axes &&
      other.pinch == pinch &&
      other.mouseWheel == mouseWheel &&
      other.maxZoom == maxZoom;

  @override
  int get hashCode => Object.hash(axes, pinch, mouseWheel, maxZoom);
}

/// Lets the user move a zoomed [LvCartesianChart] by dragging, by moving
/// two fingers on a trackpad, or with a sideways mouse wheel.
///
/// Panning stops at the edges of the axes' own ranges. On the x-axis only, a
/// vertical drag still reaches a scrolling parent, so a chart in a list
/// does not trap the list's scrolling. On a focused chart, the arrow keys
/// pan by a tenth of the plot.
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/charts/zoom-and-pan/).
///
/// {@category Interaction}
@immutable
final class LvPanBehavior {
  /// Creates a pan behaviour.
  const LvPanBehavior({this.axes = LvAxes.x});

  /// The axes that pan.
  final LvAxes axes;

  @override
  bool operator ==(Object other) =>
      other is LvPanBehavior && other.axes == axes;

  @override
  int get hashCode => axes.hashCode;
}

/// Keeps the newest data of a live chart in view: the x-axis shows the
/// last [span] of the data, and moves along as points arrive.
///
/// ![Three sensors, with the newest ten seconds in view](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-live.webp)
///
/// ```dart
/// LvCartesianChart(
///   followBehavior: const LvFollowBehavior(span: 10000), // the last 10 s
///   xAxis: const LvDateTimeAxis(),
///   series: <LvCartesianSeries>[LvLineSeries(data: live.data)],
/// )
/// ```
///
/// [span] is in x values: milliseconds on a time axis, indices on a
/// category axis. Until the data covers a whole span, it starts at the left
/// edge and grows to the right. The y-axis still fits every point held.
///
/// Following is how the chart picks its x range while the
/// [LvChartController]'s `xRange` is null. A zoom or pan stops it, leaving
/// the view where the gesture put it, even fully zoomed out; the zoom and
/// pan limits take in all the data held. Panning back to the newest points,
/// until the view's right edge is within a pixel of the follow window's,
/// follows again, at [span] even if the view was zoomed. So does setting
/// `xRange` to null, for instance with `controller.reset()`. A zoom that
/// ends at the newest points keeps its own span and doesn't follow.
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/charts/real-time/).
///
/// {@category Interaction}
@immutable
final class LvFollowBehavior {
  /// Creates a follow behaviour showing the last [span] of the data.
  const LvFollowBehavior({required this.span})
    : assert(span > 0, 'span must be positive');

  /// How much of the newest data to show, in x values.
  final double span;

  @override
  bool operator ==(Object other) =>
      other is LvFollowBehavior && other.span == span;

  @override
  int get hashCode => span.hashCode;
}

/// Builds the box a trackball or tooltip shows for [hit].
typedef LvTooltipBuilder = Widget Function(
  BuildContext context,
  LvChartHit hit,
);

/// Shows the values of every series at one x: a vertical line through the
/// nearest point, a marker on each series, and a box listing their values.
///
/// ![A trackball with a box of its own](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-trackball.webp)
///
/// It follows the mouse while it hovers over the plot. On a touch screen, a
/// long press shows it and moving the finger moves it; lifting the finger
/// hides it. A trackball takes the hover from an [LvTooltipBehavior] on the
/// same chart; taps still show the tooltip. On a focused chart, Left and
/// Right step it from point to point, and screen readers announce each.
///
/// ```dart
/// LvCartesianChart(
///   trackballBehavior: const LvTrackballBehavior(),
///   series: series,
/// )
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/charts/trackball-and-tooltip/).
///
/// {@category Interaction}
@immutable
final class LvTrackballBehavior {
  /// Creates a trackball behaviour.
  const LvTrackballBehavior({
    this.builder,
    this.showLine = true,
    this.showMarkers = true,
  });

  /// Builds the box, or null for the default: the x value, then a row per
  /// series with its colour, name and value.
  final LvTooltipBuilder? builder;

  /// Whether to draw the vertical line.
  final bool showLine;

  /// Whether to mark each series' point.
  final bool showMarkers;

  @override
  bool operator ==(Object other) =>
      other is LvTrackballBehavior &&
      other.builder == builder &&
      other.showLine == showLine &&
      other.showMarkers == showMarkers;

  @override
  int get hashCode => Object.hash(builder, showLine, showMarkers);
}

/// Shows the value of the data point nearest the pointer, in a box above it.
///
/// ![A tooltip on one bar](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-bar.webp)
///
/// It follows the mouse while it hovers over the plot, and on a touch
/// screen a tap shows it. A tap away from any point, or anywhere outside
/// the chart, hides it. A shown tooltip stays on its point while the chart
/// zooms and pans. On a focused chart without a trackball, Left and Right
/// step it from point to point.
///
/// ```dart
/// LvCartesianChart(
///   tooltipBehavior: const LvTooltipBehavior(hitRadius: 32),
///   series: series,
/// )
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/charts/trackball-and-tooltip/).
///
/// {@category Interaction}
@immutable
final class LvTooltipBehavior {
  /// Creates a tooltip behaviour.
  const LvTooltipBehavior({this.builder, this.hitRadius = 24})
    : assert(hitRadius >= 0, 'hitRadius must not be negative');

  /// Builds the box, or null for the default: the x value, then the series'
  /// colour, name and value.
  final LvTooltipBuilder? builder;

  /// How far from a point, in logical pixels, the pointer may be and still
  /// show it. A bar counts from its edges.
  final double hitRadius;

  @override
  bool operator ==(Object other) =>
      other is LvTooltipBehavior &&
      other.builder == builder &&
      other.hitRadius == hitRadius;

  @override
  int get hashCode => Object.hash(builder, hitRadius);
}

/// What a trackball or tooltip shows: one point per series for a trackball,
/// one point for a tooltip.
@immutable
final class LvChartHit {
  /// Creates a hit.
  const LvChartHit({
    required this.points,
    required this.xText,
    required this.anchor,
    required this.plotRect,
    this.lineX,
  });

  /// The points shown, in series order.
  final List<LvHitPoint> points;

  /// The x value of the nearest point, formatted for its axis.
  final String xText;

  /// Where the box points at, in the chart's local coordinates: the point
  /// for a tooltip, and the pointer's height on the line for a trackball.
  final Offset anchor;

  /// The plot area, in the chart's local coordinates.
  final Rect plotRect;

  /// The x position of a trackball's line, or null for a tooltip.
  final double? lineX;

  @override
  bool operator ==(Object other) =>
      other is LvChartHit &&
      listEquals(other.points, points) &&
      other.xText == xText &&
      other.anchor == anchor &&
      other.plotRect == plotRect &&
      other.lineX == lineX;

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(points), xText, anchor, plotRect, lineX);
}

/// One series' point in an [LvChartHit].
@immutable
final class LvHitPoint {
  /// Creates a hit point.
  const LvHitPoint({
    required this.seriesIndex,
    required this.series,
    required this.index,
    required this.x,
    required this.y,
    required this.xText,
    required this.yText,
    required this.position,
    required this.color,
  });

  /// The series' position in the chart's list.
  final int seriesIndex;

  /// The series.
  final LvCartesianSeries series;

  /// The point's index in the series' data.
  final int index;

  /// The point's x value.
  final double x;

  /// The point's y value.
  final double y;

  /// [x], formatted for its axis.
  final String xText;

  /// [y], formatted for its axis.
  final String yText;

  /// Where the point is drawn, in the chart's local coordinates.
  final Offset position;

  /// The series' colour.
  final Color color;

  /// The series' name, or "Series n" (counting from 1) when it has none.
  String get label => series.name ?? 'Series ${seriesIndex + 1}';

  @override
  bool operator ==(Object other) =>
      other is LvHitPoint &&
      other.seriesIndex == seriesIndex &&
      other.series == series &&
      other.index == index &&
      other.x == x &&
      other.y == y &&
      other.xText == xText &&
      other.yText == yText &&
      other.position == position &&
      other.color == color;

  @override
  int get hashCode => Object.hash(
    seriesIndex,
    series,
    index,
    x,
    y,
    xText,
    yText,
    position,
    color,
  );
}
