// A small line chart drawn with lumaviz_core alone, on Flutter's widgets
// layer: the readings are read in place through LvXYMapped, LvLinearScale
// picks round ticks, LvNumberFormatter and LvDateTimeFormatter write the
// labels, and the colours come from the nearest LvTheme. lumaviz_charts does
// the same at scale; this shows the pieces it is built from.
//
// Run it with `flutter run -d chrome`. Only the web platform is checked in:
// add another with `flutter create . --platforms macos` (or android, ios,
// windows, linux), and in the Lumaviz repository delete the
// test/widget_test.dart that adds.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

void main() => runApp(const CoreExample());

/// One day's step count.
class Reading {
  /// Creates a reading.
  const Reading(this.day, this.steps);

  /// The day.
  final DateTime day;

  /// The steps walked that day.
  final double steps;
}

/// Thirty days of readings, kept as the app's own objects.
final List<Reading> readings = <Reading>[
  for (int i = 0; i < 30; i++)
    Reading(
      DateTime(2026, 11, 1 + i),
      7000 + 2500 * math.sin(i / 4) + (i * 37 % 11) * 180,
    ),
];

/// The example app: a theme, and a chart that reads it.
class CoreExample extends StatelessWidget {
  /// Creates the app.
  const CoreExample({super.key});

  @override
  Widget build(BuildContext context) {
    // Start from the default tokens and change two of them.
    final LvThemeData theme = LvThemeData.fallback.copyWith(
      chart: LvThemeData.fallback.chart.copyWith(
        palette: const <Color>[Color(0xFF009E73)],
        lineWidth: 3,
      ),
    );
    return WidgetsApp(
      title: 'lumaviz_core',
      color: const Color(0xFF009E73),
      textStyle: const TextStyle(fontSize: 14, color: Color(0xFF111827)),
      builder: (BuildContext context, Widget? child) => LvTheme(
        data: theme,
        child: ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'Steps per day, November',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: MiniLineChart(
                      data: LvXYMapped<Reading>(
                        readings,
                        x: (Reading r) =>
                            r.day.millisecondsSinceEpoch.toDouble(),
                        y: (Reading r) => r.steps,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A line through x/y data, with y ticks and the first and last dates, in
/// the colours of the nearest [LvTheme].
class MiniLineChart extends StatelessWidget {
  /// Creates a chart of [data], whose x values are times in milliseconds.
  const MiniLineChart({super.key, required this.data});

  /// The points.
  final LvXYData data;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _LinePainter(data, LvTheme.of(context).chart),
  );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.data, this.theme);

  final LvXYData data;
  final LvChartThemeData theme;

  static const LvDateTimeFormatter _dates = LvDateTimeFormatter('d MMM');

  @override
  void paint(Canvas canvas, Size size) {
    final LvXYBounds? bounds = data.bounds();
    if (bounds == null) return;
    const double left = 56;
    final double bottom = size.height - 24;

    // A y scale widened to round ticks, and an x scale over the data.
    final LvLinearScale y = LvLinearScale(
      domain: (bounds.minY, bounds.maxY),
      range: (bottom, 0),
    ).nice(count: 5);
    final LvLinearScale x = LvLinearScale(
      domain: (bounds.minX, bounds.maxX),
      range: (left, size.width),
    );

    final List<double> ticks = y.ticks(count: 5);
    final LvNumberFormatter format = LvNumberFormatter.forStep(
      ticks.length > 1 ? ticks[1] - ticks[0] : 1,
    );
    final Paint grid = Paint()..color = theme.gridLineColor;
    for (final double tick in ticks) {
      final double py = y.map(tick);
      canvas.drawLine(Offset(left, py), Offset(size.width, py), grid);
      _label(canvas, format.format(tick), Offset(left - theme.labelGap, py), 1);
    }
    for (final int i in <int>[0, data.length - 1]) {
      final DateTime day = DateTime.fromMillisecondsSinceEpoch(
        data.xAt(i).toInt(),
      );
      _label(
        canvas,
        _dates.format(day),
        Offset(x.map(data.xAt(i)), bottom + 14),
        i == 0 ? 0 : 1,
      );
    }
    canvas.drawLine(
      Offset(left, bottom),
      Offset(size.width, bottom),
      Paint()..color = theme.axisLineColor,
    );

    final Path line = Path()..moveTo(x.map(data.xAt(0)), y.map(data.yAt(0)));
    for (int i = 1; i < data.length; i++) {
      line.lineTo(x.map(data.xAt(i)), y.map(data.yAt(i)));
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = theme.seriesColor(0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = theme.lineWidth
        ..strokeJoin = StrokeJoin.round,
    );
  }

  /// Draws [text] centred vertically on [at], with its [anchor] (0 left,
  /// 1 right) there.
  void _label(Canvas canvas, String text, Offset at, double anchor) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: theme.labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      at - Offset(painter.width * anchor, painter.height / 2),
    );
    painter.dispose();
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) =>
      oldDelegate.data != data || oldDelegate.theme != theme;
}
