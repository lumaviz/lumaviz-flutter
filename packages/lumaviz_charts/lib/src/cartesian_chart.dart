import 'package:flutter/gestures.dart' show DeviceGestureSettings;
import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'axis.dart';
import 'interaction.dart';
import 'render_cartesian_chart.dart';
import 'series.dart';

/// A chart with an x-axis and a y-axis, drawing one or more series.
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

  /// What a screen reader announces for the chart. When null, it announces
  /// the kind of chart and the series names.
  final String? semanticLabel;

  /// The default [semanticLabel], such as "Line chart, 2 series: Revenue,
  /// Costs". Series of mixed kinds make a "Chart".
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
  };

  @override
  State<LvCartesianChart> createState() => _LvCartesianChartState();
}

class _LvCartesianChartState extends State<LvCartesianChart> {
  LvChartController? _own;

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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: _CartesianChartRenderer(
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
    ),
  );
}

class _CartesianChartRenderer extends LeafRenderObjectWidget {
  const _CartesianChartRenderer({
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
      ..gestureSettings = gestureSettings;
  }
}
