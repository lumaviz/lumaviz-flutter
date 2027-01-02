import 'package:flutter/widgets.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

const _products = <String>[
  'Lamp', 'Desk', 'Chair', 'Shelf', 'Sofa', 'Rug', 'Mirror', 'Stool', //
];
const _quarters = <String>['Q1', 'Q2', 'Q3', 'Q4'];

class GridStackedHeadersSample extends StatelessWidget {
  const GridStackedHeadersSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:grid]
    return LvDataGrid<int>.indexed(
      rowCount: _products.length,
      headerHeight: 34, // each level of groups adds a row this tall
      headerGroups: const [
        LvGridHeaderGroup(
          label: 'Units sold, 2026',
          groups: [
            LvGridHeaderGroup(label: 'First half', columns: ['Q1', 'Q2']),
            LvGridHeaderGroup(label: 'Second half', columns: ['Q3', 'Q4']),
          ],
        ),
      ],
      columns: [
        const LvGridColumn<int, String>(
          id: 'product',
          label: 'Product',
          width: 160,
        ),
        for (final quarter in _quarters)
          LvGridColumn<int, int>(
            id: quarter,
            label: quarter,
            width: 130,
            alignment: AlignmentDirectional.centerEnd,
          ),
      ],
      cellValue: (row, column) =>
          column == 0 ? _products[row] : 40 + (row * 31 + column * 47) % 160,
    );
    // --8<-- [end:grid]
  }
}
