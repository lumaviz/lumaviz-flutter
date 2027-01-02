import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

import '../grid/orders.dart';
import 'panel.dart';

const _days = 90;

/// Three months of daily revenue, in thousands.
final List<double> _revenue = () {
  final random = math.Random(21);
  return [
    for (int i = 0; i < _days; i++)
      34 +
          i * 0.22 +
          7 * math.sin(i / 7 * 2 * math.pi) +
          random.nextDouble() * 8,
  ];
}();

final _start = DateTime(2026, 10);
double _dayAt(int i) =>
    DateTime(2026, 10, 1 + i).millisecondsSinceEpoch.toDouble();

final _revenueData = LvXYIndexed(
  length: _days,
  x: _dayAt,
  y: (i) => _revenue[i],
);
final _lastYear = LvXYIndexed(
  length: _days,
  x: _dayAt,
  y: (i) => _revenue[i] * 0.78 + 3 * math.cos(i / 9),
);

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _byWeekday = <double>[38, 41, 44, 47, 58, 72, 61];
final _weekdayData = LvXYIndexed(
  length: 7,
  x: (i) => i.toDouble(),
  y: (i) => _byWeekday[i],
);

List<double> _trend(int seed, double slope) {
  final random = math.Random(seed);
  double v = 50;
  return [
    for (int i = 0; i < 30; i++) v += (random.nextDouble() - 0.5) * 8 + slope,
  ];
}

final _kpis = [
  ('Revenue', r'$1.42M', '+12.4%', _trend(1, 1.1)),
  ('Orders', '8,214', '+6.1%', _trend(2, 0.7)),
  ('Average order', r'$173', '+5.9%', _trend(3, 0.5)),
  ('Returns', '2.8%', '-0.6%', _trend(4, -0.8)),
];

/// A shop's numbers on one page: every Lumaviz component at work together.
class ShopDashboard extends StatefulWidget {
  const ShopDashboard({super.key});

  @override
  State<ShopDashboard> createState() => _ShopDashboardState();
}

class _ShopDashboardState extends State<ShopDashboard> {
  final _orders = makeOrders(500);
  final _grid = LvGridController(
    sort: const LvGridSort('placed', ascending: false),
  );

  @override
  void dispose() {
    _grid.dispose();
    super.dispose();
  }

  Widget _kpi((String, String, String, List<double>) kpi) {
    final (name, value, change, trend) = kpi;
    final theme = LvTheme.of(context);
    return Panel(
      title: name,
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text('$change on last year', style: theme.chart.labelStyle),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: LvSparkline.values(
              trend,
              kind: LvSparklineKind.area,
              baseline: null,
              markers: const LvSparklineMarkers(last: true),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PanelRows(
    rows: [
      PanelRow(height: 112, [for (final kpi in _kpis) (1, _kpi(kpi))]),
      PanelRow(height: 320, [
        (
          3,
          Panel(
            title: 'Revenue, October to December',
            child: LvCartesianChart(
              semanticLabel: 'Daily revenue against last year',
              xAxis: LvDateTimeAxis(min: _start),
              yAxis: const LvNumericAxis(
                formatter: LvNumberFormatter(prefix: r'$', suffix: 'k'),
              ),
              legend: const LvLegend(),
              trackballBehavior: const LvTrackballBehavior(),
              zoomBehavior: const LvZoomBehavior(mouseWheel: false),
              panBehavior: const LvPanBehavior(),
              series: [
                LvAreaSeries(name: 'This year', data: _revenueData),
                LvLineSeries(name: 'Last year', data: _lastYear, width: 1.5),
              ],
            ),
          ),
        ),
        (
          1,
          const Panel(
            title: 'Quarter target',
            child: LvRadialGauge(
              semanticLabel: 'Share of the quarter target reached',
              axes: [
                LvArcAxis(showTicks: false, showLabels: false, lineWidth: 18),
              ],
              pointers: [LvGaugeBar(value: 87, strokeCap: StrokeCap.round)],
              annotations: [
                LvRadialAnnotation(
                  child: Text(
                    '87%',
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700),
                  ),
                ),
                LvRadialAnnotation(
                  angle: 180,
                  radius: 0.75,
                  child: Text(r'of $1.6M'),
                ),
              ],
            ),
          ),
        ),
      ]),
      PanelRow(height: 380, [
        (
          1,
          Panel(
            title: 'Average by weekday',
            child: LvCartesianChart(
              semanticLabel: 'Average revenue by weekday',
              xAxis: const LvCategoryAxis(labels: _weekdays),
              tooltipBehavior: const LvTooltipBehavior(),
              series: [LvBarSeries(name: 'Revenue', data: _weekdayData)],
            ),
          ),
        ),
        (
          2,
          Panel(
            title: 'Latest orders',
            child: LvDataGrid<Order>(
              rows: _orders,
              columns: orderColumns,
              controller: _grid,
            ),
          ),
        ),
      ]),
    ],
  );
}
