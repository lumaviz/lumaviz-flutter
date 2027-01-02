import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, listEquals;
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

import 'geometry.dart';
import 'pointer.dart';

// What the radial and linear gauges' two layers have in common. Each gauge
// paints its face (axes, bands, ticks, labels) in one repaint boundary and
// its pointers in another, so a moving pointer never repaints the face.

/// The smallest area, in logical pixels square, that grabs a draggable
/// pointer and that screen readers show for it: the platform's minimum touch
/// target, 48 on Android, 44 on iOS, and elsewhere 24, the WCAG 2.2 minimum
/// target size.
double get gaugeTapTarget => switch (defaultTargetPlatform) {
  TargetPlatform.android || TargetPlatform.fuchsia => 48,
  TargetPlatform.iOS => 44,
  TargetPlatform.macOS || TargetPlatform.windows || TargetPlatform.linux => 24,
};

/// Called with the index of a pointer in the gauge's list.
typedef PointerCallback = void Function(int pointer);

/// Called with the index of a pointer and the value under the finger.
typedef PointerValueCallback = void Function(int pointer, double value);

/// A tick label laid out, and where it goes.
final class GaugeLabel {
  /// Creates a label.
  GaugeLabel(this.painter, this.rect);

  /// The laid-out text.
  final TextPainter painter;

  /// Where the text goes.
  final Rect rect;
}

/// Every k-th of [labels], for the smallest k at which none overlap with
/// [gap] between them, or just the first label when none fit.
List<GaugeLabel> thinLabels(List<GaugeLabel> labels, double gap) {
  final double half = gap / 2;
  for (int k = 1; k < labels.length; k++) {
    bool fits = true;
    for (int j = k; j < labels.length && fits; j += k) {
      fits = !labels[j - k].rect.inflate(half).overlaps(labels[j].rect);
    }
    if (fits) {
      return <GaugeLabel>[for (int j = 0; j < labels.length; j += k) labels[j]];
    }
  }
  return labels.take(1).toList();
}

/// [text] laid out on one line in [style].
TextPainter layoutLabel(
  String text,
  TextStyle style,
  TextDirection textDirection,
  TextScaler textScaler,
) => TextPainter(
  text: TextSpan(text: text, style: style),
  textDirection: textDirection,
  textScaler: textScaler,
  maxLines: 1,
)..layout();

/// The static layer of a gauge: a repaint boundary that lays out its
/// labels once per layout and paints them, the axis lines, bands and ticks.
///
/// There is no widget per tick or label.
abstract class RenderGaugeFaceBox extends RenderBox {
  /// Creates the face.
  RenderGaugeFaceBox({
    required this._theme,
    required this._textScaler,
    required this._textDirection,
  });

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

  final List<TextPainter> _painters = <TextPainter>[];

  /// [text] laid out in [style], kept until the next [disposeLabels].
  @protected
  TextPainter label(String text, TextStyle style) {
    final TextPainter painter = layoutLabel(
      text,
      style,
      _textDirection,
      _textScaler,
    );
    _painters.add(painter);
    return painter;
  }

  /// Lets go of every label laid out so far.
  @protected
  void disposeLabels() {
    for (final TextPainter painter in _painters) {
      painter.dispose();
    }
    _painters.clear();
  }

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
  void paint(PaintingContext context, Offset offset) {
    assert(() {
      _debugPaintCount++;
      return true;
    }());
    final Canvas canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    paintFace(canvas);
    canvas.restore();
  }

  /// Paints the face, with the canvas's origin at this box's top left.
  @protected
  void paintFace(Canvas canvas);

  @override
  void dispose() {
    disposeLabels();
    super.dispose();
  }
}

/// The live layer of a gauge: a repaint boundary that paints the pointers
/// part way through their animation, and lets the user drag the draggable
/// ones.
///
/// While values animate, only this repaints: the face below keeps its
/// layer. A drag that starts on a draggable pointer wins over scrolling
/// parents at once, as grabbing a handle should.
abstract class RenderGaugePointerBox extends RenderBox
    implements MouseTrackerAnnotation {
  /// Creates the pointer layer.
  RenderGaugePointerBox({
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
    _grab = GrabRecognizer(debugOwner: this)
      ..onStart = _startDrag
      ..onUpdate = _updateDrag
      ..onEnd = _endDrag;
  }

  /// The radius around a pointer's handle that a touch grabs it within:
  /// half of [gaugeTapTarget], however small the pointer is drawn.
  static double get hitRadius => gaugeTapTarget / 2;

  /// The pointers, in paint order.
  List<LvPointer> get pointers => _pointers;
  List<LvPointer> _pointers;
  set pointers(List<LvPointer> value) {
    if (listEquals(value, _pointers)) return;
    _pointers = value;
    final int? active = _active;
    if (active != null && (active >= value.length || !canGrab(value[active]))) {
      _endDrag();
    }
    markNeedsPaint();
  }

  /// Each pointer's value when the running animation started.
  List<double> get from => _from;
  List<double> _from;
  set from(List<double> value) {
    if (sameValues(value, _from)) return;
    _from = value;
    markNeedsPaint();
  }

  /// Each pointer's value when the running animation ends.
  List<double> get to => _to;
  List<double> _to;
  set to(List<double> value) {
    if (sameValues(value, _to)) return;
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

  /// The pointer with keyboard focus, which gets a ring.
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

  late final GrabRecognizer _grab;

  /// The values drawn now, part way through any animation. NaN for a
  /// pointer without one.
  @visibleForTesting
  List<double> get debugValues => <double>[
    for (int i = 0; i < _pointers.length; i++)
      hasValue(i) ? valueOf(i) : double.nan,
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

  /// The scale of the axis at [axisIndex], from the last layout.
  @protected
  GaugeScale scaleOf(int axisIndex);

  /// Whether pointer [i] has a value to show.
  bool hasValue(int i) => !_to[i].isNaN;

  /// The value pointer [i] shows now, clamped to its axis. Without one, the
  /// axis's minimum, which is where the keyboard moves the pointer from.
  double valueOf(int i) {
    final GaugeScale scale = scaleOf(_pointers[i].axisIndex);
    if (!hasValue(i)) return scale.min;
    return scale.clamp(lerpDouble(_from[i], _to[i], _progress.value)!);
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
    for (int i = 0; i < _pointers.length; i++) {
      if (hasValue(i)) paintPointer(canvas, i);
    }
    final int? focused = _focused;
    if (focused != null &&
        focused < _pointers.length &&
        canGrab(_pointers[focused])) {
      final (Offset at, double radius) = handle(focused);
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

  /// Paints pointer [i], with the canvas's origin at this box's top left.
  @protected
  void paintPointer(Canvas canvas, int i);

  /// Where pointer [i] is grabbed and ringed, and the size of that spot.
  @protected
  (Offset, double) handle(int i);

  /// How far [position] is from what grabs pointer [i]: its handle, unless
  /// a gauge grabs some pointers along more of their length.
  @protected
  double distanceTo(int i, Offset position) =>
      (position - handle(i).$1).distance;

  /// Whether [pointer] can be grabbed here: it is draggable, and of a kind
  /// this gauge shows.
  @protected
  bool canGrab(LvPointer pointer) => pointer.draggable;

  /// A drag of pointer [i] starts with the finger at [position].
  @protected
  void startDrag(int i, Offset position) {}

  /// The value under the finger at [position] while pointer [i] is dragged.
  @protected
  double dragValue(int i, Offset position);

  /// The drag has ended.
  @protected
  void endDrag() {}

  /// The draggable pointer nearest [position] within reach, the later one
  /// when two are as near, or null.
  int? _pointerAt(Offset position) {
    int? best;
    double bestDistance = double.infinity;
    for (int i = 0; i < _pointers.length; i++) {
      if (!canGrab(_pointers[i]) || !hasValue(i)) continue;
      final double d = distanceTo(i, position);
      if (d <= math.max(hitRadius, handle(i).$2) && d <= bestDistance) {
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
    _active = i;
    startDrag(i, position);
    onDragStart?.call(i);
  }

  void _updateDrag(Offset position) {
    final int? i = _active;
    if (i == null) return;
    onDragUpdate?.call(i, dragValue(i, position));
  }

  void _endDrag() {
    final int? i = _active;
    _active = null;
    endDrag();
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

/// Paints [marker] in [color] around the canvas's origin: its painter, or
/// its built-in shape with the tip of a triangle towards −y.
void paintMarker(Canvas canvas, LvGaugeMarker marker, Color color) {
  final LvPointerPainter? painter = marker.painter;
  if (painter != null) {
    painter(canvas, Size.square(marker.size), color);
    return;
  }
  final Paint paint = Paint()..color = color;
  final double h = marker.size / 2;
  switch (marker.shape) {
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

/// Takes a pointer as soon as it lands, and reports where it moves.
class GrabRecognizer extends OneSequenceGestureRecognizer {
  /// Creates the recognizer.
  GrabRecognizer({super.debugOwner});

  /// Called with where the pointer landed, once the gesture is won.
  ValueChanged<Offset>? onStart;

  /// Called with where the pointer moved to.
  ValueChanged<Offset>? onUpdate;

  /// Called when the pointer goes up or is cancelled.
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
