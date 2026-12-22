import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis.dart';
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

  /// The series, in paint order.
  List<LvCartesianSeries> get series => _series;
  List<LvCartesianSeries> _series;
  set series(List<LvCartesianSeries> value) {
    if (listEquals(value, _series)) return;
    _series = value;
    markNeedsLayout();
  }

  /// The horizontal axis.
  LvNumericAxis get xAxis => _xAxis;
  LvNumericAxis _xAxis;
  set xAxis(LvNumericAxis value) {
    if (value == _xAxis) return;
    _xAxis = value;
    markNeedsLayout();
  }

  /// The vertical axis.
  LvNumericAxis get yAxis => _yAxis;
  LvNumericAxis _yAxis;
  set yAxis(LvNumericAxis value) {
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

  // Bounds and smallest x gaps of each series' data, kept while the data
  // object stays the same, since computing them reads every point.
  Map<LvXYData, LvXYBounds?> _bounds = Map<LvXYData, LvXYBounds?>.identity();
  Map<LvXYData, double?> _gaps = Map<LvXYData, double?>.identity();

  (double, double) _xRange = (0, 1);
  (double, double) _yRange = (0, 1);
  List<double> _xTicks = const <double>[];
  List<double> _yTicks = const <double>[];
  List<TextPainter> _xLabels = <TextPainter>[];
  List<TextPainter> _yLabels = <TextPainter>[];
  Rect _plot = Rect.zero;
  final List<Float32List> _buffers = <Float32List>[];
  final List<ScatterProjector> _scatter = <ScatterProjector>[];
  Float32List _segments = Float32List(0);

  /// The plot area, inside the tick labels, in local coordinates.
  Rect get plotRect => _plot;

  /// The resolved range of the x-axis.
  (double, double) get xRange => _xRange;

  /// The resolved range of the y-axis.
  (double, double) get yRange => _yRange;

  /// The x-axis tick values.
  List<double> get xTicks => _xTicks;

  /// The y-axis tick values.
  List<double> get yTicks => _yTicks;

  /// The x-axis tick label texts.
  List<String> get xLabelTexts => _texts(_xLabels);

  /// The y-axis tick label texts.
  List<String> get yLabelTexts => _texts(_yLabels);

  static List<String> _texts(List<TextPainter> labels) => <String>[
    for (final TextPainter p in labels) p.plainText,
  ];

  /// The x position in local coordinates of [value].
  double mapX(double value) {
    final (double x0, double x1) = _xRange;
    return _plot.left + (value - x0) / (x1 - x0) * _plot.width;
  }

  /// The y position in local coordinates of [value].
  double mapY(double value) {
    final (double y0, double y1) = _yRange;
    return _plot.bottom - (value - y0) / (y1 - y0) * _plot.height;
  }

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
    // Bounds read every point, so they are computed only for an axis that
    // takes its range from the data, and kept while the data stays the same.
    final Map<LvXYData, LvXYBounds?> bounds =
        Map<LvXYData, LvXYBounds?>.identity();
    final Map<LvXYData, double?> gaps = Map<LvXYData, double?>.identity();
    final bool fromData =
        _xAxis.min == null ||
        _xAxis.max == null ||
        _yAxis.min == null ||
        _yAxis.max == null;
    LvXYBounds? all;
    for (final LvCartesianSeries s in _series) {
      if (_bounds.containsKey(s.data)) bounds[s.data] = _bounds[s.data];
      if (_gaps.containsKey(s.data)) gaps[s.data] = _gaps[s.data];
      if (!fromData) continue;
      LvXYBounds? b = bounds.containsKey(s.data)
          ? bounds[s.data]
          : (bounds[s.data] = s.data.bounds());
      if (b == null) continue;
      b = switch (s) {
        LvAreaSeries(:final double baseline) => _withY(b, baseline),
        LvBarSeries(:final double baseline) => _padX(
          _withY(b, baseline),
          (gaps.containsKey(s.data)
                  ? gaps[s.data]
                  : (gaps[s.data] = smallestGap(s.data))) ??
              1,
        ),
        _ => b,
      };
      all = all == null ? b : all.union(b);
    }
    _bounds = bounds;
    _gaps = gaps;

    _xRange = _xAxis.resolveRange(all?.minX, all?.maxX);
    _yRange = _yAxis.resolveRange(all?.minY, all?.maxY);
    _xTicks = _ticks(_xAxis, _xRange);
    _yTicks = _ticks(_yAxis, _yRange);

    _disposeLabels();
    _xLabels = _labels(_xAxis, _xRange, _xTicks);
    _yLabels = _labels(_yAxis, _yRange, _yTicks);

    final double gap = _theme.labelGap;
    final double yLabelWidth = _yLabels.fold(
      0,
      (double w, TextPainter p) => math.max(w, p.width),
    );
    final double xLabelHeight = _xLabels.fold(
      0,
      (double h, TextPainter p) => math.max(h, p.height),
    );
    // Labels centred on the first and last ticks reach past the plot's
    // corners, so leave room for half of them.
    final double left = _yLabels.isEmpty ? 0 : yLabelWidth + gap;
    final double top = _yLabels.isEmpty ? 0 : _yLabels.last.height / 2;
    final double right = _xLabels.isEmpty ? 0 : _xLabels.last.width / 2;
    final double bottom = _xLabels.isEmpty ? 0 : xLabelHeight + gap;
    _plot = Rect.fromLTRB(
      left,
      top,
      math.max(left, size.width - right),
      math.max(top, size.height - bottom),
    );
  }

  static LvXYBounds _withY(LvXYBounds b, double y) =>
      LvXYBounds(b.minX, b.maxX, math.min(b.minY, y), math.max(b.maxY, y));

  // Room for half a bar slot beyond the first and last bars.
  static LvXYBounds _padX(LvXYBounds b, double gap) =>
      LvXYBounds(b.minX - gap / 2, b.maxX + gap / 2, b.minY, b.maxY);

  double? _gapOf(LvXYData data) =>
      _gaps.containsKey(data) ? _gaps[data] : (_gaps[data] = smallestGap(data));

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

  List<double> _ticks(LvNumericAxis axis, (double, double) range) =>
      axis.tickCount == 0
      ? const <double>[]
      : LvTicks.linear(range.$1, range.$2, count: axis.tickCount);

  List<TextPainter> _labels(
    LvNumericAxis axis,
    (double, double) range,
    List<double> ticks,
  ) {
    if (!axis.showLabels || ticks.isEmpty) return <TextPainter>[];
    final LvFormatter<double> formatter =
        axis.formatter ??
        LvNumberFormatter.forStep(
          LvTicks.step(range.$1, range.$2, count: axis.tickCount),
        );
    return <TextPainter>[
      for (final double t in ticks)
        TextPainter(
          text: TextSpan(text: formatter.format(t), style: _theme.labelStyle),
          textDirection: _textDirection,
          textScaler: _textScaler,
          maxLines: 1,
        )..layout(),
    ];
  }

  void _disposeLabels() {
    for (final TextPainter p in _xLabels) {
      p.dispose();
    }
    for (final TextPainter p in _yLabels) {
      p.dispose();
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
      for (final double t in _yTicks) {
        final double y = mapY(t);
        canvas.drawLine(Offset(_plot.left, y), Offset(_plot.right, y), grid);
      }
    }
    if (_xAxis.showGridLines) {
      for (final double t in _xTicks) {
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
    for (int i = 0; i < _xLabels.length; i++) {
      final TextPainter p = _xLabels[i];
      p.paint(
        canvas,
        Offset(mapX(_xTicks[i]) - p.width / 2, _plot.bottom + gap),
      );
    }
    for (int i = 0; i < _yLabels.length; i++) {
      final TextPainter p = _yLabels[i];
      p.paint(
        canvas,
        Offset(_plot.left - gap - p.width, mapY(_yTicks[i]) - p.height / 2),
      );
    }
  }

  void _paintSeries(Canvas canvas) {
    if (_plot.width <= 0 || _plot.height <= 0) return;
    final LvXYWindow window = LvXYWindow(
      xStart: _xRange.$1,
      xEnd: _xRange.$2,
      yStart: _yRange.$1,
      yEnd: _yRange.$2,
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
      final Color color = s.color ?? _theme.seriesColor(i);
      if (s is LvScatterSeries) {
        canvas.drawRawPoints(
          PointMode.points,
          _scatter[i].project(s.data, window, s.size / 2),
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
      final int n = s.data.project(window, points);
      if (n == 0) continue;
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
            (_gapOf(s.data) ?? 1) * perUnit * s.widthFactor / 2,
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
