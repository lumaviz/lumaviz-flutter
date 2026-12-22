import 'package:flutter/widgets.dart';

import 'candidate_b/leaf_cell.dart';
import 'data.dart';

const Color kStripeColor = Color(0xFFF3F5FA);
const Color kHeaderColor = Color(0xFFE4E8F2);

const TextStyle kCellStyle = TextStyle(
  fontSize: 13,
  height: kLineHeight / 13,
  color: Color(0xFF1F2937),
);
const TextStyle kHeaderStyle = TextStyle(
  fontSize: 13,
  height: kLineHeight / 13,
  fontWeight: FontWeight.w600,
  color: Color(0xFF111827),
);

/// The one cell widget both candidates build, so they do identical work per
/// cell. Row stripes and the header background are painted by each grid.
class SpikeCell extends StatelessWidget {
  const SpikeCell(
    this.text, {
    super.key,
    this.header = false,
    this.wrap = false,
  });

  final String text;
  final bool header;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: kCellVerticalPadding,
      ),
      child: Text(
        text,
        style: header ? kHeaderStyle : kCellStyle,
        maxLines: wrap ? null : 1,
        softWrap: wrap,
        overflow: wrap ? TextOverflow.clip : TextOverflow.ellipsis,
      ),
    );
  }
}

/// How candidate B builds a data cell (the second spike, for RFC-0001).
/// Header cells are always [SpikeCell]s.
enum CellMode {
  /// [SpikeCell] (Padding and Text) in its own repaint boundary.
  text,

  /// [SpikeCell] without a per-cell repaint boundary.
  textNoBoundary,

  /// [LeafCell]: one render object that paints its own text.
  leaf,

  /// [LeafCell] in its own repaint boundary.
  leafBoundary,

  /// No widget at all: the grid lays out and paints the text itself.
  canvas;

  static CellMode parse(String name) => CellMode.values.firstWhere(
    (CellMode m) => m.name.toLowerCase() == name.toLowerCase(),
    orElse: () => CellMode.text,
  );
}

/// Everything a candidate grid needs. Row 0 is the header; display row `r`
/// (from 1) shows data row `data.order[r - 1]`.
class GridConfig {
  const GridConfig({
    required this.data,
    required this.contentSized,
    required this.vertical,
    required this.horizontal,
    this.cellMode = CellMode.text,
  });

  final SpikeData data;
  final bool contentSized;
  final ScrollController vertical;
  final ScrollController horizontal;
  final CellMode cellMode;

  Widget buildCell(int row, int column) {
    if (row == 0) {
      return SpikeCell('Col $column', header: true);
    }
    final String text = cellText(data.order[row - 1], column);
    return switch (cellMode) {
      CellMode.leaf || CellMode.leafBoundary => LeafCell(
        text,
        style: kCellStyle,
        wrap: contentSized,
      ),
      // Canvas mode never builds data cells; this keeps the delegate total.
      CellMode.canvas => const SizedBox.shrink(),
      CellMode.text ||
      CellMode.textNoBoundary => SpikeCell(text, wrap: contentSized),
    };
  }
}
