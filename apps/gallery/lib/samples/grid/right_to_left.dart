import 'package:flutter/widgets.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

import 'orders.dart';

final _orders = makeOrders();

class GridRightToLeftSample extends StatelessWidget {
  const GridRightToLeftSample({super.key});

  @override
  Widget build(BuildContext context) {
    // --8<-- [start:grid]
    // An app in Arabic or Hebrew already has this Directionality. Columns,
    // pinning, resizing and the arrow keys all follow it.
    return Directionality(
      textDirection: TextDirection.rtl,
      child: LvDataGrid<Order>(
        rows: _orders,
        columns: orderColumns,
        pinnedColumns: 1,
      ),
    );
    // --8<-- [end:grid]
  }
}
