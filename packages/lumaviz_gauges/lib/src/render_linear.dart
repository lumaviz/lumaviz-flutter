import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis.dart';
import 'linear_geometry.dart';
import 'pointer.dart';
import 'render_layer.dart';

/// The static part of a linear gauge: axis lines, range bands, ticks and
/// labels.
class LinearGaugeFace extends LeafRenderObjectWidget {
  /// Creates a face.
  const LinearGaugeFace({
    super.key,
    required this.axes,
    required this.metrics,
    required this.theme,
    required this.textScaler,
    required this.textDirection,
  });

  /// The axes to draw.
  final List<LvLinearAxis> axes;

  /// Where the axes go, across and along their lines.
  final LinearMetrics metrics;

  /// The gauge tokens.
  final LvGaugeThemeData theme;

  /// Scales label text.
  final TextScaler textScaler;

  /// The direction of label text, and of horizontal axes.
  final TextDirection textDirection;

  @override
  RenderLinearGaugeFace createRenderObject(BuildContext context) =>
      RenderLinearGaugeFace(
        axes: axes,
        metrics: metrics,
        theme: theme,
        textScaler: textScaler,
        textDirection: textDirection,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLinearGaugeFace renderObject,
  ) {
    renderObject
      ..axes = axes
      ..metrics = metrics
      ..theme = theme
      ..textScaler = textScaler
      ..textDirection = textDirection;
  }
}

/// Paints a [LinearGaugeFace] in a layer of its own, so that pointers moving
/// above it never repaint it.
///
/// Labels are laid out here, once per layout; there is no widget per tick
/// or label.
class RenderLinearGaugeFace extends RenderGaugeFaceBox {
  /// Creates the render object.
  RenderLinearGaugeFace({
    required this._axes,
    required this._metrics,
    required super.theme,
    required super.textScaler,
    required super.textDirection,
  });

  /// The axes to draw.
  List<LvLinearAxis> get axes => _axes;
  List<LvLinearAxis> _axes;
  set axes(List<LvLinearAxis> value) {
    if (listEquals(value, _axes)) return;
    _axes = value;
    markNeedsLayout();
  }

  /// Where the axes go, across and along their lines.
  LinearMetrics get metrics => _metrics;
  LinearMetrics _metrics;
  set metrics(LinearMetrics value) {
    if (value == _metrics) return;
    _metrics = value;
    markNeedsLayout();
  }

  LinearFrame _frame = const LinearFrame(Axis.horizontal, 0, 0, <double>[]);
  List<_AxisFace> _faces = const <_AxisFace>[];

  /// Where the axis lines sit, from the last layout.
  LinearFrame get frame => _frame;

  /// The labels each axis shows, after thinning.
  @visibleForTesting
  List<List<String>> get debugLabels => <List<String>>[
    for (final _AxisFace f in _faces)
      <String>[for (final GaugeLabel l in f.shown) l.painter.plainText],
  ];

  /// Where each axis's shown labels are, after thinning.
  @visibleForTesting
  List<List<Rect>> get debugLabelRects => <List<Rect>>[
    for (final _AxisFace f in _faces)
      <Rect>[for (final GaugeLabel l in f.shown) l.rect],
  ];

  @override
  void performLayout() {
    _frame = _metrics.frame(size);
    disposeLabels();
    _faces = <_AxisFace>[for (int i = 0; i < _axes.length; i++) _layoutAxis(i)];
  }

  _AxisFace _layoutAxis(int i) {
    final LvLinearAxis axis = _axes[i];
    final LinearAxisScale scale = LinearAxisScale(
      axis,
      reversed: isReversed(axis, _metrics.orientation, textDirection),
    );
    final double line = lineWidthOf(axis, theme.axisLineWidth);
    final bool ticks = axis.showTicks && scale.ticks.isNotEmpty;
    final double start = labelStart(axis, line, theme, ticks);
    final bool inside = axis.labelPosition == LvGaugeLabelPosition.inside;
    final double cross = _frame.lines[i];
    final TextStyle style = theme.labelStyle.merge(axis.labelStyle);
    final List<GaugeLabel> labels = <GaugeLabel>[];
    if (axis.showLabels) {
      for (final double t in scale.ticks) {
        final TextPainter painter = label(scale.format(t), style);
        final double main = _frame.along(scale.fractionOf(t), scale.reversed);
        final double w = painter.width;
        final double h = painter.height;
        final Rect rect = _metrics.orientation == Axis.horizontal
            ? Rect.fromLTWH(
                main - w / 2,
                inside ? cross + start : cross - start - h,
                w,
                h,
              )
            : Rect.fromLTWH(
                inside ? cross + start : cross - start - w,
                main - h / 2,
                w,
                h,
              );
        labels.add(GaugeLabel(painter, rect));
      }
    }
    return _AxisFace(
      scale: scale,
      line: line,
      cross: cross,
      shown: thinLabels(labels, theme.labelGap),
    );
  }

  @override
  void paintFace(Canvas canvas) {
    for (final _AxisFace face in _faces) {
      _paintAxis(canvas, face);
    }
  }

  void _paintAxis(Canvas canvas, _AxisFace face) {
    final LinearAxisScale scale = face.scale;
    final LvLinearAxis axis = scale.axis;
    final double c = face.cross;
    if (axis.showAxisLine && face.line > 0) {
      canvas.drawLine(
        _frame.point(_frame.start, c),
        _frame.point(_frame.end, c),
        Paint()
          ..strokeWidth = face.line
          ..color = axis.lineColor ?? theme.axisLineColor,
      );
    }
    for (int i = 0; i < axis.ranges.length; i++) {
      final LvRangeBand band = axis.ranges[i];
      final double from = _frame.along(
        scale.fractionOf(band.from),
        scale.reversed,
      );
      final double to = _frame.along(scale.fractionOf(band.to), scale.reversed);
      final double width = band.thickness ?? face.line;
      if (from == to || width <= 0) continue;
      canvas.drawLine(
        _frame.point(from, c + band.offset),
        _frame.point(to, c + band.offset),
        Paint()
          ..strokeWidth = width
          ..color = band.color ?? theme.rangeColor(i),
      );
    }
    if (axis.showTicks) {
      _paintTicks(
        canvas,
        face,
        scale.minorTicks,
        tickSpan(axis.tickPosition, face.line, theme.minorTickLength),
        Paint()
          ..strokeWidth = theme.minorTickWidth
          ..color = theme.minorTickColor,
      );
      _paintTicks(
        canvas,
        face,
        scale.ticks,
        tickSpan(axis.tickPosition, face.line, theme.tickLength),
        Paint()
          ..strokeWidth = theme.tickWidth
          ..color = theme.tickColor,
      );
    }
    for (final GaugeLabel label in face.shown) {
      label.painter.paint(canvas, label.rect.topLeft);
    }
  }

  void _paintTicks(
    Canvas canvas,
    _AxisFace face,
    List<double> values,
    (double, double) span,
    Paint paint,
  ) {
    final LinearAxisScale scale = face.scale;
    final double near = face.cross + span.$1;
    final double far = face.cross + span.$2;
    for (final double v in values) {
      final double main = _frame.along(scale.fractionOf(v), scale.reversed);
      canvas.drawLine(_frame.point(main, near), _frame.point(main, far), paint);
    }
  }
}

/// One axis laid out.
final class _AxisFace {
  _AxisFace({
    required this.scale,
    required this.line,
    required this.cross,
    required this.shown,
  });

  final LinearAxisScale scale;

  /// The axis line's width.
  final double line;

  /// The cross coordinate of the line's middle.
  final double cross;

  /// The labels left after thinning.
  final List<GaugeLabel> shown;
}

/// The live part of a linear gauge: its pointers.
class LinearGaugePointers extends LeafRenderObjectWidget {
  /// Creates the pointer layer.
  const LinearGaugePointers({
    super.key,
    required this.axes,
    required this.metrics,
    required this.textDirection,
    required this.pointers,
    required this.from,
    required this.to,
    required this.progress,
    required this.theme,
    this.focused,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
  });

  /// The gauge's axes.
  final List<LvLinearAxis> axes;

  /// Where the axes go, across and along their lines.
  final LinearMetrics metrics;

  /// The direction of horizontal axes.
  final TextDirection textDirection;

  /// The pointers, in paint order.
  final List<LvPointer> pointers;

  /// Each pointer's value when the running animation started.
  final List<double> from;

  /// Each pointer's value when the running animation ends.
  final List<double> to;

  /// How far the animation has run, from 0 to 1.
  final Animation<double> progress;

  /// The gauge tokens.
  final LvGaugeThemeData theme;

  /// The pointer with keyboard focus, which gets a ring.
  final int? focused;

  /// Called when a drag on a draggable pointer starts.
  final PointerCallback? onDragStart;

  /// Called as the drag moves, with the value under the finger.
  final PointerValueCallback? onDragUpdate;

  /// Called when the drag ends.
  final PointerCallback? onDragEnd;

  @override
  RenderLinearGaugePointers createRenderObject(BuildContext context) =>
      RenderLinearGaugePointers(
        axes: axes,
        metrics: metrics,
        textDirection: textDirection,
        pointers: pointers,
        from: from,
        to: to,
        progress: progress,
        theme: theme,
        focused: focused,
        onDragStart: onDragStart,
        onDragUpdate: onDragUpdate,
        onDragEnd: onDragEnd,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLinearGaugePointers renderObject,
  ) {
    renderObject
      ..axes = axes
      ..metrics = metrics
      ..textDirection = textDirection
      ..pointers = pointers
      ..from = from
      ..to = to
      ..progress = progress
      ..theme = theme
      ..focused = focused
      ..onDragStart = onDragStart
      ..onDragUpdate = onDragUpdate
      ..onDragEnd = onDragEnd;
  }
}

/// Paints a [LinearGaugePointers] in a layer of its own, and lets the user
/// drag its markers and bars along their axes.
///
/// Needles are left out: they belong to radial gauges.
class RenderLinearGaugePointers extends RenderGaugePointerBox {
  /// Creates the render object.
  RenderLinearGaugePointers({
    required this._axes,
    required this._metrics,
    required this._textDirection,
    required super.pointers,
    required super.from,
    required super.to,
    required super.progress,
    required super.theme,
    super.focused,
    super.onDragStart,
    super.onDragUpdate,
    super.onDragEnd,
  });

  /// The gauge's axes.
  List<LvLinearAxis> get axes => _axes;
  List<LvLinearAxis> _axes;
  set axes(List<LvLinearAxis> value) {
    if (listEquals(value, _axes)) return;
    _axes = value;
    markNeedsLayout();
  }

  /// Where the axes go, across and along their lines.
  LinearMetrics get metrics => _metrics;
  LinearMetrics _metrics;
  set metrics(LinearMetrics value) {
    if (value == _metrics) return;
    _metrics = value;
    markNeedsLayout();
  }

  /// The direction of horizontal axes.
  TextDirection get textDirection => _textDirection;
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  LinearFrame _frame = const LinearFrame(Axis.horizontal, 0, 0, <double>[]);
  List<LinearAxisScale> _scales = const <LinearAxisScale>[];

  /// Where the axis lines sit, from the last layout.
  LinearFrame get frame => _frame;

  @override
  void performLayout() {
    _frame = _metrics.frame(size);
    _scales = <LinearAxisScale>[
      for (final LvLinearAxis a in _axes)
        LinearAxisScale(
          a,
          reversed: isReversed(a, _metrics.orientation, _textDirection),
        ),
    ];
  }

  @override
  LinearAxisScale scaleOf(int axisIndex) => _scales[axisIndex];

  @override
  bool canGrab(LvPointer pointer) =>
      pointer.draggable && pointer is! LvGaugeNeedle;

  double _lineOf(int axisIndex) =>
      lineWidthOf(_axes[axisIndex], theme.axisLineWidth);

  /// The main coordinate of [value] on the axis at [axisIndex].
  double _mainOf(int axisIndex, double value) {
    final LinearAxisScale scale = _scales[axisIndex];
    return _frame.along(scale.fractionOf(value), scale.reversed);
  }

  @override
  void paintPointer(Canvas canvas, int i) {
    final LvPointer pointer = pointers[i];
    final int axis = pointer.axisIndex;
    final double cross = _frame.lines[axis];
    switch (pointer) {
      case LvGaugeBar():
        final double origin = _mainOf(axis, pointer.origin ?? _axes[axis].min);
        final double end = _mainOf(axis, valueOf(i));
        final double width = pointer.thickness ?? _lineOf(axis);
        if (origin == end || width <= 0) return;
        final Offset p1 = _frame.point(origin, cross + pointer.offset);
        final Offset p2 = _frame.point(end, cross + pointer.offset);
        final Color color = pointer.color ?? theme.barColor;
        final LvGaugeBarPainter? painter = pointer.painter;
        if (painter != null) {
          painter(
            canvas,
            Path()
              ..moveTo(p1.dx, p1.dy)
              ..lineTo(p2.dx, p2.dy),
            width,
            color,
          );
          return;
        }
        canvas.drawLine(
          p1,
          p2,
          Paint()
            ..strokeWidth = width
            ..strokeCap = pointer.strokeCap
            ..color = color,
        );
      case LvGaugeMarker():
        final Offset at = _frame.point(
          _mainOf(axis, valueOf(i)),
          cross + pointer.offset,
        );
        canvas.save();
        canvas.translate(at.dx, at.dy);
        _orient(canvas, _scales[axis].reversed);
        paintMarker(canvas, pointer, pointer.color ?? theme.pointerColor);
        canvas.restore();
      case LvGaugeNeedle():
        break;
    }
  }

  /// Turns the canvas so that +x points the way values grow and −y points
  /// outwards: up on a horizontal gauge, left on a vertical one.
  void _orient(Canvas canvas, bool reversed) {
    if (_metrics.orientation == Axis.horizontal) {
      if (reversed) canvas.scale(-1, 1);
    } else {
      canvas.rotate(-math.pi / 2);
      if (!reversed) canvas.scale(-1, 1);
    }
  }

  /// Where pointer [i] is grabbed and ringed, and the size of that spot: a
  /// marker's centre, or a bar's end.
  @override
  (Offset, double) handle(int i) {
    final LvPointer pointer = pointers[i];
    final int axis = pointer.axisIndex;
    final double main = _mainOf(axis, valueOf(i));
    final double cross = _frame.lines[axis];
    return switch (pointer) {
      LvGaugeMarker(:final double offset, :final double size) => (
        _frame.point(main, cross + offset),
        size / 2,
      ),
      LvGaugeBar(:final double offset, :final double? thickness) => (
        _frame.point(main, cross + offset),
        (thickness ?? _lineOf(axis)) / 2,
      ),
      LvGaugeNeedle() => (_frame.point(main, cross), 0.0),
    };
  }

  @override
  double dragValue(int i, Offset position) {
    final LinearAxisScale scale = _scales[pointers[i].axisIndex];
    return scale.valueAt(_frame.fractionAt(position, scale.reversed));
  }
}
