// A Material app whose Lumaviz chart and gauge follow its theme through
// lumaviz_material. Switch between light and dark, or pick another seed
// colour: the series colours, axes, labels, tooltip and gauge change with
// the rest of the app.
//
// Run it with `flutter run -d chrome`. Only the web platform is checked in:
// add another with `flutter create . --platforms macos` (or android, ios,
// windows, linux), and in the Lumaviz repository delete the
// test/widget_test.dart that adds.

import 'dart:math' as math;

import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_gauges/lumaviz_gauges.dart';
import 'package:lumaviz_material/lumaviz_material.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const MaterialExample());

/// The example app.
class MaterialExample extends StatefulWidget {
  /// Creates the app.
  const MaterialExample({super.key});

  @override
  State<MaterialExample> createState() => _MaterialExampleState();
}

class _MaterialExampleState extends State<MaterialExample> {
  static const Map<String, Color> _seeds = <String, Color>{
    'Indigo': Colors.indigo,
    'Teal': Colors.teal,
    'Orange': Colors.deepOrange,
  };

  Color _seed = Colors.indigo;
  bool _dark = false;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'lumaviz_material',
    theme: ThemeData(colorSchemeSeed: _seed),
    darkTheme: ThemeData(colorSchemeSeed: _seed, brightness: Brightness.dark),
    themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
    // Below the app's theme, so every route gets tokens that follow it.
    builder: (BuildContext context, Widget? child) =>
        LvMaterialTheme(child: child!),
    home: Scaffold(
      appBar: AppBar(
        title: const Text('Lumaviz + Material'),
        actions: <Widget>[
          const Text('Dark'),
          Switch(
            value: _dark,
            onChanged: (bool value) => setState(() => _dark = value),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          SegmentedButton<Color>(
            segments: <ButtonSegment<Color>>[
              for (final MapEntry<String, Color> seed in _seeds.entries)
                ButtonSegment<Color>(value: seed.value, label: Text(seed.key)),
            ],
            selected: <Color>{_seed},
            onSelectionChanged: (Set<Color> value) =>
                setState(() => _seed = value.single),
          ),
          const SizedBox(height: 16),
          const Card(
            child: Padding(padding: EdgeInsets.all(16), child: _RevenueChart()),
          ),
          const SizedBox(height: 16),
          const Card(
            child: Padding(padding: EdgeInsets.all(16), child: _LoadGauge()),
          ),
        ],
      ),
    ),
  );
}

/// Three series, so the palette shows: primary, tertiary and a spread hue.
class _RevenueChart extends StatelessWidget {
  const _RevenueChart();

  static final List<LvXYIndexed> _regions = <LvXYIndexed>[
    for (int r = 0; r < 3; r++)
      LvXYIndexed(
        length: 52,
        x: (int i) => i.toDouble(),
        y: (int i) => 40 + 10 * r + 12 * math.sin(i / 6 + r),
      ),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text('Revenue per week', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      SizedBox(
        height: 240,
        child: LvCartesianChart(
          semanticLabel: 'Revenue per week by region',
          zoomBehavior: const LvZoomBehavior(),
          panBehavior: const LvPanBehavior(),
          trackballBehavior: const LvTrackballBehavior(),
          legend: const LvLegend(),
          series: <LvCartesianSeries>[
            LvLineSeries(name: 'North', data: _regions[0]),
            LvLineSeries(name: 'South', data: _regions[1]),
            LvAreaSeries(name: 'West', data: _regions[2]),
          ],
        ),
      ),
    ],
  );
}

/// A gauge whose track, ticks, bar and needle come from the colour scheme.
class _LoadGauge extends StatefulWidget {
  const _LoadGauge();

  @override
  State<_LoadGauge> createState() => _LoadGaugeState();
}

class _LoadGaugeState extends State<_LoadGauge> {
  double _load = 64;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text('Server load', style: Theme.of(context).textTheme.titleMedium),
      SizedBox(
        height: 220,
        child: LvRadialGauge(
          semanticLabel: 'Server load',
          axes: const <LvArcAxis>[
            LvArcAxis(
              formatter: LvNumberFormatter(suffix: '%'),
              ranges: <LvRangeBand>[
                LvRangeBand(from: 0, to: 60),
                LvRangeBand(from: 60, to: 85),
                LvRangeBand(from: 85, to: 100),
              ],
            ),
          ],
          pointers: <LvPointer>[
            LvGaugeBar(value: _load, thickness: 6, offset: 14),
            LvGaugeNeedle(
              value: _load,
              draggable: true,
              semanticLabel: 'Load',
              onChanged: (double value) => setState(() => _load = value),
            ),
          ],
          annotations: <LvRadialAnnotation>[
            LvRadialAnnotation(
              angle: 180,
              radius: 0.4,
              child: Text(
                '${_load.round()}%',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
