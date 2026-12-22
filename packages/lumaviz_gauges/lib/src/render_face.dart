import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis.dart';
import 'geometry.dart';

/// The static part of a radial gauge: axis lines, range bands, ticks and
/// labels.
class GaugeFace extends LeafRenderObjectWidget {
  /// Creates a face.
  const GaugeFace({
    super.key,
    required this.axes,
    required this.pads,
    required this.theme,
    required this.textScaler,
    required this.textDirection,
  });

  /// The axes to draw.
  final List<LvArcAxis> axes;

  /// How far each axis's bands and pointers reach outside its line.
  final List<double> pads;

  /// The gauge tokens.
  final LvGaugeThemeData theme;

  /// Scales label text.
  final TextScaler textScaler;

  /// The direction of label text.
  final TextDirection textDirection;

  @override
  RenderGaugeFace createRenderObject(BuildContext context) => RenderGaugeFace(
    axes: axes,
    pads: pads,
    theme: theme,
    textScaler: textScaler,
    textDirection: textDirection,
  );

  @override
  void updateRenderObject(BuildContext context, RenderGaugeFace renderObject) {
    renderObject
      ..axes = axes
      ..pads = pads
      ..theme = theme
      ..textScaler = textScaler
      ..textDirection = textDirection;
  }
}

/// Paints a [GaugeFace] in a layer of its own, so that pointers moving above
/// it never repaint it.
///
/// Labels are laid out here, once per layout; there is no widget per tick
/// or label.
class RenderGaugeFace extends RenderBox {
  /// Creates the render object.
  RenderGaugeFace({
    required this._axes,
    required this._pads,
    required this._theme,
    required this._textScaler,
    required this._textDirection,
  });

  /// The axes to draw.
  List<LvArcAxis> get axes => _axes;
  List<LvArcAxis> _axes;
  set axes(List<LvArcAxis> value) {
    if (listEquals(value, _axes)) return;
    _axes = value;
    markNeedsLayout();
  }

  /// How far each axis's bands and pointers reach outside its line.
  List<double> get pads => _pads;
  List<double> _pads;
  set pads(List<double> value) {
    if (listEquals(value, _pads)) return;
    _pads = value;
    markNeedsLayout();
  }

  /// The gauge tokens.
  LvGaugeThemeData get theme => _theme;
  LvGaugeThemeData _theme;
  set theme(LvGaugeThemeData value) {
    if (value == _theme) return;
    _theme = value;
    markNeedsLayout();
  }

  /// Scales label text.
  TextScaler get textScaler => _textScaler;
  TextScaler _textScaler;
  set textScaler(TextScaler value) {
    if (value == _textScaler) return;
    _textScaler = value;
    markNeedsLayout();
  }

  /// The direction of label text.
  TextDirection get textDirection => _textDirection;
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  RadialFrame _frame = const RadialFrame(Offset.zero, 0);
  List<_AxisFace> _faces = const <_AxisFace>[];

  /// Where the gauge sits, from the last layout.
  RadialFrame get frame => _frame;

  /// The labels each axis shows, after thinning.
  @visibleForTesting
  List<List<String>> get debugLabels => <List<String>>[
    for (final _AxisFace f in _faces)
      <String>[for (final _Label l in f.shown) l.painter.plainText],
  ];

  /// How many times this has painted.
  @visibleForTesting
  int get debugPaintCount => _debugPaintCount;
  int _debugPaintCount = 0;

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.biggest;

  @override
  void performLayout() {
    _frame = RadialFrame.fit(size, _axes, _pads);
    _disposeLabels();
    _faces = <_AxisFace>[for (final LvArcAxis a in _axes) _layoutAxis(a)];
  }

  _AxisFace _layoutAxis(LvArcAxis axis) {
    final ArcScale scale = ArcScale(axis);
    final double outer = axis.radius * _frame.radius;
    final double line = axis.lineWidth ?? _theme.axisLineWidth;
    final double tickStart = outer - (axis.showAxisLine ? line : 0);
    final bool ticks = axis.showTicks && scale.ticks.isNotEmpty;
    final double labelStart =
        tickStart - (ticks ? _theme.tickLength : 0) - _theme.labelGap;
    final TextStyle style = _theme.labelStyle.merge(axis.labelStyle);
    final List<_Label> labels = <_Label>[
      if (axis.showLabels)
        for (final double t in scale.ticks) _place(scale, t, style, labelStart),
    ];
    return _AxisFace(
      scale: scale,
      outer: outer,
      line: line,
      tickStart: tickStart,
      labels: labels,
      shown: _thin(labels),
    );
  }

  _Label _place(ArcScale scale, double tick, TextStyle style, double start) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: scale.format(tick), style: style),
      textDirection: _textDirection,
      textScaler: _textScaler,
      maxLines: 1,
    )..layout();
    final Offset dir = direction(scale.angleOf(tick));
    // Move the label in until its edge, not its centre, touches the circle,
    // but never past the centre on a gauge too small for its labels.
    final double half =
        dir.dx.abs() * painter.width / 2 + dir.dy.abs() * painter.height / 2;
    return _Label(
      painter,
      Rect.fromCenter(
        center: _frame.center + dir * math.max(0, start - half),
        width: painter.width,
        height: painter.height,
      ),
    );
  }

  /// Every k-th label, for the smallest k at which none overlap.
  List<_Label> _thin(List<_Label> labels) {
    final double gap = _theme.labelGap / 2;
    for (int k = 1; k < labels.length; k++) {
      bool fits = true;
      for (int j = k; j < labels.length && fits; j += k) {
        fits = !labels[j - k].rect.inflate(gap).overlaps(labels[j].rect);
      }
      if (fits) {
        return <_Label>[for (int j = 0; j < labels.length; j += k) labels[j]];
      }
    }
    return labels.take(1).toList();
  }

  void _disposeLabels() {
    for (final _AxisFace f in _faces) {
      for (final _Label l in f.labels) {
        l.painter.dispose();
      }
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    assert(() {
      _debugPaintCount++;
      return true;
    }());
    final Canvas canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    for (final _AxisFace face in _faces) {
      _paintAxis(canvas, face);
    }
    canvas.restore();
  }

  void _paintAxis(Canvas canvas, _AxisFace face) {
    final LvArcAxis axis = face.scale.axis;
    final Offset center = _frame.center;
    final double track = face.outer - face.line / 2;
    if (axis.showAxisLine && face.line > 0) {
      drawArc(
        canvas,
        center,
        track,
        axis.startAngle,
        axis.startAngle + axis.sweepAngle,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = face.line
          ..color = axis.lineColor ?? _theme.axisLineColor,
      );
    }
    for (int i = 0; i < axis.ranges.length; i++) {
      final LvRangeBand band = axis.ranges[i];
      drawArc(
        canvas,
        center,
        track - band.offset,
        face.scale.angleOf(band.from),
        face.scale.angleOf(band.to),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = band.thickness ?? face.line
          ..color = band.color ?? _theme.rangeColor(i),
      );
    }
    if (axis.showTicks) {
      _paintTicks(
        canvas,
        face,
        face.scale.minorTicks,
        _theme.minorTickLength,
        Paint()
          ..strokeWidth = _theme.minorTickWidth
          ..color = _theme.minorTickColor,
      );
      _paintTicks(
        canvas,
        face,
        face.scale.ticks,
        _theme.tickLength,
        Paint()
          ..strokeWidth = _theme.tickWidth
          ..color = _theme.tickColor,
      );
    }
    for (final _Label label in face.shown) {
      label.painter.paint(canvas, label.rect.topLeft);
    }
  }

  void _paintTicks(
    Canvas canvas,
    _AxisFace face,
    List<double> values,
    double length,
    Paint paint,
  ) {
    final double from = face.tickStart;
    final double to = math.max(0, from - length);
    for (final double v in values) {
      final double angle = face.scale.angleOf(v);
      canvas.drawLine(
        _frame.point(angle, from),
        _frame.point(angle, to),
        paint,
      );
    }
  }

  @override
  void dispose() {
    _disposeLabels();
    super.dispose();
  }
}

/// Strokes the arc of [radius] around [center] from [from] to [to] degrees,
/// if it has a length.
void drawArc(
  Canvas canvas,
  Offset center,
  double radius,
  double from,
  double to,
  Paint paint,
) {
  if (radius <= 0 || from == to) return;
  canvas.drawArc(
    Rect.fromCircle(center: center, radius: radius),
    canvasRadians(from),
    radians(to - from),
    false,
    paint,
  );
}

/// One axis laid out.
final class _AxisFace {
  _AxisFace({
    required this.scale,
    required this.outer,
    required this.line,
    required this.tickStart,
    required this.labels,
    required this.shown,
  });

  final ArcScale scale;

  /// The radius of the axis line's outer edge.
  final double outer;

  /// The axis line's width.
  final double line;

  /// The radius where ticks start.
  final double tickStart;

  /// Every label, laid out.
  final List<_Label> labels;

  /// The labels left after thinning.
  final List<_Label> shown;
}

final class _Label {
  _Label(this.painter, this.rect);

  final TextPainter painter;
  final Rect rect;
}
