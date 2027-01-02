import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'annotation.dart';
import 'axis.dart';
import 'gauge_state.dart';
import 'linear_geometry.dart';
import 'pointer.dart';
import 'render_linear.dart';

/// A straight gauge: one or more linear axes with ticks, labels and range
/// bands, marker and bar pointers that show values on them, and
/// annotations.
///
/// ![A battery level with a limit](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/gauges-linear_levels.webp)
///
/// ```dart
/// LvLinearGauge(
///   semanticLabel: 'Battery',
///   axes: const <LvLinearAxis>[
///     LvLinearAxis(
///       ranges: <LvRangeBand>[LvRangeBand(from: 0, to: 20)],
///     ),
///   ],
///   pointers: <LvPointer>[
///     LvGaugeBar(value: charge),
///     LvGaugeMarker(value: charge, shape: LvGaugeMarkerShape.triangle, offset: 14),
///   ],
/// )
/// ```
///
/// [orientation] lays the axes out across or up and down. A horizontal
/// axis runs from left to right, or from right to left when the ambient
/// [Directionality] is right-to-left, and a vertical axis runs from bottom
/// to top; [LvLinearAxis.inverted] reverses either.
///
/// Each axis has an outside and an inside. The outside is above a
/// horizontal axis line and left of a vertical one; the inside is below and
/// right. Ticks and labels sit inside unless their axis says otherwise, and
/// a positive [LvGaugeMarker.offset], [LvGaugeBar.offset],
/// [LvRangeBand.offset] or [LvLinearAnnotation.offset] moves inwards. A
/// pointer's painter gets a canvas turned so that −y points outwards and +x
/// the way values grow.
///
/// Several axes stack across the gauge in order, top to bottom or left to
/// right, [axisSpacing] apart, and share the same length. The gauge is as
/// long as its constraints allow (240 logical pixels when unbounded) and as
/// thick as its axes, their labels and their pointers need. In a thicker
/// box, the axes are centred.
///
/// [LvGaugeNeedle] is for radial gauges: a linear gauge reports one as an
/// error in debug builds and leaves it out in release builds.
///
/// The axes and their bands are painted once, in a layer of their own.
/// Pointers paint in another layer, so a pointer animating to a new value,
/// or being dragged, repaints only that layer. There is no widget per tick
/// or label; annotations are the only children.
///
/// Colours, sizes and label style come from the nearest [LvTheme]'s
/// [LvGaugeThemeData].
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/gauges/linear-gauge/).
///
/// {@category Gauges}
class LvLinearGauge extends StatefulWidget {
  /// Creates a linear gauge.
  const LvLinearGauge({
    super.key,
    this.orientation = Axis.horizontal,
    this.axes = const <LvLinearAxis>[LvLinearAxis()],
    this.pointers = const <LvPointer>[],
    this.annotations = const <LvLinearAnnotation>[],
    this.axisSpacing = 16,
    this.animationDuration = const Duration(milliseconds: 500),
    this.animationCurve = Curves.easeOutCubic,
    this.semanticLabel,
  }) : assert(axisSpacing >= 0, 'axisSpacing must not be negative');

  /// Whether the axes run across ([Axis.horizontal]) or up and down
  /// ([Axis.vertical]).
  final Axis orientation;

  /// The axes, stacked across the gauge in order. There must be at least
  /// one.
  final List<LvLinearAxis> axes;

  /// The markers and bars, drawn in order above the axes and annotations.
  /// Each one shows its value on the axis at its [LvPointer.axisIndex].
  final List<LvPointer> pointers;

  /// Widgets placed on the gauge, such as a label for the current value.
  final List<LvLinearAnnotation> annotations;

  /// The space between two axes, in logical pixels: from what one axis
  /// draws on its inside to what the next draws on its outside.
  final double axisSpacing;

  /// How long a pointer takes to move to a new value. [Duration.zero], or
  /// the platform's reduce-motion setting, makes pointers jump. A pointer
  /// being dragged always follows the finger directly.
  final Duration animationDuration;

  /// The easing of pointer movement.
  final Curve animationCurve;

  /// What a screen reader announces for the gauge, such as "Fuel". When
  /// null, "Gauge". The values of pointers that are not draggable are
  /// announced as the gauge's value; each draggable pointer is announced as
  /// a slider of its own.
  final String? semanticLabel;

  @override
  State<LvLinearGauge> createState() => _LvLinearGaugeState();
}

class _LvLinearGaugeState extends GaugeState<LvLinearGauge> {
  @override
  List<LvPointer> get pointers => widget.pointers;

  @override
  Duration get animationDuration => widget.animationDuration;

  @override
  Curve get animationCurve => widget.animationCurve;

  @override
  String? get semanticLabel => widget.semanticLabel;

  @override
  String get gaugeName => 'LvLinearGauge';

  TextDirection get _textDirection =>
      Directionality.maybeOf(context) ?? TextDirection.ltr;

  bool _reversed(LvLinearAxis axis, TextDirection textDirection) =>
      isReversed(axis, widget.orientation, textDirection);

  @override
  LinearAxisScale scaleOf(int axisIndex) {
    final LvLinearAxis axis = widget.axes[axisIndex];
    return LinearAxisScale(axis, reversed: _reversed(axis, _textDirection));
  }

  @override
  bool shows(LvPointer pointer) => pointer is! LvGaugeNeedle;

  // Arrows move a pointer the way they point along its axis. Across a
  // horizontal axis, up increases; across a vertical one, right increases,
  // or left in right-to-left text.
  @override
  ({bool right, bool up}) arrowsFor(
    LvPointer pointer,
    TextDirection textDirection,
  ) {
    final bool reversed = _reversed(
      widget.axes[pointer.axisIndex],
      textDirection,
    );
    return widget.orientation == Axis.horizontal
        ? (right: !reversed, up: true)
        : (right: textDirection != TextDirection.rtl, up: reversed);
  }

  // Label sizes need text layout, so they are kept until something they
  // depend on changes, rather than measured on every rebuild (such as each
  // step of a drag).
  List<LabelRoom> _labels = const <LabelRoom>[];
  (List<LvLinearAxis>, Axis, TextStyle, TextScaler, TextDirection)? _labelKey;

  List<LabelRoom> _labelRoom(
    TextStyle style,
    TextScaler textScaler,
    TextDirection textDirection,
  ) {
    final (List<LvLinearAxis>, Axis, TextStyle, TextScaler, TextDirection)?
    key = _labelKey;
    if (key == null ||
        !listEquals(key.$1, widget.axes) ||
        key.$2 != widget.orientation ||
        key.$3 != style ||
        key.$4 != textScaler ||
        key.$5 != textDirection) {
      _labels = measureLabels(
        widget.axes,
        widget.orientation,
        style,
        textScaler,
        textDirection,
      );
      _labelKey = (
        widget.axes,
        widget.orientation,
        style,
        textScaler,
        textDirection,
      );
    }
    return _labels;
  }

  bool _debugCheckConfig() {
    final int axes = widget.axes.length;
    if (axes == 0) {
      throw FlutterError('LvLinearGauge needs at least one axis.');
    }
    debugCheckPointerAxes(axes);
    for (int i = 0; i < widget.pointers.length; i++) {
      if (widget.pointers[i] is LvGaugeNeedle) {
        throw FlutterError(
          'Pointer $i of an LvLinearGauge is an LvGaugeNeedle, which only '
          'radial gauges show. Use an LvGaugeMarker or an LvGaugeBar.',
        );
      }
    }
    for (int i = 0; i < widget.annotations.length; i++) {
      final int axis = widget.annotations[i].axisIndex;
      if (axis >= axes) {
        throw FlutterError(
          'Annotation $i of an LvLinearGauge is on axis $axis, but the gauge '
          'has $axes ${axes == 1 ? 'axis' : 'axes'}.',
        );
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    assert(_debugCheckConfig());
    final LvGaugeThemeData theme = LvTheme.of(context).gauge;
    final TextDirection textDirection = _textDirection;
    final TextScaler textScaler =
        MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final LinearMetrics metrics = layoutLinear(
      axes: widget.axes,
      pointers: widget.pointers,
      theme: theme,
      labels: _labelRoom(theme.labelStyle, textScaler, textDirection),
      orientation: widget.orientation,
      spacing: widget.axisSpacing,
    );
    return buildGauge(
      textDirection: textDirection,
      delegate: _LinearLayout(
        axes: widget.axes,
        metrics: metrics,
        textDirection: textDirection,
        annotations: widget.annotations,
        pointers: widget.pointers,
        controls: draggable,
        lineWidth: theme.axisLineWidth,
      ),
      face: LinearGaugeFace(
        axes: widget.axes,
        metrics: metrics,
        theme: theme,
        textScaler: textScaler,
        textDirection: textDirection,
      ),
      annotations: <Widget>[
        for (final LvLinearAnnotation a in widget.annotations) a.child,
      ],
      pointerLayer: LinearGaugePointers(
        axes: widget.axes,
        metrics: metrics,
        textDirection: textDirection,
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

/// Sizes the gauge to its axes and places annotations by value and offset.
class _LinearLayout extends GaugeLayoutDelegate {
  _LinearLayout({
    required this.axes,
    required this.metrics,
    required this.textDirection,
    required this.annotations,
    required super.pointers,
    required super.controls,
    required super.lineWidth,
  });

  final List<LvLinearAxis> axes;
  final LinearMetrics metrics;
  final TextDirection textDirection;
  final List<LvLinearAnnotation> annotations;

  @override
  Size getSize(BoxConstraints constraints) => metrics.sizeFor(constraints);

  @override
  (Offset, double) handleAt(Size size, LvPointer pointer) {
    final LvLinearAxis axis = axes[pointer.axisIndex];
    return linearHandle(
      metrics.frame(size),
      LinearAxisScale(
        axis,
        reversed: isReversed(axis, metrics.orientation, textDirection),
      ),
      pointer.axisIndex,
      pointer,
      pointer.value,
      lineWidth,
    );
  }

  @override
  void placeAnnotations(Size size) {
    final LinearFrame frame = metrics.frame(size);
    for (int i = 0; i < annotations.length; i++) {
      final LvLinearAnnotation a = annotations[i];
      final LvLinearAxis axis = axes[a.axisIndex];
      final double fraction = ((a.value - axis.min) / (axis.max - axis.min))
          .clamp(0.0, 1.0);
      final Offset spot = frame.point(
        frame.along(
          fraction,
          isReversed(axis, metrics.orientation, textDirection),
        ),
        frame.lines[a.axisIndex] + a.offset,
      );
      final Size child = layoutChild((
        GaugeSlot.annotation,
        i,
      ), BoxConstraints.loose(size));
      positionChild((
        GaugeSlot.annotation,
        i,
      ), spot - a.alignment.alongSize(child));
    }
  }

  // Only where annotations go matters here: a child that changes size
  // lays the gauge out again by itself.
  List<(double, int, double, Alignment)> get _placements =>
      <(double, int, double, Alignment)>[
        for (final LvLinearAnnotation a in annotations)
          (a.value, a.axisIndex, a.offset, a.alignment),
      ];

  @override
  bool shouldRelayout(_LinearLayout oldDelegate) =>
      super.shouldRelayout(oldDelegate) ||
      oldDelegate.metrics != metrics ||
      oldDelegate.textDirection != textDirection ||
      !listEquals(oldDelegate.axes, axes) ||
      !listEquals(oldDelegate._placements, _placements);
}
