import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

const _teams = <String>[
  'All teams', 'Design', 'Mobile', 'Web', 'Platform', 'Data', 'Support', //
  'Sales', 'Finance', 'Legal', 'People', 'Research', 'Security', 'Docs',
];
const _months = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

double _spend(int team, int month) => team == 0
    ? [for (int t = 1; t < _teams.length; t++) _spend(t, month)]
          .reduce((a, b) => a + b)
    : 12.0 + (team * 17 + month * 29) % 41;

class GridPinnedSample extends StatelessWidget {
  const GridPinnedSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:grid]
    // No row objects here: the grid asks for each cell by its index.
    return LvDataGrid<int>.indexed(
      rowCount: _teams.length,
      pinnedColumns: 1, // "Team" stays while the months scroll sideways
      frozenRows: 1, // "All teams" stays while the teams scroll
      columns: [
        const LvGridColumn<int, String>(id: 'team', label: 'Team'),
        for (final month in _months)
          LvGridColumn<int, double>(
            id: month,
            label: month,
            width: 90,
            sortable: false,
            formatter: const LvNumberFormatter(prefix: r'$', suffix: 'k'),
            alignment: AlignmentDirectional.centerEnd,
          ),
      ],
      cellValue: (row, column) =>
          column == 0 ? _teams[row] : _spend(row, column - 1),
    );
    // --8<-- [end:grid]
  }
}
