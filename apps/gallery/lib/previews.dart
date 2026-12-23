// Widget previews of Lumaviz components, for `flutter widget-preview start`.
// Each one also shows a component at a large text size or right to left,
// which is how the accessibility and i18n pass looks at them.

import 'package:flutter/widget_previews.dart';
import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

import 'src/data.dart';

/// The size of chart previews.
const Size chartSize = Size(420, 280);

/// The size of gauge previews.
const Size gaugeSize = Size(280, 280);

/// Lays a preview out right to left.
Widget rightToLeft(Widget child) =>
    Directionality(textDirection: TextDirection.rtl, child: child);

@Preview(group: 'Charts', name: 'Line with legend', size: chartSize)
Widget lineChart() => LvCartesianChart(
  legend: const LvLegend(),
  series: <LvCartesianSeries>[
    LvLineSeries(name: 'Demand', data: randomWalk(300, seed: 2, step: 4)),
    LvLineSeries(name: 'Supply', data: randomWalk(300, seed: 3, step: 4)),
  ],
);

@Preview(
  group: 'Charts',
  name: 'Line with legend, text at 200%',
  size: chartSize,
  textScaleFactor: 2,
)
Widget lineChartLargeText() => lineChart();

@Preview(
  group: 'Charts',
  name: 'Line with legend, right to left',
  size: chartSize,
  wrapper: rightToLeft,
)
Widget lineChartRtl() => lineChart();

@Preview(group: 'Charts', name: 'Bars', size: chartSize)
Widget barChart() => LvCartesianChart(
  xAxis: const LvCategoryAxis(labels: <String>['Q1', 'Q2', 'Q3', 'Q4']),
  series: <LvCartesianSeries>[
    LvBarSeries(
      name: 'Revenue',
      data: LvXYIndexed(
        length: 4,
        x: (int i) => i.toDouble(),
        y: (int i) => <double>[12, 18, 15, 22][i],
      ),
    ),
  ],
);

@Preview(group: 'Charts', name: 'Sparkline', size: Size(160, 32))
Widget sparkline() => LvSparkline(
  data: randomWalk(200, step: 3),
  markers: const LvSparklineMarkers(last: true, high: true, low: true),
);

@Preview(group: 'Gauges', name: 'Radial gauge', size: gaugeSize)
Widget radialGauge() => LvRadialGauge(
  axes: const <LvArcAxis>[
    LvArcAxis(
      ranges: <LvRangeBand>[
        LvRangeBand(from: 0, to: 60),
        LvRangeBand(from: 60, to: 85),
        LvRangeBand(from: 85, to: 100),
      ],
    ),
  ],
  pointers: const <LvPointer>[LvGaugeNeedle(value: 64)],
);

@Preview(
  group: 'Gauges',
  name: 'Radial gauge, text at 200%',
  size: gaugeSize,
  textScaleFactor: 2,
)
Widget radialGaugeLargeText() => radialGauge();

@Preview(
  group: 'Gauges',
  name: 'Radial gauge, right to left',
  size: gaugeSize,
  wrapper: rightToLeft,
)
Widget radialGaugeRtl() => radialGauge();

@Preview(group: 'Gauges', name: 'Linear gauge', size: Size(320, 120))
Widget linearGauge() => const LvLinearGauge(
  axes: <LvLinearAxis>[
    LvLinearAxis(ranges: <LvRangeBand>[LvRangeBand(from: 80, to: 100)]),
  ],
  pointers: <LvPointer>[LvGaugeBar(value: 64), LvGaugeMarker(value: 75)],
);

@Preview(
  group: 'Gauges',
  name: 'Linear gauge, right to left',
  size: Size(320, 120),
  wrapper: rightToLeft,
)
Widget linearGaugeRtl() => linearGauge();

@Preview(
  group: 'Gauges',
  name: 'Linear gauge, text at 200%',
  size: Size(320, 160),
  textScaleFactor: 2,
)
Widget linearGaugeLargeText() => linearGauge();
