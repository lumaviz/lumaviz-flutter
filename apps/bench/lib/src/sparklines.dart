import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';

import 'series.dart';

/// Rows in the sparkline list; the series' points are split between them.
const int kSparklineRows = 500;

/// The height of one row of the sparkline list.
const double kSparklineRowHeight = 24;

const Color _sparklineColor = Color(0xFF3B5BDB);

/// One sparkline over the visible part of the series, made with
/// [LvSparkline.values] on a view of the y column: nothing is copied. A new
/// range makes a new view, so the sparkline reads its points again.
class SparklineChart extends StatelessWidget {
  const SparklineChart({super.key, required this.series, required this.range});

  final BenchSeries series;
  final ValueListenable<XRange> range;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<XRange>(
    valueListenable: range,
    builder: (BuildContext context, XRange r, Widget? _) {
      // x is the point index, so the range picks the indices directly.
      final int n = series.length;
      final int start = math.max(0, math.min(n - 1, r.start.floor()));
      final int end = math.max(start + 1, math.min(n, r.end.ceil() + 1));
      return LvSparkline.values(
        Float64List.sublistView(series.ys, start, end),
        color: _sparklineColor,
        lineWidth: 1,
        yRange: (series.minY, series.maxY),
      );
    },
  );
}

/// What the sparkline list scenarios move: the scroll position, and a
/// shift of one point that gives every row new data, as a live dashboard
/// would.
class SparklineListFeed {
  SparklineListFeed(this.series)
    : chunk = math.max(3, series.length ~/ kSparklineRows);

  final BenchSeries series;

  /// Points per row.
  final int chunk;

  final ScrollController scroll = ScrollController();

  /// 0 or 1: how far each row's window is moved along its chunk.
  final ValueNotifier<int> shift = ValueNotifier<int>(0);

  /// Row [row]'s y values: a view of its chunk, [chunk] − 1 long.
  Float64List rowValues(int row, int shift) {
    final int start = math.min(row * chunk, series.length - chunk) + shift;
    return Float64List.sublistView(series.ys, start, start + chunk - 1);
  }

  void dispose() {
    scroll.dispose();
    shift.dispose();
  }
}

/// [kSparklineRows] rows, each a label and a sparkline over its own part of
/// the series, in a lazily built list.
class SparklineList extends StatelessWidget {
  const SparklineList({super.key, required this.feed});

  final SparklineListFeed feed;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: feed.shift,
    builder: (BuildContext context, int shift, Widget? _) => ListView.builder(
      controller: feed.scroll,
      itemExtent: kSparklineRowHeight,
      itemCount: kSparklineRows,
      itemBuilder: (BuildContext context, int row) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 72,
              child: Text(
                'Sensor $row',
                style: const TextStyle(fontSize: 12, color: Color(0xFF374151)),
              ),
            ),
            Expanded(
              child: LvSparkline.values(
                feed.rowValues(row, shift),
                color: _sparklineColor,
                lineWidth: 1,
                markers: const LvSparklineMarkers(last: true),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
