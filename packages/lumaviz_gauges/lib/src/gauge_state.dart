import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'geometry.dart';
import 'pointer.dart';
import 'render_layer.dart' show gaugeTapTarget;

// What the radial and linear gauges' states share: pointers animating to
// new values, dragging, keyboard focus and screen reader actions, and the
// stack of layers the gauge is built from.

/// The children of a gauge, for its layout delegate.
enum GaugeSlot {
  /// The face: axes, bands, ticks and labels.
  face,

  /// The pointer layer.
  pointers,

  /// An annotation, with its index: `(GaugeSlot.annotation, i)`.
  annotation,

  /// A draggable pointer's focus and semantics, with the pointer's index.
  control,
}

/// Sizes a gauge, stacks its layers over the whole of it, puts each
/// draggable pointer's control over the pointer, and leaves placing
/// annotations to the gauge.
abstract class GaugeLayoutDelegate extends MultiChildLayoutDelegate {
  /// Creates the delegate for a gauge with [pointers], of which those at
  /// [controls] are draggable. [lineWidth] is the theme's axis line width.
  GaugeLayoutDelegate({
    required this.pointers,
    required this.controls,
    required this.lineWidth,
  }) : tapTarget = gaugeTapTarget;

  /// The gauge's pointers.
  final List<LvPointer> pointers;

  /// The indices of the draggable pointers, which each have a control.
  final List<int> controls;

  /// The theme's axis line width, which pointers on an axis without its own
  /// take their thickness from.
  final double lineWidth;

  /// The smallest side of a control: the platform's minimum touch target.
  final double tapTarget;

  @override
  void performLayout(Size size) {
    final BoxConstraints tight = BoxConstraints.tight(size);
    for (final GaugeSlot id in <GaugeSlot>[
      GaugeSlot.face,
      GaugeSlot.pointers,
    ]) {
      layoutChild(id, tight);
      positionChild(id, Offset.zero);
    }
    // Each control is where screen readers find its pointer, and where the
    // keyboard focus shows: a square around the pointer's handle, at the
    // value it is moving to, no smaller than a touch target.
    for (final int i in controls) {
      final (Offset center, double radius) = handleAt(size, pointers[i]);
      final double side = math.max(tapTarget, radius * 2);
      layoutChild((
        GaugeSlot.control,
        i,
      ), BoxConstraints.tight(Size.square(side)));
      positionChild((
        GaugeSlot.control,
        i,
      ), center - Offset(side / 2, side / 2));
    }
    placeAnnotations(size);
  }

  /// Where [pointer] is grabbed when it shows its value, in a gauge [size]
  /// big, and the radius of that spot.
  (Offset, double) handleAt(Size size, LvPointer pointer);

  /// Lays out and positions the annotations, `(GaugeSlot.annotation, i)`.
  void placeAnnotations(Size size);

  // What the handles of the controls depend on: the closures in pointers
  // change on every rebuild, so whole pointers are not compared.
  List<Object> get _handles => <Object>[
    for (final int i in controls)
      (
        i,
        pointers[i].value,
        pointers[i].axisIndex,
        switch (pointers[i]) {
          LvGaugeNeedle(:final double length, :final double width) => (
            length,
            width,
          ),
          LvGaugeMarker(:final double offset, :final double size) => (
            offset,
            size,
          ),
          LvGaugeBar(:final double offset, :final double? thickness) => (
            offset,
            thickness,
          ),
        },
      ),
  ];

  @override
  bool shouldRelayout(GaugeLayoutDelegate oldDelegate) =>
      oldDelegate.lineWidth != lineWidth ||
      oldDelegate.tapTarget != tapTarget ||
      !listEquals(oldDelegate._handles, _handles);
}

/// How a key or a screen reader moves a pointer.
enum GaugeAdjust {
  /// One step up.
  up,

  /// One step down.
  down,

  /// One major tick up.
  pageUp,

  /// One major tick down.
  pageDown,

  /// To the axis's minimum.
  toMin,

  /// To the axis's maximum.
  toMax,
}

/// The state both gauges share: pointer animation, drag, keyboard focus,
/// screen reader actions and semantics.
abstract class GaugeState<W extends StatefulWidget> extends State<W>
    with SingleTickerProviderStateMixin {
  /// The gauge's pointers.
  List<LvPointer> get pointers;

  /// How long a pointer takes to move to a new value.
  Duration get animationDuration;

  /// The easing of pointer movement.
  Curve get animationCurve;

  /// What a screen reader announces for the gauge.
  String? get semanticLabel;

  /// The gauge widget's name, for focus node labels.
  String get gaugeName;

  /// The scale of the axis at [axisIndex].
  GaugeScale scaleOf(int axisIndex);

  /// Whether this gauge shows [pointer]: some pointers suit one gauge only.
  bool shows(LvPointer pointer) => true;

  /// Which way the arrow keys move [pointer]: whether the right arrow and
  /// the up arrow increase its value.
  ({bool right, bool up}) arrowsFor(
    LvPointer pointer,
    TextDirection textDirection,
  );

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: animationDuration,
    value: 1,
  );

  /// How far the running animation has gone, eased.
  late final CurvedAnimation progress = CurvedAnimation(
    parent: _controller,
    curve: animationCurve,
  );

  // Pointer values animate from _from to _to. Both lists are replaced, never
  // changed in place, so the pointer layer sees a new value.
  late List<double> _from = _targets();
  late List<double> _to = _from;
  final Set<int> _dragging = <int>{};
  final Map<int, FocusNode> _focusNodes = <int, FocusNode>{};
  int? _focused;

  /// Each pointer's value when the running animation started.
  List<double> get from => _from;

  /// Each pointer's value when the running animation ends.
  List<double> get to => _to;

  /// The pointer whose focus ring shows, if any.
  int? get focused => _focused;

  // An infinite value goes to the axis's end here, since there is no way to
  // animate towards infinity. NaN, no value, stays.
  List<double> _targets() => <double>[
    for (final LvPointer p in pointers)
      p.value.isInfinite ? _scaleOf(p).clamp(p.value) : p.value,
  ];

  @override
  void didUpdateWidget(covariant W oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = animationDuration;
    progress.curve = animationCurve;
    _dragging.removeWhere((int i) => i >= pointers.length);
    _pruneFocusNodes();
    _retarget();
  }

  /// Starts pointers towards their new values, from wherever they are now.
  void _retarget() {
    final List<double> targets = _targets();
    if (sameValues(targets, _to)) return;
    final bool jump =
        animationDuration == Duration.zero ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final double t = progress.value;
    final List<double> from = <double>[
      for (int i = 0; i < targets.length; i++)
        // New pointers, dragged pointers and reduced motion jump, and so
        // does a pointer to or from no value.
        jump ||
                _dragging.contains(i) ||
                i >= _to.length ||
                _to[i].isNaN ||
                targets[i].isNaN
            ? targets[i]
            : _from[i] + (_to[i] - _from[i]) * t,
    ];
    _from = from;
    _to = targets;
    if (sameValues(from, targets)) {
      _controller.stop();
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    progress.dispose();
    _controller.dispose();
    for (final FocusNode node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// Whether pointer [i] can be moved by the user here.
  bool _isControl(int i) => pointers[i].draggable && shows(pointers[i]);

  /// The indices of the pointers the user can move.
  List<int> get draggable => <int>[
    for (int i = 0; i < pointers.length; i++)
      if (_isControl(i)) i,
  ];

  FocusNode _focusNode(int i) =>
      _focusNodes[i] ??= FocusNode(debugLabel: '$gaugeName pointer $i');

  /// Lets go of the focus nodes of pointers that are gone or no longer
  /// draggable, once the frame no longer uses them.
  void _pruneFocusNodes() {
    final List<int> stale = <int>[
      for (final int i in _focusNodes.keys)
        if (i >= pointers.length || !_isControl(i)) i,
    ];
    if (stale.isEmpty) return;
    final List<FocusNode> nodes = <FocusNode>[
      for (final int i in stale) _focusNodes.remove(i)!,
    ];
    if (stale.contains(_focused)) _focused = null;
    SchedulerBinding.instance.addPostFrameCallback((Duration _) {
      for (final FocusNode node in nodes) {
        node.dispose();
      }
    });
  }

  GaugeScale _scaleOf(LvPointer p) => scaleOf(p.axisIndex);

  /// Reports [value] for pointer [i], if it differs from what it shows.
  void _report(int i, double value) {
    final LvPointer p = pointers[i];
    if (value != p.value) p.onChanged?.call(value);
  }

  /// A drag of pointer [i] has started.
  void onDragStart(int i) {
    _dragging.add(i);
    _focusNodes[i]?.requestFocus();
  }

  /// Pointer [i] is dragged to [value].
  void onDragUpdate(int i, double value) {
    final LvPointer p = pointers[i];
    final GaugeScale scale = _scaleOf(p);
    _report(i, snapToStep(value, scale.min, scale.max, p.step));
  }

  /// The drag of pointer [i] has ended.
  void onDragEnd(int i) => _dragging.remove(i);

  void _onHighlight(int i, bool shown) {
    setState(() {
      if (shown) {
        _focused = i;
      } else if (_focused == i) {
        _focused = null;
      }
    });
  }

  /// Pointer [p]'s value after [adjust], from a key or a screen reader.
  static double _adjusted(GaugeScale scale, LvPointer p, GaugeAdjust adjust) {
    final double value = scale.clamp(p.value);
    final double? step = p.step;
    return switch (adjust) {
      GaugeAdjust.up || GaugeAdjust.down => stepFrom(
        value,
        adjust == GaugeAdjust.up ? 1 : -1,
        step ?? scale.minorStep,
        step == null ? 0 : scale.min,
        scale.min,
        scale.max,
      ),
      GaugeAdjust.pageUp => snapToStep(
        value + scale.step,
        scale.min,
        scale.max,
        step,
      ),
      GaugeAdjust.pageDown => snapToStep(
        value - scale.step,
        scale.min,
        scale.max,
        step,
      ),
      GaugeAdjust.toMin => scale.min,
      GaugeAdjust.toMax => scale.max,
    };
  }

  void _adjust(int i, GaugeAdjust adjust) {
    final LvPointer p = pointers[i];
    _report(i, _adjusted(_scaleOf(p), p, adjust));
  }

  /// [value] as screen readers hear it: through the axis's formatter, or
  /// with enough decimals for the pointer's step.
  /// Empty for no value.
  static String _describe(GaugeScale scale, LvPointer p, double value) {
    if (value.isNaN) return '';
    final double v = scale.clamp(value);
    return scale.formatter?.format(v) ??
        LvNumberFormatter.forStep(p.step ?? scale.minorStep).format(v);
  }

  String _readOnlyValues() => <String>[
    for (final LvPointer p in pointers)
      if (!p.draggable && shows(p) && !p.value.isNaN)
        <String>[
          ?p.semanticLabel,
          _describe(_scaleOf(p), p, p.value),
        ].join(' '),
  ].join(', ');

  /// Throws a [FlutterError] if a pointer is on an axis the gauge lacks.
  bool debugCheckPointerAxes(int axisCount) {
    for (int i = 0; i < pointers.length; i++) {
      final int axis = pointers[i].axisIndex;
      if (axis >= axisCount) {
        throw FlutterError(
          'Pointer $i of an $gaugeName is on axis $axis, but the gauge has '
          '$axisCount ${axisCount == 1 ? 'axis' : 'axes'}.',
        );
      }
    }
    return true;
  }

  /// The gauge: its semantics around [face], [annotations], [pointerLayer]
  /// and a control for each draggable pointer, stacked by [delegate].
  Widget buildGauge({
    required TextDirection textDirection,
    required GaugeLayoutDelegate delegate,
    required Widget face,
    required List<Widget> annotations,
    required Widget pointerLayer,
  }) {
    final String values = _readOnlyValues();
    return Semantics(
      container: true,
      label: semanticLabel ?? 'Gauge',
      value: values.isEmpty ? null : values,
      textDirection: textDirection,
      child: CustomMultiChildLayout(
        delegate: delegate,
        children: <Widget>[
          LayoutId(id: GaugeSlot.face, child: face),
          for (int i = 0; i < annotations.length; i++)
            LayoutId(id: (GaugeSlot.annotation, i), child: annotations[i]),
          LayoutId(id: GaugeSlot.pointers, child: pointerLayer),
          for (final int i in delegate.controls)
            LayoutId(
              id: (GaugeSlot.control, i),
              child: _control(i, textDirection),
            ),
        ],
      ),
    );
  }

  Widget _control(int i, TextDirection textDirection) {
    final LvPointer p = pointers[i];
    final GaugeScale scale = _scaleOf(p);
    final double value = scale.clamp(p.value);
    final double up = _adjusted(scale, p, GaugeAdjust.up);
    final double down = _adjusted(scale, p, GaugeAdjust.down);
    final bool adjustable = p.onChanged != null;
    final ({bool right, bool up}) arrows = arrowsFor(p, textDirection);
    return _PointerControl(
      focusNode: _focusNode(i),
      label: p.semanticLabel ?? semanticLabel ?? 'Gauge',
      // Without a value, all three are empty: semantics takes all or none.
      value: _describe(scale, p, p.value),
      increasedValue: p.value.isNaN ? '' : _describe(scale, p, up),
      decreasedValue: p.value.isNaN ? '' : _describe(scale, p, down),
      onIncrease: adjustable && up != value
          ? () => _adjust(i, GaugeAdjust.up)
          : null,
      onDecrease: adjustable && down != value
          ? () => _adjust(i, GaugeAdjust.down)
          : null,
      onAdjust: (GaugeAdjust adjust) => _adjust(i, adjust),
      onHighlight: (bool shown) => _onHighlight(i, shown),
      rightIncreases: arrows.right,
      upIncreases: arrows.up,
      textDirection: textDirection,
    );
  }
}

class _AdjustIntent extends Intent {
  const _AdjustIntent(this.adjust);

  final GaugeAdjust adjust;
}

/// A draggable pointer's presence for the keyboard and screen readers: a
/// focusable slider over the pointer, which paints nothing and lets pointer
/// events through.
class _PointerControl extends StatefulWidget {
  const _PointerControl({
    required this.focusNode,
    required this.label,
    required this.value,
    required this.increasedValue,
    required this.decreasedValue,
    required this.onIncrease,
    required this.onDecrease,
    required this.onAdjust,
    required this.onHighlight,
    required this.rightIncreases,
    required this.upIncreases,
    required this.textDirection,
  });

  final FocusNode focusNode;
  final String label;
  final String value;
  final String increasedValue;
  final String decreasedValue;
  final VoidCallback? onIncrease;
  final VoidCallback? onDecrease;
  final ValueChanged<GaugeAdjust> onAdjust;
  final ValueChanged<bool> onHighlight;
  final bool rightIncreases;
  final bool upIncreases;
  final TextDirection textDirection;

  @override
  State<_PointerControl> createState() => _PointerControlState();
}

class _PointerControlState extends State<_PointerControl> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    super.dispose();
  }

  void _onHighlightMode(FocusHighlightMode mode) => _update();

  // Like other focusable controls, the ring shows for keyboard users only.
  void _update() {
    final bool shown =
        widget.focusNode.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    if (shown == _shown) return;
    _shown = shown;
    widget.onHighlight(shown);
  }

  @override
  Widget build(BuildContext context) {
    const _AdjustIntent up = _AdjustIntent(GaugeAdjust.up);
    const _AdjustIntent down = _AdjustIntent(GaugeAdjust.down);
    final bool right = widget.rightIncreases;
    final bool upward = widget.upIncreases;
    return Semantics(
      container: true,
      slider: true,
      label: widget.label,
      value: widget.value,
      increasedValue: widget.increasedValue,
      decreasedValue: widget.decreasedValue,
      onIncrease: widget.onIncrease,
      onDecrease: widget.onDecrease,
      textDirection: widget.textDirection,
      child: Shortcuts(
        shortcuts: <ShortcutActivator, Intent>{
          const SingleActivator(LogicalKeyboardKey.arrowUp): upward ? up : down,
          const SingleActivator(LogicalKeyboardKey.arrowDown): upward
              ? down
              : up,
          const SingleActivator(LogicalKeyboardKey.arrowRight): right
              ? up
              : down,
          const SingleActivator(LogicalKeyboardKey.arrowLeft): right
              ? down
              : up,
          const SingleActivator(LogicalKeyboardKey.pageUp): const _AdjustIntent(
            GaugeAdjust.pageUp,
          ),
          const SingleActivator(LogicalKeyboardKey.pageDown):
              const _AdjustIntent(GaugeAdjust.pageDown),
          const SingleActivator(LogicalKeyboardKey.home): const _AdjustIntent(
            GaugeAdjust.toMin,
          ),
          const SingleActivator(LogicalKeyboardKey.end): const _AdjustIntent(
            GaugeAdjust.toMax,
          ),
        },
        child: Actions(
          actions: <Type, Action<Intent>>{
            _AdjustIntent: CallbackAction<_AdjustIntent>(
              onInvoke: (_AdjustIntent intent) {
                widget.onAdjust(intent.adjust);
                return null;
              },
            ),
          },
          child: Focus(
            focusNode: widget.focusNode,
            onFocusChange: (bool _) => _update(),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}
