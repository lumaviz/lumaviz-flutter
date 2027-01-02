import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';

const _revenue = <double>[
  31, 34, 33, 38, 41, 39, 44, 47, 45, 43, 48, 53, 51, 56, 60, 58, //
];
const _visitors = <double>[
  52, 49, 55, 61, 58, 50, 46, 53, 62, 66, 60, 57, 63, 70, 68, 65, //
];
const _change = <double>[
  3, -1, 5, 3, -2, 5, 3, -2, -2, 5, 5, -2, 5, 4, -2, 6, //
];

class SparklineSample extends StatelessWidget {
  const SparklineSample({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    children: [
      // --8<-- [start:sparklines]
      // x is the index, so a list of values is all it needs.
      _Kpi(
        name: 'Revenue',
        value: r'$58k',
        chart: LvSparkline.values(
          _revenue,
          markers: LvSparklineMarkers(high: true, low: true, last: true),
        ),
      ),
      _Kpi(
        name: 'Visitors',
        value: '6,540',
        chart: LvSparkline.values(
          _visitors,
          kind: LvSparklineKind.area,
          baseline: null, // fill to the bottom edge rather than to zero
          referenceLine: LvSparklineReferenceLine.average(),
        ),
      ),
      _Kpi(
        name: 'Daily change',
        value: '+6%',
        chart: LvSparkline.values(_change, kind: LvSparklineKind.bar),
      ),
      // --8<-- [end:sparklines]
    ],
  );
}

/// A name, its value, and the sparkline that led to it.
class _Kpi extends StatelessWidget {
  const _Kpi({required this.name, required this.value, required this.chart});

  final String name;
  final String value;
  final Widget chart;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Row(
      children: [
        SizedBox(width: 104, child: Text(name)),
        SizedBox(
          width: 96,
          child: Text(
            value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: chart,
          ),
        ),
      ],
    ),
  );
}
