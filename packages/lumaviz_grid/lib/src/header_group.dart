part of 'data_grid.dart';

/// A header over some of an [LvDataGrid]'s columns, for stacked headers.
///
/// ![Headers over quarters, halves and a year](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-stacked_headers.webp)
///
/// It sits above the headers of its [columns], named by [LvGridColumn.id],
/// and of its [groups], so a group within a group adds another header row.
/// Every header row is [LvDataGrid.headerHeight] tall, and the header of a
/// column in no group reaches from the top of the header down to the rows.
///
/// A group's columns stay together: a column moves only among the other
/// columns and groups of its group, and dragging a group's header moves the
/// whole group. Dragging the end edge of a group's header resizes its last
/// column. The edge of the pinned columns splits a group that has columns
/// on both sides into two headers.
///
/// ```dart
/// LvDataGrid<Sale>(
///   rows: sales,
///   columns: [region, q1, q2, q3, q4],
///   headerGroups: const [
///     LvGridHeaderGroup(label: '2026', groups: [
///       LvGridHeaderGroup(label: 'First half', columns: ['q1', 'q2']),
///       LvGridHeaderGroup(label: 'Second half', columns: ['q3', 'q4']),
///     ]),
///   ],
/// )
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/grid/columns-and-headers/#stacked-headers).
final class LvGridHeaderGroup {
  /// A header labelled [label] over [columns] and [groups].
  const LvGridHeaderGroup({
    required this.label,
    this.columns = const <String>[],
    this.groups = const <LvGridHeaderGroup>[],
  });

  /// The text of the group's header.
  final String label;

  /// The ids of the columns right under this group. A column belongs to one
  /// group at most: the first that names it, depth first.
  final List<String> columns;

  /// The groups under this one, each a header row lower.
  final List<LvGridHeaderGroup> groups;

  @override
  String toString() => 'LvGridHeaderGroup($label)';
}

/// One group's header: the run of columns, as places in the view, that it
/// spans in header row [level] (0 is the top row).
final class _HeaderSpan {
  const _HeaderSpan(this.group, this.level, this.first, this.last);

  final LvGridHeaderGroup group;
  final int level;
  final int first;
  final int last;

  @override
  bool operator ==(Object other) =>
      other is _HeaderSpan &&
      identical(other.group, group) &&
      other.level == level &&
      other.first == first &&
      other.last == last;

  @override
  int get hashCode => Object.hash(identityHashCode(group), level, first, last);
}

/// Where the group headers go over the columns as shown.
final class _HeaderLayout {
  _HeaderLayout._(this.chains, this.depth, this.spans);

  /// No groups: one header row.
  static final _HeaderLayout none = _HeaderLayout._(
    const <List<LvGridHeaderGroup>>[],
    0,
    const <_HeaderSpan>[],
  );

  /// Lays [groups] out over the columns with [ids], in the order shown, the
  /// first [pinned] of them pinned.
  factory _HeaderLayout.of(
    List<String> ids,
    int pinned,
    List<LvGridHeaderGroup> groups,
  ) {
    if (groups.isEmpty || ids.isEmpty) return none;
    // Each column's groups, from the top.
    final Map<String, List<LvGridHeaderGroup>> chainOf =
        <String, List<LvGridHeaderGroup>>{};
    void visit(LvGridHeaderGroup group, List<LvGridHeaderGroup> above) {
      final List<LvGridHeaderGroup> chain = <LvGridHeaderGroup>[
        ...above,
        group,
      ];
      for (final String id in group.columns) {
        chainOf.putIfAbsent(id, () => chain);
      }
      for (final LvGridHeaderGroup inner in group.groups) {
        visit(inner, chain);
      }
    }

    for (final LvGridHeaderGroup group in groups) {
      visit(group, const <LvGridHeaderGroup>[]);
    }
    final List<List<LvGridHeaderGroup>> chains = <List<LvGridHeaderGroup>>[
      for (final String id in ids) chainOf[id] ?? const <LvGridHeaderGroup>[],
    ];
    int depth = 0;
    for (final List<LvGridHeaderGroup> chain in chains) {
      depth = math.max(depth, chain.length);
    }
    if (depth == 0) return none;

    // A span is a run of neighbouring columns under the same group, on one
    // side of the pinned columns.
    final List<_HeaderSpan> spans = <_HeaderSpan>[];
    for (int level = 0; level < depth; level++) {
      int place = 0;
      while (place < chains.length) {
        if (chains[place].length <= level) {
          place++;
          continue;
        }
        final LvGridHeaderGroup group = chains[place][level];
        final int first = place;
        place++;
        while (place < chains.length &&
            place != pinned &&
            chains[place].length > level &&
            identical(chains[place][level], group)) {
          place++;
        }
        spans.add(_HeaderSpan(group, level, first, place - 1));
      }
    }
    return _HeaderLayout._(chains, depth, spans);
  }

  /// Per place in the view: the groups over its column, from the top.
  final List<List<LvGridHeaderGroup>> chains;

  /// How many header rows the groups add above the columns' headers.
  final int depth;

  final List<_HeaderSpan> spans;

  /// How many group rows sit above the header of the column at [place].
  int levelOf(int place) => place < chains.length ? chains[place].length : 0;

  /// Per place: [levelOf].
  List<int> levels(int count) => <int>[
    for (int place = 0; place < count; place++) levelOf(place),
  ];

  /// Whether the edge before [place] is inside a group at header row
  /// [level]: the columns on both sides of it are under the same group
  /// there.
  bool splits(int place, int level) =>
      place > 0 &&
      place < chains.length &&
      chains[place - 1].length > level &&
      chains[place].length > level &&
      identical(chains[place - 1][level], chains[place][level]);
}

/// The header of a group of columns: its label, across the group, with
/// the gestures that move the group and resize its last column.
Widget _buildHeaderGroup(
  LvGridHeaderGroup group,
  LvGridThemeData theme, {
  required _HeaderGestures gestures,
  required bool moves,
  required bool resizes,
  bool dragging = false,
  Map<CustomSemanticsAction, VoidCallback>? actions,
}) {
  Widget cell = Padding(
    padding: theme.cellPadding,
    child: Center(
      child: Text(
        group.label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: theme.headerTextStyle,
      ),
    ),
  );
  if (dragging) cell = ColoredBox(color: theme.selectionColor, child: cell);
  return _headerChrome(
    cell,
    gestures: gestures,
    moves: moves,
    resizes: resizes,
    actions: actions,
  );
}
