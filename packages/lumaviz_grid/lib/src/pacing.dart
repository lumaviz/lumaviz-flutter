part of 'data_grid.dart';

// Long work on the UI isolate (reading a million values to sort, filter,
// search or group them, or writing them out as CSV) runs a slice at a time
// between frames.
//
// A chain of zero-delay yields is not enough: on macOS it starves vsync, so
// reading a million rows that way held frames back for 30 to 47 ms, and a
// 1M-row CSV export drew 6 frames in 4.2 s. So each slice starts after a
// frame, and runs for as long as that frame leaves free.

/// How long the first slice works, before any frame has been measured.
const int _firstSliceUs = 4000;

/// The longest and shortest a slice works between two frames.
const int _maxSliceUs = 10000;
const int _minSliceUs = 2000;

/// How many rows a read works through between two looks at the clock.
const int _sliceRows = 1024;

/// Waits for the next frame, which it asks for, and returns how long work
/// may go on before the frame after it: a frame's time at the display's
/// refresh rate, less what the frame itself took on the UI thread and 2 ms,
/// between [_minSliceUs] and [_maxSliceUs].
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

/// The clock of one piece of long work, such as a sort: it says when the
/// slice under way has used its time, and waits for the frame that starts
/// the next one ([_nextSlice]).
///
/// A read loop looks at [due] every [_sliceRows] rows:
///
/// ```dart
/// for (int start = 0; start < count; start += _sliceRows) {
///   if (slices.due) {
///     await slices.next();
///     if (cancelled()) return null;
///   }
///   final int end = math.min(count, start + _sliceRows);
///   for (int i = start; i < end; i++) { ... }
/// }
/// ```
///
/// One clock serves every step of the work, so a filter, the sort after it
/// and a grouping after that share their slices.
final class _Slices {
  final Stopwatch _clock = Stopwatch()..start();
  int _budgetUs = _firstSliceUs;

  /// Whether the slice under way has used its time.
  bool get due => _clock.elapsedMicroseconds >= _budgetUs;

  /// Waits for the next frame, then starts a slice as long as that frame
  /// leaves free.
  Future<void> next() async {
    _budgetUs = await _nextSlice();
    _clock
      ..reset()
      ..start();
  }

  /// Starts a slice now, as long as the last: after waiting on other work,
  /// such as a background isolate, while frames ran.
  void restart() {
    _clock
      ..reset()
      ..start();
  }
}
