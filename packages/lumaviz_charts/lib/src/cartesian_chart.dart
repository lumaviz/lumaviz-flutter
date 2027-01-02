import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart' show DeviceGestureSettings;
import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis.dart';
import 'chart_keys.dart';
import 'interaction.dart';
import 'legend.dart';
import 'legend_view.dart';
import 'render_cartesian_chart.dart';
import 'series.dart';

/// A chart with an x-axis and a y-axis, drawing one or more series.
///
/// ![A line chart with a legend and a trackball](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-line.webp)
///
/// ```dart
/// LvCartesianChart(
///   semanticLabel: 'Daily revenue, January',
///   series: <LvCartesianSeries>[
///     LvLineSeries(
///       name: 'Revenue',
///       data: LvXYMapped<Sale>(sales, x: (Sale s) => s.day, y: (Sale s) => s.total),
///     ),
///   ],
/// )
/// ```
///
/// The chart fills its constraints. Along an unbounded axis (such as height
/// in a scrolling column) it takes [RenderLvCartesianChart.defaultSize], so
/// give it a height with a `SizedBox` or `AspectRatio` there.
///
/// Colours, line width and label style come from the nearest [LvTheme].
///
/// ## Keyboard
///
/// A chart with a [zoomBehavior], [panBehavior], [trackballBehavior] or
/// [tooltipBehavior] takes focus with Tab, and shows a ring in the theme's
/// axis line colour while it has keyboard focus. Then:
///
/// * **+** (or **=**) zooms in and **-** zooms out, around the plot's
///   centre, on the axes the zoom behaviour allows.
/// * The arrow keys pan by a tenth of the plot, on the axes the pan
///   behaviour allows. Panning back to the newest points makes a
///   [followBehavior] follow again.
/// * With a trackball or tooltip, **Left** and **Right** step through the
///   points instead, shown as a pointer over them would show them. The first
///   press picks the point nearest the centre in the first shown series, or
///   starts from the point already shown; steps stop at the visible edges.
///   **Shift** with Left or Right pans. **Escape** hides the trackball or
///   tooltip. Screen readers hear each point.
/// * **Home** (or **0**) shows the axes' own ranges again, as
///   [LvChartController.reset] does, which also makes a [followBehavior]
///   follow again.
///
/// Keys the chart can't act on, such as Up and Down without a y pan, go on
/// to the widgets above it. A chart with none of these behaviours takes no
/// focus.
///
/// ## Text direction
///
/// The plot is never mirrored: in right-to-left text too, x grows to the
/// right and y upwards, as charts usually do, and Right and Up show larger
/// values. Tick labels and the legend follow the text direction.
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/charts/).
///
/// {@category Charts}
class LvCartesianChart extends StatefulWidget {
  /// Creates a cartesian chart.
  const LvCartesianChart({
    super.key,
    required this.series,
    this.xAxis = const LvNumericAxis(),
    this.yAxis = const LvNumericAxis(),
    this.controller,
    this.zoomBehavior,
    this.panBehavior,
    this.trackballBehavior,
    this.tooltipBehavior,
    this.followBehavior,
    this.legend,
    this.semanticLabel,
  });

  /// The series, in paint order: later series draw on top.
  final List<LvCartesianSeries> series;

  /// The horizontal axis: numeric, log, date-time or category.
  final LvAxis xAxis;

  /// The vertical axis: numeric or log.
  final LvValueAxis yAxis;

  /// Holds the visible ranges. When null, the chart keeps its own, which
  /// zoom and pan gestures still change.
  final LvChartController? controller;

  /// How the user can zoom, or null (the default) for no zooming.
  final LvZoomBehavior? zoomBehavior;

  /// How the user can pan a zoomed chart, or null (the default) for no
  /// panning.
  final LvPanBehavior? panBehavior;

  /// Shows every series' value at the pointer's x, or null (the default)
  /// for no trackball.
  final LvTrackballBehavior? trackballBehavior;

  /// Shows the value of the point under the pointer, or null (the default)
  /// for no tooltip.
  final LvTooltipBehavior? tooltipBehavior;

  /// Keeps the newest data in view while the x range is not set, or null
  /// (the default) to show all of it.
  final LvFollowBehavior? followBehavior;

  /// A legend with an item per series, or null (the default) for none.
  final LvLegend? legend;

  /// What a screen reader announces for the chart. When null, it announces
  /// the kind of chart and the series names.
  final String? semanticLabel;

  /// The default [semanticLabel], such as "Line chart, 2 series: Revenue,
  /// Costs". Series of mixed kinds, and [LvCustomSeries], make a "Chart".
  String describe() {
    final Set<String> kinds = <String>{
      for (final LvCartesianSeries s in series) _kindOf(s),
    };
    final String kind = kinds.length == 1 ? kinds.single : 'Chart';
    final String count = series.length == 1 ? '' : ', ${series.length} series';
    final List<String> names = <String>[
      for (final LvCartesianSeries s in series)
        if (s.name != null) s.name!,
    ];
    return names.isEmpty ? '$kind$count' : '$kind$count: ${names.join(', ')}';
  }

  static String _kindOf(LvCartesianSeries series) => switch (series) {
    LvLineSeries() => 'Line chart',
    LvStepLineSeries() => 'Step chart',
    LvAreaSeries() => 'Area chart',
    LvBarSeries() => 'Bar chart',
    LvScatterSeries() => 'Scatter chart',
    LvCustomSeries() => 'Chart',
  };

  @override
  State<LvCartesianChart> createState() => _LvCartesianChartState();
}

class _LvCartesianChartState extends State<LvCartesianChart> {
  LvChartController? _own;
  final ValueNotifier<LvChartHit?> _hit = ValueNotifier<LvChartHit?>(null);

  LvChartController get _controller =>
      widget.controller ?? (_own ??= LvChartController());

  @override
  void didUpdateWidget(LvCartesianChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != null && _own != null) {
      _own!.dispose();
      _own = null;
    }
  }

  @override
  void dispose() {
    _own?.dispose();
    _hit.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  // Keeps the plot's render object, and what it shows, when a legend comes
  // or goes.
  final GlobalKey _plotKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final Widget plot = KeyedSubtree(key: _plotKey, child: _plot(context));
    final LvLegend? legend = widget.legend;
    if (legend == null) return plot;
    final Widget legendView = ChartLegend(
      legend: legend,
      series: widget.series,
      controller: _controller,
    );
    // A legend above or below stacks with the plot vertically.
    final bool stacked = legend.position.isHorizontal;
    final bool first =
        legend.position == LvLegendPosition.top ||
        legend.position == LvLegendPosition.left;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool boundedMain = stacked
            ? constraints.hasBoundedHeight
            : constraints.hasBoundedWidth;
        final bool boundedCross = stacked
            ? constraints.hasBoundedWidth
            : constraints.hasBoundedHeight;
        // Along an unbounded direction the plot takes its default size.
        final Widget body = boundedMain ? Expanded(child: plot) : plot;
        return Flex(
          direction: stacked ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: boundedCross
              ? CrossAxisAlignment.stretch
              : CrossAxisAlignment.center,
          textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
          children: <Widget>[
            if (first) legendView,
            body,
            if (!first) legendView,
          ],
        );
      },
    );
  }

  Widget _plot(BuildContext context) {
    final LvTrackballBehavior? trackball = widget.trackballBehavior;
    final LvTooltipBehavior? tooltip = widget.tooltipBehavior;
    // The same shape whatever the behaviours, so that changing them keeps
    // the chart's render object and what it shows.
    return TapRegion(
      enabled: tooltip != null,
      onTapOutside: (PointerDownEvent event) => _hit.value = null,
      child: FocusableActionDetector(
        enabled: _usesKeys,
        focusNode: _focusNode,
        // The chart's own semantics node says it is focusable, rather than
        // an empty node around it.
        includeFocusSemantics: false,
        shortcuts: chartShortcuts,
        actions: _actions,
        onShowFocusHighlight: (bool value) {
          if (value != _focusRing) setState(() => _focusRing = value);
        },
        onFocusChange: _focusChanged,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: _focusRing
              ? BoxDecoration(
                  border: Border.all(
                    color: LvTheme.of(context).chart.axisLineColor,
                    width: 2,
                  ),
                  borderRadius: const BorderRadius.all(Radius.circular(3)),
                )
              : const BoxDecoration(),
          child: Stack(
            children: <Widget>[
              _chart(context),
              if (trackball != null || tooltip != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: _HitLayer(
                      hit: _hit,
                      trackball: trackball,
                      tooltip: tooltip,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // Keyboard. A chart takes focus when it has a behaviour the keys drive.
  // Each action is enabled only while it can act, so other keys (and keys
  // for behaviours the chart lacks) reach the widgets above it.

  final GlobalKey _rendererKey = GlobalKey();
  final FocusNode _focusNode = FocusNode(debugLabel: 'LvCartesianChart');
  bool _focusRing = false;
  bool _focused = false;
  // Whether a key showed the trackball or tooltip since the chart took
  // focus, so that losing focus hides it.
  bool _shownByKey = false;

  bool get _usesKeys =>
      widget.zoomBehavior != null ||
      widget.panBehavior != null ||
      widget.trackballBehavior != null ||
      widget.tooltipBehavior != null;

  bool get _inspects =>
      widget.trackballBehavior != null || widget.tooltipBehavior != null;

  RenderLvCartesianChart? get _renderer =>
      _rendererKey.currentContext?.findRenderObject()
          as RenderLvCartesianChart?;

  late final Map<Type, Action<Intent>> _actions = <Type, Action<Intent>>{
    ChartZoomIntent: ChartAction<ChartZoomIntent>(
      enabled: (ChartZoomIntent intent) => widget.zoomBehavior != null,
      onInvoke: (ChartZoomIntent intent) => _renderer?.zoomBy(intent.factor),
    ),
    ChartPanIntent: ChartAction<ChartPanIntent>(
      enabled: _canPan,
      onInvoke: _pan,
    ),
    ChartStepIntent: ChartAction<ChartStepIntent>(
      enabled: (ChartStepIntent intent) =>
          _inspects || _canPan(ChartPanIntent(intent.step.toDouble(), 0)),
      onInvoke: (ChartStepIntent intent) {
        if (!_inspects) {
          _pan(ChartPanIntent(intent.step.toDouble(), 0));
          return;
        }
        final LvChartHit? hit = _renderer?.stepHit(intent.step);
        if (hit == null) return;
        _shownByKey = true;
        _announce(hit);
      },
    ),
    ChartResetIntent: ChartAction<ChartResetIntent>(
      enabled: (ChartResetIntent intent) =>
          (widget.zoomBehavior != null || widget.panBehavior != null) &&
          _controller.isZoomed,
      onInvoke: (ChartResetIntent intent) => _controller.reset(),
    ),
    ChartHideIntent: ChartAction<ChartHideIntent>(
      enabled: (ChartHideIntent intent) => _hit.value != null,
      onInvoke: (ChartHideIntent intent) => _hit.value = null,
    ),
  };

  bool _canPan(ChartPanIntent intent) {
    final LvPanBehavior? pan = widget.panBehavior;
    return pan != null &&
        ((intent.dx != 0 && pan.axes.hasX) ||
            (intent.dy != 0 && pan.axes.hasY));
  }

  void _pan(ChartPanIntent intent) {
    final RenderLvCartesianChart? renderer = _renderer;
    if (renderer == null) return;
    final Rect plot = renderer.plotRect;
    renderer.panBy(
      Offset(
        intent.dx * chartPanStep * plot.width,
        intent.dy * chartPanStep * plot.height,
      ),
    );
  }

  void _focusChanged(bool focused) {
    if (!mounted) return;
    if (!focused && _shownByKey) _hit.value = null;
    _shownByKey = false;
    setState(() => _focused = focused);
  }

  /// Tells screen readers what a key showed. A tooltip's box is a live
  /// region, which they announce by themselves; a trackball's is not.
  void _announce(LvChartHit hit) {
    if (hit.lineX == null) return;
    final String text = <String>[
      hit.xText,
      for (final LvHitPoint p in hit.points) '${p.label}: ${p.yText}',
    ].join(', ');
    SemanticsService.sendAnnouncement(
      View.of(context),
      text,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  Widget _chart(BuildContext context) => RepaintBoundary(
    child: _CartesianChartRenderer(
      key: _rendererKey,
      series: widget.series,
      xAxis: widget.xAxis,
      yAxis: widget.yAxis,
      theme: LvTheme.of(context).chart,
      textScaler: MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
      textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
      controller: _controller,
      zoomBehavior: widget.zoomBehavior,
      panBehavior: widget.panBehavior,
      semanticLabel: widget.semanticLabel ?? widget.describe(),
      gestureSettings: MediaQuery.maybeGestureSettingsOf(context),
      trackballBehavior: widget.trackballBehavior,
      tooltipBehavior: widget.tooltipBehavior,
      followBehavior: widget.followBehavior,
      hit: _hit,
      focused: _focused,
      onFocus: _focusNode.requestFocus,
    ),
  );
}

/// The box a trackball or tooltip shows by default: [hit]'s x value, then a
/// row per point with its series' colour, name and value, styled by the
/// nearest [LvTheme].
///
/// A [LvTooltipBuilder] can return one, for instance inside its own
/// decoration.
class LvChartTooltip extends StatelessWidget {
  /// Creates the default box for [hit].
  const LvChartTooltip({super.key, required this.hit});

  /// What to show.
  final LvChartHit hit;

  @override
  Widget build(BuildContext context) {
    final LvChartThemeData theme = LvTheme.of(context).chart;
    final Widget box = DecoratedBox(
      decoration: BoxDecoration(
        color: theme.tooltipColor,
        borderRadius: const BorderRadius.all(Radius.circular(4)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: DefaultTextStyle(
          style: theme.tooltipTextStyle,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                hit.xText,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              for (final LvHitPoint p in hit.points)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: p.color,
                        shape: BoxShape.circle,
                      ),
                      child: const SizedBox.square(dimension: 8),
                    ),
                    const SizedBox(width: 6),
                    Text('${p.label}: ${p.yText}'),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
    // A tooltip appears once per tap or point, so screen readers announce
    // it; a trackball changes with every pointer move, so they don't.
    return Semantics(
      container: true,
      liveRegion: hit.lineX == null,
      child: box,
    );
  }
}

/// Draws the shown hit above the chart: the trackball's line, a marker on
/// each point, and the box.
class _HitLayer extends StatelessWidget {
  const _HitLayer({
    required this.hit,
    required this.trackball,
    required this.tooltip,
  });

  final ValueListenable<LvChartHit?> hit;
  final LvTrackballBehavior? trackball;
  final LvTooltipBehavior? tooltip;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<LvChartHit?>(
    valueListenable: hit,
    builder: (BuildContext context, LvChartHit? hit, Widget? _) {
      if (hit == null) return const SizedBox.shrink();
      final bool isTrackball = hit.lineX != null;
      final LvTooltipBuilder? builder = isTrackball
          ? trackball?.builder
          : tooltip?.builder;
      return Directionality(
        textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: CustomPaint(
                painter: _HitPainter(
                  hit,
                  line: isTrackball && (trackball?.showLine ?? false),
                  markers: !isTrackball || (trackball?.showMarkers ?? false),
                  lineColor: LvTheme.of(context).chart.trackballLineColor,
                ),
              ),
            ),
            Positioned.fill(
              child: CustomSingleChildLayout(
                delegate: _BoxLayout(hit.anchor, beside: isTrackball),
                child: builder?.call(context, hit) ?? LvChartTooltip(hit: hit),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _HitPainter extends CustomPainter {
  _HitPainter(
    this.hit, {
    required this.line,
    required this.markers,
    required this.lineColor,
  });

  final LvChartHit hit;
  final bool line;
  final bool markers;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect plot = hit.plotRect;
    final double? x = hit.lineX;
    if (line && x != null) {
      canvas.drawLine(
        Offset(x, plot.top),
        Offset(x, plot.bottom),
        Paint()
          ..color = lineColor
          ..strokeWidth = 1,
      );
    }
    if (!markers) return;
    final Paint ring = Paint()..color = const Color(0xFFFFFFFF);
    for (final LvHitPoint p in hit.points) {
      if (!plot.inflate(0.5).contains(p.position)) continue;
      canvas
        ..drawCircle(p.position, 5, ring)
        ..drawCircle(p.position, 3.5, Paint()..color = p.color);
    }
  }

  @override
  bool shouldRepaint(_HitPainter oldDelegate) =>
      oldDelegate.hit != hit ||
      oldDelegate.line != line ||
      oldDelegate.markers != markers ||
      oldDelegate.lineColor != lineColor;
}

/// Places the box next to [anchor]: beside a trackball's line, on the right
/// unless there is no room, or above a tooltip's point unless there is no
/// room, always inside the chart.
class _BoxLayout extends SingleChildLayoutDelegate {
  _BoxLayout(this.anchor, {required this.beside});

  static const double gap = 12;

  final Offset anchor;
  final bool beside;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    double x;
    double y;
    if (beside) {
      x = anchor.dx + gap;
      if (x + childSize.width > size.width) {
        x = anchor.dx - gap - childSize.width;
      }
      y = anchor.dy - childSize.height / 2;
    } else {
      x = anchor.dx - childSize.width / 2;
      y = anchor.dy - gap - childSize.height;
      if (y < 0) y = anchor.dy + gap;
    }
    return Offset(
      x.clamp(0, math.max(0, size.width - childSize.width)),
      y.clamp(0, math.max(0, size.height - childSize.height)),
    );
  }

  @override
  bool shouldRelayout(_BoxLayout oldDelegate) =>
      oldDelegate.anchor != anchor || oldDelegate.beside != beside;
}

class _CartesianChartRenderer extends LeafRenderObjectWidget {
  const _CartesianChartRenderer({
    super.key,
    required this.series,
    required this.xAxis,
    required this.yAxis,
    required this.theme,
    required this.textScaler,
    required this.textDirection,
    required this.controller,
    required this.zoomBehavior,
    required this.panBehavior,
    required this.semanticLabel,
    required this.gestureSettings,
    required this.trackballBehavior,
    required this.tooltipBehavior,
    required this.followBehavior,
    required this.hit,
    required this.focused,
    required this.onFocus,
  });

  final List<LvCartesianSeries> series;
  final LvAxis xAxis;
  final LvValueAxis yAxis;
  final LvChartThemeData theme;
  final TextScaler textScaler;
  final TextDirection textDirection;
  final LvChartController controller;
  final LvZoomBehavior? zoomBehavior;
  final LvPanBehavior? panBehavior;
  final String semanticLabel;
  final DeviceGestureSettings? gestureSettings;
  final LvTrackballBehavior? trackballBehavior;
  final LvTooltipBehavior? tooltipBehavior;
  final LvFollowBehavior? followBehavior;
  final ValueNotifier<LvChartHit?> hit;
  final bool focused;
  final VoidCallback onFocus;

  @override
  RenderLvCartesianChart createRenderObject(BuildContext context) =>
      RenderLvCartesianChart(
        series: series,
        xAxis: xAxis,
        yAxis: yAxis,
        theme: theme,
        textScaler: textScaler,
        textDirection: textDirection,
        controller: controller,
        zoomBehavior: zoomBehavior,
        panBehavior: panBehavior,
        semanticLabel: semanticLabel,
        gestureSettings: gestureSettings,
        trackballBehavior: trackballBehavior,
        tooltipBehavior: tooltipBehavior,
        followBehavior: followBehavior,
        hit: hit,
        focused: focused,
        onFocus: onFocus,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderLvCartesianChart renderObject,
  ) {
    renderObject
      ..series = series
      ..xAxis = xAxis
      ..yAxis = yAxis
      ..theme = theme
      ..textScaler = textScaler
      ..textDirection = textDirection
      ..controller = controller
      ..zoomBehavior = zoomBehavior
      ..panBehavior = panBehavior
      ..semanticLabel = semanticLabel
      ..gestureSettings = gestureSettings
      ..trackballBehavior = trackballBehavior
      ..tooltipBehavior = tooltipBehavior
      ..followBehavior = followBehavior
      ..hit = hit
      ..focused = focused
      ..onFocus = onFocus;
  }
}
