import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';

import '../theme.dart';
import '../widgets.dart';

/// KPI tiles and a table of 200 rows, each with a sparkline.
class SparklineDemo extends StatelessWidget {
  const SparklineDemo({super.key});

  static final List<Float64List> _rows = <Float64List>[
    for (int r = 0; r < 200; r++) _walk(r, 120),
  ];

  static Float64List _walk(int seed, int count) {
    final math.Random random = math.Random(seed);
    final Float64List ys = Float64List(count);
    double y = 50;
    for (int i = 0; i < count; i++) {
      y += (random.nextDouble() - 0.48) * 6;
      ys[i] = y;
    }
    return ys;
  }

  @override
  Widget build(BuildContext context) {
    final GalleryColors colors = GalleryTheme.of(context);
    final TextStyle value = TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      color: colors.text,
    );
    final TextStyle label = TextStyle(fontSize: 12, color: colors.muted);
    Widget tile(String name, Float64List ys, LvSparkline spark) => DemoPanel(
      title: name,
      child: Row(
        children: <Widget>[
          Text(ys.last.toStringAsFixed(1), style: value),
          const SizedBox(width: 12),
          Expanded(child: spark),
        ],
      ),
    );
    return PanelGrid(
      height: 120,
      children: <Widget>[
        tile(
          'Line, with the high, low and last points',
          _rows[0],
          LvSparkline.values(
            _rows[0],
            semanticLabel: 'Revenue',
            markers: const LvSparklineMarkers(
              high: true,
              low: true,
              last: true,
            ),
          ),
        ),
        tile(
          'Area, with the average',
          _rows[1],
          LvSparkline.values(
            _rows[1],
            semanticLabel: 'Visitors',
            kind: LvSparklineKind.area,
            baseline: null,
            referenceLine: const LvSparklineReferenceLine.average(),
          ),
        ),
        tile(
          'Bars around a baseline',
          _rows[2],
          LvSparkline.values(
            Float64List.fromList(<double>[
              for (int i = 1; i < 40; i++) _rows[2][i] - _rows[2][i - 1],
            ]),
            semanticLabel: 'Daily change',
            kind: LvSparklineKind.bar,
          ),
        ),
        DemoPanel(
          title: '200 rows',
          caption: 'Sparklines add no layers, so a long list stays cheap.',
          child: ListView.builder(
            itemCount: _rows.length,
            itemExtent: 28,
            itemBuilder: (BuildContext context, int i) => Row(
              children: <Widget>[
                SizedBox(
                  width: 90,
                  child: Text('Store ${i + 1}', style: label),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: LvSparkline.values(
                      _rows[i],
                      markers: const LvSparklineMarkers(last: true),
                    ),
                  ),
                ),
                SizedBox(
                  width: 56,
                  child: Text(
                    _rows[i].last.toStringAsFixed(1),
                    textAlign: TextAlign.end,
                    style: label,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
