import 'package:flutter/widgets.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

import '../sample_button.dart';
import 'orders.dart';

class GridCsvSample extends StatefulWidget {
  const GridCsvSample({super.key});

  @override
  State<GridCsvSample> createState() => _GridCsvSampleState();
}

class _GridCsvSampleState extends State<GridCsvSample> {
  final _orders = makeOrders();
  final _controller = LvGridController()..selectRows([0, 1, 2]);
  String _csv = 'The CSV shows here.';

  // --8<-- [start:export]
  // The rows come as the grid shows them: sorted, filtered, in its column
  // order. For a big export, write the stream's chunks to a file instead.
  Future<void> _export({bool selectedOnly = false}) async {
    final csv = await _controller.csv(selectedOnly: selectedOnly).join();
    if (mounted) setState(() => _csv = csv);
  }
  // --8<-- [end:export]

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
          SampleButton(label: 'Export all', onPressed: _export),
          SampleButton(
            label: 'Export selected',
            onPressed: () => _export(selectedOnly: true),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Expanded(
        flex: 3,
        child: LvDataGrid<Order>(
          rows: _orders,
          columns: orderColumns,
          controller: _controller,
          selection: const LvGridSelectionBehavior(
            mode: LvGridSelectionMode.multiple,
          ),
        ),
      ),
      const SizedBox(height: 12),
      Expanded(
        child: Text(
          _csv,
          maxLines: 5,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontFamily: 'RobotoMono', fontSize: 12),
        ),
      ),
    ],
  );
}
