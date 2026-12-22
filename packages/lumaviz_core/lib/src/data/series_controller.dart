part of 'xy_data.dart';

/// Holds a live series: the newest points of a stream, up to a fixed
/// capacity, in an [LvXYRingBuffer] that a chart reads as its [data].
///
/// ```dart
/// final LvSeriesController live = LvSeriesController(capacity: 10000);
///
/// LvLineSeries(data: live.data); // in the chart's series
///
/// live.append(t, value); // one point
/// live.appendAll(times, values); // a batch, such as two Float64Lists
/// ```
///
/// Once the buffer is full, each new point drops the oldest. x must not
/// decrease from one point to the next. Points show in [data] at once.
/// Listeners, such as charts, hear about them once per frame however many
/// points arrived, and never during build or layout:
///
/// * after an append from a timer, a stream or a gesture, at the start of
///   the next frame;
/// * after an append from an animation callback, before that frame builds;
/// * after an append during build, layout or paint, once that frame is done.
///
/// The controller needs a Flutter binding, as every app and widget test
/// has. Dispose of it when it is no longer needed.
class LvSeriesController extends ChangeNotifier {
  /// Creates a controller that keeps at most [capacity] points.
  LvSeriesController({required int capacity}) : _capacity = capacity {
    if (capacity < 1) {
      throw ArgumentError.value(capacity, 'capacity', 'must be at least 1');
    }
  }

  final int _capacity;

  /// The points, oldest first. Give it to a series as its data.
  late final LvXYRingBuffer data = LvXYRingBuffer._(this, _capacity);

  /// Appends one point, dropping the oldest if the buffer is full.
  void append(double x, double y) {
    assert(ChangeNotifier.debugAssertNotDisposed(this));
    data._add(x, y);
    _changed();
  }

  /// Appends a batch of points: `(xs[i], ys[i])` for each i, in order.
  ///
  /// Typed lists, such as `Float64List`s, are copied in bulk. A batch
  /// longer than the capacity leaves only its newest points.
  void appendAll(List<double> xs, List<double> ys) {
    assert(ChangeNotifier.debugAssertNotDisposed(this));
    if (xs.length != ys.length) {
      throw ArgumentError(
        'xs has ${xs.length} values and ys has ${ys.length}; they must have '
        'the same length.',
      );
    }
    if (xs.isEmpty) return;
    data._addAll(xs, ys);
    _changed();
  }

  /// Removes every point.
  void clear() {
    assert(ChangeNotifier.debugAssertNotDisposed(this));
    if (data.length == 0) return;
    data._clear();
    _changed();
  }

  bool _pending = false;
  bool _disposed = false;
  int? _frameCallback;

  void _changed() {
    if (_pending) return;
    _pending = true;
    final SchedulerBinding binding = SchedulerBinding.instance;
    switch (binding.schedulerPhase) {
      case SchedulerPhase.transientCallbacks:
        // Microtasks run after the animation callbacks, before the frame
        // builds.
        scheduleMicrotask(_notify);
      case SchedulerPhase.persistentCallbacks:
        binding.addPostFrameCallback(_onFrame, debugLabel: 'LvSeries');
      case SchedulerPhase.idle:
      case SchedulerPhase.midFrameMicrotasks:
      case SchedulerPhase.postFrameCallbacks:
        // From a microtask too, so a listener that appends again waits a
        // frame rather than looping.
        _frameCallback = binding.scheduleFrameCallback(_onFrame);
    }
  }

  void _onFrame(Duration _) {
    _frameCallback = null;
    _notify();
  }

  void _notify() {
    if (_disposed) return;
    _pending = false;
    notifyListeners();
  }

  @override
  void dispose() {
    final int? id = _frameCallback;
    if (id != null) SchedulerBinding.instance.cancelFrameCallbackWithId(id);
    _disposed = true;
    super.dispose();
  }
}
