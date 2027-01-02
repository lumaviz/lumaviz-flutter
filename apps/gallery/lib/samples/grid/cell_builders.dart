import 'package:flutter/widgets.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

class Stock {
  const Stock(this.name, this.level, this.share, this.history);

  final String name;
  final String level;
  final double share;
  final List<double> history;
}

const _stock = <Stock>[
  Stock('Espresso beans', 'High', 0.92, [4, 5, 5, 6, 7, 7, 8, 9]),
  Stock('Oat milk', 'Low', 0.18, [9, 8, 6, 6, 5, 3, 3, 2]),
  Stock('Paper cups', 'Medium', 0.54, [5, 7, 4, 6, 5, 7, 5, 6]),
  Stock('Filters', 'High', 0.81, [3, 3, 5, 6, 6, 8, 8, 8]),
  Stock('Syrup', 'Low', 0.12, [7, 6, 6, 4, 4, 3, 2, 1]),
  Stock('Napkins', 'Medium', 0.47, [6, 5, 6, 4, 6, 5, 4, 5]),
  Stock('Tea', 'High', 0.77, [5, 5, 6, 6, 7, 6, 8, 8]),
];

class GridCellBuildersSample extends StatelessWidget {
  const GridCellBuildersSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:grid]
    return LvDataGrid<Stock>(
      rows: _stock,
      rowHeight: 44,
      columns: [
        LvGridColumn<Stock, String>(
          id: 'name',
          label: 'Item',
          width: 160,
          value: (s) => s.name,
        ),
        // Any widget can be a cell. The column still sorts by its value.
        LvGridColumn<Stock, String>(
          id: 'level',
          label: 'Level',
          value: (s) => s.level,
          cellBuilder: (context, level, row) => _Chip(level),
        ),
        LvGridColumn<Stock, double>(
          id: 'share',
          label: 'Left',
          width: 170,
          value: (s) => s.share,
          cellBuilder: (context, share, row) => _Meter(share),
        ),
        LvGridColumn<Stock, List<double>>(
          id: 'history',
          label: 'Last 8 weeks',
          width: 190,
          sortable: false,
          value: (s) => s.history,
          cellBuilder: (context, history, row) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: LvSparkline.values(
              history,
              yRange: const (0, 10), // one scale for every row
              markers: const LvSparklineMarkers(last: true),
            ),
          ),
        ),
      ],
    );
    // --8<-- [end:grid]
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.level);

  final String level;

  @override
  Widget build(BuildContext context) {
    final color = switch (level) {
      'High' => const Color(0xFF00664A),
      'Low' => const Color(0xFF9A3412),
      _ => const Color(0xFF7A5200),
    };
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          level,
          style: const TextStyle(fontSize: 12, color: Color(0xFFFFFFFF)),
        ),
      ),
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter(this.share);

  final double share;

  @override
  Widget build(BuildContext context) {
    final theme = LvTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Text(
              '${(share * 100).round()}%',
              style: theme.grid.cellTextStyle,
            ),
          ),
          Expanded(
            child: Container(
              height: 8,
              alignment: AlignmentDirectional.centerStart,
              decoration: BoxDecoration(
                color: theme.gauge.axisLineColor,
                borderRadius: BorderRadius.circular(4),
              ),
              child: FractionallySizedBox(
                widthFactor: share,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.gauge.barColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
