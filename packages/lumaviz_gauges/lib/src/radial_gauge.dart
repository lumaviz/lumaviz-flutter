import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'annotation.dart';
import 'axis.dart';
import 'gauge_state.dart';
import 'geometry.dart';
import 'pointer.dart';
import 'render_face.dart';
import 'render_pointers.dart';

/// A round gauge: one or more arc axes with ticks, labels and range bands,
/// pointers that show values on them, and annotations.
///
/// ![A speedometer](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-speedometer.webp)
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
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/gauges/radial-gauge/).
///
/// {@category Gauges}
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

class _LvRadialGaugeState extends GaugeState<LvRadialGauge> {
  @override
  List<LvPointer> get pointers => widget.pointers;

  @override
  Duration get animationDuration => widget.animationDuration;

  @override
  Curve get animationCurve => widget.animationCurve;

  @override
  String? get semanticLabel => widget.semanticLabel;

  @override
  String get gaugeName => 'LvRadialGauge';

  @override
  ArcScale scaleOf(int axisIndex) => ArcScale(widget.axes[axisIndex]);

  // Up and clockwise increase; left and right swap in right-to-left text.
  @override
  ({bool right, bool up}) arrowsFor(
    LvPointer pointer,
    TextDirection textDirection,
  ) => (right: textDirection != TextDirection.rtl, up: true);

  // Labels outside an axis need text layout to know how far they reach, so
  // that is kept until something it depends on changes, rather than
  // measured on every rebuild (such as each step of a drag).
  List<double> _outsideLabels = const <double>[];
  (List<LvArcAxis>, TextStyle, TextScaler, TextDirection)? _labelKey;

  List<double> _outsideLabelReach(
    TextStyle style,
    TextScaler textScaler,
    TextDirection textDirection,
  ) {
    final (List<LvArcAxis>, TextStyle, TextScaler, TextDirection)? key =
        _labelKey;
    if (key == null ||
        !listEquals(key.$1, widget.axes) ||
        key.$2 != style ||
        key.$3 != textScaler ||
        key.$4 != textDirection) {
      _outsideLabels = measureOutsideLabels(
        widget.axes,
        style,
        textScaler,
        textDirection,
      );
      _labelKey = (widget.axes, style, textScaler, textDirection);
    }
    return _outsideLabels;
  }

  bool _debugCheckConfig() {
    if (widget.axes.isEmpty) {
      throw FlutterError('LvRadialGauge needs at least one axis.');
    }
    return debugCheckPointerAxes(widget.axes.length);
  }

  @override
  Widget build(BuildContext context) {
    assert(_debugCheckConfig());
    final LvGaugeThemeData theme = LvTheme.of(context).gauge;
    final TextDirection textDirection =
        Directionality.maybeOf(context) ?? TextDirection.ltr;
    final TextScaler textScaler =
        MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final List<double> bands = outerPads(
      widget.axes,
      widget.pointers,
      theme.axisLineWidth,
    );
    final List<double> ticks = tickPads(
      widget.axes,
      theme,
      _outsideLabelReach(theme.labelStyle, textScaler, textDirection),
    );
    final List<double> pads = <double>[
      for (int i = 0; i < bands.length; i++) math.max(bands[i], ticks[i]),
    ];
    return buildGauge(
      textDirection: textDirection,
      delegate: _RadialLayout(
        axes: widget.axes,
        pads: pads,
        annotations: widget.annotations,
        pointers: widget.pointers,
        controls: draggable,
        lineWidth: theme.axisLineWidth,
      ),
      face: GaugeFace(
        axes: widget.axes,
        pads: pads,
        theme: theme,
        textScaler: textScaler,
        textDirection: textDirection,
      ),
      annotations: <Widget>[
        for (final LvRadialAnnotation a in widget.annotations) a.child,
      ],
      pointerLayer: GaugePointers(
        axes: widget.axes,
        pads: pads,
        pointers: widget.pointers,
        from: from,
        to: to,
        progress: progress,
        theme: theme,
        focused: focused,
        onDragStart: onDragStart,
        onDragUpdate: onDragUpdate,
        onDragEnd: onDragEnd,
      ),
    );
  }
}

/// Sizes the gauge to its arcs and places annotations by angle and radius.
class _RadialLayout extends GaugeLayoutDelegate {
  _RadialLayout({
    required this.axes,
    required this.pads,
    required this.annotations,
    required super.pointers,
    required super.controls,
    required super.lineWidth,
  });

  final List<LvArcAxis> axes;
  final List<double> pads;
  final List<LvRadialAnnotation> annotations;

  @override
  Size getSize(BoxConstraints constraints) =>
      RadialFrame.sizeFor(constraints, axes);

  @override
  (Offset, double) handleAt(Size size, LvPointer pointer) {
    final ArcScale scale = ArcScale(axes[pointer.axisIndex]);
    return radialHandle(
      RadialFrame.fit(size, axes, pads),
      scale,
      pointer,
      scale.clamp(pointer.value),
      lineWidth,
    );
  }

  @override
  void placeAnnotations(Size size) {
    final RadialFrame frame = RadialFrame.fit(size, axes, pads);
    for (int i = 0; i < annotations.length; i++) {
      final LvRadialAnnotation a = annotations[i];
      final Size child = layoutChild((
        GaugeSlot.annotation,
        i,
      ), BoxConstraints.loose(size));
      positionChild(
        (GaugeSlot.annotation, i),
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
  bool shouldRelayout(_RadialLayout oldDelegate) =>
      super.shouldRelayout(oldDelegate) ||
      !listEquals(oldDelegate.axes, axes) ||
      !listEquals(oldDelegate.pads, pads) ||
      !listEquals(oldDelegate._placements, _placements);
}
