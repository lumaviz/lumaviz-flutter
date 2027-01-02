import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';

// --8<-- [start:theme]
const _ink = Color(0xFFF5E9FF);
const _label = TextStyle(
  fontFamily: 'Roboto',
  fontSize: 11,
  color: Color(0xFFCDB8E0),
);

/// One theme for every Lumaviz component below it.
const brandTheme = LvThemeData(
  chart: LvChartThemeData(
    palette: [Color(0xFFFFB86B), Color(0xFF7EE0C6), Color(0xFFFF7EB6)],
    lineWidth: 3,
    axisLineColor: Color(0xFF7C6591),
    gridLineColor: Color(0x22F5E9FF),
    labelStyle: _label,
    legendTextStyle: TextStyle(fontSize: 12, color: _ink),
  ),
  gauge: LvGaugeThemeData(
    axisLineColor: Color(0xFF4A3560),
    axisLineWidth: 12,
    barColor: Color(0xFFFFB86B),
    labelStyle: _label,
  ),
);
// --8<-- [end:theme]

LvXYIndexed _wave(double phase) => LvXYIndexed(
  length: 60,
  x: (i) => i.toDouble(),
  y: (i) => 50 + 30 * math.sin(i / 9 + phase) + i / 3,
);
final _plays = _wave(0);
final _saves = _wave(1.4);

class BrandSample extends StatelessWidget {
  const BrandSample({super.key});

  @override
  Widget build(BuildContext context) => LvTheme(
    data: brandTheme,
    child: Container(
      decoration: BoxDecoration(
        color: const Color(0xFF2A1B3D),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: LvCartesianChart(
              semanticLabel: 'Plays and saves',
              legend: const LvLegend(),
              xAxis: const LvNumericAxis(nice: false),
              series: [
                LvLineSeries(name: 'Plays', data: _plays),
                LvLineSeries(name: 'Saves', data: _saves),
              ],
            ),
          ),
          const SizedBox(width: 24),
          const Expanded(
            flex: 2,
            child: LvRadialGauge(
              semanticLabel: 'Storage used',
              axes: [LvArcAxis(showTicks: false, showLabels: false)],
              pointers: [LvGaugeBar(value: 68, strokeCap: StrokeCap.round)],
              annotations: [
                LvRadialAnnotation(
                  child: Text(
                    '68%',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
