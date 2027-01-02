import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// A titled box in the colours of the nearest [LvTheme].
class Panel extends StatelessWidget {
  const Panel({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = LvTheme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        border: Border.all(color: theme.chart.gridLineColor),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: theme.grid.headerTextStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// Panels side by side, each with its share of the width.
class PanelRow {
  const PanelRow(this.panels, {required this.height});

  final List<(int flex, Widget panel)> panels;
  final double height;
}

/// Rows of panels that scroll. Where a row has less than 250 pixels for
/// each panel, its panels go below each other, or two by two if short.
class PanelRows extends StatelessWidget {
  const PanelRows({super.key, required this.rows});

  final List<PanelRow> rows;

  static const _gap = 12.0;

  Widget _across(List<(int, Widget)> panels, double height) => SizedBox(
    height: height,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (flex, panel)) in panels.indexed) ...[
          if (i > 0) const SizedBox(width: _gap),
          Expanded(flex: flex, child: panel),
        ],
      ],
    ),
  );

  List<Widget> _lay(PanelRow row, double width) {
    final count = row.panels.length;
    final flex = row.panels.fold(0, (sum, panel) => sum + panel.$1);
    final narrowest = width / flex;
    if (count == 1 || narrowest >= 220) {
      return [_across(row.panels, row.height)];
    }
    if (count == 4 && width >= 480) {
      return [
        _across(row.panels.sublist(0, 2), row.height),
        _across(row.panels.sublist(2), row.height),
      ];
    }
    return [
      for (final (_, panel) in row.panels) _across([(1, panel)], row.height),
    ];
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final lines = [
        for (final row in rows) ..._lay(row, constraints.maxWidth),
      ];
      return ListView.separated(
        itemCount: lines.length,
        separatorBuilder: (context, _) => const SizedBox(height: _gap),
        itemBuilder: (context, i) => lines[i],
      );
    },
  );
}
