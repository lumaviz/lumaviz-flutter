import 'package:flutter/widgets.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

import 'orders.dart';

class GridPagesSample extends StatefulWidget {
  const GridPagesSample({super.key});

  @override
  State<GridPagesSample> createState() => _GridPagesSampleState();
}

class _GridPagesSampleState extends State<GridPagesSample> {
  final _orders = makeOrders();
  final _controller = LvGridController()..pageSize = 20;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // --8<-- [start:grid]
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: LvDataGrid<Order>(
          rows: _orders,
          columns: orderColumns,
          controller: _controller, // with pageSize set to 20
        ),
      ),
      // Goes anywhere, and can be left out for a pager of your own.
      LvGridPager(
        controller: _controller,
        label: (page, count) => '${page + 1} / $count',
      ),
    ],
  );
  // --8<-- [end:grid]
}
