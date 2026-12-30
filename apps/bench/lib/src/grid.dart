import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

import 'series.dart';

/// Columns in the grid: an id, a name and 18 numbers.
const int kGridColumns = 20;

/// The columns the sort and filter scenarios sort and filter by.
const int kGridTextColumn = 1;
const int kGridNumberColumn = 2;

/// What the filter scenarios look for in the name column: about 0.4% and
/// 0.3% of the rows, the first of them far from the top.
const String kGridTextFilter = 'lima 10';
const String kGridSearch = 'lima 99';

const List<String> _words = <String>[
  'alpha',
  'Bravo',
  'charlie',
  'Delta',
  'echo',
  'Foxtrot',
  'golf',
  'Hotel',
  'india',
  'Juliet',
  'kilo',
  'Lima',
];

/// What the grid scenarios move: the scroll positions, the number of rows
/// shown and the sort. Every cell is computed from the series' y column and
/// the row's index, read in place: nothing is stored per row or per cell,
/// as an app reading its own columns would.
class GridFeed {
  GridFeed(this.series, {this.contentRows = false})
    : rows = ValueNotifier<int>(series.length);

  final BenchSeries series;

  /// Rows as tall as their content: the name column wraps to two lines
  /// where a name is too long for it, and every column sizes rows, as they
  /// do by default.
  final bool contentRows;

  /// How many of the series' rows the grid shows: all of them, or fewer
  /// for a sort at the gate's size.
  final ValueNotifier<int> rows;

  /// How many rows stay under the header: none, or a few for the frozen
  /// scroll scenario.
  final ValueNotifier<int> frozenRows = ValueNotifier<int>(0);

  /// The group headers over the columns: none, or [groupsOfFour] for the
  /// grouped sideways scroll scenario.
  final ValueNotifier<List<LvGridHeaderGroup>> headerGroups =
      ValueNotifier<List<LvGridHeaderGroup>>(const <LvGridHeaderGroup>[]);

  /// Two rows of group headers: one over every column after the pinned id
  /// column, and below it one over each run of four.
  late final List<LvGridHeaderGroup> groupsOfFour = <LvGridHeaderGroup>[
    LvGridHeaderGroup(
      label: 'All',
      groups: <LvGridHeaderGroup>[
        for (int first = 1; first < columns.length; first += 4)
          LvGridHeaderGroup(
            label:
                'Columns $first to ${math.min(first + 3, columns.length - 1)}',
            columns: <String>[
              for (int c = first; c < math.min(first + 4, columns.length); c++)
                columns[c].id,
            ],
          ),
      ],
    ),
  ];

  /// Which way the grid reads: left to right, or right to left for the
  /// mirrored scroll scenario.
  final ValueNotifier<TextDirection> direction = ValueNotifier<TextDirection>(
    TextDirection.ltr,
  );

  final ScrollController vertical = ScrollController();
  final ScrollController horizontal = ScrollController();
  final LvGridController controller = LvGridController();

  /// The data row the sort scenarios wait for: the one the sort puts first.
  int? watchRow;

  /// Whether the grid has read [watchRow] since the scenario started.
  bool seen = false;

  /// While true, the name column holds one of 12 words, the same for 50
  /// rows at a time, as a status column would: what the group scenario
  /// groups by. The columns stay the same, so the other scenarios compare
  /// with runs from before it.
  bool kinds = false;

  late final List<LvGridColumn<int, Object?>> columns = _columns(edits: false);

  /// Whether every column takes edits: true for the editable scroll
  /// scenario only.
  final ValueNotifier<bool> editable = ValueNotifier<bool>(false);

  /// [columns], each with an `onCommit` that stores nothing: what an
  /// editable grid adds to every cell it builds.
  late final List<LvGridColumn<int, Object?>> editableColumns = _columns(
    edits: true,
  );

  static void _store(int row, Object? value) {}

  List<LvGridColumn<int, Object?>> _columns({required bool edits}) =>
      <LvGridColumn<int, Object?>>[
        LvGridColumn<int, int>(
          id: 'id',
          label: 'Id',
          width: 90,
          onCommit: edits ? _store : null,
        ),
        LvGridColumn<int, String>(
          id: 'name',
          label: 'Name',
          width: contentRows ? 110 : 170,
          maxLines: contentRows ? 2 : 1,
          onCommit: edits ? _store : null,
        ),
        for (int c = 2; c < kGridColumns; c++)
          LvGridColumn<int, double>(
            id: 'c$c',
            label: 'Value $c',
            width: 110,
            alignment: AlignmentDirectional.centerEnd,
            formatter: const LvNumberFormatter(decimals: 2),
            onCommit: edits ? _store : null,
          ),
      ];

  String columnId(int column) => columns[column].id;

  /// A name per row, in no particular order, with mixed case. The smallest
  /// is far from the top, so the sort scenarios can see it arrive.
  static String nameOf(int row) =>
      '${_words[(row * 7 + row ~/ 13 + 5) % _words.length]} '
      '${((row + 40503) * 2654435761) & 0xFFFFF}';

  /// The name column's value while [kinds] is set. The first kind in
  /// order, 'alpha', starts at row 150, off the screen at the top.
  static String kindOf(int row) => _words[((row ~/ 50) * 7 + 3) % 12];

  /// Column [column]'s value at [row]: the y column, read at an offset.
  double numberOf(int row, int column) =>
      series.ys[(row + column * 104729) % series.length];

  Object? cellValue(int row, int column) {
    if (column == 0 && row == watchRow) seen = true;
    return switch (column) {
      0 => row,
      kGridTextColumn => kinds ? kindOf(row) : nameOf(row),
      _ => numberOf(row, column),
    };
  }

  /// The value above which 0.5% of the first [count] rows of [column] lie.
  double topHalfPercent(int column, int count) {
    final List<double> values = <double>[
      for (int row = 0; row < count; row++) numberOf(row, column),
    ]..sort();
    return values[(count * 0.995).floor().clamp(0, count - 1)];
  }

  /// The first of the first [count] rows that [test] keeps, or -1.
  int firstKept(bool Function(int row) test, int count) {
    for (int row = 0; row < count; row++) {
      if (test(row)) return row;
    }
    return -1;
  }

  /// The data row an ascending sort by [column] shows first, among the
  /// first [count] rows: the smallest value, the earliest row on a tie. Text
  /// is compared without case, as the grid does.
  int firstAfterSort(int column, int count) {
    int best = 0;
    if (column == kGridTextColumn) {
      String low = nameOf(0).toLowerCase();
      for (int row = 1; row < count; row++) {
        final String key = nameOf(row).toLowerCase();
        if (key.compareTo(low) < 0) {
          low = key;
          best = row;
        }
      }
    } else {
      double low = numberOf(0, column);
      for (int row = 1; row < count; row++) {
        final double v = numberOf(row, column);
        if (v < low) {
          low = v;
          best = row;
        }
      }
    }
    return best;
  }
}

/// `LvDataGrid.indexed` over [GridFeed], with the id column pinned, in
/// [GridFeed.direction].
class BenchGrid extends StatelessWidget {
  const BenchGrid({super.key, required this.feed});

  final GridFeed feed;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge(<Listenable>[
      feed.rows,
      feed.frozenRows,
      feed.headerGroups,
      feed.editable,
      feed.direction,
    ]),
    builder: (BuildContext context, Widget? _) => Directionality(
      textDirection: feed.direction.value,
      child: LvDataGrid<int>.indexed(
        rowCount: feed.rows.value,
        frozenRows: feed.frozenRows.value,
        headerGroups: feed.headerGroups.value,
        columns: feed.editable.value ? feed.editableColumns : feed.columns,
        cellValue: feed.cellValue,
        controller: feed.controller,
        verticalController: feed.vertical,
        horizontalController: feed.horizontal,
        pinnedColumns: 1,
        rowSizing: feed.contentRows
            ? LvGridRowSizing.content
            : LvGridRowSizing.fixed,
      ),
    ),
  );
}
