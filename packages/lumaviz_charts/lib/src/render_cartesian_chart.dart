import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis.dart';
import 'axis_layout.dart';
import 'geometry.dart';
import 'series.dart';

/// Lays out and paints an [LvCartesianChart]: axes, tick labels, grid lines
/// and series, all in one render object, with no widget per point or label.
///
/// Axis ranges and tick labels are computed in layout. Series points are
/// projected onto the plot in paint, one min-max-decimated path per series,
/// so a series costs about as much to draw as the plot is wide.
class RenderLvCartesianChart extends RenderBox {
  /// Creates the render object.
  RenderLvCartesianChart({
    required this._series,
    required this._xAxis,
    required this._yAxis,
    required this._theme,
    required this._textScaler,
    required this._textDirection,
  });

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

  // Facts about each series' data that read every point, kept while the
  // data object stays the same: bounds, smallest x gap, smallest positive x
  // and y, and the log view a log axis reads through.
  Map<LvXYData, LvXYBounds?> _bounds = Map<LvXYData, LvXYBounds?>.identity();
  Map<LvXYData, double?> _gaps = Map<LvXYData, double?>.identity();
  Map<LvXYData, double?> _positiveX = Map<LvXYData, double?>.identity();
  Map<LvXYData, double?> _positiveY = Map<LvXYData, double?>.identity();
  Map<LvXYData, _LogView> _views = Map<LvXYData, _LogView>.identity();

  AxisLayout _x = AxisLayout.empty;
  AxisLayout _y = AxisLayout.empty;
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
    _x = resolveAxis(_xAxis, xData);
    _y = resolveAxis(_yAxis, yData);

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
    for (final LvCartesianSeries s in _series) {
      final LvXYData data = s.data;
      carry(bounds, _bounds, data);
      carry(gaps, _gaps, data);
      carry(positiveX, _positiveX, data);
      carry(positiveY, _positiveY, data);
      carry(views, _views, data);
      final _LogView? view = views[data];
      if (view != null) carry(gaps, _gaps, view.data);
      if (!needX && !needY) continue;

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
          final double perUnit = window.width / (window.xEnd - window.xStart);
          final double halfWidth = math.max(
            0.5,
            (_gapOf(data) ?? 1) * perUnit * s.widthFactor / 2,
          );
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

  @override
  void dispose() {
    _disposeLabels();
    super.dispose();
  }
}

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
