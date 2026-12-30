import 'dart:math' as math;

import 'package:flutter/scheduler.dart';

/// Collects engine frame timings. In profile builds the engine reports them
/// in batches about every 100 ms, so [settle] waits for a quiet spell before
/// a scenario's frames are read.
class FrameRecorder {
  final List<FrameTiming> _frames = <FrameTiming>[];
  final Stopwatch _clock = Stopwatch()..start();
  int _lastArrivalMs = 0;

  void attach() => SchedulerBinding.instance.addTimingsCallback(_onTimings);

  void _onTimings(List<FrameTiming> timings) {
    _frames.addAll(timings);
    _lastArrivalMs = _clock.elapsedMilliseconds;
  }

  /// Returns once no frame has been reported for [quiet], counting from now
  /// or from the last report, whichever is later.
  Future<void> settle({
    Duration quiet = const Duration(milliseconds: 600),
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final int start = _clock.elapsedMilliseconds;
    while (true) {
      final int now = _clock.elapsedMilliseconds;
      if (now - math.max(start, _lastArrivalMs) >= quiet.inMilliseconds) return;
      if (now - start >= timeout.inMilliseconds) return;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  /// Keeps the UI thread busy for [duration] without asking for a frame,
  /// so a scenario starts at the clock speed a touch would give it rather
  /// than the idle one [settle] leaves. Phones lower their clocks within
  /// tens of milliseconds of idle and take a few hundred to raise them
  /// again, which a scenario's first frames would otherwise measure.
  Future<void> warmUp([
    Duration duration = const Duration(milliseconds: 300),
  ]) async {
    final Stopwatch busy = Stopwatch()..start();
    while (busy.elapsed < duration) {
      final int until = busy.elapsedMicroseconds + 4000;
      while (busy.elapsedMicroseconds < until) {}
      await Future<void>.delayed(Duration.zero);
    }
  }

  /// Runs [action] alone and returns exactly the frames it produced.
  Future<List<FrameTiming>> record(Future<void> Function() action) async {
    await settle();
    await warmUp();
    _frames.clear();
    await action();
    await settle();
    return List<FrameTiming>.of(_frames);
  }
}

double durationMs(Duration d) => d.inMicroseconds / 1000.0;

double _round(double v) => (v * 100).roundToDouble() / 100;

/// Nearest-rank percentile of an ascending list.
double _percentile(List<double> sorted, double p) =>
    sorted[math.min(
      sorted.length - 1,
      math.max(0, (p * sorted.length).ceil() - 1),
    )];

Map<String, double>? _stats(List<double> values) {
  if (values.isEmpty) return null;
  final List<double> sorted = List<double>.of(values)..sort();
  return <String, double>{
    'p50': _round(_percentile(sorted, 0.50)),
    'p90': _round(_percentile(sorted, 0.90)),
    'p95': _round(_percentile(sorted, 0.95)),
    'p99': _round(_percentile(sorted, 0.99)),
    'max': _round(sorted.last),
  };
}

/// Build (UI thread) and raster times in ms. A frame fits the budget when
/// both fit, so `frame` is the larger of the two per frame. `total` is the
/// whole span from vsync to the end of raster, which is what a user waits for.
Map<String, Object?> summarize(
  String scenario,
  List<FrameTiming> frames, [
  Map<String, Object?> extra = const <String, Object?>{},
]) {
  final List<double> build = <double>[
    for (final FrameTiming f in frames) durationMs(f.buildDuration),
  ];
  final List<double> raster = <double>[
    for (final FrameTiming f in frames) durationMs(f.rasterDuration),
  ];
  final List<double> worst = <double>[
    for (int i = 0; i < frames.length; i++) math.max(build[i], raster[i]),
  ];
  final List<double> total = <double>[
    for (final FrameTiming f in frames) durationMs(f.totalSpan),
  ];
  return <String, Object?>{
    'scenario': scenario,
    'frames': frames.length,
    'build': _stats(build),
    'raster': _stats(raster),
    'frame': _stats(worst),
    'total': _stats(total),
    'over8ms': worst.where((double v) => v > 1000 / 120).length,
    'over16ms': worst.where((double v) => v > 1000 / 60).length,
    ...extra,
  };
}
