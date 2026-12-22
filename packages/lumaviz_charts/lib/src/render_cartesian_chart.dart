import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/foundation.dart' show ValueNotifier, listEquals;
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

/// Lays out and paints an [LvCartesianChart]: axes, tick labels, grid lines
/// and series, all in one render object, with no widget per point or label.
///
/// Axis ranges and tick labels are computed in layout. Series points are
/// projected onto the plot in paint, one min-max-decimated path per series,
/// so a series costs about as much to draw as the plot is wide.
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
    this._hit,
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
    markNeedsLayout();
  }

  /// Scales tick label text, following the platform's text size setting.
  TextScaler get textScaler => _textScaler;
  TextScaler _textScaler;
  set textScaler(TextScaler value) {
    if (value == _textScaler) return;
    _textScaler = value;
    markNeedsLayout();
  }

  /// The direction of tick label text.
  TextDirection get textDirection => _textDirection;
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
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
    _scheduleHitRefresh();
  }

  /// How a tooltip shows, or null for none.
  LvTooltipBehavior? get tooltipBehavior => _tooltipBehavior;
  LvTooltipBehavior? _tooltipBehavior;
  set tooltipBehavior(LvTooltipBehavior? value) {
    if (value == _tooltipBehavior) return;
    _tooltipBehavior = value;
    _updateRecognizers();
    _scheduleHitRefresh();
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

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _controller.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _controller.removeListener(markNeedsLayout);
    super.detach();
  }

  // Facts about each series' data that read every point, kept while the
  // data object stays the same: bounds, smallest x gap, smallest positive x
  // and y, and the log view a log axis reads through.
  Map<LvXYData, LvXYBounds?> _bounds = Map<LvXYData, LvXYBounds?>.identity();
  Map<LvXYData, double?> _gaps = Map<LvXYData, double?>.identity();
  Map<LvXYData, double?> _positiveX = Map<LvXYData, double?>.identity();
  Map<LvXYData, double?> _positiveY = Map<LvXYData, double?>.identity();
  Map<LvXYData, _LogView> _views = Map<LvXYData, _LogView>.identity();

  // The visible axes, and the axes' own ranges that gestures keep inside.
  AxisLayout _x = AxisLayout.empty;
  AxisLayout _y = AxisLayout.empty;
  AxisLayout _xFull = AxisLayout.empty;
  AxisLayout _yFull = AxisLayout.empty;
  List<_Label> _xLabels = <_Label>[];
  List<_Label> _yLabels = <_Label>[];
  List<_Label> _xShown = const <_Label>[];
  List<_Label> _yShown = const <_Label>[];
  Rect _plot = Rect.zero;
  final List<Float32List> _buffers = <Float32List>[];
  final List<ScatterProjector> _scatter = <ScatterProjector>[];
  Float32List _segments = Float32List(0);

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

    final (AxisData xData, AxisData yData) = _collectData();
    _xFull = resolveAxis(_xAxis, xData);
    _yFull = resolveAxis(_yAxis, yData);
    final (double, double)? xWindow = _validWindow(_xAxis, _controller.xRange);
    final (double, double)? yWindow = _validWindow(_yAxis, _controller.yRange);
    _x = xWindow == null ? _xFull : resolveAxis(_xAxis, xData, window: xWindow);
    _y = yWindow == null ? _yFull : resolveAxis(_yAxis, yData, window: yWindow);
    markNeedsSemanticsUpdate();

    _disposeLabels();
    _xLabels = _makeLabels(_x);
    _yLabels = _makeLabels(_y);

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
    final double left = _yLabels.isEmpty ? 0 : yLabelWidth + gap;
    final double top = _yLabels.isEmpty ? 0 : _yLabels.last.painter.height / 2;
    final double right = _xLabels.isEmpty ? 0 : _xLabels.last.painter.width / 2;
    final double bottom = _xLabels.isEmpty ? 0 : xLabelHeight + gap;
    _plot = Rect.fromLTRB(
      left,
      top,
      math.max(left, size.width - right),
      math.max(top, size.height - bottom),
    );

    _xShown = _thin(_xLabels, horizontal: true);
    _yShown = _thin(_yLabels, horizontal: false);
    _scheduleHitRefresh();
  }

  /// The span of the data along each axis, including bar and area baselines
  /// and room for the first and last bars. Reads the data only for an axis
  /// that takes its range from it, and then once per data object.
  (AxisData, AxisData) _collectData() {
    final bool needX = _needsData(_xAxis);
    final bool needY = _needsData(_yAxis);
    final bool logX = _xAxis is LvLogAxis;
    final bool logY = _yAxis is LvLogAxis;
    final bool padBars = _xAxis is LvNumericAxis || _xAxis is LvDateTimeAxis;

    final Map<LvXYData, LvXYBounds?> bounds =
        Map<LvXYData, LvXYBounds?>.identity();
    final Map<LvXYData, double?> gaps = Map<LvXYData, double?>.identity();
    final Map<LvXYData, double?> positiveX = Map<LvXYData, double?>.identity();
    final Map<LvXYData, double?> positiveY = Map<LvXYData, double?>.identity();
    final Map<LvXYData, _LogView> views = Map<LvXYData, _LogView>.identity();
    void carry<V>(Map<LvXYData, V> to, Map<LvXYData, V> from, LvXYData key) {
      if (from.containsKey(key)) to[key] = from[key] as V;
    }

    V cached<V>(Map<LvXYData, V> map, LvXYData key, V Function() compute) =>
        map.containsKey(key) ? map[key] as V : (map[key] = compute());

    double? minX, maxX, minY, maxY, posX, posY;
    for (int i = 0; i < _series.length; i++) {
      final LvCartesianSeries s = _series[i];
      final LvXYData data = s.data;
      carry(bounds, _bounds, data);
      carry(gaps, _gaps, data);
      carry(positiveX, _positiveX, data);
      carry(positiveY, _positiveY, data);
      carry(views, _views, data);
      final _LogView? view = views[data];
      if (view != null) carry(gaps, _gaps, view.data);
      // A hidden series keeps its caches but leaves the axes' ranges.
      if (_controller.isSeriesHidden(i) || (!needX && !needY)) continue;

      final LvXYBounds? b = cached(bounds, data, data.bounds);
      if (b == null) continue;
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
        final double gap = cached(gaps, data, () => smallestGap(data)) ?? 1;
        x0 -= gap / 2;
        x1 += gap / 2;
      }
      minX = math.min(minX ?? x0, x0);
      maxX = math.max(maxX ?? x1, x1);
      minY = math.min(minY ?? y0, y0);
      maxY = math.max(maxY ?? y1, y1);
      if (logX && needX) {
        final double? p = cached(
          positiveX,
          data,
          () => smallestPositive(data, x: true),
        );
        if (p != null) posX = math.min(posX ?? p, p);
      }
      if (logY && needY) {
        final double? p = cached(
          positiveY,
          data,
          () => smallestPositive(data, x: false),
        );
        if (p != null) posY = math.min(posY ?? p, p);
      }
    }
    _bounds = bounds;
    _gaps = gaps;
    _positiveX = positiveX;
    _positiveY = positiveY;
    _views = views;
    return (
      AxisData(min: minX, max: maxX, positiveMin: posX),
      AxisData(min: minY, max: maxY, positiveMin: posY),
    );
  }

  // A log axis can't show a range that reaches zero; it ignores one.
  static (double, double)? _validWindow(
    LvAxis axis,
    (double, double)? window,
  ) => window != null && axis is LvLogAxis && !(window.$1 > 0 && window.$2 > 0)
      ? null
      : window;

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

  double? _gapOf(LvXYData data) =>
      _gaps.containsKey(data) ? _gaps[data] : (_gaps[data] = smallestGap(data));

  /// The data as the window reads it: itself on linear axes, and through a
  /// cached log view when an axis is logarithmic.
  LvXYData _view(LvXYData data) {
    if (!_x.log && !_y.log) return data;
    final _LogView? cached = _views[data];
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
          ? (int i) => log10(data.yAt(i + skip))
          : (int i) => data.yAt(i + skip),
      sortedByX: data.sortedByX,
    );
    _views[data] = _LogView(logX, logY, view);
    return view;
  }

  bool _debugCheckSorted() {
    for (final LvCartesianSeries s in _series) {
      if (s is! LvScatterSeries && !s.data.sortedByX) {
        throw FlutterError(
          '${s.runtimeType} needs data sorted by x.\n'
          'Its data was created with sortedByX: false. Sort the data, or '
          'draw it with LvScatterSeries, which takes points in any order.',
        );
      }
    }
    return true;
  }

  List<_Label> _makeLabels(AxisLayout axis) {
    final List<int> labelled = <int>[
      for (int i = 0; i < axis.ticks.length; i++)
        if (axis.labels[i] != null) i,
    ];
    final int stride = (labelled.length / maxLabels).ceil();
    return <_Label>[
      for (int j = 0; j < labelled.length; j += math.max(1, stride))
        _Label(
          labelled[j],
          TextPainter(
            text: TextSpan(
              text: axis.labels[labelled[j]],
              style: _theme.labelStyle,
            ),
            textDirection: _textDirection,
            textScaler: _textScaler,
            maxLines: 1,
          )..layout(),
        ),
    ];
  }

  /// Every k-th label, for the smallest k at which none overlap.
  List<_Label> _thin(List<_Label> labels, {required bool horizontal}) {
    if (labels.length < 2) return labels;
    final AxisLayout axis = horizontal ? _x : _y;
    final double gap = _theme.labelGap;
    double at(_Label l) =>
        horizontal ? mapX(axis.ticks[l.tick]) : mapY(axis.ticks[l.tick]);
    double extent(_Label l) => horizontal ? l.painter.width : l.painter.height;
    for (int k = 1; k < labels.length; k++) {
      bool fits = true;
      for (int j = k; j < labels.length && fits; j += k) {
        final _Label a = labels[j - k];
        final _Label b = labels[j];
        fits = (at(b) - at(a)).abs() >= (extent(a) + extent(b)) / 2 + gap;
      }
      if (fits) {
        return <_Label>[for (int j = 0; j < labels.length; j += k) labels[j]];
      }
    }
    return <_Label>[labels.first];
  }

  void _disposeLabels() {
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
      p.paint(
        canvas,
        Offset(mapX(_x.ticks[l.tick]) - p.width / 2, _plot.bottom + gap),
      );
    }
    for (final _Label l in _yShown) {
      final TextPainter p = l.painter;
      p.paint(
        canvas,
        Offset(
          _plot.left - gap - p.width,
          mapY(_y.ticks[l.tick]) - p.height / 2,
        ),
      );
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
    }
    for (int i = 0; i < _series.length; i++) {
      if (_controller.isSeriesHidden(i)) continue;
      final LvCartesianSeries s = _series[i];
      final LvXYData data = _view(s.data);
      final Color color = s.color ?? _theme.seriesColor(i);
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
        continue;
      }
      if (_buffers[i].length < window.capacity) {
        _buffers[i] = Float32List(window.capacity);
      }
      final Float32List points = _buffers[i];
      final int n = data.project(window, points);
      if (n == 0) continue;
      if (_y.log) _placeMissing(points, n);
      switch (s) {
        case LvLineSeries():
          if (n < 2) continue;
          canvas.drawPath(
            linePath(points, n),
            _stroke(color, s.width ?? _theme.lineWidth),
          );
        case LvStepLineSeries():
          if (n < 2) continue;
          canvas.drawPath(
            stepPath(points, n, s.mode),
            _stroke(color, s.width ?? _theme.lineWidth),
          );
        case LvAreaSeries():
          if (n < 2) continue;
          canvas.drawPath(
            areaPath(points, n, _baseY(s.baseline)),
            Paint()
              ..color = s.fillColor ?? color.withValues(alpha: color.a / 4),
          );
          final double lineWidth = s.lineWidth ?? _theme.lineWidth;
          if (lineWidth > 0) {
            canvas.drawPath(linePath(points, n), _stroke(color, lineWidth));
          }
        case LvBarSeries():
          final double halfWidth = _barHalfWidth(s, data);
          if (_segments.length < 4 * n) _segments = Float32List(4 * n);
          final int bars = barSegments(
            points,
            n,
            _baseY(s.baseline),
            _segments,
          );
          canvas.drawRawPoints(
            PointMode.lines,
            Float32List.sublistView(_segments, 0, 4 * bars),
            Paint()
              ..color = color
              ..strokeWidth = 2 * halfWidth
              ..strokeCap = StrokeCap.butt,
          );
        case LvScatterSeries():
      }
    }
    canvas.restore();
  }

  // On a log y-axis, values at or below zero project to infinity. They are
  // drawn a plot's height below it instead, so a line through one drops
  // straight out of the bottom.
  void _placeMissing(Float32List points, int n) {
    final double below = _plot.bottom + _plot.height;
    final double above = _plot.top - _plot.height;
    for (int j = 1; j < 2 * n; j += 2) {
      final double y = points[j];
      if (y.isNaN || y == double.infinity) {
        points[j] = below;
      } else if (y == double.negativeInfinity) {
        points[j] = above;
      }
    }
  }

  // Half a bar's width in pixels: [widthFactor] of the smallest gap between
  // x values, at least half a pixel. [view] is the data as the window reads
  // it.
  double _barHalfWidth(LvBarSeries s, LvXYData view) {
    final double perUnit = _plot.width / (_x.to - _x.from);
    return math.max(0.5, (_gapOf(view) ?? 1) * perUnit * s.widthFactor / 2);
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
    // several pointer events can arrive between two frames.
    final (double, double)? xWindow = _validWindow(_xAxis, _controller.xRange);
    final (double, double)? yWindow = _validWindow(_yAxis, _controller.yRange);
    return (
      zx == 1 && dx == 0
          ? xWindow
          : _moved(
              _xFull,
              xWindow,
              scale: zx,
              focus: ((at.dx - _plot.left) / _plot.width).clamp(0.0, 1.0),
              shift: -dx / _plot.width,
              maxZoom: maxZoom,
            ),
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

  /// [window] (all of [full] when null) zoomed by [scale] around [focus]
  /// (0 to 1 along it) and moved by [shift] of its spans, in axis space,
  /// then kept inside [full]. Returns the range in data values, or null when
  /// it covers all of [full].
  static (double, double)? _moved(
    AxisLayout full,
    (double, double)? window, {
    required double scale,
    required double focus,
    required double shift,
    required double maxZoom,
  }) {
    final double from0 = window == null ? full.from : full.toAxis(window.$1);
    final double to0 = window == null ? full.to : full.toAxis(window.$2);
    final double fullSpan = full.to - full.from;
    final double span0 = to0 - from0;
    // Never zoom in past maxZoom, but leave a narrower range an app set.
    final double minSpan = math.min(span0, fullSpan / maxZoom);
    final double span = (span0 / scale).clamp(minSpan, fullSpan);
    if (span >= fullSpan * (1 - 1e-12)) return null;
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
    _hit?.value = hit;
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
      final bool valid =
          _tooltipBehavior != null &&
          on.$1 < _series.length &&
          !_controller.isSeriesHidden(on.$1) &&
          on.$2 < _series[on.$1].data.length;
      final LvChartHit? hit = valid ? _tooltipHit(on) : null;
      hit == null ? _hideHit() : _hit?.value = hit;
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
      final double half = s is LvBarSeries ? _barHalfWidth(s, _view(data)) : 0;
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
    final LvZoomBehavior? zoom = _zoomBehavior;
    final LvPanBehavior? pan = _panBehavior;
    if (zoom == null && pan == null) {
      config.isImage = true;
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
      if (pan.axes.hasX && _controller.xRange != null) {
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
  /// "Showing x 25 to 75". A null range is the axis's own.
  String _describe(_Ranges ranges) {
    bool acts(bool Function(LvAxes axes) on) =>
        (_zoomBehavior != null && on(_zoomBehavior!.axes)) ||
        (_panBehavior != null && on(_panBehavior!.axes));
    String span(AxisLayout visible, AxisLayout full, (double, double)? range) {
      final (double from, double to) = range ?? (full.start, full.end);
      return '${visible.format(from)} to ${visible.format(to)}';
    }

    return 'Showing ${<String>[if (acts((LvAxes a) => a.hasX)) 'x ${span(_x, _xFull, ranges.$1)}', if (acts((LvAxes a) => a.hasY)) 'y ${span(_y, _yFull, ranges.$2)}'].join(', ')}';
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

/// A series' data seen through log10 on one or both axes.
final class _LogView {
  _LogView(this.logX, this.logY, this.data);

  final bool logX;
  final bool logY;
  final LvXYData data;
}
