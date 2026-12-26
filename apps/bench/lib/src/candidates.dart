import 'dart:math' as math;
import 'dart:ui';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'decimate.dart';
import 'grid.dart';
import 'series.dart';
import 'sparklines.dart';
import 'stream.dart';

const Color kLineColor = Color(0xFF3B5BDB);

/// What is compared. The prototypes are not Lumaviz code: they set the
/// numbers `lumaviz_charts` must reach, and `lumaviz` is the real chart.
enum Candidate {
  lumaviz('lumaviz', 'lumaviz_charts LvCartesianChart, axes and labels on'),
  lumavizBar('lumaviz_bar', 'lumaviz_charts LvBarSeries'),
  lumavizArea('lumaviz_area', 'lumaviz_charts LvAreaSeries'),
  lumavizTime(
    'lumaviz_time',
    'lumaviz_charts LvLineSeries on an LvDateTimeAxis (x read as ms)',
  ),
  lumavizScatter(
    'lumaviz_scatter',
    'lumaviz_charts LvScatterSeries, data marked unsorted (full scan), '
        'with a tooltip',
  ),
  lumavizZoom(
    'lumaviz_zoom',
    'lumaviz_charts LvLineSeries moved by an LvChartController, no rebuilds, '
        'with a trackball',
  ),
  lumavizStream(
    'lumaviz_stream',
    'lumaviz_charts: 5 live LvSeriesController series at 1,000 points/s '
        'each, following the newest 10 s',
  ),
  lumavizSparkline(
    'lumaviz_sparkline',
    'lumaviz_charts LvSparkline.values over a view of the y column, '
        'following the visible range',
  ),
  lumavizSparklines(
    'lumaviz_sparklines',
    'lumaviz_charts: $kSparklineRows LvSparkline.values rows in a ListView, '
        'the points split between them',
  ),
  lumavizGrid(
    'lumaviz_grid',
    'lumaviz_grid LvDataGrid.indexed, $kGridColumns columns, the id pinned, '
        'cells read in place',
  ),
  lumavizGridContent(
    'lumaviz_grid_content',
    'lumaviz_grid as lumaviz_grid, rows as tall as their content (names wrap '
        'to two lines), every column sizing rows',
  ),
  naive('naive', 'Naive CustomPainter (one Path through every point)'),
  flChart('fl_chart', 'fl_chart 1.3.2 LineChart'),
  columns('columns', 'Prototype: min-max over typed columns'),
  mapped('mapped', 'Prototype: min-max over List<T> through mappers');

  const Candidate(this.id, this.label);

  final String id;
  final String label;

  static Candidate parse(String id) => Candidate.values.firstWhere(
    (Candidate c) => c.id == id,
    orElse: () => throw ArgumentError.value(id, 'CANDIDATE'),
  );
}

/// The data each candidate reads, prepared before the chart is shown. Only
/// fl_chart and the mapped prototype need more than the series' own columns:
/// fl_chart needs an `FlSpot` per point, and the mapped prototype reads the
/// app's own `Sample` objects.
class PreparedData {
  PreparedData._(
    this.series, {
    this.spots,
    this.samples,
    this.xy,
    this.feed,
    this.sparklines,
    this.grid,
  });

  factory PreparedData.of(Candidate candidate, BenchSeries series) =>
      switch (candidate) {
        Candidate.naive ||
        Candidate.columns ||
        Candidate.lumavizSparkline => PreparedData._(series),
        Candidate.lumavizSparklines => PreparedData._(
          series,
          sparklines: SparklineListFeed(series),
        ),
        Candidate.lumavizGrid => PreparedData._(series, grid: GridFeed(series)),
        Candidate.lumavizGridContent => PreparedData._(
          series,
          grid: GridFeed(series, contentRows: true),
        ),
        Candidate.lumaviz ||
        Candidate.lumavizBar ||
        Candidate.lumavizArea ||
        Candidate.lumavizTime ||
        Candidate.lumavizZoom => PreparedData._(
          series,
          xy: LvXYColumns(x: series.xs, y: series.ys),
        ),
        Candidate.lumavizScatter => PreparedData._(
          series,
          xy: LvXYColumns(x: series.xs, y: series.ys, sortedByX: false),
        ),
        Candidate.flChart => PreparedData._(
          series,
          spots: List<FlSpot>.generate(
            series.length,
            (int i) => FlSpot(series.xs[i], series.ys[i]),
            growable: false,
          ),
        ),
        Candidate.mapped => PreparedData._(series, samples: toSamples(series)),
        // The points are split between the live series, each prefilled.
        Candidate.lumavizStream => PreparedData._(
          series,
          feed: StreamFeed(
            capacity: math.max(1, series.length ~/ kStreamSeries),
          )..prefill(),
        ),
      };

  final BenchSeries series;
  final List<FlSpot>? spots;
  final List<Sample>? samples;

  /// The series' own columns, read in place by `lumaviz_charts`.
  final LvXYColumns? xy;

  /// The live series, for the streaming candidate; it ignores [series]'
  /// points and the visible range.
  final StreamFeed? feed;

  /// The sparkline list's scroll position and data, for the list candidate;
  /// it ignores the visible range.
  final SparklineListFeed? sparklines;

  /// The grid's scroll positions, rows and sort, for the grid candidate; it
  /// ignores the visible range.
  final GridFeed? grid;
}

/// Builds the chart for [candidate], following [range].
Widget buildChart(
  Candidate candidate,
  PreparedData data,
  ValueListenable<XRange> range,
) {
  final BenchSeries s = data.series;
  return switch (candidate) {
    Candidate.lumaviz ||
    Candidate.lumavizBar ||
    Candidate.lumavizArea ||
    Candidate.lumavizTime ||
    Candidate.lumavizScatter => ValueListenableBuilder<XRange>(
      valueListenable: range,
      builder: (BuildContext context, XRange r, Widget? _) => LvCartesianChart(
        tooltipBehavior: candidate == Candidate.lumavizScatter
            ? const LvTooltipBehavior()
            : null,
        xAxis: candidate == Candidate.lumavizTime
            ? LvDateTimeAxis(
                min: DateTime.fromMillisecondsSinceEpoch(r.start.round()),
                max: DateTime.fromMillisecondsSinceEpoch(r.end.round()),
              )
            : LvNumericAxis(min: r.start, max: r.end),
        yAxis: LvNumericAxis(min: s.minY, max: s.maxY),
        series: <LvCartesianSeries>[
          switch (candidate) {
            Candidate.lumavizBar => LvBarSeries(
              data: data.xy!,
              color: kLineColor,
              baseline: s.minY,
            ),
            Candidate.lumavizArea => LvAreaSeries(
              data: data.xy!,
              color: kLineColor,
              lineWidth: 1,
              baseline: s.minY,
            ),
            Candidate.lumavizScatter => LvScatterSeries(
              data: data.xy!,
              color: kLineColor,
              size: 2,
            ),
            _ => LvLineSeries(data: data.xy!, color: kLineColor, width: 1),
          },
        ],
      ),
    ),
    Candidate.lumavizZoom => ControllerChart(data: data, range: range),
    Candidate.lumavizStream => StreamChart(feed: data.feed!),
    Candidate.lumavizSparkline => SparklineChart(series: s, range: range),
    Candidate.lumavizSparklines => SparklineList(feed: data.sparklines!),
    Candidate.lumavizGrid ||
    Candidate.lumavizGridContent => BenchGrid(feed: data.grid!),
    Candidate.naive => CustomPaint(
      painter: NaivePainter(s, range),
      size: Size.infinite,
    ),
    Candidate.columns => CustomPaint(
      painter: MinMaxPainter(
        range,
        (XRange r, Size size, Float32List out) =>
            decimateColumns(s.xs, s.ys, r, s.minY, s.maxY, size, out),
      ),
      size: Size.infinite,
    ),
    Candidate.mapped => CustomPaint(
      painter: MinMaxPainter(
        range,
        (XRange r, Size size, Float32List out) => decimateMapped<Sample>(
          data.samples!,
          _time,
          _value,
          r,
          s.minY,
          s.maxY,
          size,
          out,
        ),
      ),
      size: Size.infinite,
    ),
    Candidate.flChart => ValueListenableBuilder<XRange>(
      valueListenable: range,
      builder: (BuildContext context, XRange r, Widget? _) => LineChart(
        LineChartData(
          minX: r.start,
          maxX: r.end,
          minY: s.minY,
          maxY: s.maxY,
          clipData: const FlClipData.all(),
          lineTouchData: const LineTouchData(enabled: false),
          titlesData: const FlTitlesData(show: false),
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          lineBarsData: <LineChartBarData>[
            LineChartBarData(
              spots: data.spots!,
              barWidth: 1,
              color: kLineColor,
              dotData: const FlDotData(show: false),
            ),
          ],
        ),
        duration: Duration.zero,
      ),
    ),
  };
}

/// A chart that follows [range] through its [LvChartController], as zoom
/// and pan gestures move it: the widget is built once.
class ControllerChart extends StatefulWidget {
  const ControllerChart({super.key, required this.data, required this.range});

  final PreparedData data;
  final ValueListenable<XRange> range;

  @override
  State<ControllerChart> createState() => _ControllerChartState();
}

class _ControllerChartState extends State<ControllerChart> {
  final LvChartController _controller = LvChartController();

  @override
  void initState() {
    super.initState();
    widget.range.addListener(_follow);
    _follow();
  }

  void _follow() {
    final XRange r = widget.range.value;
    _controller.xRange = (r.start, r.end);
  }

  @override
  void dispose() {
    widget.range.removeListener(_follow);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final BenchSeries s = widget.data.series;
    return LvCartesianChart(
      controller: _controller,
      zoomBehavior: const LvZoomBehavior(),
      panBehavior: const LvPanBehavior(),
      trackballBehavior: const LvTrackballBehavior(),
      yAxis: LvNumericAxis(min: s.minY, max: s.maxY),
      series: <LvCartesianSeries>[
        LvLineSeries(data: widget.data.xy!, color: kLineColor, width: 1),
      ],
    );
  }
}

double _time(Sample s) => s.time;
double _value(Sample s) => s.value;

Paint _linePaint() => Paint()
  ..color = kLineColor
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1;

/// What an app might write first: one `Path` through every point, every
/// frame, clipped to the chart.
class NaivePainter extends CustomPainter {
  NaivePainter(this.series, this.range) : super(repaint: range);

  final BenchSeries series;
  final ValueListenable<XRange> range;
  final Paint _paint = _linePaint();

  @override
  void paint(Canvas canvas, Size size) {
    final XRange r = range.value;
    final Float64List xs = series.xs;
    final Float64List ys = series.ys;
    final double sx = size.width / r.span;
    final double sy = size.height / (series.maxY - series.minY);
    final Path path = Path()
      ..moveTo(
        (xs[0] - r.start) * sx,
        size.height - (ys[0] - series.minY) * sy,
      );
    for (int i = 1; i < xs.length; i++) {
      path.lineTo(
        (xs[i] - r.start) * sx,
        size.height - (ys[i] - series.minY) * sy,
      );
    }
    canvas
      ..clipRect(Offset.zero & size)
      ..drawPath(path, _paint);
  }

  @override
  bool shouldRepaint(NaivePainter oldDelegate) =>
      oldDelegate.series != series || oldDelegate.range != range;
}

/// Decimates the visible range to at most four points per pixel column and
/// draws them as one polyline.
class MinMaxPainter extends CustomPainter {
  MinMaxPainter(this.range, this.decimate) : super(repaint: range);

  final ValueListenable<XRange> range;
  final int Function(XRange range, Size size, Float32List out) decimate;
  final Paint _paint = _linePaint();
  Float32List _buffer = Float32List(0);

  @override
  void paint(Canvas canvas, Size size) {
    final int capacity = decimatedCapacity(size);
    if (_buffer.length < capacity) _buffer = Float32List(capacity);
    final int points = decimate(range.value, size, _buffer);
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRawPoints(
        PointMode.polygon,
        Float32List.sublistView(_buffer, 0, points * 2),
        _paint,
      );
  }

  @override
  bool shouldRepaint(MinMaxPainter oldDelegate) =>
      oldDelegate.range != range || oldDelegate.decimate != decimate;
}
