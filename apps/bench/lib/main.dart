// Runs the chart scenarios for one candidate and prints one JSON line per
// result, prefixed with `@@BENCH@@`. Run it in profile mode:
//
//   flutter run --profile -d <device> --dart-define=CANDIDATE=columns
//
// tool/run_bench.sh runs every candidate and collects the lines. Defines:
// CANDIDATE (naive, fl_chart, columns, mapped), POINTS (default 1000000),
// CAP_SECONDS (wall-time cap per scenario, default 20), STEPS (frames per
// scenario, default 120; full_redraw takes half) and AUTO_EXIT. The
// lumaviz_stream candidate runs the stream scenario in place of pan, zoom
// and full_redraw, and lumaviz_sparklines runs scroll and refresh.
// ignore_for_file: avoid_print

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'src/app.dart';
import 'src/candidates.dart';
import 'src/series.dart';
import 'src/sparklines.dart';
import 'src/stream.dart';
import 'src/timing.dart';

const String _candidateId = String.fromEnvironment(
  'CANDIDATE',
  defaultValue: 'columns',
);
const int _points = int.fromEnvironment('POINTS', defaultValue: 1000000);
const int _capSeconds = int.fromEnvironment('CAP_SECONDS', defaultValue: 20);
const bool _autoExit = bool.fromEnvironment('AUTO_EXIT', defaultValue: true);

/// Frames per animated scenario. More give a steadier p95 on phones, whose
/// clocks change speed within a second.
const int _steps = int.fromEnvironment('STEPS', defaultValue: 120);

/// Frames of the stream scenario: 10 s at 60 Hz.
const int _streamFrames = 600;

double _mb(int bytes) => (bytes / (1024 * 1024) * 10).roundToDouble() / 10;

void _emit(Map<String, Object?> result) =>
    print('@@BENCH@@ ${jsonEncode(result)}');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final FrameRecorder recorder = FrameRecorder()..attach();
  final Candidate candidate = Candidate.parse(_candidateId);

  final int rssStart = ProcessInfo.currentRss;
  final BenchSeries series = BenchSeries.generate(_points);
  final int rssSeries = ProcessInfo.currentRss;
  final Stopwatch prepare = Stopwatch()..start();
  final PreparedData data = PreparedData.of(candidate, series);
  final double prepareMs = durationMs(prepare.elapsed);
  final int rssPrepared = ProcessInfo.currentRss;

  final ValueNotifier<XRange> range = ValueNotifier<XRange>(series.fullRange);
  final GlobalKey<BenchHostState> host = GlobalKey<BenchHostState>();
  runApp(
    BenchApp(
      child: BenchHost(
        key: host,
        builder: () => buildChart(candidate, data, range),
      ),
    ),
  );
  await SchedulerBinding.instance.endOfFrame;
  final FlutterView view = PlatformDispatcher.instance.views.first;
  // On Android the view's size can arrive after the first frame.
  for (int i = 0; i < 500 && view.physicalSize.isEmpty; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }

  _emit(<String, Object?>{
    'type': 'meta',
    'candidate': candidate.id,
    'label': candidate.label,
    'points': _points,
    'capSeconds': _capSeconds,
    'steps': _steps,
    'os': Platform.operatingSystem,
    'osVersion': Platform.operatingSystemVersion,
    'cpus': Platform.numberOfProcessors,
    'viewport': <double>[
      (view.physicalSize.width / view.devicePixelRatio).roundToDouble(),
      (view.physicalSize.height / view.devicePixelRatio).roundToDouble(),
    ],
    'devicePixelRatio': view.devicePixelRatio,
    'prepareMs': prepareMs,
    'rssStartMB': _mb(rssStart),
    'rssSeriesMB': _mb(rssSeries),
    'rssPreparedMB': _mb(rssPrepared),
  });

  // First paint of the whole series, data already in memory.
  double firstWallMs = 0;
  final List<FrameTiming> first = await recorder.record(() async {
    final Stopwatch wall = Stopwatch()..start();
    host.currentState!.show();
    await SchedulerBinding.instance.endOfFrame.timeout(
      const Duration(seconds: 60),
      onTimeout: () => stderr.writeln('first_paint: no frame in 60 s'),
    );
    firstWallMs = durationMs(wall.elapsed);
  });
  _emit(
    summarize('first_paint', first, <String, Object?>{
      'wallMs': firstWallMs,
      'rssMB': _mb(ProcessInfo.currentRss),
    }),
  );

  final XRange full = series.fullRange;
  final StreamFeed? feed = data.feed;
  final SparklineListFeed? list = data.sparklines;

  if (feed != null) {
    // Live data in real time, the chart following the newest points.
    await _stream(recorder, feed);
  } else if (list != null) {
    // Scroll the whole list, top to bottom: rows scroll in and paint for the
    // first time.
    final ScrollPosition position = list.scroll.position;
    final double extent = position.maxScrollExtent;
    await _frames('scroll', recorder, _steps, (int i) {
      position.jumpTo(extent * i / (_steps - 1));
    });
    // Every row gets new data each frame, as on a live dashboard: each
    // visible sparkline reads and paints its points again.
    position.jumpTo(0);
    await _frames('refresh', recorder, _steps, (int i) {
      list.shift.value = i.isEven ? 1 : 0;
    });
  } else {
    // Pan a window of 10% of the data from the start to the end.
    final double window = full.span * 0.1;
    await _scenario('pan', recorder, range, <XRange>[
      for (int i = 0; i < _steps; i++)
        XRange(
          full.start + (full.span - window) * i / (_steps - 1),
          full.start + (full.span - window) * i / (_steps - 1) + window,
        ),
    ]);

    // Zoom from the whole series to 0.1% of it, around the middle.
    final double middle = full.start + full.span / 2;
    await _scenario('zoom', recorder, range, <XRange>[
      for (int i = 0; i < _steps; i++)
        () {
          final double span = full.span * math.pow(0.001, i / (_steps - 1));
          return XRange(middle - span / 2, middle + span / 2);
        }(),
    ]);

    // Every point visible every frame: the worst case for reading in place.
    await _scenario('full_redraw', recorder, range, <XRange>[
      for (int i = 0; i < _steps ~/ 2; i++)
        XRange(full.start + (i.isEven ? 0 : 0.5), full.end),
    ]);
  }

  // A mouse sweeping across the middle of the window, one hover event per
  // frame: the trackball or tooltip's lookup, and the layer above the
  // chart. Candidates without them only hit-test.
  await _hover(recorder, view);

  _emit(<String, Object?>{
    'type': 'memory',
    'scenario': 'memory',
    'rssMB': _mb(ProcessInfo.currentRss),
    'maxRssMB': _mb(ProcessInfo.maxRss),
  });
  _emit(<String, Object?>{'type': 'done'});
  if (_autoExit) exit(0);
}

/// Sends a hover event per frame, moving across the window, and records the
/// frames. The view is left at the full range.
Future<void> _hover(FrameRecorder recorder, FlutterView view) async {
  final Size size = view.physicalSize / view.devicePixelRatio;
  const int device = 7;
  GestureBinding.instance.handlePointerEvent(
    PointerAddedEvent(
      kind: PointerDeviceKind.mouse,
      device: device,
      position: Offset(size.width * 0.05, size.height / 2),
    ),
  );
  int done = 0;
  final Stopwatch wall = Stopwatch()..start();
  final List<FrameTiming> frames = await recorder.record(() {
    final Completer<void> finished = Completer<void>();
    void tick(Duration _) {
      if (done == _steps || wall.elapsed.inSeconds >= _capSeconds) {
        finished.complete();
        return;
      }
      final double t = done++ / (_steps - 1);
      GestureBinding.instance.handlePointerEvent(
        PointerHoverEvent(
          kind: PointerDeviceKind.mouse,
          device: device,
          position: Offset(size.width * (0.05 + 0.9 * t), size.height / 2),
        ),
      );
      SchedulerBinding.instance.scheduleFrameCallback(tick);
    }

    SchedulerBinding.instance
      ..scheduleFrameCallback(tick)
      ..scheduleFrame();
    return finished.future;
  });
  wall.stop();
  GestureBinding.instance.handlePointerEvent(
    const PointerRemovedEvent(kind: PointerDeviceKind.mouse, device: device),
  );
  _emit(
    summarize('hover', frames, <String, Object?>{
      'steps': done,
      'capped': done < _steps,
      'wallMs': durationMs(wall.elapsed),
    }),
  );
}

/// Appends the points due to [feed]'s series at the start of each frame, in
/// real time, for [_streamFrames] frames, and records the frames.
Future<void> _stream(FrameRecorder recorder, StreamFeed feed) async {
  int done = 0;
  int appended = 0;
  bool stalled = false;
  final Stopwatch wall = Stopwatch();
  final List<FrameTiming> frames = await recorder.record(() {
    final Completer<void> finished = Completer<void>();
    wall.start();
    final Timer watchdog = Timer(Duration(seconds: _capSeconds + 30), () {
      stalled = true;
      if (!finished.isCompleted) finished.complete();
    });
    void tick(Duration _) {
      if (finished.isCompleted) return;
      if (done == _streamFrames || wall.elapsed.inSeconds >= _capSeconds) {
        watchdog.cancel();
        finished.complete();
        return;
      }
      appended += feed.advance(wall.elapsed);
      done++;
      SchedulerBinding.instance.scheduleFrameCallback(tick);
    }

    SchedulerBinding.instance
      ..scheduleFrameCallback(tick)
      ..scheduleFrame();
    return finished.future;
  });
  wall.stop();
  _emit(
    summarize('stream', frames, <String, Object?>{
      'steps': done,
      'planned': _streamFrames,
      'capped': done < _streamFrames,
      'stalled': stalled,
      'wallMs': durationMs(wall.elapsed),
      'series': feed.seriesCount,
      'pointsPerSeries': appended,
      'capacityPerSeries': feed.capacity,
    }),
  );
}

/// Sets [range] to each of [steps], one per frame, and records the frames.
/// Stops early after [_capSeconds], for candidates that take seconds a frame.
Future<void> _scenario(
  String name,
  FrameRecorder recorder,
  ValueNotifier<XRange> range,
  List<XRange> steps,
) => _frames(name, recorder, steps.length, (int i) => range.value = steps[i]);

/// Calls [step] with 0 to [count] − 1, one call per frame, and records the
/// frames. Stops early after [_capSeconds], for candidates that take seconds
/// a frame.
Future<void> _frames(
  String name,
  FrameRecorder recorder,
  int count,
  void Function(int step) step,
) async {
  int done = 0;
  bool capped = false;
  bool stalled = false;
  final Stopwatch wall = Stopwatch();
  final List<FrameTiming> frames = await recorder.record(() {
    final Completer<void> finished = Completer<void>();
    wall.start();
    // A hidden window gets no frames, so tick would never run again.
    final Timer watchdog = Timer(Duration(seconds: _capSeconds + 30), () {
      stalled = true;
      if (!finished.isCompleted) finished.complete();
    });
    void tick(Duration _) {
      if (finished.isCompleted) return;
      if (done == count || wall.elapsed.inSeconds >= _capSeconds) {
        capped = done < count;
        watchdog.cancel();
        finished.complete();
        return;
      }
      step(done++);
      SchedulerBinding.instance.scheduleFrameCallback(tick);
    }

    SchedulerBinding.instance
      ..scheduleFrameCallback(tick)
      ..scheduleFrame();
    return finished.future;
  });
  wall.stop();
  _emit(
    summarize(name, frames, <String, Object?>{
      'steps': done,
      'capped': capped,
      'stalled': stalled,
      'wallMs': durationMs(wall.elapsed),
    }),
  );
}
