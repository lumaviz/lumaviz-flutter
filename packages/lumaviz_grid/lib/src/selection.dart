part of 'data_grid.dart';

/// How many rows of an [LvDataGrid] can be selected at once.
enum LvGridSelectionMode {
  /// One row: selecting a row deselects the others.
  single,

  /// Any number of rows. A tap selects one row; with Ctrl (Cmd on Apple
  /// platforms) it adds or removes one, and with Shift it selects the rows
  /// from the last one picked. On a touch screen a tap adds or removes.
  multiple,
}

/// Turns taps and keys into row selection in an [LvDataGrid].
///
/// ![Three selected rows](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/grid-selection.webp)
///
/// The selection itself lives in [LvGridController], kept by data row, so a
/// sort keeps it. On a focused grid, Space selects the row with focus (in
/// [LvGridSelectionMode.multiple], adds or removes it), Shift with Up or
/// Down extends the selection, Ctrl+A (Cmd+A) selects every row, and Escape
/// clears the selection.
///
/// ```dart
/// LvDataGrid<Order>(
///   rows: orders,
///   columns: columns,
///   selection: const LvGridSelectionBehavior(
///     mode: LvGridSelectionMode.multiple,
///   ),
/// )
/// ```
///
/// See the [guide](https://lumaviz.github.io/lumaviz-flutter/grid/selection-and-keyboard/).
@immutable
final class LvGridSelectionBehavior {
  /// Creates a selection behaviour.
  const LvGridSelectionBehavior({this.mode = LvGridSelectionMode.single});

  /// How many rows can be selected at once.
  final LvGridSelectionMode mode;

  @override
  bool operator ==(Object other) =>
      other is LvGridSelectionBehavior && other.mode == mode;

  @override
  int get hashCode => mode.hashCode;
}

/// A set of data rows, one bit each: 125 KB for every row of a 1M-row grid
/// selected, where a `Set<int>` would take tens of megabytes.
final class _RowBits {
  Uint32List _words = Uint32List(0);
  int? _count = 0;

  bool operator [](int row) {
    if (row < 0) return false;
    final int word = row >> 5;
    return word < _words.length && (_words[word] >> (row & 31)) & 1 == 1;
  }

  /// How many rows are in the set.
  int get count {
    final int? cached = _count;
    if (cached != null) return cached;
    int n = 0;
    for (int i = 0; i < _words.length; i++) {
      int w = _words[i];
      while (w != 0) {
        w &= w - 1;
        n++;
      }
    }
    return _count = n;
  }

  bool get isEmpty => count == 0;

  /// A copy that later changes to this set leave alone.
  _RowBits _copy() => _RowBits()
    .._words = Uint32List.fromList(_words)
    .._count = _count;

  /// The rows in the set, in ascending order.
  Iterable<int> get rows sync* {
    for (int i = 0; i < _words.length; i++) {
      final int w = _words[i];
      if (w == 0) continue;
      for (int b = 0; b < 32; b++) {
        if ((w >> b) & 1 == 1) yield (i << 5) + b;
      }
    }
  }

  void _ensure(int row) {
    final int need = (row >> 5) + 1;
    if (need <= _words.length) return;
    final Uint32List next = Uint32List(
      need > _words.length * 2 ? need : _words.length * 2,
    );
    next.setAll(0, _words);
    _words = next;
  }

  /// Adds or removes [row]; returns whether the set changed.
  bool set(int row, bool value) {
    if (row < 0 || this[row] == value) return false;
    _ensure(row);
    final int word = row >> 5;
    final int mask = 1 << (row & 31);
    _words[word] = value ? _words[word] | mask : _words[word] & ~mask;
    _count = null;
    return true;
  }

  /// Adds rows [start] (inclusive) to [end] (exclusive).
  void addRange(int start, int end) {
    if (end <= start) return;
    _ensure(end - 1);
    int row = start;
    // Bit by bit up to a word boundary, then whole words.
    while (row < end && (row & 31) != 0) {
      set(row, true);
      row++;
    }
    while (row + 32 <= end) {
      _words[row >> 5] = 0xFFFFFFFF;
      row += 32;
    }
    while (row < end) {
      set(row, true);
      row++;
    }
    _count = null;
  }

  /// Empties the set; returns whether it held anything.
  bool clear() {
    if (isEmpty) return false;
    _words = Uint32List(0);
    _count = 0;
    return true;
  }

  /// [count] rows were inserted at [index]: the rows at and after it move
  /// down by [count].
  void insert(int index, int count) =>
      _remap((int row) => row < index ? row : row + count);

  /// [count] rows were removed at [index]: those rows leave the set, and
  /// the rows after them move up by [count].
  void remove(int index, int count) => _remap(
    (int row) => row < index ? row : (row < index + count ? -1 : row - count),
  );

  void _remap(int Function(int row) map) {
    if (isEmpty) return;
    final List<int> rows = this.rows.map(map).where((int r) => r >= 0).toList();
    _words = Uint32List(0);
    _count = 0;
    for (final int row in rows) {
      set(row, true);
    }
  }
}
