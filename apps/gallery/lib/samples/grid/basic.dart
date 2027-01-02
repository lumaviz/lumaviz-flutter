import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

class Planet {
  const Planet(this.name, this.kind, this.moons, this.days, this.radius);

  final String name;
  final String kind;
  final int moons;
  final double days;
  final double radius;
}

const _planets = <Planet>[
  Planet('Mercury', 'Rocky', 0, 88, 2440),
  Planet('Venus', 'Rocky', 0, 224.7, 6052),
  Planet('Earth', 'Rocky', 1, 365.2, 6371),
  Planet('Mars', 'Rocky', 2, 687, 3390),
  Planet('Jupiter', 'Gas giant', 95, 4331, 69911),
  Planet('Saturn', 'Gas giant', 146, 10747, 58232),
  Planet('Uranus', 'Ice giant', 28, 30589, 25362),
  Planet('Neptune', 'Ice giant', 16, 59800, 24622),
];

class GridBasicSample extends StatelessWidget {
  const GridBasicSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:grid]
    return LvDataGrid<Planet>(
      rows: _planets, // your own list, read in place
      columns: [
        LvGridColumn<Planet, String>(
          id: 'name',
          label: 'Planet',
          value: (p) => p.name,
        ),
        LvGridColumn<Planet, String>(
          id: 'kind',
          label: 'Kind',
          value: (p) => p.kind,
        ),
        LvGridColumn<Planet, int>(
          id: 'moons',
          label: 'Moons',
          value: (p) => p.moons,
          alignment: AlignmentDirectional.centerEnd,
        ),
        LvGridColumn<Planet, double>(
          id: 'days',
          label: 'Year',
          width: 140,
          value: (p) => p.days,
          formatter: const LvNumberFormatter(decimals: 1, suffix: ' days'),
          alignment: AlignmentDirectional.centerEnd,
        ),
        LvGridColumn<Planet, double>(
          id: 'radius',
          label: 'Radius',
          width: 140,
          value: (p) => p.radius,
          formatter: const LvNumberFormatter(suffix: ' km'),
          alignment: AlignmentDirectional.centerEnd,
        ),
      ],
    );
    // --8<-- [end:grid]
  }
}
