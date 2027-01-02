import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/foundation.dart'
    show
        Listenable,
        TargetPlatform,
        ValueNotifier,
        VoidCallback,
        defaultTargetPlatform,
        listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart'
    show
        MouseCursor,
        MouseTrackerAnnotation,
        PointerEnterEventListener,
        PointerExitEventListener;
import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis.dart';
import 'axis_layout.dart';
import 'geometry.dart';
import 'interaction.dart';
import 'lookup.dart';
import 'series.dart';

part 'series_renderer.dart';

/// Lays out and paints an [LvCartesianChart]: axes, tick labels, grid lines
/// and series, all in one render object, with no widget per point or label.
///
/// Axis ranges and tick labels are computed in layout. Series points are
/// projected onto the plot in paint, one min-max-decimated (or LTTB) path
/// per series, so a series costs about as much to draw as the plot is wide.
/// Data that reports its changes, such as an [LvSeriesController]'s, is
/// listened to: it lays the chart out again once per frame while points
/// arrive. For an [LvXYRingBuffer], what would read every point (the
/// bounds, the smallest x gap that sets bar widths, the smallest positive
/// y for a log axis) is kept up to date from the points that arrived
/// instead.
///
/// The visible ranges come from a [LvChartController]. With a zoom or pan
/// behaviour, this handles the gestures itself and writes the new ranges
/// back to the controller. With a trackball or tooltip, it finds the points
/// under the pointer and writes them to [hit], for a layer above to draw:
/// moving the pointer never repaints the series.
class RenderLvCartesianChart extends RenderBox
    implements MouseTrackerAnnotation {
  /// Creates the render object.
  RenderLvCartesianChart({
    required this._series,
    required this._xAxis,
    required this._yAxis,
    required this._theme,
    required this._textScaler,
    required this._textDirection,
    required this._controller,
    this._zoomBehavior,
    this._panBehavior,
    this._semanticLabel = '',
    this._gestureSettings,
    this._trackballBehavior,
    this._tooltipBehavior,
    this._followBehavior,
    this._hit,
    this._focused = false,
    this._onFocus,
  }) {
    _updateRecognizers();
  }

  /// The size used along an axis with no bounding constraint, such as the
  /// height inside a scrolling column.
  static const Size defaultSize = Size(400, 300);

  /// Labels laid out per axis at most; more are thinned before layout.
  static const int maxLabels = 200;

  /// The series, in paint order.
  List<LvCartesianSeries> get series => _series;
  List<LvCartesianSeries> _series;
  set series(List<LvCartesianSeries> value) {
    if (listEquals(value, _series)) return;
    _series = value;
    if (attached) {
      _stopListeningToData();
      _listenToData();
    }
    markNeedsLayout();
  }

  /// The horizontal axis.
  LvAxis get xAxis => _xAxis;
  LvAxis _xAxis;
  set xAxis(LvAxis value) {
    if (value == _xAxis) return;
    _xAxis = value;
    markNeedsLayout();
  }

  /// The vertical axis.
  LvValueAxis get yAxis => _yAxis;
  LvValueAxis _yAxis;
  set yAxis(LvValueAxis value) {
    if (value == _yAxis) return;
    _yAxis = value;
    markNeedsLayout();
  }

  /// The chart tokens.
  LvChartThemeData get theme => _theme;
  LvChartThemeData _theme;
  set theme(LvChartThemeData value) {
    if (value == _theme) return;
    _theme = value;
    _labelStyleChanged = true;
    markNeedsLayout();
  }

  /// Scales tick label text, following the platform's text size setting.
  TextScaler get textScaler => _textScaler;
  TextScaler _textScaler;
  set textScaler(TextScaler value) {
    if (value == _textScaler) return;
    _textScaler = value;
    _labelStyleChanged = true;
    markNeedsLayout();
  }

  /// The direction of tick label text.
  TextDirection get textDirection => _textDirection;
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    _labelStyleChanged = true;
    markNeedsLayout();
  }

  /// Holds the visible ranges.
  LvChartController get controller => _controller;
  LvChartController _controller;
  set controller(LvChartController value) {
    if (identical(value, _controller)) return;
    if (attached) _controller.removeListener(markNeedsLayout);
    _controller = value;
    if (attached) _controller.addListener(markNeedsLayout);
    markNeedsLayout();
  }

  /// How the user can zoom, or null for no zooming.
  LvZoomBehavior? get zoomBehavior => _zoomBehavior;
  LvZoomBehavior? _zoomBehavior;
  set zoomBehavior(LvZoomBehavior? value) {
    if (value == _zoomBehavior) return;
    _zoomBehavior = value;
    _updateRecognizers();
    markNeedsSemanticsUpdate();
  }

  /// How the user can pan, or null for no panning.
  LvPanBehavior? get panBehavior => _panBehavior;
  LvPanBehavior? _panBehavior;
  set panBehavior(LvPanBehavior? value) {
    if (value == _panBehavior) return;
    _panBehavior = value;
    _updateRecognizers();
    markNeedsSemanticsUpdate();
  }

  /// What a screen reader announces for the chart.
  String get semanticLabel => _semanticLabel;
  String _semanticLabel;
  set semanticLabel(String value) {
    if (value == _semanticLabel) return;
    _semanticLabel = value;
    markNeedsSemanticsUpdate();
  }

  /// Touch slop and similar settings for the gestures, from the platform.
  DeviceGestureSettings? get gestureSettings => _gestureSettings;
  DeviceGestureSettings? _gestureSettings;
  set gestureSettings(DeviceGestureSettings? value) {
    if (value == _gestureSettings) return;
    _gestureSettings = value;
    _drag?.gestureSettings = value;
    _scale?.gestureSettings = value;
    _tap?.gestureSettings = value;
    _longPress?.gestureSettings = value;
  }

  /// How a trackball shows, or null for none.
  LvTrackballBehavior? get trackballBehavior => _trackballBehavior;
  LvTrackballBehavior? _trackballBehavior;
  set trackballBehavior(LvTrackballBehavior? value) {
    if (value == _trackballBehavior) return;
    _trackballBehavior = value;
    _updateRecognizers();
    markNeedsSemanticsUpdate();
    _scheduleHitRefresh();
  }

  /// How a tooltip shows, or null for none.
  LvTooltipBehavior? get tooltipBehavior => _tooltipBehavior;
  LvTooltipBehavior? _tooltipBehavior;
  set tooltipBehavior(LvTooltipBehavior? value) {
    if (value == _tooltipBehavior) return;
    _tooltipBehavior = value;
    _updateRecognizers();
    markNeedsSemanticsUpdate();
    _scheduleHitRefresh();
  }

  /// Keeps the newest data in view while the controller's x range is null,
  /// or null to show all of it.
  LvFollowBehavior? get followBehavior => _followBehavior;
  LvFollowBehavior? _followBehavior;
  set followBehavior(LvFollowBehavior? value) {
    if (value == _followBehavior) return;
    _followBehavior = value;
    markNeedsLayout();
  }

  /// Receives what the trackball or tooltip shows, or null when neither
  /// shows. Setting it to null from outside hides them.
  ValueNotifier<LvChartHit?>? get hit => _hit;
  ValueNotifier<LvChartHit?>? _hit;
  set hit(ValueNotifier<LvChartHit?>? value) {
    if (identical(value, _hit)) return;
    _hit = value;
    _scheduleHitRefresh();
  }

  /// Whether the chart has keyboard focus, for screen readers.
  bool get focused => _focused;
  bool _focused;
  set focused(bool value) {
    if (value == _focused) return;
    _focused = value;
    markNeedsSemanticsUpdate();
  }

  /// Gives the chart keyboard focus, or null when it takes none. While it is
  /// set and the chart has a behaviour the keys drive (zoom, pan, trackball
  /// or tooltip), screen readers hear the chart as focusable, and their
  /// focus action calls this.
  VoidCallback? get onFocus => _onFocus;
  VoidCallback? _onFocus;
  set onFocus(VoidCallback? value) {
    if (value == _onFocus) return;
    _onFocus = value;
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _controller.addListener(markNeedsLayout);
    _listenToData();
  }

  @override
  void detach() {
    _controller.removeListener(markNeedsLayout);
    _stopListeningToData();
    super.detach();
  }

  // The series' data that report changes. A change lays the chart out
  // again: the axes may refit or follow. The data's notifier calls at most
  // once a frame, and never during build or layout.
  final List<Listenable> _listening = <Listenable>[];

  void _listenToData() {
    for (final LvCartesianSeries s in _series) {
      final Listenable? changes = s.data.changes;
      if (changes == null) continue;
      changes.addListener(markNeedsLayout);
      _listening.add(changes);
    }
  }

  void _stopListeningToData() {
    for (final Listenable changes in _listening) {
      changes.removeListener(markNeedsLayout);
    }
    _listening.clear();
  }

  // Facts about each series' data that read every point (bounds, smallest
  // x gap, smallest positive x and y) and the log view a log axis reads
  // through, kept while the data object and its revision stay the same.
  // For live data, the smallest gaps and positive y are kept up to date
  // from revision to revision instead (see RunningSmallest).
  Map<LvXYData, _Facts> _facts = Map<LvXYData, _Facts>.identity();

  _Facts _factsOf(LvXYData data) {
    final _Facts? facts = _facts[data];
    if (facts != null && facts.revision == data.revision) return facts;
    return _facts[data] = _Facts(data.revision, facts?.running ?? _Running());
  }

  /// The smallest x gap of [data]: read for its revision, or for live data
  /// kept up to date from the points that arrived.
  static double? _gapOf(LvXYData data, _Facts facts) => (facts.gap ??= (
    data is LvXYRingBuffer
        ? (facts.running.gap ??= RunningSmallest(SmallestOf.xGap)).valueIn(data)
        : smallestGap(data),
  )).$1;

  // The visible axes, and the axes' own ranges that gestures keep inside.
  AxisLayout _x = AxisLayout.empty;
  AxisLayout _y = AxisLayout.empty;
  AxisLayout _xFull = AxisLayout.empty;
  AxisLayout _yFull = AxisLayout.empty;
  List<_Label> _xLabels = <_Label>[];
  List<_Label> _yLabels = <_Label>[];
  List<_Label> _xShown = const <_Label>[];
  List<_Label> _yShown = const <_Label>[];
  TextPainter? _xTitle;
  TextPainter? _yTitle;
  Rect _plot = Rect.zero;
  final List<Float32List> _buffers = <Float32List>[];
  final List<ScatterProjector> _scatter = <ScatterProjector>[];
  final List<LttbProjector> _lttb = <LttbProjector>[];
  Float32List _segments = Float32List(0);

  // The x range a follow behaviour shows while the controller's is null.
  (double, double)? _followRange;

  // Whether the tick labels' style changed since the last layout, so their
  // painters can't be reused.
  bool _labelStyleChanged = false;

  /// The plot area, inside the tick labels, in local coordinates.
  Rect get plotRect => _plot;

  /// The resolved range of the x-axis, in data values (milliseconds since
  /// the epoch on a time axis, category indices on a category axis).
  (double, double) get xRange => (_x.start, _x.end);

  /// The resolved range of the y-axis.
  (double, double) get yRange => (_y.start, _y.end);

  /// The x-axis tick values.
  List<double> get xTicks => _x.ticks;

  /// The y-axis tick values.
  List<double> get yTicks => _y.ticks;

  /// The x-axis tick labels shown, after thinning.
  List<String> get xLabelTexts => _texts(_xShown);

  /// The y-axis tick labels shown, after thinning.
  List<String> get yLabelTexts => _texts(_yShown);

  static List<String> _texts(List<_Label> labels) => <String>[
    for (final _Label l in labels) l.painter.plainText,
  ];

  /// The x position in local coordinates of [value].
  double mapX(double value) => _plot.left + _x.fraction(value) * _plot.width;

  /// The y position in local coordinates of [value].
  double mapY(double value) => _plot.bottom - _y.fraction(value) * _plot.height;

  Size _sizeFor(BoxConstraints constraints) => constraints.constrain(
    Size(
      constraints.hasBoundedWidth ? constraints.maxWidth : defaultSize.width,
      constraints.hasBoundedHeight ? constraints.maxHeight : defaultSize.height,
    ),
  );

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _sizeFor(constraints);

  @override
  void performLayout() {
    size = _sizeFor(constraints);
    assert(_debugCheckSorted());
    assert(_debugCheckXAxis());

    final (AxisData xData, AxisData yData) = _collectData();
    final (double, double)? follow = _followWindow(xData);
    _followRange = follow;
    // Zooming and panning reach every point held, and the follow window.
    final AxisData xSpan = follow == null
        ? xData
        : AxisData(
            min: math.min(xData.min!, follow.$1),
            max: math.max(xData.max!, follow.$2),
            positiveMin: xData.positiveMin,
          );
    _xFull = resolveAxis(_xAxis, xSpan);
    // Reading the points in view needs x to run upwards. It doesn't when all
    // of the data lies beyond the one end the axis was given.
    if (_xFull.start > _xFull.end) {
      _xFull = resolveAxis(_xAxis, xSpan, window: (_xFull.end, _xFull.start));
    }
    _yFull = resolveAxis(_yAxis, yData);
    final (double, double)? xWindow = _validWindow(
      _xAxis,
      _upwards(_controller.xRange) ?? follow,
    );
    final (double, double)? yWindow = _validWindow(_yAxis, _controller.yRange);
    _x = xWindow == null ? _xFull : resolveAxis(_xAxis, xData, window: xWindow);
    // A y-axis that fits the visible points does so once x shows part of
    // the data; a range on the controller wins.
    _y = yWindow != null
        ? resolveAxis(_yAxis, yData, window: yWindow)
        : xWindow != null && _yAxis.fitVisible && _needsData(_yAxis)
        ? resolveAxis(_yAxis, _visibleY(yData))
        : _yFull;
    markNeedsSemanticsUpdate();

    _xTitle = _makeTitle(_xAxis, _xTitle);
    _yTitle = _makeTitle(_yAxis, _yTitle);
    final Map<String, TextPainter> spare = _spareLabels();
    // An x label wider than the chart ends in an ellipsis.
    _xLabels = _makeLabels(_x, spare, maxWidth: size.width);
    _yLabels = _makeLabels(_y, spare);
    for (final TextPainter painter in spare.values) {
      painter.dispose();
    }

    final double gap = _theme.labelGap;
    final double yLabelWidth = _yLabels.fold(
      0,
      (double w, _Label l) => math.max(w, l.painter.width),
    );
    final double xLabelHeight = _xLabels.fold(
      0,
      (double h, _Label l) => math.max(h, l.painter.height),
    );
    // Labels centred on the first and last ticks reach past the plot's
    // corners, so leave room for half of them.
    final double left =
        _titleRoom(_yTitle) + (_yLabels.isEmpty ? 0 : yLabelWidth + gap);
    final double top = _yLabels.isEmpty ? 0 : _yLabels.last.painter.height / 2;
    final double right = _xLabels.isEmpty ? 0 : _xLabels.last.painter.width / 2;
    final double bottom =
        _titleRoom(_xTitle) + (_xLabels.isEmpty ? 0 : xLabelHeight + gap);
    _plot = Rect.fromLTRB(
      left,
      top,
      math.max(left, size.width - right),
      math.max(top, size.height - bottom),
    );

    _xShown = _thin(_xLabels, horizontal: true);
    if (_xAxis is LvCategoryAxis) _shortenNames();
    _xTitle?.layout(maxWidth: _plot.width);
    _yTitle?.layout(maxWidth: _plot.height);
    _yShown = _thin(_yLabels, horizontal: false);
    _scheduleHitRefresh();
  }

  /// The span of the data along each axis, including bar and area baselines
  /// and room for the first and last bars. Reads the data only for an axis
  /// that takes its range from it (or follows it), and then once per data
  /// object and revision.
  (AxisData, AxisData) _collectData() {
    final bool needX = _needsData(_xAxis) || _followBehavior != null;
    final bool needY = _needsData(_yAxis);
    final bool logX = _xAxis is LvLogAxis;
    final bool logY = _yAxis is LvLogAxis;
    final bool padBars = _xAxis is LvNumericAxis || _xAxis is LvDateTimeAxis;

    // The facts of the data still shown carry over; the rest are dropped.
    final Map<LvXYData, _Facts> kept = Map<LvXYData, _Facts>.identity();
    double? minX, maxX, minY, maxY, posX, posY;
    for (int i = 0; i < _series.length; i++) {
      final LvCartesianSeries s = _series[i];
      final LvXYData data = s.data;
      final _Facts facts = kept[data] = _factsOf(data);
      // A hidden series keeps its facts but leaves the axes' ranges.
      if (_controller.isSeriesHidden(i) || (!needX && !needY)) continue;

      final LvXYBounds? b = (facts.bounds ??= (finiteBounds(data),)).$1;
      if (b == null) continue;
      // Without a single y, the series still counts towards the x-axis.
      final bool hasY = b.minY <= b.maxY;
      double x0 = b.minX, x1 = b.maxX, y0 = b.minY, y1 = b.maxY;
      final double? baseline = switch (s) {
        LvAreaSeries(:final double baseline) => baseline,
        LvBarSeries(:final double baseline) => baseline,
        _ => null,
      };
      if (baseline != null && (!logY || baseline > 0)) {
        y0 = math.min(y0, baseline);
        y1 = math.max(y1, baseline);
        if (logY) posY = math.min(posY ?? baseline, baseline);
      }
      if (s is LvBarSeries && padBars) {
        final double gap = _gapOf(data, facts) ?? 1;
        x0 -= gap / 2;
        x1 += gap / 2;
      }
      minX = math.min(minX ?? x0, x0);
      maxX = math.max(maxX ?? x1, x1);
      if (y0 <= y1) {
        minY = math.min(minY ?? y0, y0);
        maxY = math.max(maxY ?? y1, y1);
      }
      if (logX && needX) {
        final double? p = (facts.positiveX ??= (
          smallestPositive(data, x: true),
        )).$1;
        if (p != null) posX = math.min(posX ?? p, p);
      }
      if (logY && needY && hasY) {
        // When every y is above zero, the smallest is the bounds' least.
        final double? p = b.minY > 0
            ? b.minY
            : (facts.positiveY ??= (
                data is LvXYRingBuffer
                    ? (facts.running.positiveY ??= RunningSmallest(
                        SmallestOf.positiveY,
                      )).valueIn(data)
                    : smallestPositive(data, x: false),
              )).$1;
        if (p != null) posY = math.min(posY ?? p, p);
      }
    }
    _facts = kept;
    return (
      AxisData(min: minX, max: maxX, positiveMin: posX),
      AxisData(min: minY, max: maxY, positiveMin: posY),
    );
  }

  /// The y span of the shown series' points between the x-axis ends, and
  /// the point just past each end, with bar and area baselines, for a
  /// y-axis that fits the visible points. Sorted data is searched; large
  /// [LvXYColumns] are read through their block summary. Returns [full]
  /// when any shown series holds data in any order, or no point is in view.
  AxisData _visibleY(AxisData full) {
    final bool logY = _yAxis is LvLogAxis;
    final double lo = math.min(_x.start, _x.end);
    final double hi = math.max(_x.start, _x.end);
    double? minY, maxY, posY;
    for (int i = 0; i < _series.length; i++) {
      if (_controller.isSeriesHidden(i)) continue;
      final LvCartesianSeries s = _series[i];
      final LvXYData data = s.data;
      final int n = data.length;
      if (n == 0) continue;
      if (!data.sortedByX) return full;
      final int start = math.max(0, data.lowerBoundX(lo) - 1);
      final int end = math.min(n, data.lowerBoundX(hi) + 1);
      if (start >= end) continue;
      double low = double.infinity;
      double high = double.negativeInfinity;
      if (data is LvXYColumns && end - start >= 2 * MinMaxSummary.block2) {
        final _Facts facts = _factsOf(data);
        (low, high) = (facts.summary ??= MinMaxSummary(
          data.x,
          data.y,
        )).yRange(data.y, start, end);
      } else {
        for (int j = start; j < end; j++) {
          final double y = data.yAt(j);
          if (y < low) low = y;
          if (y > high) high = y;
        }
      }
      if (low <= high && !(low.isFinite && high.isFinite)) {
        (low, high) = finiteYRange(data, start, end);
      }
      if (!(low <= high)) continue;
      double? positive = low > 0 ? low : null;
      if (logY && positive == null && high > 0) {
        // Some values in view are at or below zero, which a log axis skips:
        // find the smallest positive one.
        for (int j = start; j < end; j++) {
          final double y = data.yAt(j);
          if (y > 0 && (positive == null || y < positive)) positive = y;
        }
      }
      final double? baseline = switch (s) {
        LvAreaSeries(:final double baseline) => baseline,
        LvBarSeries(:final double baseline) => baseline,
        _ => null,
      };
      if (baseline != null && (!logY || baseline > 0)) {
        low = math.min(low, baseline);
        high = math.max(high, baseline);
        if (logY) positive = math.min(positive ?? baseline, baseline);
      }
      minY = math.min(minY ?? low, low);
      maxY = math.max(maxY ?? high, high);
      if (positive != null) posY = math.min(posY ?? positive, positive);
    }
    if (minY == null || maxY == null) return full;
    return AxisData(
      min: minY,
      max: maxY,
      positiveMin: posY ?? full.positiveMin,
    );
  }

  /// The x range that shows the last span of [x], or null when not
  /// following. Until the data covers a span, it starts at the data.
  (double, double)? _followWindow(AxisData x) {
    final LvFollowBehavior? follow = _followBehavior;
    final double? min = x.min;
    final double? max = x.max;
    if (follow == null || min == null || max == null) return null;
    final double end = math.max(max, min + follow.span);
    return (end - follow.span, end);
  }

  // A log axis can't show a range that reaches zero; it ignores one.
  static (double, double)? _validWindow(
    LvAxis axis,
    (double, double)? window,
  ) => window != null && axis is LvLogAxis && !(window.$1 > 0 && window.$2 > 0)
      ? null
      : window;

  /// [range] from its smaller end to its larger one.
  static (double, double)? _upwards((double, double)? range) =>
      range != null && range.$1 > range.$2 ? (range.$2, range.$1) : range;

  static bool _needsData(LvAxis axis) => switch (axis) {
    LvNumericAxis(:final double? min, :final double? max) ||
    LvLogAxis(
      :final double? min,
      :final double? max,
    ) => min == null || max == null,
    LvDateTimeAxis(:final DateTime? min, :final DateTime? max) =>
      min == null || max == null,
    LvCategoryAxis(:final List<String> labels) => labels.isEmpty,
  };

  /// The smallest x gap of [data] as the window reads it (see [_view]):
  /// its own on a linear x-axis, and between the log10 of its x values on a
  /// log one.
  double? _viewGap(LvXYData data) {
    final _Facts facts = _factsOf(data);
    if (!_x.log) return _gapOf(data, facts);
    if (data is LvXYRingBuffer) {
      return (facts.logGap ??= (
        (facts.running.logGap ??= RunningSmallest(
          SmallestOf.logXGap,
        )).valueIn(data),
      )).$1;
    }
    final LvXYData view = _view(data);
    final _LogView log = facts.view!;
    return (log.gap ??= (smallestGap(view),)).$1;
  }

  /// The data as the window reads it: itself on linear axes, and through a
  /// cached log view when an axis is logarithmic.
  LvXYData _view(LvXYData data) {
    if (!_x.log && !_y.log) return data;
    final _Facts facts = _factsOf(data);
    final _LogView? cached = facts.view;
    if (cached != null && cached.logX == _x.log && cached.logY == _y.log) {
      return cached.data;
    }
    final bool logX = _x.log;
    final bool logY = _y.log;
    // Sorted data skips its points at or below zero, which come first.
    final int skip = logX && data.sortedByX
        ? data.lowerBoundX(double.minPositive)
        : 0;
    final LvXYData view = LvXYIndexed(
      length: data.length - skip,
      x: logX
          ? (int i) => log10(data.xAt(i + skip))
          : (int i) => data.xAt(i + skip),
      y: logY
          ? (int i) => _logY(data.yAt(i + skip))
          : (int i) => data.yAt(i + skip),
      sortedByX: data.sortedByX,
    );
    facts.view = _LogView(logX, logY, view);
    return view;
  }

  // A log y-axis has no place for values at or below zero, which are drawn
  // below it (see [_placeBelow]). A missing value stays missing.
  static double _logY(double y) => y.isFinite ? log10(y) : double.nan;

  bool _debugCheckSorted() {
    for (final LvCartesianSeries s in _series) {
      if (s is! LvScatterSeries && s is! LvCustomSeries && !s.data.sortedByX) {
        throw FlutterError(
          '${s.runtimeType} needs data sorted by x.\n'
          'Its data was created with sortedByX: false. Sort the data, or '
          'draw it with LvScatterSeries or LvCustomSeries, which take points '
          'in any order.',
        );
      }
    }
    return true;
  }

  bool _debugCheckXAxis() {
    final (Object?, Object?, bool) ends = switch (_xAxis) {
      LvNumericAxis(:final double? min, :final double? max) ||
      LvLogAxis(
        :final double? min,
        :final double? max,
      ) => (min, max, min != null && max != null && min > max),
      LvDateTimeAxis(:final DateTime? min, :final DateTime? max) => (
        min,
        max,
        min != null && max != null && min.isAfter(max),
      ),
      LvCategoryAxis() => (null, null, false),
    };
    if (ends.$3) {
      throw FlutterError(
        'The x-axis has a min above its max.\n'
        'It runs from ${ends.$1} to ${ends.$2}. An x-axis runs from its '
        'smaller value to its larger one, so swap them. Only a y-axis can '
        'run the other way.',
      );
    }
    return true;
  }

  /// The last layout's label painters by text, for [_makeLabels] to reuse:
  /// a live or panning chart moves its ticks every frame, but mostly keeps
  /// their texts. Painters that can't be reused are disposed of.
  Map<String, TextPainter> _spareLabels() {
    final Map<String, TextPainter> spare = <String, TextPainter>{};
    for (final _Label l in <_Label>[..._xLabels, ..._yLabels]) {
      final String text = l.painter.plainText;
      if (_labelStyleChanged || spare.containsKey(text)) {
        l.painter.dispose();
      } else {
        spare[text] = l.painter;
      }
    }
    _labelStyleChanged = false;
    _xLabels = const <_Label>[];
    _yLabels = const <_Label>[];
    return spare;
  }

  /// Lays out [axis]'s labels, taking painters from [spare] where the text
  /// matches.
  List<_Label> _makeLabels(
    AxisLayout axis,
    Map<String, TextPainter> spare, {
    double maxWidth = double.infinity,
  }) {
    final List<int> labelled = <int>[
      for (int i = 0; i < axis.ticks.length; i++)
        if (axis.labels[i] != null) i,
    ];
    final int stride = (labelled.length / maxLabels).ceil();
    return <_Label>[
      for (int j = 0; j < labelled.length; j += math.max(1, stride))
        _Label(
          labelled[j],
          _labelPainter(axis.labels[labelled[j]]!, spare)
            ..layout(maxWidth: maxWidth),
        ),
    ];
  }

  TextPainter _labelPainter(String text, Map<String, TextPainter> spare) =>
      spare.remove(text) ??
      TextPainter(
        text: TextSpan(text: text, style: _theme.labelStyle),
        textDirection: _textDirection,
        textScaler: _textScaler,
        maxLines: 1,
        ellipsis: '\u2026',
        // So that a shortened label is centred as it looks.
        textWidthBasis: TextWidthBasis.longestLine,
      );

  /// The painter of [axis]'s title, [old] where it still serves.
  TextPainter? _makeTitle(LvAxis axis, TextPainter? old) {
    final String title = axis.title ?? '';
    if (!_labelStyleChanged && old?.plainText == title) return old;
    old?.dispose();
    if (title.isEmpty) return null;
    return _labelPainter(title, <String, TextPainter>{})..layout();
  }

  double _titleRoom(TextPainter? title) =>
      title == null ? 0 : title.height + _theme.labelGap;

  /// Where names on a category axis overlap, shows more of them, shortened
  /// with an ellipsis, if there is room for about eight letters of each.
  void _shortenNames() {
    if (_xShown.length == _xLabels.length) return;
    // Each name keeps to its own band, so none reaches past the plot.
    final Rect wide = Rect.fromLTRB(
      _plot.left,
      _plot.top,
      math.max(_plot.left, size.width),
      _plot.bottom,
    );
    final double band =
        (_x.fraction(_x.ticks[_xLabels[1].tick]) -
                _x.fraction(_x.ticks[_xLabels[0].tick]))
            .abs() *
        wide.width;
    final double gap = _theme.labelGap;
    final double least = 4 * _xLabels.first.painter.height + gap;
    if (!(band > 0)) return;
    final int every = (least / band).ceil();
    if ((_xLabels.length / every).ceil() <= _xShown.length) return;
    _plot = wide;
    _xShown = <_Label>[
      for (int i = 0; i < _xLabels.length; i += every) _xLabels[i],
    ];
    final double width = every * band - gap;
    for (final _Label l in _xShown) {
      // A band partly out of view has room for less.
      final double centre = mapX(_x.ticks[l.tick]);
      final double side = math.min(centre, size.width - centre);
      l.painter.layout(maxWidth: math.min(width, side + width / 2));
    }
  }

  /// Every k-th label, for the smallest k at which none overlap.
  List<_Label> _thin(List<_Label> labels, {required bool horizontal}) {
    if (labels.length < 2) return labels;
    final double gap = _theme.labelGap;
    double start(_Label l) => horizontal ? _xLabelLeft(l) : _yLabelTop(l);
    double end(_Label l) =>
        start(l) + (horizontal ? l.painter.width : l.painter.height);
    for (int k = 1; k < labels.length; k++) {
      bool fits = true;
      for (int j = k; j < labels.length && fits; j += k) {
        final _Label a = labels[j - k];
        final _Label b = labels[j];
        // An axis can run either way, so b may be on either side of a.
        fits = math.max(start(b) - end(a), start(a) - end(b)) >= gap - 1e-6;
      }
      if (fits) {
        return <_Label>[for (int j = 0; j < labels.length; j += k) labels[j]];
      }
    }
    return <_Label>[labels.first];
  }

  /// The left edge of an x label: centred on its tick, but moved in where it
  /// would reach outside the chart. The plot keeps its place, so it doesn't
  /// shift as labels come and go while panning.
  double _xLabelLeft(_Label l) => _inside(
    mapX(_x.ticks[l.tick]) - l.painter.width / 2,
    size.width - l.painter.width,
  );

  /// The top edge of a y label, as [_xLabelLeft].
  double _yLabelTop(_Label l) => _inside(
    mapY(_y.ticks[l.tick]) - l.painter.height / 2,
    size.height - l.painter.height,
  );

  static double _inside(double start, double last) =>
      math.max(0, math.min(start, last));

  void _disposeLabels() {
    _xTitle?.dispose();
    _yTitle?.dispose();
    for (final _Label l in _xLabels) {
      l.painter.dispose();
    }
    for (final _Label l in _yLabels) {
      l.painter.dispose();
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final Canvas canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    _paintGrid(canvas);
    _paintLabels(canvas);
    _paintSeries(canvas);
    canvas.restore();
  }

  void _paintGrid(Canvas canvas) {
    final Paint grid = Paint()
      ..color = _theme.gridLineColor
      ..strokeWidth = 1;
    if (_yAxis.showGridLines) {
      for (final double t in _y.ticks) {
        final double y = mapY(t);
        canvas.drawLine(Offset(_plot.left, y), Offset(_plot.right, y), grid);
      }
    }
    if (_xAxis.showGridLines) {
      for (final double t in _x.ticks) {
        final double x = mapX(t);
        canvas.drawLine(Offset(x, _plot.top), Offset(x, _plot.bottom), grid);
      }
    }
    final Paint axis = Paint()
      ..color = _theme.axisLineColor
      ..strokeWidth = 1;
    if (_xAxis.showAxisLine) {
      canvas.drawLine(_plot.bottomLeft, _plot.bottomRight, axis);
    }
    if (_yAxis.showAxisLine) {
      canvas.drawLine(_plot.topLeft, _plot.bottomLeft, axis);
    }
  }

  void _paintLabels(Canvas canvas) {
    final double gap = _theme.labelGap;
    for (final _Label l in _xShown) {
      final TextPainter p = l.painter;
      p.paint(canvas, Offset(_xLabelLeft(l), _plot.bottom + gap));
    }
    for (final _Label l in _yShown) {
      final TextPainter p = l.painter;
      p.paint(canvas, Offset(_plot.left - gap - p.width, _yLabelTop(l)));
    }
    if (_plot.isEmpty) return;
    if (_xTitle case final TextPainter p) {
      p.paint(
        canvas,
        Offset(_plot.center.dx - p.width / 2, size.height - p.height),
      );
    }
    if (_yTitle case final TextPainter p) {
      canvas
        ..save()
        ..translate(0, _plot.center.dy + p.width / 2)
        ..rotate(-math.pi / 2);
      p.paint(canvas, Offset.zero);
      canvas.restore();
    }
  }

  void _paintSeries(Canvas canvas) {
    if (_plot.width <= 0 || _plot.height <= 0) return;
    final LvXYWindow window = LvXYWindow(
      xStart: _x.from,
      xEnd: _x.to,
      yStart: _y.from,
      yEnd: _y.to,
      left: _plot.left,
      top: _plot.top,
      width: _plot.width,
      height: _plot.height,
    );
    canvas.save();
    canvas.clipRect(_plot);
    while (_buffers.length < _series.length) {
      _buffers.add(Float32List(0));
      _scatter.add(ScatterProjector());
      _lttb.add(LttbProjector());
    }
    for (int i = 0; i < _series.length; i++) {
      if (_controller.isSeriesHidden(i)) continue;
      final LvCartesianSeries s = _series[i];
      final Color color = s.color ?? _theme.seriesColor(i);
      final LvSeriesRenderer? renderer = s.renderer;
      if (renderer == null) {
        _paintBuiltIn(canvas, i, s, color, window);
        continue;
      }
      canvas.save();
      assert(_debugKeepSaveCount(canvas));
      renderer.paint(canvas, LvSeriesPaintContext._(this, i, s, color, window));
      assert(_debugCheckSaveCount(canvas, renderer));
      canvas.restore();
    }
    canvas.restore();
  }

  // The canvas's save count before a renderer paints, in debug builds.
  int _debugSaveCount = 0;

  bool _debugKeepSaveCount(Canvas canvas) {
    _debugSaveCount = canvas.getSaveCount();
    return true;
  }

  bool _debugCheckSaveCount(Canvas canvas, LvSeriesRenderer renderer) {
    final int change = canvas.getSaveCount() - _debugSaveCount;
    if (change == 0) return true;
    final (String more, String fewer) = change > 0
        ? ('save', 'restore')
        : ('restore', 'save');
    final int times = change.abs();
    throw FlutterError.fromParts(<DiagnosticsNode>[
      ErrorSummary(
        'The series renderer $renderer called canvas.$more() $times more '
        'time${times == 1 ? '' : 's'} than canvas.$fewer().',
      ),
      ErrorHint(
        'Pair each save() or saveLayer() in LvSeriesRenderer.paint with a '
        'restore() in the same call.',
      ),
    ]);
  }

  /// Paints series [i], [s], as its type draws it: one decimated path, or
  /// one batch of points, onto the plot in [window].
  void _paintBuiltIn(
    Canvas canvas,
    int i,
    LvCartesianSeries s,
    Color color,
    LvXYWindow window,
  ) {
    if (s is LvCustomSeries) return;
    final LvXYData data = _view(s.data);
    if (s is LvScatterSeries) {
      canvas.drawRawPoints(
        PointMode.points,
        _scatter[i].project(data, window, s.size / 2),
        Paint()
          ..color = color
          ..strokeWidth = s.size
          ..strokeCap = s.shape == LvMarkerShape.circle
              ? StrokeCap.round
              : StrokeCap.square,
      );
      return;
    }
    if (_buffers[i].length < window.capacity) {
      _buffers[i] = Float32List(window.capacity);
    }
    final Float32List points = _buffers[i];
    final int n = _usesLttb(s)
        ? _lttb[i].project(data, window, points)
        : _projectMinMax(data, window, points);
    if (n == 0) return;
    if (_y.log) _placeBelow(points, n);
    switch (s) {
      case LvLineSeries():
        final double width = s.width ?? _theme.lineWidth;
        canvas.drawPath(linePath(points, n), _stroke(color, width));
        _paintLone(canvas, points, n, color, width);
      case LvStepLineSeries():
        final double width = s.width ?? _theme.lineWidth;
        canvas.drawPath(stepPath(points, n, s.mode), _stroke(color, width));
        _paintLone(canvas, points, n, color, width);
      case LvAreaSeries():
        canvas.drawPath(
          areaPath(points, n, _baseY(s.baseline)),
          Paint()..color = s.fillColor ?? color.withValues(alpha: color.a / 4),
        );
        final double lineWidth = s.lineWidth ?? _theme.lineWidth;
        if (lineWidth > 0) {
          canvas.drawPath(linePath(points, n), _stroke(color, lineWidth));
          _paintLone(canvas, points, n, color, lineWidth);
        }
      case LvBarSeries():
        final double halfWidth = _barHalfWidth(s);
        if (_segments.length < 4 * n) _segments = Float32List(4 * n);
        final int bars = barSegments(points, n, _baseY(s.baseline), _segments);
        canvas.drawRawPoints(
          PointMode.lines,
          Float32List.sublistView(_segments, 0, 4 * bars),
          Paint()
            ..color = color
            ..strokeWidth = 2 * halfWidth
            ..strokeCap = StrokeCap.butt,
        );
      case LvScatterSeries() || LvCustomSeries():
    }
  }

  /// Draws a dot, twice the line's width across, at each point that a line
  /// has nothing to join to.
  static void _paintLone(
    Canvas canvas,
    Float32List points,
    int n,
    Color color,
    double width,
  ) {
    final Float32List? lone = lonePoints(points, n);
    if (lone == null) return;
    canvas.drawRawPoints(
      PointMode.points,
      lone,
      Paint()
        ..color = color
        ..strokeWidth = 2 * width
        ..strokeCap = StrokeCap.round,
    );
  }

  // Each renderer's projected points, apart from the built-in buffers so
  // that a renderer's paintDefault leaves them alone. Made only for series
  // whose renderer projects.
  final List<Float32List> _rendererPoints = <Float32List>[];
  final List<LttbProjector?> _rendererLttb = <LttbProjector?>[];

  /// Series [i]'s visible points of [raw] in [window], projected and
  /// reduced as a line series does, for its renderer.
  Float32List _projectFor(
    int i,
    LvXYData raw,
    LvXYWindow window,
    LvDownsampling downsampling,
  ) {
    while (_rendererPoints.length <= i) {
      _rendererPoints.add(Float32List(0));
      _rendererLttb.add(null);
    }
    if (_rendererPoints[i].length < window.capacity) {
      _rendererPoints[i] = Float32List(window.capacity);
    }
    final Float32List points = _rendererPoints[i];
    final LvXYData data = _view(raw);
    final int n = switch (downsampling) {
      LvDownsampling.minMax => _projectMinMax(data, window, points),
      LvDownsampling.lttb => (_rendererLttb[i] ??= LttbProjector()).project(
        data,
        window,
        points,
      ),
    };
    if (_y.log) _placeBelow(points, n);
    return Float32List.sublistView(points, 0, 2 * n);
  }

  /// Writes [data]'s points in [window] to [out] as [LvXYData.project] does.
  /// Large sorted [LvXYColumns] are read through a block summary of their y
  /// values, made once per data object and revision, so each pixel column
  /// reads about one entry per block rather than every point. Live data (an
  /// [LvXYRingBuffer]) changes every frame and is read point by point.
  int _projectMinMax(LvXYData data, LvXYWindow window, Float32List out) {
    if (data is LvXYColumns &&
        data.sortedByX &&
        data.length >= 2 * MinMaxSummary.block1 * window.width) {
      final _Facts facts = _factsOf(data);
      return projectMinMax(
        data,
        facts.summary ??= MinMaxSummary(data.x, data.y),
        window,
        out,
      );
    }
    return data.project(window, out);
  }

  // On a log y-axis, values at or below zero project to infinity. They are
  // drawn a plot's height below it instead, so a line through one drops
  // straight out of the bottom. A missing value stays NaN.
  void _placeBelow(Float32List points, int n) {
    final double below = _plot.bottom + _plot.height;
    final double above = _plot.top - _plot.height;
    for (int j = 1; j < 2 * n; j += 2) {
      final double y = points[j];
      if (y == double.infinity) {
        points[j] = below;
      } else if (y == double.negativeInfinity) {
        points[j] = above;
      }
    }
  }

  static bool _usesLttb(LvCartesianSeries s) => switch (s) {
    LvLineSeries(downsampling: LvDownsampling.lttb) ||
    LvAreaSeries(downsampling: LvDownsampling.lttb) => true,
    _ => false,
  };

  // Half a bar's width in pixels: [widthFactor] of the smallest gap between
  // x values as the window reads them, at least half a pixel.
  double _barHalfWidth(LvBarSeries s) {
    final double perUnit = _plot.width / (_x.to - _x.from);
    return math.max(0.5, (_viewGap(s.data) ?? 1) * perUnit * s.widthFactor / 2);
  }

  // A baseline far outside the plot is drawn just past its edge: the clip
  // hides the rest, and huge coordinates stay out of the path.
  double _baseY(double baseline) =>
      mapY(baseline).clamp(_plot.top - 1, _plot.bottom + 1);

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  // Gestures. A pan along one axis goes to a drag recognizer for that axis.
  // Pinches, trackpad gestures and pans along both axes go to a scale
  // recognizer, which pans by the movement of the fingers' focal point.
  DragGestureRecognizer? _drag;
  ScaleGestureRecognizer? _scale;
  TapGestureRecognizer? _tap;
  LongPressGestureRecognizer? _longPress;
  double _lastScale = 1;
  Offset _lastFocal = Offset.zero;

  void _updateRecognizers() {
    _drag?.dispose();
    _scale?.dispose();
    _tap?.dispose();
    _longPress?.dispose();
    _drag = null;
    _scale = null;
    _tap = null;
    _longPress = null;
    // Touch shows tooltips with a tap and the trackball with a long press;
    // a mouse shows them by hovering.
    const Set<PointerDeviceKind> touch = <PointerDeviceKind>{
      PointerDeviceKind.touch,
      PointerDeviceKind.stylus,
      PointerDeviceKind.invertedStylus,
    };
    if (_tooltipBehavior != null) {
      _tap = TapGestureRecognizer(debugOwner: this, supportedDevices: touch)
        ..onTapUp = (TapUpDetails d) {
          _showTooltip(d.localPosition);
        }
        ..gestureSettings = _gestureSettings;
    }
    if (_trackballBehavior != null) {
      _longPress =
          LongPressGestureRecognizer(debugOwner: this, supportedDevices: touch)
            ..onLongPressStart = (LongPressStartDetails d) {
              _showTrackball(d.localPosition);
            }
            ..onLongPressMoveUpdate = (LongPressMoveUpdateDetails d) {
              _showTrackball(d.localPosition);
            }
            ..onLongPressEnd = (LongPressEndDetails d) {
              _hideTrackball();
            }
            ..onLongPressCancel = _hideTrackball
            ..gestureSettings = _gestureSettings;
    }
    final LvPanBehavior? pan = _panBehavior;
    // A drag along one axis only, so a drag along the other still reaches a
    // scrolling parent. The scale recognizer pans both axes itself.
    if (pan != null && pan.axes != LvAxes.both) {
      _drag =
          (pan.axes == LvAxes.x
                ? HorizontalDragGestureRecognizer(debugOwner: this)
                : VerticalDragGestureRecognizer(debugOwner: this))
            ..dragStartBehavior = DragStartBehavior.down
            ..onUpdate = (DragUpdateDetails d) {
              _change(shift: d.delta);
            }
            ..gestureSettings = _gestureSettings;
    }
    if ((_zoomBehavior?.pinch ?? false) || pan != null) {
      _scale = ScaleGestureRecognizer(debugOwner: this)
        ..dragStartBehavior = DragStartBehavior.down
        ..onStart = (ScaleStartDetails d) {
          _lastScale = 1;
          _lastFocal = d.localFocalPoint;
        }
        ..onUpdate = _onScaleUpdate
        ..gestureSettings = _gestureSettings;
    }
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    final double scale = d.scale / _lastScale;
    final Offset shift = d.localFocalPoint - _lastFocal;
    _lastScale = d.scale;
    _lastFocal = d.localFocalPoint;
    final bool pinch = _zoomBehavior?.pinch ?? false;
    _change(focal: d.localFocalPoint, zoom: pinch ? scale : 1, shift: shift);
  }

  @override
  bool hitTestSelf(Offset position) =>
      _zoomBehavior != null ||
      _panBehavior != null ||
      _trackballBehavior != null ||
      _tooltipBehavior != null;

  @override
  void handleEvent(PointerEvent event, covariant BoxHitTestEntry entry) {
    if (event is PointerDownEvent) {
      _drag?.addPointer(event);
      _scale?.addPointer(event);
      _tap?.addPointer(event);
      _longPress?.addPointer(event);
    } else if (event is PointerHoverEvent) {
      if (_trackballBehavior != null) {
        _showTrackball(event.localPosition);
      } else if (_tooltipBehavior != null) {
        _showTooltip(event.localPosition);
      }
    } else if (event is PointerPanZoomStartEvent) {
      _scale?.addPointerPanZoom(event);
    } else if (event is PointerScrollEvent) {
      final bool zoom = _zoomBehavior?.mouseWheel ?? false;
      final bool pan =
          (_panBehavior?.axes.hasX ?? false) && event.scrollDelta.dx != 0;
      if (zoom || pan) {
        GestureBinding.instance.pointerSignalResolver.register(
          event,
          (PointerSignalEvent e) => _onWheel(e as PointerScrollEvent, zoom),
        );
      }
    }
  }

  // The wheel zooms around the pointer, twofold for every 200 logical pixels
  // it scrolls; a sideways wheel pans.
  void _onWheel(PointerScrollEvent event, bool zoom) {
    _change(
      focal: globalToLocal(event.position),
      zoom: zoom ? math.pow(2, -event.scrollDelta.dy / 200).toDouble() : 1,
      shift: Offset(-event.scrollDelta.dx, 0),
    );
  }

  /// Zooms by [zoom] around [focal] (local coordinates; the plot's centre
  /// when null) and moves the content by [shift] pixels, on the axes the
  /// behaviours allow, keeping inside the axes' own ranges.
  void _change({Offset? focal, double zoom = 1, Offset shift = Offset.zero}) {
    final _Ranges? ranges = _after(focal: focal, zoom: zoom, shift: shift);
    if (ranges != null) _controller.setRanges(x: ranges.$1, y: ranges.$2);
  }

  /// Zooms by [factor] around the plot's centre, on the axes the zoom
  /// behaviour allows: a factor above 1 zooms in. Returns whether the
  /// visible ranges changed.
  ///
  /// This is how the chart's + and - keys zoom, and it moves the view as a
  /// pinch would: within the axes' own ranges and up to
  /// [LvZoomBehavior.maxZoom], stopping [LvFollowBehavior] on x.
  bool zoomBy(double factor) =>
      _zoomBehavior != null && _changeIfAny(zoom: factor);

  /// Moves the view by [delta] logical pixels, on the axes the pan behaviour
  /// allows, and returns whether the visible ranges changed. A positive
  /// `dx` shows larger x values and a positive `dy` larger y values,
  /// whatever the text direction: the plot is never mirrored.
  ///
  /// This is how the chart's arrow keys pan, within the axes' own ranges as
  /// a drag would. It stops [LvFollowBehavior] on x, and follows again when
  /// it reaches the newest points.
  bool panBy(Offset delta) =>
      _panBehavior != null && _changeIfAny(shift: Offset(-delta.dx, delta.dy));

  bool _changeIfAny({double zoom = 1, Offset shift = Offset.zero}) {
    final _Ranges? ranges = _after(zoom: zoom, shift: shift);
    if (ranges == null ||
        (ranges.$1 == _controller.xRange && ranges.$2 == _controller.yRange)) {
      return false;
    }
    _controller.setRanges(x: ranges.$1, y: ranges.$2);
    return true;
  }

  /// The ranges that [_change] would set, or null when it changes nothing.
  _Ranges? _after({
    Offset? focal,
    double zoom = 1,
    Offset shift = Offset.zero,
  }) {
    if (_plot.width <= 0 || _plot.height <= 0) return null;
    final LvZoomBehavior? zoomBehavior = _zoomBehavior;
    final LvPanBehavior? pan = _panBehavior;
    final double maxZoom = zoomBehavior?.maxZoom ?? double.infinity;
    final double zx = zoomBehavior != null && zoomBehavior.axes.hasX ? zoom : 1;
    final double zy = zoomBehavior != null && zoomBehavior.axes.hasY ? zoom : 1;
    final double dx = pan != null && pan.axes.hasX ? shift.dx : 0;
    final double dy = pan != null && pan.axes.hasY ? shift.dy : 0;
    if (zx == 1 && zy == 1 && dx == 0 && dy == 0) return null;
    final Offset at = focal ?? _plot.center;
    // Start from the controller's ranges rather than the last layout's:
    // several pointer events can arrive between two frames. While following,
    // x starts from the follow window, and a gesture on x stops following,
    // unless it pans the view back to the newest points.
    final (double, double)? xSet = _validWindow(
      _xAxis,
      _upwards(_controller.xRange),
    );
    final (double, double)? xWindow =
        xSet ?? _validWindow(_xAxis, _followRange);
    final (double, double)? yWindow = _validWindow(_yAxis, _controller.yRange);
    final (double, double)? x = zx == 1 && dx == 0
        ? xSet
        : _moved(
            _xFull,
            xWindow,
            scale: zx,
            focus: ((at.dx - _plot.left) / _plot.width).clamp(0.0, 1.0),
            shift: -dx / _plot.width,
            maxZoom: maxZoom,
            keepFull: _followBehavior != null,
          );
    return (
      // Only a pan towards newer points follows again: a zoom that ends at
      // the newest points keeps its span, and a slow pan away from them,
      // under a pixel per event, still stops following.
      zx == 1 && dx < 0 && _reachesNewest(x) ? null : x,
      zy == 1 && dy == 0
          ? yWindow
          : _moved(
              _yFull,
              yWindow,
              scale: zy,
              focus: ((_plot.bottom - at.dy) / _plot.height).clamp(0.0, 1.0),
              shift: dy / _plot.height,
              maxZoom: maxZoom,
            ),
    );
  }

  /// Whether [window] reaches the end of the follow window, the newest
  /// points, to within a pixel, so that the chart can follow again.
  bool _reachesNewest((double, double)? window) {
    final (double, double)? follow = _followBehavior == null
        ? null
        : _validWindow(_xAxis, _followRange);
    if (follow == null || window == null) return false;
    final AxisLayout full = _xFull;
    final double end = full.toAxis(window.$2);
    final double pixel = (end - full.toAxis(window.$1)) / _plot.width;
    return end >= full.toAxis(follow.$2) - pixel;
  }

  /// [window] (all of [full] when null) zoomed by [scale] around [focus]
  /// (0 to 1 along it) and moved by [shift] of its spans, in axis space,
  /// then kept inside [full]. Returns the range in data values, or null when
  /// it covers all of [full], unless [keepFull] asks for that range itself.
  static (double, double)? _moved(
    AxisLayout full,
    (double, double)? window, {
    required double scale,
    required double focus,
    required double shift,
    required double maxZoom,
    bool keepFull = false,
  }) {
    final double from0 = window == null ? full.from : full.toAxis(window.$1);
    final double to0 = window == null ? full.to : full.toAxis(window.$2);
    final double fullSpan = full.to - full.from;
    final double span0 = to0 - from0;
    // Never zoom in past maxZoom, but leave a narrower range an app set.
    final double minSpan = math.min(span0, fullSpan / maxZoom);
    final double span = (span0 / scale).clamp(minSpan, fullSpan);
    if (span >= fullSpan * (1 - 1e-12)) {
      return keepFull ? (full.start, full.end) : null;
    }
    final double anchor = from0 + focus * span0;
    final double from = (anchor - focus * span + shift * span0).clamp(
      full.from,
      full.to - span,
    );
    return (full.fromAxis(from), full.fromAxis(from + span));
  }

  // Trackball and tooltip. The shown hit comes from a pointer position for a
  // trackball, and from a data point for a tooltip, so that after a layout
  // (zoom, pan, new data) a trackball looks again under the pointer and a
  // tooltip follows its point.
  Offset? _trackballAt;
  (int, int)? _tooltipOn;
  bool _refreshScheduled = false;
  // The data the tooltip's point is in, and how many points that data had
  // dropped from its front then: a live series' indices move down as old
  // points go, and the tooltip stays on its point.
  LvXYData? _tooltipData;
  int _tooltipDropped = 0;

  static int _droppedOf(LvXYData data) =>
      data is LvXYRingBuffer ? data.dropped : 0;

  @override
  PointerEnterEventListener? get onEnter => null;

  @override
  PointerExitEventListener? get onExit => _onExit;

  void _onExit(PointerExitEvent event) => _hideHit();

  @override
  MouseCursor get cursor => MouseCursor.defer;

  @override
  bool get validForMouseTracker => attached;

  void _showTrackball(Offset position) {
    final LvChartHit? hit = _trackballHit(position);
    _tooltipOn = null;
    _trackballAt = hit == null ? null : position;
    _hit?.value = hit;
  }

  void _showTooltip(Offset position) {
    final (int, int)? on = _nearestTo(position);
    final LvChartHit? hit = on == null ? null : _tooltipHit(on);
    _trackballAt = null;
    _tooltipOn = hit == null ? null : on;
    if (on != null) _keepTooltipData(on.$1);
    _hit?.value = hit;
  }

  void _keepTooltipData(int series) {
    final LvXYData data = _series[series].data;
    _tooltipData = data;
    _tooltipDropped = _droppedOf(data);
  }

  void _hideTrackball() {
    if (_trackballAt != null) _hideHit();
  }

  void _hideHit() {
    _trackballAt = null;
    _tooltipOn = null;
    _hit?.value = null;
  }

  // Layout and widget updates can't notify listeners; this looks again once
  // the frame is done.
  void _scheduleHitRefresh() {
    if (_refreshScheduled || (_trackballAt == null && _tooltipOn == null)) {
      return;
    }
    _refreshScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((Duration _) {
      _refreshScheduled = false;
      if (attached) _refreshHit();
    });
  }

  void _refreshHit() {
    final Offset? at = _trackballAt;
    final (int, int)? on = _tooltipOn;
    if (_hit?.value == null) {
      // Hidden from outside.
      _trackballAt = null;
      _tooltipOn = null;
    } else if (at != null) {
      _trackballBehavior == null ? _hideHit() : _showTrackball(at);
    } else if (on != null) {
      final (int i, int j) = on;
      final LvXYData? data = i < _series.length ? _series[i].data : null;
      final int index = data != null && identical(data, _tooltipData)
          ? j - (_droppedOf(data) - _tooltipDropped)
          : j;
      final bool valid =
          _tooltipBehavior != null &&
          data != null &&
          !_controller.isSeriesHidden(i) &&
          index >= 0 &&
          index < data.length;
      final LvChartHit? hit = valid ? _tooltipHit((i, index)) : null;
      if (hit == null) {
        _hideHit();
      } else {
        _tooltipOn = (i, index);
        _keepTooltipData(i);
        _hit?.value = hit;
      }
    }
  }

  // The data x value at pixel [px].
  double _valueAtX(double px) => _x.fromAxis(
    _x.from + (px - _plot.left) / _plot.width * (_x.to - _x.from),
  );

  (double, double) get _visibleX =>
      _x.start <= _x.end ? (_x.start, _x.end) : (_x.end, _x.start);

  /// Each series' point nearest [position] along x, with the line through
  /// the nearest of them, or null when the position is outside the plot or
  /// no point is visible.
  LvChartHit? _trackballHit(Offset position) {
    if (_plot.width <= 0 || _plot.height <= 0 || !_plot.contains(position)) {
      return null;
    }
    final double target = _valueAtX(position.dx);
    final (double lo, double hi) = _visibleX;
    final List<LvHitPoint> points = <LvHitPoint>[];
    LvHitPoint? nearest;
    for (int i = 0; i < _series.length; i++) {
      if (_controller.isSeriesHidden(i)) continue;
      final int j = nearestByX(
        _series[i].data,
        target,
        lo,
        hi,
        distance: (double x) => (mapX(x) - position.dx).abs(),
      );
      final LvHitPoint? point = j < 0 ? null : _point(i, j);
      if (point == null) continue;
      points.add(point);
      if (nearest == null ||
          (point.position.dx - position.dx).abs() <
              (nearest.position.dx - position.dx).abs()) {
        nearest = point;
      }
    }
    if (nearest == null) return null;
    return LvChartHit(
      points: points,
      xText: nearest.xText,
      anchor: Offset(nearest.position.dx, position.dy),
      plotRect: _plot,
      lineX: nearest.position.dx,
    );
  }

  /// The series and index of the point nearest [position] within the
  /// tooltip's hit radius, or null. A bar counts from its edges, and of two
  /// equally near points the one drawn on top wins.
  (int, int)? _nearestTo(Offset position) {
    final double radius = _tooltipBehavior!.hitRadius;
    if (_plot.width <= 0 ||
        _plot.height <= 0 ||
        !_plot.inflate(radius).contains(position)) {
      return null;
    }
    final (double lo, double hi) = _visibleX;
    (int, int)? best;
    double bestDistance = radius;
    for (int i = 0; i < _series.length; i++) {
      if (_controller.isSeriesHidden(i)) continue;
      final LvCartesianSeries s = _series[i];
      final LvXYData data = s.data;
      final double half = s is LvBarSeries ? _barHalfWidth(s) : 0;
      final double base = s is LvBarSeries ? _baseY(s.baseline) : 0;
      final double a = _valueAtX(position.dx - radius - half);
      final double b = _valueAtX(position.dx + radius + half);
      final (int j, double d) = nearestPoint(
        data,
        math.max(lo, math.min(a, b)),
        math.min(hi, math.max(a, b)),
        distance: (int k) {
          final double px = mapX(data.xAt(k));
          final double py = mapY(data.yAt(k));
          if (!px.isFinite || !py.isFinite) return double.infinity;
          if (s is! LvBarSeries) {
            return (Offset(px, py) - position).distance;
          }
          final double dx = math.max(0, (position.dx - px).abs() - half);
          final double top = math.min(py, base);
          final double bottom = math.max(py, base);
          final double dy = position.dy < top
              ? top - position.dy
              : (position.dy > bottom ? position.dy - bottom : 0);
          return Offset(dx, dy).distance;
        },
      );
      if (j >= 0 && d <= bestDistance) {
        best = (i, j);
        bestDistance = d;
      }
    }
    return best;
  }

  /// Moves what the trackball (or, with none, the tooltip) shows [step]
  /// points along a series, as the chart's Left and Right keys do, and
  /// returns the new hit, or null when there is no point to show.
  ///
  /// It steps from the point shown: for a trackball, the point of the first
  /// series it lists. When nothing shows, it starts at the point of the
  /// first shown series nearest the plot's centre. It stops at the first
  /// and last points in the visible x range. A positive [step] moves to
  /// larger x, whatever the text direction. The hit shows exactly as it
  /// would for a pointer over that point, and is written to [hit].
  LvChartHit? stepHit(int step) {
    if (_trackballBehavior == null && _tooltipBehavior == null) return null;
    if (_plot.width <= 0 || _plot.height <= 0) return null;
    final (int, int)? shown = _shownPoint();
    final (int, int)? on = shown == null
        ? _pointNearCentre()
        : _neighbour(shown, step);
    if (on == null) return _hit?.value;
    final (int i, int j) = on;
    if (_trackballBehavior != null) {
      final LvXYData data = _series[i].data;
      final double px = mapX(data.xAt(j));
      final double py = mapY(data.yAt(j));
      // Rect.contains leaves out the right and bottom edges.
      const double inside = 1e-3;
      _showTrackball(
        Offset(
          px.clamp(_plot.left, _plot.right - inside),
          py.isFinite
              ? py.clamp(_plot.top, _plot.bottom - inside)
              : _plot.center.dy,
        ),
      );
    } else {
      final LvChartHit? hit = _tooltipHit(on);
      _trackballAt = null;
      _tooltipOn = hit == null ? null : on;
      _keepTooltipData(i);
      _hit?.value = hit;
    }
    return _hit?.value;
  }

  /// The series and index of the point shown (a trackball's first), or
  /// null when none shows or it no longer belongs to a shown series.
  (int, int)? _shownPoint() {
    final LvChartHit? hit = _hit?.value;
    if (hit == null || hit.points.isEmpty) return null;
    final LvHitPoint point = hit.points.first;
    final int i = point.seriesIndex;
    if (i >= _series.length ||
        _controller.isSeriesHidden(i) ||
        _series[i] != point.series ||
        point.index >= _series[i].data.length) {
      return null;
    }
    return (i, point.index);
  }

  /// The visible point nearest the plot's centre along x, in the first shown
  /// series that has one.
  (int, int)? _pointNearCentre() {
    final double centre = _plot.center.dx;
    final double target = _valueAtX(centre);
    final (double lo, double hi) = _visibleX;
    for (int i = 0; i < _series.length; i++) {
      if (_controller.isSeriesHidden(i)) continue;
      final int j = nearestByX(
        _series[i].data,
        target,
        lo,
        hi,
        distance: (double x) => (mapX(x) - centre).abs(),
      );
      if (j < 0) continue;
      final (int, int) on = (i, j);
      final (int, int)? found = _hasPlace(on)
          ? on
          : _neighbour(on, 1) ?? _neighbour(on, -1);
      if (found != null) return found;
    }
    return null;
  }

  /// Whether a point is somewhere to show: not a missing value, nor one a
  /// log axis has no place for.
  bool _hasPlace((int, int) on) {
    final LvXYData data = _series[on.$1].data;
    return mapX(data.xAt(on.$2)).isFinite && mapY(data.yAt(on.$2)).isFinite;
  }

  /// The point [step] points along x from point [on] of its series, or the
  /// next one past it that has a place on the plot. With none left that way,
  /// [on] itself, or null when it has no place in view either.
  (int, int)? _neighbour((int, int) on, int step) {
    (int, int)? next = _stepFrom(on, step);
    while (next != null && !_hasPlace(next)) {
      final (int, int)? further = _stepFrom(next, step.sign);
      if (further == null || further == next) {
        final double x = _series[on.$1].data.xAt(on.$2);
        final (double lo, double hi) = _visibleX;
        return _hasPlace(on) && x >= lo && x <= hi ? on : null;
      }
      next = further;
    }
    return next;
  }

  /// The point [step] points along x from point [on] of its series, kept to
  /// the visible x range. A trackball finds its points by x, so for one this
  /// steps over points that share an x.
  (int, int)? _stepFrom((int, int) on, int step) {
    final (int i, int j) = on;
    final LvXYData data = _series[i].data;
    final (double lo, double hi) = _visibleX;
    if (data.sortedByX) {
      final int first = data.lowerBoundX(lo);
      final int end = _upperBoundX(data, hi);
      if (first >= end) return null;
      int k = j;
      if (_trackballBehavior == null) {
        k += step;
      } else {
        for (int s = 0; s < step.abs(); s++) {
          final double x = data.xAt(k.clamp(0, data.length - 1));
          k = step > 0 ? _upperBoundX(data, x) : data.lowerBoundX(x) - 1;
        }
      }
      return (i, k.clamp(first, end - 1));
    }
    // Data in any order: the next point in order of x, then of index.
    int k = j;
    for (int s = 0; s < step.abs(); s++) {
      final int next = _nextByX(i, k, forward: step > 0, lo: lo, hi: hi);
      if (next < 0) break;
      k = next;
    }
    final double x = data.xAt(k);
    return x >= lo && x <= hi ? (i, k) : null;
  }

  /// The index of the visible point of series [i] that follows (or, unless
  /// [forward], precedes) point [k] in order of x, then of index, leaving out
  /// points with no place on the plot; -1 when none does. Reads every point.
  int _nextByX(
    int i,
    int k, {
    required bool forward,
    required double lo,
    required double hi,
  }) {
    final LvXYData data = _series[i].data;
    final double xk = data.xAt(k);
    int best = -1;
    double bestX = 0;
    for (int m = 0; m < data.length; m++) {
      final double x = data.xAt(m);
      if (!(x >= lo && x <= hi) || m == k) continue;
      final bool after = x > xk || (x == xk && m > k);
      if (after != forward) continue;
      final bool better =
          best < 0 ||
          (forward
              ? (x < bestX || (x == bestX && m < best))
              : (x > bestX || (x == bestX && m > best)));
      if (better && _hasPlace((i, m))) {
        best = m;
        bestX = x;
      }
    }
    return best;
  }

  LvChartHit? _tooltipHit((int, int) on) {
    final LvHitPoint? point = _point(on.$1, on.$2);
    if (point == null || !_plot.inflate(0.5).contains(point.position)) {
      return null;
    }
    return LvChartHit(
      points: <LvHitPoint>[point],
      xText: point.xText,
      anchor: point.position,
      plotRect: _plot,
    );
  }

  /// Series [i]'s point [j], or null when it has no place on the plot.
  LvHitPoint? _point(int i, int j) {
    final LvCartesianSeries s = _series[i];
    final double x = s.data.xAt(j);
    final double y = s.data.yAt(j);
    final Offset position = Offset(mapX(x), mapY(y));
    if (!position.dx.isFinite || !position.dy.isFinite) return null;
    return LvHitPoint(
      seriesIndex: i,
      series: s,
      index: j,
      x: x,
      y: y,
      xText: _x.describe(x),
      yText: _y.describe(y),
      position: position,
      color: s.color ?? _theme.seriesColor(i),
    );
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..label = _semanticLabel
      ..textDirection = _textDirection;
    final VoidCallback? onFocus = _onFocus;
    if (onFocus != null && hitTestSelf(Offset.zero)) {
      config.isFocused = _focused;
      // As Flutter's Focus widget does: not on iOS, where the action
      // misbehaves (flutter/flutter#150030).
      if (defaultTargetPlatform != TargetPlatform.iOS) config.onFocus = onFocus;
    }
    final LvZoomBehavior? zoom = _zoomBehavior;
    final LvPanBehavior? pan = _panBehavior;
    if (zoom == null && pan == null) {
      config.isImage = true;
      if (_xTitle != null || _yTitle != null) {
        config.value = <String>[
          if (_xTitle != null) 'x: ${_xAxis.title}',
          if (_yTitle != null) 'y: ${_yAxis.title}',
        ].join(', ');
      }
      return;
    }
    final _Ranges now = ((_x.start, _x.end), (_y.start, _y.end));
    config.value = _describe(now);
    if (zoom != null) {
      config
        ..increasedValue = _describe(_after(zoom: 2) ?? now)
        ..decreasedValue = _describe(_after(zoom: 0.5) ?? now);
      config.onIncrease = () => _change(zoom: 2);
      config.onDecrease = () => _change(zoom: 0.5);
    }
    if (pan != null) {
      // Scrolling left shows what lies to the right, and so on.
      if (pan.axes.hasX &&
          (_controller.xRange != null || _followRange != null)) {
        config.onScrollLeft = () => _change(shift: Offset(-_plot.width / 2, 0));
        config.onScrollRight = () => _change(shift: Offset(_plot.width / 2, 0));
      }
      if (pan.axes.hasY && _controller.yRange != null) {
        config.onScrollUp = () => _change(shift: Offset(0, -_plot.height / 2));
        config.onScrollDown = () => _change(shift: Offset(0, _plot.height / 2));
      }
    }
  }

  /// Says what [ranges] show, on the axes that zoom or pan, such as
  /// "Showing x 25 to 75", or an axis's title in place of "x". A null range
  /// is the axis's own.
  String _describe(_Ranges ranges) {
    bool acts(bool Function(LvAxes axes) on) =>
        (_zoomBehavior != null && on(_zoomBehavior!.axes)) ||
        (_panBehavior != null && on(_panBehavior!.axes));
    String span(AxisLayout visible, AxisLayout full, (double, double)? range) {
      final (double from, double to) = range ?? (full.start, full.end);
      return '${visible.format(from)} to ${visible.format(to)}';
    }

    return 'Showing ${<String>[if (acts((LvAxes a) => a.hasX)) '${_xTitle == null ? 'x' : _xAxis.title} ${span(_x, _xFull, ranges.$1)}', if (acts((LvAxes a) => a.hasY)) '${_yTitle == null ? 'y' : _yAxis.title} ${span(_y, _yFull, ranges.$2)}'].join(', ')}';
  }

  @override
  void dispose() {
    _drag?.dispose();
    _scale?.dispose();
    _tap?.dispose();
    _longPress?.dispose();
    _disposeLabels();
    super.dispose();
  }
}

/// The visible x and y ranges; null is the axis's own.
typedef _Ranges = ((double, double)?, (double, double)?);

/// A laid-out tick label and the index of its tick.
final class _Label {
  _Label(this.tick, this.painter);

  final int tick;
  final TextPainter painter;
}

/// Facts about one data object that read every point, for one revision of
/// it. A field is null until it is first needed; the value inside may be
/// null too.
final class _Facts {
  _Facts(this.revision, this.running);

  final int revision;
  (LvXYBounds?,)? bounds;
  (double?,)? gap;
  (double?,)? logGap;
  (double?,)? positiveX;
  (double?,)? positiveY;
  _LogView? view;
  MinMaxSummary? summary;

  /// What is kept up to date for live data, carried from each revision's
  /// facts to the next.
  final _Running running;
}

/// The smallest values of live data, kept up to date as points arrive and
/// leave. A field is null until first needed.
final class _Running {
  RunningSmallest? gap;
  RunningSmallest? logGap;
  RunningSmallest? positiveY;
}

/// A series' data seen through log10 on one or both axes, with its smallest
/// x gap once a bar series needs it.
final class _LogView {
  _LogView(this.logX, this.logY, this.data);

  final bool logX;
  final bool logY;
  final LvXYData data;
  (double?,)? gap;
}
