import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'annotation.dart';
import 'axis.dart';
import 'geometry.dart';
import 'pointer.dart';
import 'render_face.dart';
import 'render_pointers.dart';

/// A round gauge: one or more arc axes with ticks, labels and range bands,
/// pointers that show values on them, and annotations.
///
/// ```dart
/// LvRadialGauge(
///   semanticLabel: 'Speed',
///   axes: const <LvArcAxis>[
///     LvArcAxis(
///       max: 200,
///       ranges: <LvRangeBand>[LvRangeBand(from: 160, to: 200)],
///     ),
///   ],
///   pointers: <LvPointer>[LvGaugeNeedle(value: speed)],
///   annotations: <LvRadialAnnotation>[
///     LvRadialAnnotation(angle: 180, radius: 0.4, child: Text('$speed km/h')),
///   ],
/// )
/// ```
///
/// The gauge fills its constraints and centres its arcs in them. Along an
/// unbounded direction it takes the shape of its arcs: a half circle is
/// about twice as wide as it is tall.
///
/// The axes and their bands are painted once, in a layer of their own.
/// Pointers paint in another layer, so a pointer animating to a new value,
/// or being dragged, repaints only that layer. There is no widget per tick
/// or label; annotations are the only children.
///
/// Colours, sizes and label style come from the nearest [LvTheme]'s
/// [LvGaugeThemeData].
class LvRadialGauge extends StatefulWidget {
  /// Creates a radial gauge.
  const LvRadialGauge({
    super.key,
    this.axes = const <LvArcAxis>[LvArcAxis()],
    this.pointers = const <LvPointer>[],
    this.annotations = const <LvRadialAnnotation>[],
    this.animationDuration = const Duration(milliseconds: 500),
    this.animationCurve = Curves.easeOutCubic,
    this.semanticLabel,
  });

  /// The axes, drawn in order. There must be at least one. Give them
  /// different [LvArcAxis.radius] values to nest them.
  final List<LvArcAxis> axes;

  /// The pointers, drawn in order above the axes and annotations. Each one
  /// shows its value on the axis at its [LvPointer.axisIndex].
  final List<LvPointer> pointers;

  /// Widgets placed on the gauge, such as a label for the current value.
  final List<LvRadialAnnotation> annotations;

  /// How long a pointer takes to move to a new value. [Duration.zero], or
  /// the platform's reduce-motion setting, makes pointers jump. A pointer
  /// being dragged always follows the finger directly.
  final Duration animationDuration;

  /// The easing of pointer movement.
  final Curve animationCurve;

  /// What a screen reader announces for the gauge, such as "Engine speed".
  /// When null, "Gauge". The values of pointers that are not draggable are
  /// announced as the gauge's value; each draggable pointer is announced as
  /// a slider of its own.
  final String? semanticLabel;

  @override
  State<LvRadialGauge> createState() => _LvRadialGaugeState();
}

class _LvRadialGaugeState extends State<LvRadialGauge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.animationDuration,
    value: 1,
  );
  late final CurvedAnimation _progress = CurvedAnimation(
    parent: _controller,
    curve: widget.animationCurve,
  );

  // Pointer values animate from _from to _to. Both lists are replaced, never
  // changed in place, so the pointer layer sees a new value.
  late List<double> _from = _targets();
  late List<double> _to = _from;
  final Set<int> _dragging = <int>{};
  final Map<int, FocusNode> _focusNodes = <int, FocusNode>{};
  int? _focused;

  List<double> _targets() => <double>[
    for (final LvPointer p in widget.pointers) p.value,
  ];

  @override
  void didUpdateWidget(LvRadialGauge oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.animationDuration;
    _progress.curve = widget.animationCurve;
    _dragging.removeWhere((int i) => i >= widget.pointers.length);
    _pruneFocusNodes();
    _retarget();
  }

  /// Starts pointers towards their new values, from wherever they are now.
  void _retarget() {
    final List<double> targets = _targets();
    if (listEquals(targets, _to)) return;
    final bool jump =
        widget.animationDuration == Duration.zero ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final double t = _progress.value;
    final List<double> from = <double>[
      for (int i = 0; i < targets.length; i++)
        // New pointers, dragged pointers and reduced motion jump.
        jump || _dragging.contains(i) || i >= _to.length
            ? targets[i]
            : _from[i] + (_to[i] - _from[i]) * t,
    ];
    _from = from;
    _to = targets;
    if (listEquals(from, targets)) {
      _controller.stop();
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    _controller.dispose();
    for (final FocusNode node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  FocusNode _focusNode(int i) =>
      _focusNodes[i] ??= FocusNode(debugLabel: 'LvRadialGauge pointer $i');

  /// Lets go of the focus nodes of pointers that are gone or no longer
  /// draggable, once the frame no longer uses them.
  void _pruneFocusNodes() {
    final List<int> stale = <int>[
      for (final int i in _focusNodes.keys)
        if (i >= widget.pointers.length || !widget.pointers[i].draggable) i,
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

  ArcScale _scaleOf(LvPointer p) => ArcScale(widget.axes[p.axisIndex]);

  /// Reports [value] for pointer [i], if it differs from what it shows.
  void _report(int i, double value) {
    final LvPointer p = widget.pointers[i];
    if (value != p.value) p.onValueChanged?.call(value);
  }

  void _onDragStart(int i) {
    _dragging.add(i);
    _focusNodes[i]?.requestFocus();
  }

  void _onDragUpdate(int i, double value) {
    final LvPointer p = widget.pointers[i];
    final LvArcAxis axis = widget.axes[p.axisIndex];
    _report(i, snapToStep(value, axis.min, axis.max, p.step));
  }

  void _onDragEnd(int i) => _dragging.remove(i);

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
  static double _adjusted(ArcScale scale, LvPointer p, _Adjust adjust) {
    final LvArcAxis axis = scale.axis;
    final double value = scale.clamp(p.value);
    final double? step = p.step;
    return switch (adjust) {
      _Adjust.up || _Adjust.down => stepFrom(
        value,
        adjust == _Adjust.up ? 1 : -1,
        step ?? scale.minorStep,
        step == null ? 0 : axis.min,
        axis.min,
        axis.max,
      ),
      _Adjust.pageUp => snapToStep(
        value + scale.step,
        axis.min,
        axis.max,
        step,
      ),
      _Adjust.pageDown => snapToStep(
        value - scale.step,
        axis.min,
        axis.max,
        step,
      ),
      _Adjust.toMin => axis.min,
      _Adjust.toMax => axis.max,
    };
  }

  void _adjust(int i, _Adjust adjust) {
    final LvPointer p = widget.pointers[i];
    _report(i, _adjusted(_scaleOf(p), p, adjust));
  }

  /// [value] as screen readers hear it: through the axis's formatter, or
  /// with enough decimals for the pointer's step.
  static String _describe(ArcScale scale, LvPointer p, double value) {
    final double v = scale.clamp(value);
    return scale.axis.formatter?.format(v) ??
        LvNumberFormatter.forStep(p.step ?? scale.minorStep).format(v);
  }

  String _readOnlyValues() => <String>[
    for (final LvPointer p in widget.pointers)
      if (!p.draggable)
        <String>[
          ?p.semanticLabel,
          _describe(_scaleOf(p), p, p.value),
        ].join(' '),
  ].join(', ');

  bool _debugCheckConfig() {
    if (widget.axes.isEmpty) {
      throw FlutterError('LvRadialGauge needs at least one axis.');
    }
    for (int i = 0; i < widget.pointers.length; i++) {
      final int axis = widget.pointers[i].axisIndex;
      if (axis >= widget.axes.length) {
        throw FlutterError(
          'Pointer $i of an LvRadialGauge is on axis $axis, but the gauge '
          'has ${widget.axes.length} '
          '${widget.axes.length == 1 ? 'axis' : 'axes'}.',
        );
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    assert(_debugCheckConfig());
    final LvGaugeThemeData theme = LvTheme.of(context).gauge;
    final TextDirection textDirection =
        Directionality.maybeOf(context) ?? TextDirection.ltr;
    final List<double> pads = outerPads(
      widget.axes,
      widget.pointers,
      theme.axisLineWidth,
    );
    final List<int> draggable = <int>[
      for (int i = 0; i < widget.pointers.length; i++)
        if (widget.pointers[i].draggable) i,
    ];
    final String values = _readOnlyValues();
    return Semantics(
      container: true,
      label: widget.semanticLabel ?? 'Gauge',
      value: values.isEmpty ? null : values,
      textDirection: textDirection,
      child: CustomMultiChildLayout(
        delegate: _GaugeLayout(
          axes: widget.axes,
          pads: pads,
          annotations: widget.annotations,
          controls: draggable,
        ),
        children: <Widget>[
          LayoutId(
            id: _Slot.face,
            child: GaugeFace(
              axes: widget.axes,
              pads: pads,
              theme: theme,
              textScaler:
                  MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
              textDirection: textDirection,
            ),
          ),
          for (int i = 0; i < widget.annotations.length; i++)
            LayoutId(
              id: (_Slot.annotation, i),
              child: widget.annotations[i].child,
            ),
          LayoutId(
            id: _Slot.pointers,
            child: GaugePointers(
              axes: widget.axes,
              pads: pads,
              pointers: widget.pointers,
              from: _from,
              to: _to,
              progress: _progress,
              theme: theme,
              focused: _focused,
              onDragStart: _onDragStart,
              onDragUpdate: _onDragUpdate,
              onDragEnd: _onDragEnd,
            ),
          ),
          for (final int i in draggable)
            LayoutId(id: (_Slot.control, i), child: _control(i, textDirection)),
        ],
      ),
    );
  }

  Widget _control(int i, TextDirection textDirection) {
    final LvPointer p = widget.pointers[i];
    final ArcScale scale = _scaleOf(p);
    final double value = scale.clamp(p.value);
    final double up = _adjusted(scale, p, _Adjust.up);
    final double down = _adjusted(scale, p, _Adjust.down);
    final bool adjustable = p.onValueChanged != null;
    return _PointerControl(
      focusNode: _focusNode(i),
      label: p.semanticLabel ?? widget.semanticLabel ?? 'Gauge',
      value: _describe(scale, p, value),
      increasedValue: _describe(scale, p, up),
      decreasedValue: _describe(scale, p, down),
      onIncrease: adjustable && up != value
          ? () => _adjust(i, _Adjust.up)
          : null,
      onDecrease: adjustable && down != value
          ? () => _adjust(i, _Adjust.down)
          : null,
      onAdjust: (_Adjust adjust) => _adjust(i, adjust),
      onHighlight: (bool shown) => _onHighlight(i, shown),
      textDirection: textDirection,
    );
  }
}

enum _Slot { face, pointers, annotation, control }

/// Sizes the gauge, stacks its layers, and places annotations.
class _GaugeLayout extends MultiChildLayoutDelegate {
  _GaugeLayout({
    required this.axes,
    required this.pads,
    required this.annotations,
    required this.controls,
  });

  final List<LvArcAxis> axes;
  final List<double> pads;
  final List<LvRadialAnnotation> annotations;
  final List<int> controls;

  @override
  Size getSize(BoxConstraints constraints) =>
      RadialFrame.sizeFor(constraints, axes);

  @override
  void performLayout(Size size) {
    final BoxConstraints tight = BoxConstraints.tight(size);
    for (final Object id in <Object>[
      _Slot.face,
      _Slot.pointers,
      for (final int i in controls) (_Slot.control, i),
    ]) {
      layoutChild(id, tight);
      positionChild(id, Offset.zero);
    }
    final RadialFrame frame = RadialFrame.fit(size, axes, pads);
    for (int i = 0; i < annotations.length; i++) {
      final LvRadialAnnotation a = annotations[i];
      final Size child = layoutChild((
        _Slot.annotation,
        i,
      ), BoxConstraints.loose(size));
      positionChild(
        (_Slot.annotation, i),
        frame.point(a.angle, a.radius * frame.radius) -
            a.alignment.alongSize(child),
      );
    }
  }

  // Only where annotations go matters here: a child that changes size
  // lays the gauge out again by itself.
  List<(double, double, Alignment)> get _placements =>
      <(double, double, Alignment)>[
        for (final LvRadialAnnotation a in annotations)
          (a.angle, a.radius, a.alignment),
      ];

  @override
  bool shouldRelayout(_GaugeLayout oldDelegate) =>
      !listEquals(oldDelegate.axes, axes) ||
      !listEquals(oldDelegate.pads, pads) ||
      !listEquals(oldDelegate._placements, _placements) ||
      !listEquals(oldDelegate.controls, controls);
}

/// How a key or a screen reader moves a pointer.
enum _Adjust { up, down, pageUp, pageDown, toMin, toMax }

class _AdjustIntent extends Intent {
  const _AdjustIntent(this.adjust);

  final _Adjust adjust;
}

/// A draggable pointer's presence for the keyboard and screen readers: a
/// focusable slider over the whole gauge, which paints nothing and lets
/// pointer events through.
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
    required this.textDirection,
  });

  final FocusNode focusNode;
  final String label;
  final String value;
  final String increasedValue;
  final String decreasedValue;
  final VoidCallback? onIncrease;
  final VoidCallback? onDecrease;
  final ValueChanged<_Adjust> onAdjust;
  final ValueChanged<bool> onHighlight;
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
    final bool rtl = widget.textDirection == TextDirection.rtl;
    const _AdjustIntent up = _AdjustIntent(_Adjust.up);
    const _AdjustIntent down = _AdjustIntent(_Adjust.down);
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
          const SingleActivator(LogicalKeyboardKey.arrowUp): up,
          const SingleActivator(LogicalKeyboardKey.arrowDown): down,
          const SingleActivator(LogicalKeyboardKey.arrowRight): rtl ? down : up,
          const SingleActivator(LogicalKeyboardKey.arrowLeft): rtl ? up : down,
          const SingleActivator(LogicalKeyboardKey.pageUp): const _AdjustIntent(
            _Adjust.pageUp,
          ),
          const SingleActivator(LogicalKeyboardKey.pageDown):
              const _AdjustIntent(_Adjust.pageDown),
          const SingleActivator(LogicalKeyboardKey.home): const _AdjustIntent(
            _Adjust.toMin,
          ),
          const SingleActivator(LogicalKeyboardKey.end): const _AdjustIntent(
            _Adjust.toMax,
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
