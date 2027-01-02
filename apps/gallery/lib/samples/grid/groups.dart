import 'package:flutter/widgets.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

import '../sample_button.dart';
import 'orders.dart';

class GridGroupsSample extends StatefulWidget {
  const GridGroupsSample({super.key});

  @override
  State<GridGroupsSample> createState() => _GridGroupsSampleState();
}

class _GridGroupsSampleState extends State<GridGroupsSample> {
  final _orders = makeOrders();
  // --8<-- [start:controller]
  final _controller = LvGridController()
    ..groupBy('status')
    ..setGroupCollapsed('New', true);
  // --8<-- [end:controller]

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          SampleButton(
            label: 'By status',
            onPressed: () => _controller.groupBy('status'),
          ),
          SampleButton(
            label: 'By city',
            onPressed: () => _controller.groupBy('city'),
          ),
          SampleButton(
            label: 'Collapse all',
            onPressed: _controller.collapseAllGroups,
          ),
          SampleButton(
            label: 'Expand all',
            onPressed: _controller.expandAllGroups,
          ),
          SampleButton(label: 'Ungroup', onPressed: _controller.clearGroup),
        ],
      ),
      const SizedBox(height: 12),
      Expanded(
        child: LvDataGrid<Order>(
          rows: _orders,
          columns: orderColumns,
          controller: _controller,
        ),
      ),
    ],
  );
}
