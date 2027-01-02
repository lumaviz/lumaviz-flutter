import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

import 'series.dart';

/// Where an [LvLegend] sits around the chart.
enum LvLegendPosition {
  /// Above the chart, items in rows.
  top,

  /// Below the chart, items in rows.
  bottom,

  /// Before the chart in reading order, items in columns.
  left,

  /// After the chart in reading order, items in columns.
  right;

  /// Whether the legend runs along the chart's width.
  bool get isHorizontal => this == top || this == bottom;
}

/// Builds one legend item.
typedef LvLegendItemBuilder = Widget Function(
  BuildContext context,
  LvLegendItem item,
);

/// A legend for an [LvCartesianChart]: an item per series, with its colour
/// and name.
///
/// ![A legend beside a chart, one series hidden](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/charts-legend.webp)
///
/// Tapping an item, or pressing Enter or Space on it, hides its series and
/// shows it again, unless [toggleSeries] is false. Which series are hidden
/// is kept in the chart's [LvChartController].
///
/// An item that toggles is at least as large as the platform's minimum
/// touch target: 48 by 48 on Android, 44 by 44 on iOS, and 24 by 24 on
/// desktops. The item is drawn at its own size in the middle of that area.
///
/// ```dart
/// LvCartesianChart(
///   legend: const LvLegend(position: LvLegendPosition.right),
///   series: series,
/// )
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/charts/legend/).
///
/// {@category Interaction}
@immutable
final class LvLegend {
  /// Creates a legend.
  const LvLegend({
    this.position = LvLegendPosition.bottom,
    this.toggleSeries = true,
    this.itemBuilder,
  });

  /// Where the legend sits.
  final LvLegendPosition position;

  /// Whether tapping an item hides and shows its series.
  final bool toggleSeries;

  /// Builds each item, or null for [LvLegendTile]. The legend adds tapping,
  /// focus and screen reader support around what it returns.
  final LvLegendItemBuilder? itemBuilder;

  @override
  bool operator ==(Object other) =>
      other is LvLegend &&
      other.position == position &&
      other.toggleSeries == toggleSeries &&
      other.itemBuilder == itemBuilder;

  @override
  int get hashCode => Object.hash(position, toggleSeries, itemBuilder);
}

/// One series' entry in a legend.
@immutable
final class LvLegendItem {
  /// Creates a legend item.
  const LvLegendItem({
    required this.seriesIndex,
    required this.series,
    required this.color,
    required this.hidden,
  });

  /// The series' position in the chart's list.
  final int seriesIndex;

  /// The series.
  final LvCartesianSeries series;

  /// The series' colour.
  final Color color;

  /// Whether the series is hidden.
  final bool hidden;

  /// The series' name, or "Series n" (counting from 1) when it has none.
  String get label => series.name ?? 'Series ${seriesIndex + 1}';

  @override
  bool operator ==(Object other) =>
      other is LvLegendItem &&
      other.seriesIndex == seriesIndex &&
      other.series == series &&
      other.color == color &&
      other.hidden == hidden;

  @override
  int get hashCode => Object.hash(seriesIndex, series, color, hidden);
}

/// The default legend item: a swatch drawn like the series (a line, a
/// filled area, a bar or a marker) and its name, faded when the series is
/// hidden. Its text follows [LvChartThemeData.legendTextStyle].
///
/// A series with a renderer shows the swatch its
/// [LvSeriesRenderer.paintSwatch] paints, if it paints one; an
/// [LvCustomSeries] otherwise shows a filled square.
class LvLegendTile extends StatelessWidget {
  /// Creates the default item for [item].
  const LvLegendTile({super.key, required this.item});

  /// What to show.
  final LvLegendItem item;

  @override
  Widget build(BuildContext context) {
    final LvChartThemeData theme = LvTheme.of(context).chart;
    return Opacity(
      opacity: item.hidden ? 0.4 : 1,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CustomPaint(
            size: const Size(16, 12),
            painter: _SwatchPainter(item.series, item.color),
          ),
          const SizedBox(width: 6),
          Text(item.label, style: theme.legendTextStyle),
        ],
      ),
    );
  }
}

class _SwatchPainter extends CustomPainter {
  _SwatchPainter(this.series, this.color);

  final LvCartesianSeries series;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (series.renderer?.paintSwatch(canvas, size, color) ?? false) return;
    final Offset c = size.center(Offset.zero);
    final Paint fill = Paint()..color = color;
    switch (series) {
      case LvLineSeries() || LvStepLineSeries():
        canvas.drawLine(
          Offset(0, c.dy),
          Offset(size.width, c.dy),
          Paint()
            ..color = color
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round,
        );
      case LvAreaSeries(:final Color? fillColor):
        canvas
          ..drawRect(
            Rect.fromLTRB(0, c.dy - 3, size.width, size.height),
            Paint()..color = fillColor ?? color.withValues(alpha: color.a / 4),
          )
          ..drawLine(
            Offset(0, c.dy - 3),
            Offset(size.width, c.dy - 3),
            Paint()
              ..color = color
              ..strokeWidth = 2,
          );
      case LvBarSeries() || LvCustomSeries():
        canvas.drawRect(
          Rect.fromCenter(center: c, width: 10, height: 10),
          fill,
        );
      case LvScatterSeries(:final LvMarkerShape shape):
        if (shape == LvMarkerShape.circle) {
          canvas.drawCircle(c, 4, fill);
        } else {
          canvas.drawRect(
            Rect.fromCenter(center: c, width: 8, height: 8),
            fill,
          );
        }
    }
  }

  @override
  bool shouldRepaint(_SwatchPainter oldDelegate) =>
      oldDelegate.series != series || oldDelegate.color != color;
}
