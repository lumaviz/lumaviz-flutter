import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/rendering.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'geometry.dart';
import 'sparkline.dart';

/// Lays out and paints an [LvSparkline].
///
/// Layout depends only on the constraints. The points are read in full once
/// per data object and revision, for the y range, the markers and the
/// average; data that reports its changes, such as an
/// `LvSeriesController`'s, repaints when it changes. After
/// that a paint projects them onto the box with the same min-max decimation
/// per pixel column as the cartesian chart, so it costs about as much as
/// the box is wide.
class RenderLvSparkline extends RenderBox {
  /// Creates the render object. Give exactly one of [data] and [values].
  RenderLvSparkline({
    LvXYData? data,
    List<double>? values,
    required this._kind,
    required this._theme,
    this._color,
    this._fillColor,
    this._lineWidth,
    this._baseline = 0,
    this._yRange,
    this._markers,
    this._referenceLine,
    this._semanticLabel,
    this._formatter,
    this._textDirection = TextDirection.ltr,
  }) : assert(
         (data == null) != (values == null),
         'Give either data or values.',
       ),
       _data = data,
       _values = values {
    assert(_debugCheckSorted());
  }

  /// The size along an axis with no bounding constraint, such as the width
  /// in a `Row` or the height in a `ListView`.
  static const Size defaultSize = Size(100, 24);

  /// The share of the gap between neighbouring x values that a bar fills.
  static const double barWidthFactor = 0.7;

  /// The points, or null when they come from [values].
  LvXYData? get data => _data;
  LvXYData? _data;

  /// The y values, x being the index, or null when the points come from
  /// [data].
  List<double>? get values => _values;
  List<double>? _values;

  /// Replaces the points. Give exactly one of [data] and [values].
  void setPoints({LvXYData? data, List<double>? values}) {
    assert((data == null) != (values == null), 'Give either data or values.');
    if (identical(data, _data) && identical(values, _values)) return;
    if (attached) _data?.changes?.removeListener(_dataChanged);
    _data = data;
    _values = values;
    _view = null;
    _viewOf = null;
    assert(_debugCheckSorted());
    if (attached) _data?.changes?.addListener(_dataChanged);
    _changed();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _data?.changes?.addListener(_dataChanged);
  }

  @override
  void detach() {
    _data?.changes?.removeListener(_dataChanged);
    super.detach();
  }

  // The data changed in place: read it again at the next paint.
  void _dataChanged() => _changed();

  /// Whether to draw a line, an area or bars.
  LvSparklineKind get kind => _kind;
  LvSparklineKind _kind;
  set kind(LvSparklineKind value) {
    if (value == _kind) return;
    _kind = value;
    _changed();
  }

  /// The chart tokens.
  LvChartThemeData get theme => _theme;
  LvChartThemeData _theme;
  set theme(LvChartThemeData value) {
    if (value == _theme) return;
    _theme = value;
    _changed();
  }

  /// The colour of the line or bars, or null for the theme's first.
  Color? get color => _color;
  Color? _color;
  set color(Color? value) {
    if (value == _color) return;
    _color = value;
    _changed();
  }

  /// The fill of an area, or null for [color] at 25% opacity.
  Color? get fillColor => _fillColor;
  Color? _fillColor;
  set fillColor(Color? value) {
    if (value == _fillColor) return;
    _fillColor = value;
    _changed();
  }

  /// The stroke width of the line, or null for the theme's.
  double? get lineWidth => _lineWidth;
  double? _lineWidth;
  set lineWidth(double? value) {
    if (value == _lineWidth) return;
    _lineWidth = value;
    _changed();
  }

  /// The y that an area fills to and bars grow from, or null for the bottom
  /// edge.
  double? get baseline => _baseline;
  double? _baseline;
  set baseline(double? value) {
    if (value == _baseline) return;
    _baseline = value;
    _changed();
  }

  /// The y values at the bottom and top edges, or null to fit the data.
  (double, double)? get yRange => _yRange;
  (double, double)? _yRange;
  set yRange((double, double)? value) {
    if (value == _yRange) return;
    _yRange = value;
    _changed();
  }

  /// Which points get a marker, or null for none.
  LvSparklineMarkers? get markers => _markers;
  LvSparklineMarkers? _markers;
  set markers(LvSparklineMarkers? value) {
    if (value == _markers) return;
    _markers = value;
    _changed();
  }

  /// A horizontal line behind the values, or null for none.
  LvSparklineReferenceLine? get referenceLine => _referenceLine;
  LvSparklineReferenceLine? _referenceLine;
  set referenceLine(LvSparklineReferenceLine? value) {
    if (value == _referenceLine) return;
    _referenceLine = value;
    _changed();
  }

  /// What a screen reader announces, or null for [describe].
  String? get semanticLabel => _semanticLabel;
  String? _semanticLabel;
  set semanticLabel(String? value) {
    if (value == _semanticLabel) return;
    _semanticLabel = value;
    markNeedsSemanticsUpdate();
  }

  /// Formats the values in [describe], or null to fit the data's range.
  LvFormatter<double>? get formatter => _formatter;
  LvFormatter<double>? _formatter;
  set formatter(LvFormatter<double>? value) {
    if (value == _formatter) return;
    _formatter = value;
    markNeedsSemanticsUpdate();
  }

  /// The direction of the semantic label's text.
  TextDirection get textDirection => _textDirection;
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsSemanticsUpdate();
  }

  void _changed() {
    _resolved = false;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  bool _debugCheckSorted() {
    final LvXYData? data = _data;
    if (data != null && !data.sortedByX) {
      throw FlutterError(
        'LvSparkline needs data sorted by x.\n'
        'Its data was created with sortedByX: false. Sort the data by x.',
      );
    }
    return true;
  }

  // The points as an LvXYData. Values are read through an indexed view,
  // made again only when the list or its length changes.
  LvXYIndexed? _view;
  List<double>? _viewOf;

  LvXYData get _points {
    final List<double>? values = _values;
    if (values == null) return _data!;
    final LvXYIndexed? view = _view;
    if (view != null &&
        identical(values, _viewOf) &&
        view.length == values.length) {
      return view;
    }
    _viewOf = values;
    return _view = _indexed(values);
  }

  static LvXYIndexed _indexed(List<double> values) {
    if (values case final Float64List ys) {
      return LvXYIndexed(length: ys.length, x: _index, y: (int i) => ys[i]);
    }
    return LvXYIndexed(
      length: values.length,
      x: _index,
      y: (int i) => values[i],
    );
  }

  static double _index(int i) => i.toDouble();

  // What a full read of the points found, kept while the points object
  // stays the same, and the smallest x gap, which only bars need.
  _Stats _stats = _Stats.empty;
  LvXYData? _statsOf;
  int _statsRevision = 0;
  double? _gap;

  _Stats get _summary {
    final LvXYData points = _points;
    if (!identical(points, _statsOf) || points.revision != _statsRevision) {
      _statsOf = points;
      _statsRevision = points.revision;
      _stats = _scan(points, _values);
      _gap = null;
      _resolved = false;
    }
    return _stats;
  }

  double get _barGap {
    _summary;
    return _gap ??= _values != null ? 1 : (smallestGap(_points) ?? 1);
  }

  static _Stats _scan(LvXYData points, List<double>? values) {
    final int n = points.length;
    if (n == 0) return _Stats.empty;
    double low = double.infinity;
    double high = double.negativeInfinity;
    double sum = 0;
    int lowIndex = -1;
    int highIndex = -1;
    int counted = 0;
    // The loop is written out twice, with no closure in it: typed lists are
    // read directly, so it runs at the same speed whatever else the app
    // calls yAt on.
    Float64List? typed;
    if (values is Float64List) {
      typed = values;
    } else if (points is LvXYColumns) {
      typed = points.y;
    }
    if (typed != null) {
      final Float64List ys = typed;
      for (int i = 0; i < n; i++) {
        final double y = ys[i];
        if (y < low) {
          low = y;
          lowIndex = i;
        }
        if (y > high) {
          high = y;
          highIndex = i;
        }
        if (y == y) {
          sum += y;
          counted++;
        }
      }
    } else {
      for (int i = 0; i < n; i++) {
        final double y = points.yAt(i);
        if (y < low) {
          low = y;
          lowIndex = i;
        }
        if (y > high) {
          high = y;
          highIndex = i;
        }
        if (y == y) {
          sum += y;
          counted++;
        }
      }
    }
    // An infinite y is a missing value too. It is rare, so the loops above
    // don't look for one: it shows in the sum, and the points are read again.
    if (!sum.isFinite) {
      low = double.infinity;
      high = double.negativeInfinity;
      sum = 0;
      lowIndex = highIndex = -1;
      counted = 0;
      for (int i = 0; i < n; i++) {
        final double y = points.yAt(i);
        if (!y.isFinite) continue;
        if (y < low) {
          low = y;
          lowIndex = i;
        }
        if (y > high) {
          high = y;
          highIndex = i;
        }
        sum += y;
        counted++;
      }
    }
    return _Stats(
      count: n,
      minX: points.xAt(0),
      maxX: points.xAt(n - 1),
      first: points.yAt(0),
      last: points.yAt(n - 1),
      low: low,
      lowIndex: lowIndex,
      high: high,
      highIndex: highIndex,
      average: counted == 0 ? double.nan : sum / counted,
    );
  }

  // Where the points go: the plot inside the box, and the data window that
  // maps onto it. Made again after a change or a new size.
  bool _resolved = false;
  bool _drawable = false;
  Rect _plot = Rect.zero;
  double _xStart = 0;
  double _xEnd = 1;
  double _yStart = 0;
  double _yEnd = 1;

  double get _width => _lineWidth ?? _theme.lineWidth;

  /// Room around the plot for the line's caps and the markers.
  double get _padding {
    if (_kind == LvSparklineKind.bar) return 0;
    final LvSparklineMarkers? m = _markers;
    final double marker = m != null && m.any ? m.size / 2 : 0;
    return math.max(_width / 2, marker);
  }

  void _resolve() {
    final _Stats s = _summary;
    if (_resolved) return;
    _resolved = true;
    final double inset = math.min(_padding, size.shortestSide / 4);
    _plot = (Offset.zero & size).deflate(inset);
    _drawable = s.hasValues;
    if (!_drawable) return;

    double x0 = s.minX;
    double x1 = s.maxX;
    if (_kind == LvSparklineKind.bar) {
      // Half a gap at each end, so the first and last bars fit.
      final double half = _barGap / 2;
      x0 -= half;
      x1 += half;
    } else if (x0 == x1) {
      x0 -= 0.5;
      x1 += 0.5;
    }

    double y0;
    double y1;
    final (double, double)? fixed = _yRange;
    if (fixed != null) {
      (y0, y1) = fixed;
    } else {
      y0 = s.low;
      y1 = s.high;
      final double? base = _kind == LvSparklineKind.line ? null : _baseline;
      for (final double? v in <double?>[base, _referenceLine?.value]) {
        if (v == null || !v.isFinite) continue;
        y0 = math.min(y0, v);
        y1 = math.max(y1, v);
      }
    }
    if (y0 == y1) {
      y0 -= 1;
      y1 += 1;
    }
    _xStart = x0;
    _xEnd = x1;
    _yStart = y0;
    _yEnd = y1;
  }

  /// The x values at the plot's left and right edges, or null when there is
  /// nothing to draw. Needs a size.
  (double, double)? get resolvedXRange {
    _resolve();
    return _drawable ? (_xStart, _xEnd) : null;
  }

  /// The y values at the plot's bottom and top edges, or null when there is
  /// nothing to draw. Needs a size.
  (double, double)? get resolvedYRange {
    _resolve();
    return _drawable ? (_yStart, _yEnd) : null;
  }

  /// Where the points are drawn: the box, less room for the line's caps and
  /// the markers. Needs a size.
  Rect get plotRect {
    _resolve();
    return _plot;
  }

  /// The x position in local coordinates of [x]. Needs a size.
  double mapX(double x) {
    _resolve();
    return _plot.left + (x - _xStart) / (_xEnd - _xStart) * _plot.width;
  }

  /// The y position in local coordinates of [y]. Needs a size.
  double mapY(double y) {
    _resolve();
    return _plot.bottom - (y - _yStart) / (_yEnd - _yStart) * _plot.height;
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(
    covariant BoxConstraints constraints,
  ) => constraints.constrain(
    Size(
      constraints.hasBoundedWidth ? constraints.maxWidth : defaultSize.width,
      constraints.hasBoundedHeight ? constraints.maxHeight : defaultSize.height,
    ),
  );

  @override
  void performLayout() {
    _resolved = false;
  }

  @override
  double computeMaxIntrinsicWidth(double height) => defaultSize.width;

  @override
  double computeMaxIntrinsicHeight(double width) => defaultSize.height;

  // Like an image, so a gesture detector around it gets taps on it.
  @override
  bool hitTestSelf(Offset position) => true;

  // Scratch space shared by every sparkline. Paints run one at a time and
  // the canvas copies what it is given, so this follows the widest
  // sparkline, not how many there are.
  static Float32List _scratch = Float32List(0);
  static Float32List _scratchSegments = Float32List(0);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) return;
    _resolve();
    if (!_drawable) return;
    final _Stats s = _stats;
    final Color color = _color ?? _theme.seriesColor(0);
    final double width = _width;
    final double baseY = _baseline == null
        ? _plot.bottom
        : mapY(_baseline!).clamp(-1.0, size.height + 1);
    final Canvas canvas = context.canvas;
    canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..clipRect(Offset.zero & size);

    final LvSparklineReferenceLine? reference = _referenceLine;
    final double referenceY = reference?.value ?? s.average;
    if (reference != null && referenceY.isFinite) {
      final double y = mapY(referenceY);
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = reference.color ?? _theme.axisLineColor
          ..strokeWidth = reference.width,
      );
    }

    final LvXYWindow window = LvXYWindow(
      xStart: _xStart,
      xEnd: _xEnd,
      yStart: _yStart,
      yEnd: _yEnd,
      left: _plot.left,
      top: _plot.top,
      width: _plot.width,
      height: _plot.height,
    );
    if (_scratch.length < window.capacity) {
      _scratch = Float32List(window.capacity);
    }
    final Float32List points = _scratch;
    final int n = _points.project(window, points);
    // Half a bar's width: [barWidthFactor] of the smallest x gap, and at
    // least half a pixel.
    final double barHalf = _kind == LvSparklineKind.bar
        ? math.max(
            0.5,
            _barGap * _plot.width / (_xEnd - _xStart) * barWidthFactor / 2,
          )
        : 0;
    switch (_kind) {
      case LvSparklineKind.line:
        _paintLine(canvas, points, n, color, width);
      case LvSparklineKind.area:
        if (n > 1) {
          canvas.drawPath(
            areaPath(points, n, baseY),
            Paint()..color = _fillColor ?? color.withValues(alpha: color.a / 4),
          );
        }
        _paintLine(canvas, points, n, color, width);
      case LvSparklineKind.bar:
        if (_scratchSegments.length < 4 * n) {
          _scratchSegments = Float32List(4 * n);
        }
        final int bars = barSegments(points, n, baseY, _scratchSegments);
        canvas.drawRawPoints(
          PointMode.lines,
          Float32List.sublistView(_scratchSegments, 0, 4 * bars),
          _barPaint(color, barHalf),
        );
    }
    _paintMarkers(canvas, s, color, baseY, barHalf);
    canvas.restore();
  }

  static void _paintLine(
    Canvas canvas,
    Float32List points,
    int n,
    Color color,
    double width,
  ) {
    if (width <= 0) return;
    // One point makes no line; a dot shows where it is.
    final Float32List? lone = lonePoints(points, n);
    if (lone != null) {
      final Paint dot = Paint()..color = color;
      for (int k = 0; k < lone.length; k += 2) {
        canvas.drawCircle(Offset(lone[k], lone[k + 1]), width, dot);
      }
    }
    if (n == 1) return;
    canvas.drawPath(
      linePath(points, n),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  static Paint _barPaint(Color color, double half) => Paint()
    ..color = color
    ..strokeWidth = 2 * half
    ..strokeCap = StrokeCap.butt;

  void _paintMarkers(
    Canvas canvas,
    _Stats s,
    Color color,
    double baseY,
    double barHalf,
  ) {
    final LvSparklineMarkers? m = _markers;
    if (m == null || !m.any) return;
    final Color base = m.color ?? color;
    // Later markers draw on top: the high and low, in their own colours,
    // over the first and last.
    if (m.first) _mark(canvas, m, 0, s.first, base, baseY, barHalf);
    if (m.last) _mark(canvas, m, s.count - 1, s.last, base, baseY, barHalf);
    if (m.low) {
      _mark(canvas, m, s.lowIndex, s.low, m.lowColor ?? base, baseY, barHalf);
    }
    if (m.high) {
      _mark(
        canvas,
        m,
        s.highIndex,
        s.high,
        m.highColor ?? base,
        baseY,
        barHalf,
      );
    }
  }

  void _mark(
    Canvas canvas,
    LvSparklineMarkers m,
    int index,
    double y,
    Color color,
    double baseY,
    double barHalf,
  ) {
    if (!y.isFinite) return;
    final Offset at = Offset(mapX(_points.xAt(index)), mapY(y));
    if (_kind == LvSparklineKind.bar) {
      canvas.drawLine(Offset(at.dx, baseY), at, _barPaint(color, barHalf));
    } else {
      canvas.drawCircle(at, m.size / 2, Paint()..color = color);
    }
  }

  /// The default semantic label: the point count, the low, high and last
  /// values, such as "Sparkline, 30 points, low 12, high 48, last 41".
  String describe() {
    final _Stats s = _summary;
    if (s.count == 0) return 'Sparkline, no data';
    final String count = s.count == 1 ? '1 point' : '${s.count} points';
    if (!s.hasValues) return 'Sparkline, $count';
    final LvFormatter<double> f = _formatter ?? _formatterFor(s);
    if (s.count == 1) return 'Sparkline, $count: ${f.format(s.last)}';
    final String last = s.last.isFinite ? ', last ${f.format(s.last)}' : '';
    return 'Sparkline, $count, low ${f.format(s.low)}, '
        'high ${f.format(s.high)}$last';
  }

  // Enough decimals to tell apart about five steps across the range, or
  // across zero to the value when all values are equal.
  static LvFormatter<double> _formatterFor(_Stats s) {
    final double step = s.high > s.low
        ? LvTicks.step(s.low, s.high, count: 5)
        : LvTicks.step(0, s.high.abs(), count: 5);
    return LvNumberFormatter(decimals: LvNumberFormatter.decimalsFor(step));
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    final String label = _semanticLabel ?? describe();
    if (label.isEmpty) return;
    config
      ..isSemanticBoundary = true
      ..isImage = true
      ..label = label
      ..textDirection = _textDirection;
  }
}

/// What one full read of a sparkline's points found.
final class _Stats {
  const _Stats({
    required this.count,
    required this.minX,
    required this.maxX,
    required this.first,
    required this.last,
    required this.low,
    required this.lowIndex,
    required this.high,
    required this.highIndex,
    required this.average,
  });

  static const _Stats empty = _Stats(
    count: 0,
    minX: 0,
    maxX: 0,
    first: double.nan,
    last: double.nan,
    low: double.nan,
    lowIndex: -1,
    high: double.nan,
    highIndex: -1,
    average: double.nan,
  );

  final int count;
  final double minX;
  final double maxX;
  final double first;
  final double last;
  final double low;
  final int lowIndex;
  final double high;
  final int highIndex;
  final double average;

  /// Whether any y is a finite number.
  bool get hasValues => lowIndex >= 0;
}
