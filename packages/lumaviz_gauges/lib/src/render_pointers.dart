import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis.dart';
import 'geometry.dart';
import 'pointer.dart';
import 'render_face.dart' show drawArc;
import 'render_layer.dart';

export 'render_layer.dart' show PointerCallback, PointerValueCallback;

/// The live part of a radial gauge: its pointers.
class GaugePointers extends LeafRenderObjectWidget {
  /// Creates the pointer layer.
  const GaugePointers({
    super.key,
    required this.axes,
    required this.pads,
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
  final List<LvArcAxis> axes;

  /// How far each axis's bands and pointers reach outside its line.
  final List<double> pads;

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
  RenderGaugePointers createRenderObject(BuildContext context) =>
      RenderGaugePointers(
        axes: axes,
        pads: pads,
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
    RenderGaugePointers renderObject,
  ) {
    renderObject
      ..axes = axes
      ..pads = pads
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

/// Paints a [GaugePointers] in a layer of its own, and lets the user drag
/// the draggable pointers.
///
/// While values animate, only this repaints: the face below keeps its
/// layer. A drag that starts on a draggable pointer wins over scrolling
/// parents at once, as grabbing a handle should.
class RenderGaugePointers extends RenderGaugePointerBox {
  /// Creates the render object.
  RenderGaugePointers({
    required this._axes,
    required this._pads,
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
  List<ArcScale> _scales = const <ArcScale>[];
  ArcDrag? _drag;

  @override
  void performLayout() {
    _frame = RadialFrame.fit(size, _axes, _pads);
    _scales = <ArcScale>[for (final LvArcAxis a in _axes) ArcScale(a)];
  }

  @override
  ArcScale scaleOf(int axisIndex) => _scales[axisIndex];

  double _lineOf(LvArcAxis axis) => axis.lineWidth ?? theme.axisLineWidth;

  /// The radius of the middle of [axis]'s line.
  double _track(LvArcAxis axis) =>
      axis.radius * _frame.radius - _lineOf(axis) / 2;

  @override
  void paintPointer(Canvas canvas, int i) {
    final LvPointer pointer = pointers[i];
    final ArcScale scale = _scales[pointer.axisIndex];
    final LvArcAxis axis = scale.axis;
    final double angle = scale.angleOf(valueOf(i));
    switch (pointer) {
      case LvGaugeBar():
        final double radius = _track(axis) - pointer.offset;
        final double from = scale.angleOf(pointer.origin ?? axis.min);
        final double thickness = pointer.thickness ?? _lineOf(axis);
        final Color color = pointer.color ?? theme.barColor;
        final LvGaugeBarPainter? painter = pointer.painter;
        if (painter == null) {
          drawArc(
            canvas,
            _frame.center,
            radius,
            from,
            angle,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = thickness
              ..strokeCap = pointer.strokeCap
              ..color = color,
          );
        } else if (radius > 0 && from != angle) {
          painter(
            canvas,
            Path()..addArc(
              Rect.fromCircle(center: _frame.center, radius: radius),
              canvasRadians(from),
              radians(angle - from),
            ),
            thickness,
            color,
          );
        }
      case LvGaugeMarker():
        _turn(
          canvas,
          _frame.point(angle, _track(axis) - pointer.offset),
          angle,
          axis,
        );
        paintMarker(canvas, pointer, pointer.color ?? theme.pointerColor);
        canvas.restore();
      case LvGaugeNeedle():
        final Color color = pointer.color ?? theme.pointerColor;
        final double outer = axis.radius * _frame.radius;
        final double length = pointer.length * outer;
        _turn(canvas, _frame.center, angle, axis);
        final LvPointerPainter? painter = pointer.painter;
        if (painter != null) {
          painter(canvas, Size(pointer.width, length), color);
        } else {
          final Paint paint = Paint()..color = color;
          final double tail = pointer.tailLength * outer;
          final double half = pointer.width / 2;
          canvas.drawPath(
            Path()
              ..moveTo(0, -length)
              ..lineTo(half, tail)
              ..lineTo(-half, tail)
              ..close(),
            paint,
          );
          if (pointer.hubRadius > 0) {
            canvas.drawCircle(Offset.zero, pointer.hubRadius, paint);
          }
        }
        canvas.restore();
    }
  }

  /// Saves the canvas, then moves it to [origin] and turns it so that −y
  /// points outwards at [angle] and +x the way [axis]'s values increase.
  /// The caller restores it.
  void _turn(Canvas canvas, Offset origin, double angle, LvArcAxis axis) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.rotate(radians(angle));
    if (axis.sweepAngle < 0) canvas.scale(-1, 1);
  }

  /// Where pointer [i] is grabbed and ringed, and the size of that spot: a
  /// needle's tip, a marker's centre, or a bar's end.
  @override
  (Offset, double) handle(int i) {
    final LvPointer pointer = pointers[i];
    final LvArcAxis axis = _axes[pointer.axisIndex];
    final double angle = _scales[pointer.axisIndex].angleOf(valueOf(i));
    return switch (pointer) {
      LvGaugeNeedle(:final double length, :final double width) => (
        _frame.point(angle, length * axis.radius * _frame.radius),
        math.max(width, 6),
      ),
      LvGaugeMarker(:final double offset, :final double size) => (
        _frame.point(angle, _track(axis) - offset),
        size / 2,
      ),
      LvGaugeBar(:final double offset, :final double? thickness) => (
        _frame.point(angle, _track(axis) - offset),
        (thickness ?? _lineOf(axis)) / 2,
      ),
    };
  }

  /// How far [position] is from what grabs pointer [i]: the whole length of
  /// a needle, or the handle of the others.
  @override
  double distanceTo(int i, Offset position) {
    final LvPointer pointer = pointers[i];
    if (pointer is LvGaugeNeedle) {
      final double outer = _axes[pointer.axisIndex].radius * _frame.radius;
      final double angle = _scales[pointer.axisIndex].angleOf(valueOf(i));
      return _distanceToSegment(
        position,
        _frame.point(angle, -pointer.tailLength * outer),
        _frame.point(angle, pointer.length * outer),
      );
    }
    return super.distanceTo(i, position);
  }

  // A needle always has a length, so ab is never zero; if the gauge has no
  // room at all, the distance is NaN, which is never within reach.
  static double _distanceToSegment(Offset p, Offset a, Offset b) {
    final Offset ab = b - a;
    final double along = (p - a).dx * ab.dx + (p - a).dy * ab.dy;
    final double t = (along / ab.distanceSquared).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }

  @override
  void startDrag(int i, Offset position) {
    final LvArcAxis axis = _axes[pointers[i].axisIndex];
    _drag = ArcDrag(
      axis.startAngle,
      axis.sweepAngle,
      angleOf(position - _frame.center),
    );
  }

  @override
  double dragValue(int i, Offset position) {
    final ArcDrag drag = _drag!..update(angleOf(position - _frame.center));
    return _scales[pointers[i].axisIndex].valueAt(drag.fraction);
  }

  @override
  void endDrag() => _drag = null;
}
