// Charts from lumaviz_charts on Flutter's widgets layer alone:
//
// - a line chart over 200,000 points, with zoom, pan, a trackball and a
//   legend that hides and shows series;
// - a bar chart on a category axis, with a tooltip;
// - sparklines for a row of KPI tiles.
//
// Run it with `flutter run -d chrome`. Only the web platform is checked in:
// add another with `flutter create . --platforms macos` (or android, ios,
// windows, linux), and in the Lumaviz repository delete the
// test/widget_test.dart that adds.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

void main() => runApp(const ChartsExample());

/// The example app, in a plain [WidgetsApp].
class ChartsExample extends StatelessWidget {
  /// Creates the app.
  const ChartsExample({super.key});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'lumaviz_charts',
    color: const Color(0xFF0072B2),
    textStyle: const TextStyle(fontSize: 14, color: Color(0xFF111827)),
    builder: (BuildContext context, Widget? child) => const ColoredBox(
      color: Color(0xFFFFFFFF),
      child: SafeArea(child: ChartsPage()),
    ),
  );
}

/// Two charts and a row of sparklines.
class ChartsPage extends StatefulWidget {
  /// Creates the page.
  const ChartsPage({super.key});

  @override
  State<ChartsPage> createState() => _ChartsPageState();
}

class _ChartsPageState extends State<ChartsPage> {
  // Two sensors, 100,000 readings each, in typed columns: the fastest form.
  final LvXYColumns _indoor = _walk(100000, base: 21, seed: 1);
  final LvXYColumns _outdoor = _walk(100000, base: 12, seed: 2);
  final LvChartController _controller = LvChartController();

  static const List<String> _months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  static const List<double> _sales = <double>[
    42,
    38,
    51,
    47,
    60,
    72,
    68,
    75,
    63,
    58,
    49,
    66,
  ];

  /// A slow wave with a random walk on top.
  static LvXYColumns _walk(int n, {required double base, required int seed}) {
    final math.Random random = math.Random(seed);
    final Float64List x = Float64List(n);
    final Float64List y = Float64List(n);
    double drift = 0;
    for (int i = 0; i < n; i++) {
      drift += random.nextDouble() - 0.5;
      x[i] = i.toDouble();
      y[i] = base + 4 * math.sin(i / 4000) + drift / 20;
    }
    return LvXYColumns(x: x, y: y);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: <Widget>[
      const _Title('Temperature, 200,000 points'),
      const Text('Pinch, scroll or drag to zoom and pan. Tap the legend.'),
      SizedBox(
        height: 280,
        child: LvCartesianChart(
          semanticLabel: 'Indoor and outdoor temperature',
          controller: _controller,
          yAxis: LvNumericAxis(formatter: LvNumberFormatter(suffix: ' °C')),
          zoomBehavior: const LvZoomBehavior(),
          panBehavior: const LvPanBehavior(),
          trackballBehavior: const LvTrackballBehavior(),
          legend: const LvLegend(),
          series: <LvCartesianSeries>[
            LvLineSeries(name: 'Indoor', data: _indoor),
            LvLineSeries(name: 'Outdoor', data: _outdoor),
          ],
        ),
      ),
      GestureDetector(
        onTap: _controller.reset,
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text('Reset zoom', style: TextStyle(color: Color(0xFF0072B2))),
        ),
      ),
      const SizedBox(height: 24),
      const _Title('Sales per month'),
      SizedBox(
        height: 220,
        child: LvCartesianChart(
          semanticLabel: 'Sales per month',
          xAxis: const LvCategoryAxis(labels: _months),
          yAxis: const LvNumericAxis(min: 0),
          tooltipBehavior: const LvTooltipBehavior(),
          series: <LvCartesianSeries>[
            LvBarSeries(
              name: 'Sales',
              data: LvXYIndexed(
                length: _sales.length,
                x: (int i) => i.toDouble(),
                y: (int i) => _sales[i],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      const _Title('This week'),
      const Row(
        children: <Widget>[
          Expanded(
            child: _Kpi(
              label: 'Visitors',
              values: <double>[120, 132, 101, 134, 190, 230, 210],
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: _Kpi(
              label: 'Sign-ups',
              values: <double>[8, 12, 9, 15, 14, 21, 25],
              kind: LvSparklineKind.bar,
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: _Kpi(
              label: 'Errors',
              values: <double>[5, 3, 6, 2, 4, 1, 2],
              kind: LvSparklineKind.area,
            ),
          ),
        ],
      ),
    ],
  );
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(
      text,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
    ),
  );
}

/// A tile with a label, the latest value and a sparkline of the week.
class _Kpi extends StatelessWidget {
  const _Kpi({
    required this.label,
    required this.values,
    this.kind = LvSparklineKind.line,
  });

  final String label;
  final List<double> values;
  final LvSparklineKind kind;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: const Color(0xFFE5E7EB)),
      borderRadius: const BorderRadius.all(Radius.circular(8)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: const TextStyle(color: Color(0xFF6B7280))),
          Text(
            values.last.toStringAsFixed(0),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 32,
            child: LvSparkline.values(
              values,
              kind: kind,
              markers: const LvSparklineMarkers(last: true),
            ),
          ),
        ],
      ),
    ),
  );
}
