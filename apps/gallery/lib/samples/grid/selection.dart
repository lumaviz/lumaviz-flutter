import 'package:flutter/widgets.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

import 'orders.dart';

class GridSelectionSample extends StatefulWidget {
  const GridSelectionSample({super.key});

  @override
  State<GridSelectionSample> createState() => _GridSelectionSampleState();
}

class _GridSelectionSampleState extends State<GridSelectionSample> {
  final _orders = makeOrders();
  final _controller = LvGridController()..selectRows([1, 2, 4]);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _summary() {
    final total = _controller.selectedRows.fold<double>(
      0,
      (sum, row) => sum + _orders[row].total,
    );
    return '${_controller.selectedCount} selected, '
        '\$${total.toStringAsFixed(2)} in total';
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // The controller tells its listeners when the selection changes.
      ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => Text(_summary()),
      ),
      const SizedBox(height: 12),
      Expanded(
        // --8<-- [start:grid]
        child: LvDataGrid<Order>(
          rows: _orders,
          columns: orderColumns,
          controller: _controller,
          selection: const LvGridSelectionBehavior(
            mode: LvGridSelectionMode.multiple,
          ),
        ),
        // --8<-- [end:grid]
      ),
    ],
  );
}
