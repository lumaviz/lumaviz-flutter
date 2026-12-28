part of 'data_grid.dart';

/// The rows that pass, grouped by one column's values, as the grid last
/// computed them.
///
/// In the display order, group `g`'s header row is the entry `-(g + 1)`,
/// followed by its rows unless the group is collapsed.
///
/// The values stay in the order they were first read, with the lookup made
/// while reading them: with a group per row, a second map or a sorted copy
/// of a million values would hold up a frame.
final class _Groups {
  _Groups(
    this.columnId,
    this.rows,
    this.starts,
    this._keys,
    this._lookup,
    this._rank,
    this._placeOf,
  );

  /// The column the rows were grouped by. Until new groups arrive, the
  /// controller may name another.
  final String columnId;

  /// The data rows, group by group: group `g` holds `rows[starts[g]]` to
  /// `rows[starts[g + 1] - 1]`, in the order they are shown.
  final Int32List rows;

  /// Where each group starts in [rows], and `rows.length` after the last.
  final Int32List starts;

  /// The values in the order they were first read; `null` for blank cells.
  final List<Object?> _keys;

  /// The place of each value in [_keys].
  final Map<Object?, int> _lookup;

  /// `_keys[_rank[g]]` is group `g`'s value.
  final Int32List _rank;

  /// The group of `_keys[k]`.
  final Int32List _placeOf;

  int get length => _keys.length;

  int countOf(int group) => starts[group + 1] - starts[group];

  /// Group [group]'s value; `null` for the group of blank cells.
  Object? valueOf(int group) => _keys[_rank[group]];

  /// The group of [value], or `null` when no row has it. Blank values all
  /// belong to one group.
  int? groupOf(Object? value) {
    final int? key = _lookup[_isBlank(value) ? null : value];
    return key == null ? null : _placeOf[key];
  }

  /// The rows shown: each group's header, then its rows unless it is
  /// collapsed. Groups are collapsed when [collapsedByDefault] says so,
  /// except those whose values are in [toggled].
  Int32List display(bool collapsedByDefault, Set<Object?> toggled) {
    final Uint8List closed = Uint8List(length);
    if (collapsedByDefault) closed.fillRange(0, length, 1);
    for (final Object? value in toggled) {
      final int? group = groupOf(value);
      if (group != null) closed[group] = collapsedByDefault ? 0 : 1;
    }
    int count = length;
    for (int g = 0; g < length; g++) {
      if (closed[g] == 0) count += countOf(g);
    }
    final Int32List out = Int32List(count);
    int n = 0;
    for (int g = 0; g < length; g++) {
      out[n++] = -(g + 1);
      if (closed[g] != 0) continue;
      for (int i = starts[g]; i < starts[g + 1]; i++) {
        out[n++] = rows[i];
      }
    }
    return out;
  }
}

/// Wraps a group's value, which may be `null`, as the focus's place.
final class _GroupKey {
  const _GroupKey(this.value);

  final Object? value;

  @override
  bool operator ==(Object other) => other is _GroupKey && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

/// Groups the data rows by the value [valueAt] reads: [rows] in the order
/// they are shown, or every row of [rowCount] in data order when `null`.
/// Rows keep their order within a group. Groups are ordered by their value
/// as a sort would order them, [ascending] or not, with the blank group
/// last. Returns `null` once [cancelled] says newer work has started.
///
/// Values are read once each, on the UI isolate, in chunks between frames,
/// and grouped with `==`. Blank values (`null`, an empty string, NaN) make
/// one group. The groups' values are then sorted as a column would be.
Future<_Groups?> _groupRows({
  required String columnId,
  required Int32List? rows,
  required int rowCount,
  required Object? Function(int row) valueAt,
  required bool ascending,
  required bool Function() cancelled,
  int Function(Object? a, Object? b)? compare,
}) async {
  final int n = rows?.length ?? rowCount;
  final Map<Object?, int> index = <Object?, int>{};
  final List<Object?> keys = <Object?>[];
  final List<int> counts = <int>[];
  final Int32List groupOf = Int32List(n);
  final _ChunkPacer pacer = _ChunkPacer();
  for (int start = 0; start < n; start += _readChunk) {
    if (start > 0) {
      await pacer.pause();
      if (cancelled()) return null;
    }
    final int end = math.min(n, start + _readChunk);
    for (int i = start; i < end; i++) {
      Object? value = valueAt(rows == null ? i : rows[i]);
      if (_isBlank(value)) value = null;
      int? group = index[value];
      if (group == null) {
        group = keys.length;
        index[value] = group;
        keys.add(value);
        counts.add(0);
      }
      counts[group]++;
      groupOf[i] = group;
    }
  }

  // rank[k] is the group shown k-th.
  final Int32List? rank = await _sortOrder(
    rowCount: keys.length,
    valueAt: (int i) => keys[i],
    ascending: ascending,
    cancelled: cancelled,
    compare: compare,
  );
  if (rank == null || cancelled()) return null;
  final int groups = keys.length;
  final Int32List placeOf = Int32List(groups);
  final Int32List starts = Int32List(groups + 1);
  for (int k = 0; k < groups; k++) {
    placeOf[rank[k]] = k;
    starts[k + 1] = starts[k] + counts[rank[k]];
  }
  final Int32List next = Int32List.fromList(
    Int32List.sublistView(starts, 0, groups),
  );
  final Int32List out = Int32List(n);
  for (int start = 0; start < n; start += _readChunk) {
    if (start > 0) {
      await pacer.pause();
      if (cancelled()) return null;
    }
    final int end = math.min(n, start + _readChunk);
    for (int i = start; i < end; i++) {
      out[next[placeOf[groupOf[i]]]++] = rows == null ? i : rows[i];
    }
  }
  return _Groups(columnId, out, starts, keys, index, rank, placeOf);
}

/// How long a frame may wait while a grouping works before it pauses: a
/// frame and a half at 120 Hz.
const Duration _frameWait = Duration(milliseconds: 12);

/// Lets the event loop run between two chunks of a grouping.
///
/// A zero delay alone can starve frames: on an M4 Pro Mac, reading a
/// million distinct values ran 30 chunks of 6 to 7 ms back to back, about
/// 280 ms, with one frame among them. Cheaper chunks left room for every
/// frame. So when a frame is waiting and none has run for [_frameWait],
/// this pauses for 1 ms, which lets that frame run first. Otherwise it
/// doesn't pause.
final class _ChunkPacer {
  _ChunkPacer() {
    _watch();
  }

  /// The time since the last frame ended, roughly.
  final Stopwatch _sinceFrame = Stopwatch()..start();

  bool _watching = false;

  void _watch() {
    if (_watching) return;
    _watching = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      _watching = false;
      _sinceFrame.reset();
    });
  }

  Future<void> pause() async {
    _watch();
    if (_sinceFrame.elapsed >= _frameWait &&
        WidgetsBinding.instance.hasScheduledFrame) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    } else {
      await Future<void>.delayed(Duration.zero);
    }
  }
}

/// A group's header row: a chevron, the group's value as its column shows
/// it, and how many rows it holds. It spans the grid's width and stays put
/// as the grid scrolls sideways.
Widget _buildGroupHeader(
  LvGridThemeData theme, {
  required String label,
  required int count,
  required bool collapsed,
  required VoidCallback onToggle,
}) {
  final TextStyle style = theme.headerTextStyle;
  return Semantics(
    button: true,
    expanded: !collapsed,
    label: '$label, $count ${count == 1 ? 'row' : 'rows'}',
    onTap: onToggle,
    excludeSemantics: true,
    child: ColoredBox(
      color: theme.groupHeaderColor,
      child: Padding(
        padding: theme.cellPadding,
        child: Row(
          children: <Widget>[
            _HeaderMark(
              shape: collapsed ? _MarkShape.right : _MarkShape.down,
              color: style.color ?? const Color(0xFF111827),
              size: (style.fontSize ?? 13) * 0.6,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '$label ($count)',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
