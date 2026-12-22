import 'package:flutter/foundation.dart';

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

/// Holds what an [LvCartesianChart] shows: the visible range of each axis.
///
/// A range is in data values (milliseconds since the epoch on a time axis,
/// category indices on a category axis). Null means the axis decides, as
/// it does with no controller. Zoom and pan gestures write here, and an app
/// can set the ranges itself, listen for changes, or give two charts the
/// same controller so they zoom together.
///
/// ```dart
/// final LvChartController controller = LvChartController();
/// controller.xRange = (100, 200); // show x from 100 to 200
/// controller.reset(); // back to the whole data
/// ```
class LvChartController extends ChangeNotifier {
  /// Creates a controller, optionally starting zoomed in.
  LvChartController({this._xRange, this._yRange});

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
}

/// Lets the user zoom an [LvCartesianChart]: with a pinch on a touch screen
/// or trackpad, and with the mouse wheel around the pointer.
///
/// Zooming never goes further out than the axes' own ranges; zooming all
/// the way out returns the chart to them. Screen readers can zoom too, with
/// the increase and decrease actions.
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
/// does not trap the list's scrolling.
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
