import 'package:flutter/widgets.dart';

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

/// Everything a candidate grid needs. Row 0 is the header; display row `r`
/// (from 1) shows data row `data.order[r - 1]`.
class GridConfig {
  const GridConfig({
    required this.data,
    required this.contentSized,
    required this.vertical,
    required this.horizontal,
  });

  final SpikeData data;
  final bool contentSized;
  final ScrollController vertical;
  final ScrollController horizontal;

  Widget buildCell(int row, int column) {
    if (row == 0) {
      return SpikeCell('Col $column', header: true);
    }
    return SpikeCell(cellText(data.order[row - 1], column), wrap: contentSized);
  }
}
