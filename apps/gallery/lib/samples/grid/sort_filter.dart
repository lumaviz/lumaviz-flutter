import 'package:flutter/widgets.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

import '../sample_button.dart';
import 'orders.dart';

class GridSortFilterSample extends StatefulWidget {
  const GridSortFilterSample({super.key});

  @override
  State<GridSortFilterSample> createState() => _GridSortFilterSampleState();
}

class _GridSortFilterSampleState extends State<GridSortFilterSample> {
  final _orders = makeOrders(5000);
  // --8<-- [start:controller]
  // Starts sorted by total, the largest first. A tap on a header changes it.
  final _controller = LvGridController(
    sort: const LvGridSort('total', ascending: false),
  );

  void _paidOnly() =>
      _controller.filterBy('status', const LvGridFilter.values({'Paid'}));

  void _over500() =>
      _controller.filterBy('total', const LvGridFilter.range(min: 500));

  // Every word has to appear somewhere in the row's text columns.
  void _searchLima() => _controller.search = 'lima silva';

  void _clear() => _controller
    ..clearFilters()
    ..search = '';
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
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SampleButton(label: 'Paid', onPressed: _paidOnly),
          SampleButton(label: r'Over $500', onPressed: _over500),
          SampleButton(label: 'Search "lima silva"', onPressed: _searchLima),
          SampleButton(label: 'Clear', onPressed: _clear),
          ValueListenableBuilder(
            valueListenable: _controller.shownRowCount,
            builder: (context, count, _) => Text('${count ?? 0} orders'),
          ),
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
