part of 'data_grid.dart';

const int _comma = 0x2C;
const int _quote = 0x22;

/// Writes [text] to [out] as one CSV field: inside double quotes, with its
/// own quotes doubled, when it holds a comma, a quote or a line break, as
/// RFC 4180 has it.
void _writeCsvField(StringBuffer out, String text) {
  for (int i = 0; i < text.length; i++) {
    final int unit = text.codeUnitAt(i);
    if (unit == _comma || unit == _quote || unit == 0x0A || unit == 0x0D) {
      out
        ..writeCharCode(_quote)
        ..write(text.replaceAll('"', '""'))
        ..writeCharCode(_quote);
      return;
    }
  }
  out.write(text);
}

/// How long the first slice of an export works, before any frame has
/// been measured.
const int _firstSliceUs = 4000;

/// The longest and shortest an export works between two frames.
const int _maxSliceUs = 10000;
const int _minSliceUs = 2000;

/// Waits for the next frame, which it asks for, and returns how long an
/// export may work before the frame after it: a frame's time at the
/// display's refresh rate, less what the frame itself took on the UI thread
/// and 2 ms, between [_minSliceUs] and [_maxSliceUs].
///
/// When no frame comes within 50 ms, as in a hidden window, it returns
/// [_maxSliceUs] then.
Future<int> _nextSlice() {
  final SchedulerBinding scheduler = SchedulerBinding.instance;
  final Completer<int> done = Completer<int>();
  late final int callback;
  final Timer fallback = Timer(const Duration(milliseconds: 50), () {
    scheduler.cancelFrameCallbackWithId(callback);
    if (!done.isCompleted) done.complete(_maxSliceUs);
  });
  callback = scheduler.scheduleFrameCallback((Duration _) {
    final Stopwatch frame = Stopwatch()..start();
    scheduler.addPostFrameCallback((Duration _) {
      fallback.cancel();
      if (done.isCompleted) return;
      final Iterable<Display> displays = scheduler.platformDispatcher.displays;
      final double rate = displays.isEmpty ? 0 : displays.first.refreshRate;
      final int periodUs = (1e6 / (rate > 0 ? rate : 60)).round();
      done.complete(
        (periodUs - frame.elapsedMicroseconds - 2000).clamp(
          _minSliceUs,
          _maxSliceUs,
        ),
      );
    });
  });
  return done.future;
}

/// The CSV text of [count] rows of [columns], a slice at a time: a header
/// line of the columns' labels, then a line per row.
///
/// The row at position `i` is `order[i]`, or `i` when [order] is `null`;
/// negative entries, group header rows, are skipped, and with [selected],
/// only the rows in it are written. [readers] read each
/// column's value in a data row. Each slice works for as long as
/// [_nextSlice] allows and comes out as one chunk; after the frame that
/// follows, [check] throws if the rows can no longer be read.
Stream<String> _csvChunks<R>({
  required List<LvGridColumn<R, Object?>> columns,
  required List<Object? Function(int row)> readers,
  required Int32List? order,
  required int count,
  required _RowBits? selected,
  required void Function() check,
}) async* {
  final StringBuffer out = StringBuffer();
  for (int c = 0; c < columns.length; c++) {
    if (c > 0) out.writeCharCode(_comma);
    _writeCsvField(out, columns[c].label);
  }
  out.write('\r\n');
  final Stopwatch slice = Stopwatch()..start();
  int budgetUs = _firstSliceUs;
  for (int i = 0; i < count; i++) {
    if (slice.elapsedMicroseconds >= budgetUs) {
      yield out.toString();
      out.clear();
      budgetUs = await _nextSlice();
      check();
      slice
        ..reset()
        ..start();
    }
    final int row = order == null ? i : order[i];
    if (row < 0 || (selected != null && !selected[row])) continue;
    for (int c = 0; c < columns.length; c++) {
      if (c > 0) out.writeCharCode(_comma);
      _writeCsvField(out, columns[c]._csvText(readers[c](row)));
    }
    out.write('\r\n');
  }
  yield out.toString();
}
