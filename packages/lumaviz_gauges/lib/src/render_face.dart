import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis.dart';
import 'geometry.dart';
import 'render_layer.dart';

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
class RenderGaugeFace extends RenderGaugeFaceBox {
  /// Creates the render object.
  RenderGaugeFace({
    required this._axes,
    required this._pads,
    required super.theme,
    required super.textScaler,
    required super.textDirection,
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

  RadialFrame _frame = const RadialFrame(Offset.zero, 0);
  List<_AxisFace> _faces = const <_AxisFace>[];

  /// Where the gauge sits, from the last layout.
  RadialFrame get frame => _frame;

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
    _frame = RadialFrame.fit(size, _axes, _pads);
    disposeLabels();
    _faces = <_AxisFace>[for (final LvArcAxis a in _axes) _layoutAxis(a)];
  }

  _AxisFace _layoutAxis(LvArcAxis axis) {
    final ArcScale scale = ArcScale(axis);
    final double outer = axis.radius * _frame.radius;
    final double line = axis.lineWidth ?? theme.axisLineWidth;
    // Without a line, ticks start at the axis's outer edge.
    final double lineInner = outer - (axis.showAxisLine ? line : 0);
    final bool ticks = axis.showTicks && scale.ticks.isNotEmpty;
    final (double tickIn, double tickOut) = ticks
        ? arcTickReach(axis.tickPosition, theme.tickLength)
        : (0.0, 0.0);
    final bool outside = axis.labelPosition == LvGaugeLabelPosition.outside;
    final double labelStart = outside
        ? outer + tickOut + theme.labelGap
        : lineInner - tickIn - theme.labelGap;
    final TextStyle style = theme.labelStyle.merge(axis.labelStyle);
    final List<GaugeLabel> labels = <GaugeLabel>[
      if (axis.showLabels)
        for (final double t in scale.ticks)
          _place(scale, t, style, labelStart, outside),
    ];
    return _AxisFace(
      scale: scale,
      outer: outer,
      line: line,
      lineInner: lineInner,
      shown: thinLabels(labels, theme.labelGap),
    );
  }

  GaugeLabel _place(
    ArcScale scale,
    double tick,
    TextStyle style,
    double start,
    bool outside,
  ) {
    final TextPainter painter = label(scale.format(tick), style);
    final Offset dir = direction(scale.angleOf(tick));
    // Move the label in (or out) until its edge, not its centre, touches the
    // circle, but never past the centre on a gauge too small for its labels.
    final double half =
        dir.dx.abs() * painter.width / 2 + dir.dy.abs() * painter.height / 2;
    final double distance = outside ? start + half : math.max(0, start - half);
    return GaugeLabel(
      painter,
      Rect.fromCenter(
        center: _frame.center + dir * distance,
        width: painter.width,
        height: painter.height,
      ),
    );
  }

  @override
  void paintFace(Canvas canvas) {
    for (final _AxisFace face in _faces) {
      _paintAxis(canvas, face);
    }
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
          ..color = axis.lineColor ?? theme.axisLineColor,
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
          ..color = band.color ?? theme.rangeColor(i),
      );
    }
    if (axis.showTicks) {
      _paintTicks(
        canvas,
        face,
        face.scale.minorTicks,
        theme.minorTickLength,
        Paint()
          ..strokeWidth = theme.minorTickWidth
          ..color = theme.minorTickColor,
      );
      _paintTicks(
        canvas,
        face,
        face.scale.ticks,
        theme.tickLength,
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
    double length,
    Paint paint,
  ) {
    final double inner = face.lineInner;
    final double outer = face.outer;
    final (double from, double to) = switch (face.scale.axis.tickPosition) {
      LvGaugeTickPosition.inside => (inner, math.max(0.0, inner - length)),
      LvGaugeTickPosition.outside => (outer, outer + length),
      LvGaugeTickPosition.cross => (
        math.max(0.0, inner - length / 2),
        outer + length / 2,
      ),
    };
    for (final double v in values) {
      final double angle = face.scale.angleOf(v);
      canvas.drawLine(
        _frame.point(angle, from),
        _frame.point(angle, to),
        paint,
      );
    }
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
    required this.lineInner,
    required this.shown,
  });

  final ArcScale scale;

  /// The radius of the axis line's outer edge.
  final double outer;

  /// The axis line's width.
  final double line;

  /// The radius of the axis line's inner edge, or of its outer edge when
  /// the line is hidden.
  final double lineInner;

  /// The labels left after thinning.
  final List<GaugeLabel> shown;
}
