import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'
    show
        MouseCursor,
        MouseTrackerAnnotation,
        PointerEnterEventListener,
        PointerExitEventListener,
        SystemMouseCursors;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis.dart';
import 'geometry.dart';
import 'pointer.dart';
import 'render_face.dart' show drawArc;

/// Called with the index of a pointer in the gauge's list.
typedef PointerCallback = void Function(int pointer);

/// Called with the index of a pointer and the value under the finger.
typedef PointerValueCallback = void Function(int pointer, double value);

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
class RenderGaugePointers extends RenderBox implements MouseTrackerAnnotation {
  /// Creates the render object.
  RenderGaugePointers({
    required this._axes,
    required this._pads,
    required this._pointers,
    required this._from,
    required this._to,
    required this._progress,
    required this._theme,
    this._focused,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
  }) {
    _grab = _GrabRecognizer(debugOwner: this)
      ..onStart = _startDrag
      ..onUpdate = _updateDrag
      ..onEnd = _endDrag;
  }

  /// The radius around a pointer's handle that a touch grabs it within: half
  /// of the 48 logical pixel minimum touch target.
  static const double hitRadius = 24;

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

  /// The pointers, in paint order.
  List<LvPointer> get pointers => _pointers;
  List<LvPointer> _pointers;
  set pointers(List<LvPointer> value) {
    if (listEquals(value, _pointers)) return;
    _pointers = value;
    final int? active = _active;
    if (active != null &&
        (active >= value.length || !value[active].draggable)) {
      _endDrag();
    }
    markNeedsPaint();
  }

  /// Each pointer's value when the running animation started.
  List<double> get from => _from;
  List<double> _from;
  set from(List<double> value) {
    if (listEquals(value, _from)) return;
    _from = value;
    markNeedsPaint();
  }

  /// Each pointer's value when the running animation ends.
  List<double> get to => _to;
  List<double> _to;
  set to(List<double> value) {
    if (listEquals(value, _to)) return;
    _to = value;
    markNeedsPaint();
  }

  /// How far the animation has run.
  Animation<double> get progress => _progress;
  Animation<double> _progress;
  set progress(Animation<double> value) {
    if (identical(value, _progress)) return;
    if (attached) _progress.removeListener(markNeedsPaint);
    _progress = value;
    if (attached) _progress.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  /// The gauge tokens.
  LvGaugeThemeData get theme => _theme;
  LvGaugeThemeData _theme;
  set theme(LvGaugeThemeData value) {
    if (value == _theme) return;
    _theme = value;
    markNeedsLayout();
  }

  /// The pointer with keyboard focus.
  int? get focused => _focused;
  int? _focused;
  set focused(int? value) {
    if (value == _focused) return;
    _focused = value;
    markNeedsPaint();
  }

  /// Called when a drag on a draggable pointer starts.
  PointerCallback? onDragStart;

  /// Called as the drag moves, with the value under the finger.
  PointerValueCallback? onDragUpdate;

  /// Called when the drag ends.
  PointerCallback? onDragEnd;

  late final _GrabRecognizer _grab;
  RadialFrame _frame = const RadialFrame(Offset.zero, 0);
  List<ArcScale> _scales = const <ArcScale>[];

  /// The values drawn now, part way through any animation.
  @visibleForTesting
  List<double> get debugValues => <double>[
    for (int i = 0; i < _pointers.length; i++) _valueOf(i),
  ];

  /// How many times this has painted.
  @visibleForTesting
  int get debugPaintCount => _debugPaintCount;
  int _debugPaintCount = 0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _progress.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _progress.removeListener(markNeedsPaint);
    super.detach();
  }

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
    _scales = <ArcScale>[for (final LvArcAxis a in _axes) ArcScale(a)];
  }

  double _valueOf(int i) => _scales[_pointers[i].axisIndex].clamp(
    lerpDouble(_from[i], _to[i], _progress.value)!,
  );

  double _lineOf(LvArcAxis axis) => axis.lineWidth ?? _theme.axisLineWidth;

  /// The radius of the middle of [axis]'s line.
  double _track(LvArcAxis axis) =>
      axis.radius * _frame.radius - _lineOf(axis) / 2;

  @override
  void paint(PaintingContext context, Offset offset) {
    assert(() {
      _debugPaintCount++;
      return true;
    }());
    final Canvas canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    for (int i = 0; i < _pointers.length; i++) {
      _paintPointer(canvas, i);
    }
    final int? focused = _focused;
    if (focused != null && focused < _pointers.length) {
      final (Offset at, double radius) = _handle(focused);
      canvas.drawCircle(
        at,
        radius + 3,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = _theme.focusColor,
      );
    }
    canvas.restore();
  }

  void _paintPointer(Canvas canvas, int i) {
    final LvPointer pointer = _pointers[i];
    final ArcScale scale = _scales[pointer.axisIndex];
    final LvArcAxis axis = scale.axis;
    final double angle = scale.angleOf(_valueOf(i));
    switch (pointer) {
      case LvGaugeBar():
        drawArc(
          canvas,
          _frame.center,
          _track(axis) - pointer.offset,
          scale.angleOf(pointer.origin ?? axis.min),
          angle,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = pointer.thickness ?? _lineOf(axis)
            ..strokeCap = pointer.strokeCap
            ..color = pointer.color ?? _theme.barColor,
        );
      case LvGaugeMarker():
        final Color color = pointer.color ?? _theme.pointerColor;
        _turned(
          canvas,
          _frame.point(angle, _track(axis) - pointer.offset),
          angle,
          axis,
          () {
            final LvPointerPainter? painter = pointer.painter;
            if (painter != null) {
              painter(canvas, Size.square(pointer.size), color);
            } else {
              _paintShape(canvas, pointer.shape, pointer.size, color);
            }
          },
        );
      case LvGaugeNeedle():
        final Color color = pointer.color ?? _theme.pointerColor;
        final double outer = axis.radius * _frame.radius;
        final double length = pointer.length * outer;
        _turned(canvas, _frame.center, angle, axis, () {
          final LvPointerPainter? painter = pointer.painter;
          if (painter != null) {
            painter(canvas, Size(pointer.width, length), color);
            return;
          }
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
        });
    }
  }

  /// Runs [paint] with the canvas moved to [origin] and turned so that −y
  /// points outwards at [angle] and +x the way [axis]'s values increase.
  void _turned(
    Canvas canvas,
    Offset origin,
    double angle,
    LvArcAxis axis,
    VoidCallback paint,
  ) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.rotate(radians(angle));
    if (axis.sweepAngle < 0) canvas.scale(-1, 1);
    paint();
    canvas.restore();
  }

  static void _paintShape(
    Canvas canvas,
    LvGaugeMarkerShape shape,
    double size,
    Color color,
  ) {
    final Paint paint = Paint()..color = color;
    final double h = size / 2;
    switch (shape) {
      case LvGaugeMarkerShape.circle:
        canvas.drawCircle(Offset.zero, h, paint);
      case LvGaugeMarkerShape.square:
        canvas.drawRect(Rect.fromLTRB(-h, -h, h, h), paint);
      case LvGaugeMarkerShape.diamond:
        canvas.drawPath(
          Path()
            ..moveTo(0, -h)
            ..lineTo(h, 0)
            ..lineTo(0, h)
            ..lineTo(-h, 0)
            ..close(),
          paint,
        );
      case LvGaugeMarkerShape.triangle:
        canvas.drawPath(
          Path()
            ..moveTo(0, -h)
            ..lineTo(h, h)
            ..lineTo(-h, h)
            ..close(),
          paint,
        );
    }
  }

  /// Where pointer [i] is grabbed and ringed, and the size of that spot: a
  /// needle's tip, a marker's centre, or a bar's end.
  (Offset, double) _handle(int i) {
    final LvPointer pointer = _pointers[i];
    final LvArcAxis axis = _axes[pointer.axisIndex];
    final double angle = _scales[pointer.axisIndex].angleOf(_valueOf(i));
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
  double _distanceTo(int i, Offset position) {
    final LvPointer pointer = _pointers[i];
    if (pointer is LvGaugeNeedle) {
      final double outer = _axes[pointer.axisIndex].radius * _frame.radius;
      final double angle = _scales[pointer.axisIndex].angleOf(_valueOf(i));
      return _distanceToSegment(
        position,
        _frame.point(angle, -pointer.tailLength * outer),
        _frame.point(angle, pointer.length * outer),
      );
    }
    return (position - _handle(i).$1).distance;
  }

  // A needle always has a length, so ab is never zero; if the gauge has no
  // room at all, the distance is NaN, which is never within reach.
  static double _distanceToSegment(Offset p, Offset a, Offset b) {
    final Offset ab = b - a;
    final double along = (p - a).dx * ab.dx + (p - a).dy * ab.dy;
    final double t = (along / ab.distanceSquared).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }

  /// The draggable pointer nearest [position] within reach, the later one
  /// when two are as near, or null.
  int? _pointerAt(Offset position) {
    int? best;
    double bestDistance = double.infinity;
    for (int i = 0; i < _pointers.length; i++) {
      if (!_pointers[i].draggable) continue;
      final double d = _distanceTo(i, position);
      if (d <= math.max(hitRadius, _handle(i).$2) && d <= bestDistance) {
        best = i;
        bestDistance = d;
      }
    }
    return best;
  }

  // The drag. A pointer down on a handle picks the pointer; the recognizer
  // then reports the drag.
  int? _pending;
  int? _active;
  ArcDrag? _drag;

  @override
  bool hitTestSelf(Offset position) => _pointerAt(position) != null;

  @override
  void handleEvent(PointerEvent event, covariant BoxHitTestEntry entry) {
    if (event is! PointerDownEvent || _active != null) return;
    _pending = _pointerAt(event.localPosition);
    if (_pending != null) _grab.addPointer(event);
  }

  void _startDrag(Offset position) {
    final int i = _pending!;
    final LvArcAxis axis = _axes[_pointers[i].axisIndex];
    _active = i;
    _drag = ArcDrag(
      axis.startAngle,
      axis.sweepAngle,
      angleOf(position - _frame.center),
    );
    onDragStart?.call(i);
  }

  void _updateDrag(Offset position) {
    final int? i = _active;
    if (i == null) return;
    final ArcDrag drag = _drag!..update(angleOf(position - _frame.center));
    onDragUpdate?.call(
      i,
      _scales[_pointers[i].axisIndex].valueAt(drag.fraction),
    );
  }

  void _endDrag() {
    final int? i = _active;
    _active = null;
    _drag = null;
    if (i != null) onDragEnd?.call(i);
  }

  @override
  PointerEnterEventListener? get onEnter => null;

  @override
  PointerExitEventListener? get onExit => null;

  @override
  MouseCursor get cursor =>
      _active == null ? SystemMouseCursors.grab : SystemMouseCursors.grabbing;

  @override
  bool get validForMouseTracker => attached;

  @override
  void dispose() {
    _grab.dispose();
    super.dispose();
  }
}

/// Takes a pointer as soon as it lands, and reports where it moves.
class _GrabRecognizer extends OneSequenceGestureRecognizer {
  _GrabRecognizer({super.debugOwner});

  ValueChanged<Offset>? onStart;
  ValueChanged<Offset>? onUpdate;
  VoidCallback? onEnd;

  Offset? _down;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    startTrackingPointer(event.pointer, event.transform);
    _down = event.localPosition;
    // Win the arena now, before a scrolling parent can claim the pointer.
    resolve(GestureDisposition.accepted);
  }

  @override
  void acceptGesture(int pointer) {
    final Offset? down = _down;
    if (down != null && onStart != null) {
      invokeCallback<void>('onStart', () => onStart!(down));
    }
  }

  @override
  void rejectGesture(int pointer) {
    stopTrackingPointer(pointer);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent && onUpdate != null) {
      invokeCallback<void>('onUpdate', () => onUpdate!(event.localPosition));
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      if (onEnd != null) invokeCallback<void>('onEnd', onEnd!);
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _down = null;
  }

  @override
  String get debugDescription => 'gauge pointer grab';
}
