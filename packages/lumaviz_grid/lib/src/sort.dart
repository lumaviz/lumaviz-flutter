part of 'data_grid.dart';

/// String columns with at most this many non-null values are sorted on the
/// UI isolate, and text filters and searches over at most this many rows
/// are matched there, so a small grid shows its new rows on the next frame.
/// Longer ones go to a background isolate. Copying the strings there is cheap next
/// to sorting them: on an M4 Pro Mac (AOT), 50,000 strings sort in 16 ms on
/// the UI isolate, two frames, while sending them blocks it for 0.3 ms and
/// 1M for 5 ms. At this size the sort takes about 2 ms on that Mac, and
/// stays within a frame on a phone about three times slower. The grid
/// benchmark (apps/bench, candidate `lumaviz_grid`) measures it per device.
const int _textOnUiLimit = 5000;

/// The order of the rows sorted by one column's values: `order[i]` is the
/// data row shown at position `i`. Returns `null` once [cancelled] says a
/// newer sort has started.
///
/// Values are read on the UI isolate, once each, a slice at a time between
/// frames ([_Slices]). Numbers, dates and booleans become 64-bit keys
/// radix-sorted in a background isolate; strings are compared without case,
/// on the UI isolate up to [_textOnUiLimit] and in a background isolate
/// above it. A [compare] function runs on the UI isolate. Ties keep the
/// data's order, and `null` (or NaN) values go last in both directions.
Future<Int32List?> _sortOrder({
  required int rowCount,
  required Object? Function(int row) valueAt,
  required bool ascending,
  required bool Function() cancelled,
  required _Slices slices,
  int Function(Object? a, Object? b)? compare,
}) async {
  final List<Object?> values = List<Object?>.filled(rowCount, null);
  final List<int> nulls = <int>[];
  final List<int> present = <int>[];
  _KeyKind? kind;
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
      final _KeyKind next = _kindOf(value);
      kind = kind == null || kind == next ? next : _KeyKind.text;
    }
  }

  final Int32List sorted;
  if (compare != null) {
    sorted = _sortWith(values, present, compare, ascending);
  } else if (kind == null) {
    sorted = Int32List(0);
  } else if (kind == _KeyKind.text) {
    final List<String> keys = List<String>.filled(present.length, '');
    for (int start = 0; start < present.length; start += _sliceRows) {
      if (slices.due) {
        await slices.next();
        if (cancelled()) return null;
      }
      final int end = math.min(present.length, start + _sliceRows);
      for (int i = start; i < end; i++) {
        keys[i] = values[present[i]].toString().toLowerCase();
      }
    }
    final _StringJob job = _StringJob(
      keys,
      Int32List.fromList(present),
      ascending,
    );
    if (present.length <= _textOnUiLimit) {
      sorted = _sortStrings(job);
    } else {
      sorted = await compute(_sortStrings, job);
      slices.restart();
    }
  } else {
    final Float64List keys = Float64List(present.length);
    for (int start = 0; start < present.length; start += _sliceRows) {
      if (slices.due) {
        await slices.next();
        if (cancelled()) return null;
      }
      final int end = math.min(present.length, start + _sliceRows);
      for (int i = start; i < end; i++) {
        keys[i] = _numericKey(values[present[i]]!);
      }
    }
    sorted = await compute(
      _sortKeys,
      _KeyJob(keys, Int32List.fromList(present), ascending),
    );
    slices.restart();
  }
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

/// Numeric keys and the data rows they belong to, for [_sortKeys].
final class _KeyJob {
  const _KeyJob(this.keys, this.rows, this.ascending);

  final Float64List keys;
  final Int32List rows;
  final bool ascending;
}

/// String keys and the data rows they belong to, for [_sortStrings].
final class _StringJob {
  const _StringJob(this.keys, this.rows, this.ascending);

  final List<String> keys;
  final Int32List rows;
  final bool ascending;
}

/// Sorts [_KeyJob.rows] by their keys: a stable radix sort on the keys'
/// 64 bits, 16 at a time, so ties keep the data's order in both
/// directions. Top-level, so it can run in a background isolate.
Int32List _sortKeys(_KeyJob job) {
  final int n = job.keys.length;
  if (n == 0) return Int32List(0);
  // The keys' bits as unsigned 32-bit halves, made to sort as unsigned
  // numbers in the keys' order: a negative key has all its bits flipped, a
  // positive one only its sign bit. Descending flips them all once more.
  final Uint32List raw = Uint32List.view(
    job.keys.buffer,
    job.keys.offsetInBytes,
    n * 2,
  );
  final int hiAt = Endian.host == Endian.little ? 1 : 0;
  final Uint32List hi = Uint32List(n);
  final Uint32List lo = Uint32List(n);
  final int flip = job.ascending ? 0 : 0xFFFFFFFF;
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
  return _gather(job.rows, perm);
}

/// Sorts [_StringJob.rows] by their keys. Top-level, so it can run in a
/// background isolate.
Int32List _sortStrings(_StringJob job) {
  final List<String> keys = job.keys;
  final Int32List perm = _identity(keys.length);
  if (job.ascending) {
    perm.sort((int a, int b) {
      final int c = keys[a].compareTo(keys[b]);
      return c != 0 ? c : a - b;
    });
  } else {
    perm.sort((int a, int b) {
      final int c = keys[b].compareTo(keys[a]);
      return c != 0 ? c : a - b;
    });
  }
  return _gather(job.rows, perm);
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
