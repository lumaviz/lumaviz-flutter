import 'package:flutter/widgets.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import 'data.dart';
import 'grid_config.dart';

const TableSpanDecoration _stripe = TableSpanDecoration(color: kStripeColor);
const TableSpanDecoration _header = TableSpanDecoration(color: kHeaderColor);

/// Candidate A: `TableView` from two_dimensional_scrollables, as an app would
/// use it. TableView cannot measure content, so in content-sized mode each
/// row gets a fixed height estimated from its text (`estimateRowHeight`).
class GridA extends StatelessWidget {
  const GridA({super.key, required this.config});

  final GridConfig config;

  @override
  Widget build(BuildContext context) {
    final GridConfig c = config;
    return TableView.builder(
      verticalDetails: ScrollableDetails.vertical(controller: c.vertical),
      horizontalDetails: ScrollableDetails.horizontal(controller: c.horizontal),
      pinnedRowCount: 1,
      pinnedColumnCount: 1,
      rowCount: kRowCount + 1,
      columnCount: kColumnCount,
      columnBuilder: (_) =>
          const TableSpan(extent: FixedTableSpanExtent(kColumnWidth)),
      rowBuilder: (int row) {
        if (row == 0) {
          return const TableSpan(
            extent: FixedTableSpanExtent(kHeaderHeight),
            backgroundDecoration: _header,
          );
        }
        final double height = c.contentSized
            ? c.data.estimatedHeightAt(row - 1)
            : kRowHeight;
        return TableSpan(
          extent: FixedTableSpanExtent(height),
          backgroundDecoration: row.isEven ? _stripe : null,
        );
      },
      cellBuilder: (BuildContext context, TableVicinity vicinity) =>
          TableViewCell(child: c.buildCell(vicinity.row, vicinity.column)),
    );
  }
}
