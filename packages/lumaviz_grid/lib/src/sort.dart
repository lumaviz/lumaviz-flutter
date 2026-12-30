part of 'data_grid.dart';

/// String columns with at most this many non-null values are sorted on the
/// UI isolate, and text filters and searches over at most this many rows
/// are matched there, so a small grid shows its new rows on the next frame.
/// Longer ones go to background isolates, where copying the strings costs
/// little next to sorting or matching them. The grid benchmark (apps/bench,
/// candidate `lumaviz_grid`) measures both per device.
const int _textOnUiLimit = 5000;

/// The fewest rows in a run: the part of a text column that [_sortOrder]
/// sends to a background isolate to sort as soon as it is read. A run is a
/// quarter of the column if that is more.
const int _minRunRows = 4096;

/// The order of the rows sorted by one column's values: `order[i]` is the
/// data row shown at position `i`. Returns `null` once [cancelled] says a
/// newer sort has started.
///
/// Values are read on the UI isolate, once each, a slice at a time between
/// frames ([_Slices]). Numbers, dates and booleans become 64-bit keys,
/// radix-sorted in a background isolate once read. Strings are compared
/// without case; each run of them goes to a background isolate as soon as
/// it is read, so the runs sort at once on a phone's several cores while
/// the rest is read, and one more isolate merges them. Strings with at most
/// [_textOnUiLimit] values are sorted on the UI isolate instead, and a
/// [compare] function runs there.
/// Ties keep the data's order, and `null` (or NaN) values go last in both
/// directions.
Future<Int32List?> _sortOrder({
  required int rowCount,
  required Object? Function(int row) valueAt,
  required bool ascending,
  required bool Function() cancelled,
  required _Slices slices,
  int Function(Object? a, Object? b)? compare,
}) async {
  if (compare != null) {
    return _sortOrderWith(
      rowCount: rowCount,
      valueAt: valueAt,
      compare: compare,
      ascending: ascending,
      cancelled: cancelled,
      slices: slices,
    );
  }
  // The rows with a value from the front, each with its key, and those
  // without from the end, last first. A number, date or boolean is read
  // straight into its key; strings, and every value once kinds mix, are
  // kept as text.
  final Int32List rows = Int32List(rowCount);
  int present = 0;
  int end = rowCount;
  Float64List? numbers = Float64List(rowCount);
  List<String>? texts;
  _KeyKind? kind;
  // The runs of rows[0, sent) sorting in background isolates, in the
  // data's order: text only, as numbers sort faster than a merge.
  final int runRows = math.max(_minRunRows, rowCount ~/ 4);
  final List<Future<_Run>> runs = <Future<_Run>>[];
  int sent = 0;
  // Copies, so a run sent to an isolate copies only its own part.
  _RunJob job(int from, int to, {required bool keys}) => _RunJob(
    rows.sublist(from, to),
    numbers: numbers?.sublist(from, to),
    texts: texts?.sublist(from, to),
    ascending: ascending,
    keys: keys,
  );
  for (int start = 0; start < rowCount; start += _sliceRows) {
    if (texts != null && present - sent >= runRows) {
      runs.add(compute(_sortRun, job(sent, present, keys: true)));
      sent = present;
    }
    if (slices.due) {
      await slices.next();
      if (cancelled()) return null;
    }
    final int stop = math.min(rowCount, start + _sliceRows);
    for (int row = start; row < stop; row++) {
      final Object? value = valueAt(row);
      if (value == null || (value is double && value.isNaN)) {
        rows[--end] = row;
        continue;
      }
      if (texts == null) {
        final _KeyKind next = _kindOf(value);
        if (next != _KeyKind.text && (kind == null || kind == next)) {
          kind = next;
          numbers![present] = _numericKey(value);
          rows[present++] = row;
          continue;
        }
        // Text from here on, and the rows read so far as text too.
        kind = _KeyKind.text;
        numbers = null;
        texts = <String>[];
        for (int i = 0; i < present; i++) {
          if (i % _sliceRows == 0 && slices.due) {
            await slices.next();
            if (cancelled()) return null;
          }
          texts.add(valueAt(rows[i]).toString());
        }
      }
      texts.add(value is String ? value : value.toString());
      rows[present++] = row;
    }
  }

  final Int32List sorted;
  if (kind == null) {
    sorted = Int32List(0);
  } else if (texts != null && runs.isEmpty && present <= _textOnUiLimit) {
    sorted = _sortRun(job(0, present, keys: false)).rows;
  } else {
    if (present > sent) {
      runs.add(compute(_sortRun, job(sent, present, keys: runs.isNotEmpty)));
    }
    final List<_Run> done = await Future.wait(runs);
    if (cancelled()) return null;
    sorted = done.length == 1
        ? done.single.rows
        : await compute(_mergeRuns, done);
    slices.restart();
  }
  if (cancelled()) return null;

  final Int32List order = Int32List(rowCount);
  order.setAll(0, sorted);
  // The rows without a value, back in the data's order.
  for (int i = rowCount - 1, at = present; i >= end; i--) {
    order[at++] = rows[i];
  }
  return order;
}

/// [_sortOrder] with the column's own [compare], which runs on this
/// isolate.
Future<Int32List?> _sortOrderWith({
  required int rowCount,
  required Object? Function(int row) valueAt,
  required int Function(Object? a, Object? b) compare,
  required bool ascending,
  required bool Function() cancelled,
  required _Slices slices,
}) async {
  final List<Object?> values = List<Object?>.filled(rowCount, null);
  final List<int> nulls = <int>[];
  final List<int> present = <int>[];
  for (int start = 0; start < rowCount; start += _sliceRows) {
    if (slices.due) {
      await slices.next();
      if (cancelled()) return null;
    }
    final int end = math.min(rowCount, start + _sliceRows);
    for (int row = start; row < end; row++) {
      final Object? value = valueAt(row);
      if (value == null || (value is double && value.isNaN)) {
        nulls.add(row);
        continue;
      }
      values[row] = value;
      present.add(row);
    }
  }
  final Int32List sorted = _sortWith(values, present, compare, ascending);
  if (cancelled()) return null;
  final Int32List order = Int32List(rowCount);
  order.setAll(0, sorted);
  order.setAll(sorted.length, nulls);
  return order;
}

enum _KeyKind { number, date, boolean, text }

_KeyKind _kindOf(Object value) => switch (value) {
  num() => _KeyKind.number,
  DateTime() => _KeyKind.date,
  bool() => _KeyKind.boolean,
  _ => _KeyKind.text,
};

double _numericKey(Object value) => switch (value) {
  final num n => n.toDouble(),
  final DateTime t => t.microsecondsSinceEpoch.toDouble(),
  final bool b => b ? 1 : 0,
  _ => 0,
};

/// A run of a column for [_sortRun]: its data rows, and their values as
/// [numbers] or as [texts].
final class _RunJob {
  const _RunJob(
    this.rows, {
    this.numbers,
    this.texts,
    required this.ascending,
    required this.keys,
  });

  final Int32List rows;
  final Float64List? numbers;
  final List<String>? texts;
  final bool ascending;

  /// Whether the sorted run keeps its keys, for [_mergeRuns]: text only.
  final bool keys;
}

/// Data rows in sorted order and, for [_mergeRuns], their text keys in the
/// same order, packed as [_sortTextRun] packs them: key i is chunks
/// starts[i] to starts[i + 1] of units, which compare as unsigned
/// integers, then by lengths[i], times [sign].
final class _Run {
  _Run(this.rows, this.starts, this.units, this.lengths, this.sign);

  _Run.rowsOnly(this.rows)
    : starts = Int32List(0),
      units = Uint32List(0),
      lengths = Int32List(0),
      sign = 1;

  final Int32List rows;
  final Int32List starts;
  final Uint32List units;
  final Int32List lengths;

  /// 1 if ascending, -1 if descending.
  final int sign;
}

/// Sorts a run of a column, ties in the data's order. Top-level, so it can
/// run in a background isolate.
_Run _sortRun(_RunJob job) {
  final Float64List? numbers = job.numbers;
  return numbers != null
      ? _sortNumberRun(numbers, job.rows, job.ascending)
      : _sortTextRun(job.texts!, job.rows, job.ascending, job.keys);
}

/// Sorts [rows] by their numeric [keys]: a stable radix sort on the keys'
/// 64 bits, 16 at a time, so ties keep the data's order in both directions.
_Run _sortNumberRun(Float64List keys, Int32List rows, bool ascending) {
  final int n = keys.length;
  if (n == 0) return _Run.rowsOnly(Int32List(0));
  // The keys' bits as unsigned 32-bit halves, made to sort as unsigned
  // numbers in the keys' order: a negative key has all its bits flipped, a
  // positive one only its sign bit. Descending flips them all once more.
  final Uint32List raw = Uint32List.view(
    keys.buffer,
    keys.offsetInBytes,
    n * 2,
  );
  final int hiAt = Endian.host == Endian.little ? 1 : 0;
  final Uint32List hi = Uint32List(n);
  final Uint32List lo = Uint32List(n);
  final int flip = ascending ? 0 : 0xFFFFFFFF;
  for (int i = 0; i < n; i++) {
    int h = raw[2 * i + hiAt];
    int l = raw[2 * i + 1 - hiAt];
    if (h & 0x80000000 != 0) {
      h = ~h & 0xFFFFFFFF;
      l = ~l & 0xFFFFFFFF;
    } else {
      h = h | 0x80000000;
    }
    hi[i] = h ^ flip;
    lo[i] = l ^ flip;
  }
  Int32List perm = _identity(n);
  Int32List spare = Int32List(n);
  final Int32List counts = Int32List(0x10001);
  for (int pass = 0; pass < 4; pass++) {
    final Uint32List digits = pass < 2 ? lo : hi;
    final int shift = pass.isEven ? 0 : 16;
    counts.fillRange(0, counts.length, 0);
    for (int i = 0; i < n; i++) {
      counts[((digits[i] >> shift) & 0xFFFF) + 1]++;
    }
    // Every key has the same digit here: nothing to move.
    if (counts[((digits[0] >> shift) & 0xFFFF) + 1] == n) continue;
    for (int d = 1; d < counts.length; d++) {
      counts[d] += counts[d - 1];
    }
    for (int i = 0; i < n; i++) {
      final int p = perm[i];
      spare[counts[(digits[p] >> shift) & 0xFFFF]++] = p;
    }
    final Int32List t = perm;
    perm = spare;
    spare = t;
  }
  return _Run.rowsOnly(_gather(rows, perm));
}

/// Sorts [rows] by their text [keys] without case, as [String.compareTo]
/// orders the lower-cased keys, with ties in the data's order.
///
/// The keys are packed into 32-bit chunks of two UTF-16 code units each,
/// so a comparison reads integers rather than strings, and [_PackedKeys]
/// sorts them without a closure per comparison: on a Pixel 7 Pro this
/// sorts 100,000 names several times faster than [List.sort] with
/// [String.compareTo].
_Run _sortTextRun(
  List<String> keys,
  Int32List rows,
  bool ascending,
  bool keep,
) {
  final int n = keys.length;
  final int sign = ascending ? 1 : -1;
  if (n == 0) return _Run.rowsOnly(Int32List(0));
  // Key i takes chunks starts[i] to starts[i + 1] of units; an odd last
  // code unit has a zero beside it, and the keys' lengths break the ties
  // that padding makes. ASCII keys are lower-cased as they are packed; any
  // other key goes through [String.toLowerCase], which can change its
  // length.
  final Int32List starts = Int32List(n + 1);
  final Int32List lengths = Int32List(n);
  final List<String?> lowered = List<String?>.filled(n, null);
  int total = 0;
  for (int i = 0; i < n; i++) {
    String key = keys[i];
    if (!_isAscii(key)) key = lowered[i] = key.toLowerCase();
    lengths[i] = key.length;
    starts[i] = total;
    total += (key.length + 1) >> 1;
  }
  starts[n] = total;
  final Uint32List units = Uint32List(total);
  for (int i = 0; i < n; i++) {
    final String? lower = lowered[i];
    final String key = lower ?? keys[i];
    final int length = key.length;
    int at = starts[i];
    int c = 0;
    if (lower == null) {
      for (; c + 1 < length; c += 2) {
        units[at++] =
            (_lowerAscii(key.codeUnitAt(c)) << 16) |
            _lowerAscii(key.codeUnitAt(c + 1));
      }
      if (c < length) units[at] = _lowerAscii(key.codeUnitAt(c)) << 16;
    } else {
      for (; c + 1 < length; c += 2) {
        units[at++] = (key.codeUnitAt(c) << 16) | key.codeUnitAt(c + 1);
      }
      if (c < length) units[at] = key.codeUnitAt(c) << 16;
    }
  }
  final Int32List perm = _identity(n);
  _PackedKeys(starts, units, lengths, ascending).sort(perm);
  final Int32List sorted = _gather(rows, perm);
  if (!keep) return _Run.rowsOnly(sorted);
  // The keys in sorted order, so a merge reads each run from the start.
  final Int32List runStarts = Int32List(n + 1);
  final Uint32List runUnits = Uint32List(total);
  final Int32List runLengths = Int32List(n);
  int at = 0;
  for (int i = 0; i < n; i++) {
    final int p = perm[i];
    runStarts[i] = at;
    for (int c = starts[p], stop = starts[p + 1]; c < stop; c++) {
      runUnits[at++] = units[c];
    }
    runLengths[i] = lengths[p];
  }
  runStarts[n] = at;
  return _Run(sorted, runStarts, runUnits, runLengths, sign);
}

bool _isAscii(String s) {
  for (int i = 0; i < s.length; i++) {
    if (s.codeUnitAt(i) >= 0x80) return false;
  }
  return true;
}

/// [unit] lower-cased, for an ASCII code unit.
int _lowerAscii(int unit) => unit >= 0x41 && unit <= 0x5A ? unit + 0x20 : unit;

/// Merges sorted [runs] of a column, in the data's order, into the order of
/// all their rows: two at a time, so each merge reads its runs from the
/// start, and ties keep the data's order. Top-level, so it can run in a
/// background isolate.
Int32List _mergeRuns(List<_Run> runs) {
  List<_Run> level = runs;
  while (level.length > 2) {
    level = <_Run>[
      for (int i = 0; i < level.length; i += 2)
        i + 1 < level.length
            ? _mergeTwo(level[i], level[i + 1], keep: true)
            : level[i],
    ];
  }
  return level.length == 1
      ? level.single.rows
      : _mergeTwo(level[0], level[1], keep: false).rows;
}

/// Merges run [a] with run [b], whose rows come after [a]'s in the data:
/// on a tie [a]'s row goes first. Keeps the keys only if [keep].
_Run _mergeTwo(_Run a, _Run b, {required bool keep}) {
  final int sign = a.sign;
  final Int32List aRows = a.rows;
  final Int32List bRows = b.rows;
  final Int32List aStarts = a.starts;
  final Int32List bStarts = b.starts;
  final Uint32List aUnits = a.units;
  final Uint32List bUnits = b.units;
  final Int32List aLengths = a.lengths;
  final Int32List bLengths = b.lengths;
  final int na = aRows.length;
  final int nb = bRows.length;
  final int n = na + nb;
  final Int32List rows = Int32List(n);
  final Int32List starts = Int32List(keep ? n + 1 : 0);
  final Uint32List units = Uint32List(keep ? aUnits.length + bUnits.length : 0);
  final Int32List lengths = Int32List(keep ? n : 0);
  int i = 0;
  int j = 0;
  int at = 0;
  for (int k = 0; k < n; k++) {
    bool fromB;
    if (i == na) {
      fromB = true;
    } else if (j == nb) {
      fromB = false;
    } else {
      // b's key against a's: b goes first only if it sorts strictly before.
      int x = bStarts[j];
      int y = aStarts[i];
      final int xEnd = bStarts[j + 1];
      final int yEnd = aStarts[i + 1];
      int c = 0;
      while (x < xEnd && y < yEnd) {
        final int u = bUnits[x];
        final int v = aUnits[y];
        if (u != v) {
          c = u < v ? -1 : 1;
          break;
        }
        x++;
        y++;
      }
      if (c == 0) c = bLengths[j] - aLengths[i];
      fromB = sign * c < 0;
    }
    if (fromB) {
      rows[k] = bRows[j];
      if (keep) {
        starts[k] = at;
        for (int c = bStarts[j], stop = bStarts[j + 1]; c < stop; c++) {
          units[at++] = bUnits[c];
        }
        lengths[k] = bLengths[j];
      }
      j++;
    } else {
      rows[k] = aRows[i];
      if (keep) {
        starts[k] = at;
        for (int c = aStarts[i], stop = aStarts[i + 1]; c < stop; c++) {
          units[at++] = aUnits[c];
        }
        lengths[k] = aLengths[i];
      }
      i++;
    }
  }
  if (!keep) return _Run.rowsOnly(rows);
  starts[n] = at;
  return _Run(rows, starts, units, lengths, sign);
}

/// Keys packed as [_sortTextRun] packs them, and a sort of key indices by
/// them: a multikey quicksort (Bentley and Sedgewick), which partitions on
/// one chunk at a time, so a chunk that many keys share, such as a common
/// first word, is read once a key rather than once a comparison. Equal
/// keys keep their indices' order, in both directions.
final class _PackedKeys {
  _PackedKeys(this.starts, this.units, this.lengths, bool ascending)
    : sign = ascending ? 1 : -1;

  final Int32List starts;
  final Uint32List units;
  final Int32List lengths;

  /// 1 to sort ascending, -1 descending.
  final int sign;

  /// The chunk of each index in the part being partitioned, times [sign],
  /// or [_end] past its key's last chunk: shorter keys first ascending, last
  /// descending.
  late Float64List _chunks;
  double get _end => -sign.toDouble();

  static const int _small = 12;

  void sort(Int32List perm) {
    final int n = perm.length;
    _chunks = Float64List(n);
    _gatherChunks(perm, 0, n, 0);
    _sortPart(perm, 0, n, 0);
  }

  double _chunkOf(int key, int depth) {
    final int at = starts[key] + depth;
    return at < starts[key + 1] ? (sign * units[at]).toDouble() : _end;
  }

  void _gatherChunks(Int32List perm, int lo, int hi, int depth) {
    final Float64List chunks = _chunks;
    for (int i = lo; i < hi; i++) {
      chunks[i] = _chunkOf(perm[i], depth);
    }
  }

  /// Sorts perm[lo, hi), whose keys agree before chunk [depth], and whose
  /// chunks at [depth] are in [_chunks].
  void _sortPart(Int32List perm, int lo, int hi, int depth) {
    final Float64List chunks = _chunks;
    while (hi - lo > 1) {
      if (hi - lo <= _small) {
        _insertionSort(perm, lo, hi, depth);
        return;
      }
      // The median of three chunks as the pivot.
      final double a = chunks[lo];
      final double b = chunks[(lo + hi) >> 1];
      final double c = chunks[hi - 1];
      final double pivot = a < b
          ? (b < c ? b : (a < c ? c : a))
          : (a < c ? a : (b < c ? c : b));
      // Three parts: [lo, lt) below the pivot, [lt, gt) equal, [gt, hi)
      // above.
      int lt = lo;
      int gt = hi;
      int i = lo;
      while (i < gt) {
        final double x = chunks[i];
        if (x < pivot) {
          _swap(perm, chunks, i++, lt++);
        } else if (x > pivot) {
          _swap(perm, chunks, i, --gt);
        } else {
          i++;
        }
      }
      if (gt - lt > 1) {
        if (pivot == _end) {
          _sortEnded(perm, lt, gt);
        } else {
          // Only [lt, gt) is sorted deeper: the parts around it keep their
          // chunks at [depth].
          _gatherChunks(perm, lt, gt, depth + 1);
          _sortPart(perm, lt, gt, depth + 1);
        }
      }
      // The smaller of the outer parts by recursion, the larger in this
      // loop, so the stack stays shallow.
      if (lt - lo < hi - gt) {
        _sortPart(perm, lo, lt, depth);
        lo = gt;
      } else {
        _sortPart(perm, gt, hi, depth);
        hi = lt;
      }
    }
  }

  /// Sorts keys that end together, equal but for padding: by length, then
  /// index.
  void _sortEnded(Int32List perm, int lo, int hi) {
    Int32List.sublistView(perm, lo, hi).sort();
    final int first = lengths[perm[lo]];
    for (int i = lo + 1; i < hi; i++) {
      if (lengths[perm[i]] != first) {
        _insertionSort(perm, lo, hi, 0);
        return;
      }
    }
  }

  void _swap(Int32List perm, Float64List chunks, int i, int j) {
    final int p = perm[i];
    perm[i] = perm[j];
    perm[j] = p;
    final double c = chunks[i];
    chunks[i] = chunks[j];
    chunks[j] = c;
  }

  void _insertionSort(Int32List perm, int lo, int hi, int depth) {
    for (int i = lo + 1; i < hi; i++) {
      final int p = perm[i];
      int j = i - 1;
      while (j >= lo && _compare(perm[j], p, depth) > 0) {
        perm[j + 1] = perm[j];
        j--;
      }
      perm[j + 1] = p;
    }
  }

  /// Key [a] against key [b] from chunk [depth] on, in the sort's
  /// direction, then by index.
  int _compare(int a, int b, int depth) {
    int i = starts[a] + depth;
    int j = starts[b] + depth;
    final int iEnd = starts[a + 1];
    final int jEnd = starts[b + 1];
    while (i < iEnd && j < jEnd) {
      final int x = units[i];
      final int y = units[j];
      if (x != y) return x < y ? -sign : sign;
      i++;
      j++;
    }
    final int byLength = lengths[a] - lengths[b];
    return byLength != 0 ? sign * byLength : a - b;
  }
}

/// Sorts the [present] rows with the column's own [compare], on this
/// isolate.
Int32List _sortWith(
  List<Object?> values,
  List<int> present,
  int Function(Object? a, Object? b) compare,
  bool ascending,
) {
  final Int32List rows = Int32List.fromList(present);
  rows.sort((int a, int b) {
    final int c = ascending
        ? compare(values[a], values[b])
        : compare(values[b], values[a]);
    return c != 0 ? c : a - b;
  });
  return rows;
}

Int32List _identity(int length) {
  final Int32List out = Int32List(length);
  for (int i = 0; i < length; i++) {
    out[i] = i;
  }
  return out;
}

Int32List _gather(Int32List rows, Int32List perm) {
  final Int32List out = Int32List(perm.length);
  for (int i = 0; i < perm.length; i++) {
    out[i] = rows[perm[i]];
  }
  return out;
}

/// Brings a view order up to date with rows inserted or removed in the
/// data, until the grid sorts or filters again: inserted rows go to the
/// end, removed ones drop out, and the data rows after them are renumbered.
/// A filtered order may not hold every removed row.
Int32List _patchOrder(Int32List order, _RowChange change) {
  switch (change.kind) {
    case _ChangeKind.insert:
      final Int32List out = Int32List(order.length + change.count);
      for (int i = 0; i < order.length; i++) {
        final int row = order[i];
        out[i] = row >= change.index ? row + change.count : row;
      }
      for (int i = 0; i < change.count; i++) {
        out[order.length + i] = change.index + i;
      }
      return out;
    case _ChangeKind.remove:
      final int end = change.index + change.count;
      final Int32List out = Int32List(order.length);
      int n = 0;
      for (int i = 0; i < order.length; i++) {
        final int row = order[i];
        if (row >= change.index && row < end) continue;
        out[n++] = row >= end ? row - change.count : row;
      }
      return n == out.length ? out : out.sublist(0, n);
    case _ChangeKind.change:
    case _ChangeKind.reset:
      return order;
  }
}
