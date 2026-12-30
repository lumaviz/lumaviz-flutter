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
// and full_redraw, lumaviz_sparklines runs scroll and refresh, and
// lumaviz_grid (POINTS rows) runs scroll, fling, scroll_x, resize, the
// sorts, the filters, the groupings, scroll_frozen, scroll_x_groups,
// scroll_editable, the CSV exports, page_turn and scroll_rtl.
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
import 'package:lumaviz_grid/lumaviz_grid.dart'
    show LvGridFilter, LvGridHeaderGroup;

import 'src/app.dart';
import 'src/candidates.dart';
import 'src/grid.dart';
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

/// The scenarios to run, by name and comma-separated, such as
/// `fling,sort_number_100k`; empty runs them all. For profiling one
/// scenario on a device without the rest.
const String _only = String.fromEnvironment('SCENARIOS');
final Set<String> _wanted = <String>{
  for (final String name in _only.split(','))
    if (name.trim().isNotEmpty) name.trim(),
};
bool _wants(String scenario) => _wanted.isEmpty || _wanted.contains(scenario);

/// How many times the grid's scenarios run, for profiling a short one.
const int _repeat = int.fromEnvironment('REPEAT', defaultValue: 1);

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
  final GridFeed? grid = data.grid;

  if (grid != null) {
    for (int i = 0; i < _repeat; i++) {
      await _grid(recorder, grid);
    }
  } else if (feed != null) {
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

/// The grid's scenarios: scrolling, then sorting.
Future<void> _grid(FrameRecorder recorder, GridFeed grid) async {
  final ScrollPosition vertical = grid.vertical.position;
  final ScrollPosition horizontal = grid.horizontal.position;

  // Jump through every row, top to bottom: each frame shows only rows that
  // are new, harder than any fling.
  final double extent = vertical.maxScrollExtent;
  await _frames('scroll', recorder, _steps, (int i) {
    vertical.jumpTo(extent * i / (_steps - 1));
  });

  // A fast fling: 160 px a frame, 9,600 px/s at 60 Hz, from the middle.
  vertical.jumpTo(extent / 2);
  await _frames('fling', recorder, _steps, (int i) {
    vertical.jumpTo(extent / 2 + 160.0 * i);
  });

  // Across every column and back, half way down.
  final double width = horizontal.maxScrollExtent;
  await _frames('scroll_x', recorder, _steps, (int i) {
    final double t = i / (_steps - 1);
    horizontal.jumpTo(width * (t < 0.5 ? t * 2 : 2 - t * 2));
  });
  horizontal.jumpTo(0);

  // Narrow the name column to half and back, a width each frame, as a drag
  // on its header's edge does. With content-sized rows its names wrap to
  // new heights.
  final String resized = grid.columnId(kGridTextColumn);
  final double from = grid.columns[kGridTextColumn].width;
  await _frames('resize', recorder, _steps, (int i) {
    final double t = i / (_steps - 1);
    final double out = t < 0.5 ? t * 2 : 2 - t * 2;
    grid.controller.setColumnWidth(resized, from * (1 - out / 2));
  });
  grid.controller.clearColumnWidths();

  // Sort at the gate's size (100,000 rows), then at every row.
  final int all = grid.series.length;
  final int gate = math.min(100000, all);
  await _sort('sort_number_100k', recorder, grid, kGridNumberColumn, gate);
  await _sort('sort_text_100k', recorder, grid, kGridTextColumn, gate);
  if (all > gate) {
    await _sort('sort_number', recorder, grid, kGridNumberColumn, all);
    await _sort('sort_text', recorder, grid, kGridTextColumn, all);
  }

  // Filter the same way: a number range, a text filter and a search.
  for (final (String suffix, int rows) in <(String, int)>[
    ('_100k', gate),
    if (all > gate) ('', all),
  ]) {
    late final double top = grid.topHalfPercent(kGridNumberColumn, rows);
    await _reorder(
      'filter_number$suffix',
      recorder,
      grid,
      rows: rows,
      what: '${grid.columnId(kGridNumberColumn)} >= top 0.5%',
      watch: () => grid.firstKept(
        (int row) => grid.numberOf(row, kGridNumberColumn) >= top,
        rows,
      ),
      start: () => grid.controller.filterBy(
        grid.columnId(kGridNumberColumn),
        LvGridFilter.range(min: top),
      ),
    );
    await _reorder(
      'filter_text$suffix',
      recorder,
      grid,
      rows: rows,
      what: "${grid.columnId(kGridTextColumn)} contains '$kGridTextFilter'",
      watch: () => grid.firstKept(
        (int row) =>
            GridFeed.nameOf(row).toLowerCase().contains(kGridTextFilter),
        rows,
      ),
      start: () => grid.controller.filterBy(
        grid.columnId(kGridTextColumn),
        const LvGridFilter.text(kGridTextFilter),
      ),
    );
    final List<String> words = kGridSearch.split(' ');
    await _reorder(
      'search$suffix',
      recorder,
      grid,
      rows: rows,
      what: "search '$kGridSearch'",
      watch: () => grid.firstKept((int row) {
        final String name = GridFeed.nameOf(row).toLowerCase();
        return words.every(name.contains);
      }, rows),
      start: () => grid.controller.search = kGridSearch,
    );
  }

  // Group, at both sizes: by a column of 12 values, then by the names,
  // where nearly every row is a group of its own.
  for (final (String suffix, int rows) in <(String, int)>[
    ('_100k', gate),
    if (all > gate) ('', all),
  ]) {
    final String name = grid.columnId(kGridTextColumn);
    grid.kinds = true;
    await _reorder(
      'group_kinds$suffix',
      recorder,
      grid,
      rows: rows,
      what: '$name as 12 kinds',
      watch: () =>
          grid.firstKept((int row) => GridFeed.kindOf(row) == 'alpha', rows),
      start: () => grid.controller.groupBy(name),
    );
    grid.kinds = false;
    await _reorder(
      'group_text$suffix',
      recorder,
      grid,
      rows: rows,
      what: '$name, a group per row',
      watch: () => grid.firstAfterSort(kGridTextColumn, rows),
      start: () => grid.controller.groupBy(name),
    );
  }
  grid.controller
    ..clearSort()
    ..clearFilters()
    ..clearGroup()
    ..search = '';
  grid.rows.value = all;

  // The jump through every row again, with three rows frozen under the
  // header. Last, so the scenarios above run as they did before it.
  grid.frozenRows.value = 3;
  await _frames('scroll_frozen', recorder, _steps, (int i) {
    vertical.jumpTo(extent * i / (_steps - 1));
  });
  grid.frozenRows.value = 0;

  // Across every column and back, half way down, under two rows of group
  // headers.
  vertical.jumpTo(extent / 2);
  grid.headerGroups.value = grid.groupsOfFour;
  await _frames('scroll_x_groups', recorder, _steps, (int i) {
    final double t = i / (_steps - 1);
    horizontal.jumpTo(width * (t < 0.5 ? t * 2 : 2 - t * 2));
  });
  grid.headerGroups.value = const <LvGridHeaderGroup>[];
  horizontal.jumpTo(0);

  // The jump through every row again, with every column editable.
  grid.editable.value = true;
  await _frames('scroll_editable', recorder, _steps, (int i) {
    vertical.jumpTo(extent * i / (_steps - 1));
  });
  grid.editable.value = false;

  // Export every row shown as CSV, at the gate's size and at every row.
  await _csv('csv_100k', recorder, grid, gate);
  if (all > gate) await _csv('csv', recorder, grid, all);
  grid.rows.value = all;

  // A new page of 100 rows each frame.
  grid.controller.pageSize = 100;
  await SchedulerBinding.instance.endOfFrame;
  await _frames('page_turn', recorder, _steps, (int i) {
    grid.controller.page = i + 1;
  });
  grid.controller.pageSize = null;

  // Across every column and back, half way down, right to left: the
  // columns run from the right edge and the grid mirrors what it paints.
  // Last, so the scenarios above run as they did before it.
  grid.direction.value = TextDirection.rtl;
  await SchedulerBinding.instance.endOfFrame;
  final ScrollPosition mirrored = grid.horizontal.position;
  grid.vertical.jumpTo(extent / 2);
  await _frames('scroll_rtl', recorder, _steps, (int i) {
    final double t = i / (_steps - 1);
    mirrored.jumpTo(width * (t < 0.5 ? t * 2 : 2 - t * 2));
  });
  mirrored.jumpTo(0);
  grid.direction.value = TextDirection.ltr;
}

/// Exports the first [rows] rows of [grid] as CSV while a frame is asked
/// for on every vsync, and records the wall time from the call to the
/// stream's end, the longest gap between frames, and the frames.
Future<void> _csv(
  String name,
  FrameRecorder recorder,
  GridFeed grid,
  int rows,
) async {
  if (!_wants(name)) return;
  grid.rows.value = rows;
  grid.vertical.jumpTo(0);
  await SchedulerBinding.instance.endOfFrame;

  const int lead = 10;
  double wallMs = 0;
  double maxGapMs = 0;
  int chars = 0;
  int chunks = 0;
  bool capped = false;
  final List<double> gaps = <double>[];
  final List<FrameTiming> frames = await recorder.record(() {
    final Completer<void> finished = Completer<void>();
    final Stopwatch wall = Stopwatch();
    StreamSubscription<String>? export;
    int ticks = 0;
    Duration? last;
    void tick(Duration stamp) {
      if (finished.isCompleted) return;
      if (last != null) {
        final double gap = durationMs(stamp - last!);
        gaps.add(gap);
        if (ticks > lead) maxGapMs = math.max(maxGapMs, gap);
      }
      last = stamp;
      ticks++;
      if (ticks == lead) {
        // Start from inside a frame, as an app's button would.
        wall.start();
        export = grid.controller.csv().listen(
          (String chunk) {
            chars += chunk.length;
            chunks++;
          },
          onDone: () {
            wallMs = durationMs(wall.elapsed);
            if (!finished.isCompleted) finished.complete();
          },
        );
      }
      if (wall.isRunning && wall.elapsed.inSeconds >= _capSeconds) {
        capped = true;
        unawaited(export?.cancel());
        finished.complete();
        return;
      }
      SchedulerBinding.instance.scheduleFrameCallback(tick);
    }

    SchedulerBinding.instance
      ..scheduleFrameCallback(tick)
      ..scheduleFrame();
    return finished.future;
  });
  final List<double> sorted = List<double>.of(gaps)..sort();
  _emit(
    summarize(name, frames, <String, Object?>{
      'rows': rows,
      'wallMs': wallMs,
      'maxGapMs': maxGapMs,
      'vsyncMs': sorted.isEmpty ? null : sorted[sorted.length ~/ 2],
      'chars': chars,
      'chunks': chunks,
      'capped': capped,
    }),
  );
}

/// Sorts the first [rows] rows of [grid] by [column], ascending: see
/// [_reorder].
Future<void> _sort(
  String name,
  FrameRecorder recorder,
  GridFeed grid,
  int column,
  int rows,
) => _reorder(
  name,
  recorder,
  grid,
  rows: rows,
  what: grid.columnId(column),
  watch: () => grid.firstAfterSort(column, rows),
  start: () => grid.controller.sortBy(grid.columnId(column)),
);

/// Shows the first [rows] rows of [grid], unsorted and unfiltered, then
/// calls [start] (a sort or a filter) while a frame is asked for on every
/// vsync, as an animation would. Records the wall time from [start] to the
/// end of the frame that shows the data row [watch] says it puts first, and
/// the longest gap between frames: what the work cost the UI thread.
Future<void> _reorder(
  String name,
  FrameRecorder recorder,
  GridFeed grid, {
  required int rows,
  required String what,
  required int Function() watch,
  required void Function() start,
}) async {
  if (!_wants(name)) return;
  final int first = watch();
  grid.controller
    ..clearSort()
    ..clearFilters()
    ..clearGroup()
    ..search = '';
  grid.rows.value = rows;
  grid.vertical.jumpTo(0);
  await SchedulerBinding.instance.endOfFrame;
  grid.watchRow = first;
  grid.seen = false;

  const int lead = 10;
  double wallMs = 0;
  double maxGapMs = 0;
  final List<double> gaps = <double>[];
  bool capped = false;
  final List<FrameTiming> frames = await recorder.record(() {
    final Completer<void> finished = Completer<void>();
    final Stopwatch wall = Stopwatch();
    int ticks = 0;
    Duration? last;
    void tick(Duration stamp) {
      if (finished.isCompleted) return;
      if (last != null) {
        final double gap = durationMs(stamp - last!);
        gaps.add(gap);
        if (ticks > lead) maxGapMs = math.max(maxGapMs, gap);
      }
      last = stamp;
      ticks++;
      if (ticks == lead) {
        // Start from inside a frame, so its work on the UI thread shows in
        // this frame's build time and in the gap before the next.
        wall.start();
        grid.seen = false;
        start();
      }
      if (wall.isRunning && wall.elapsed.inSeconds >= _capSeconds) {
        capped = true;
        finished.complete();
        return;
      }
      SchedulerBinding.instance
        ..scheduleFrameCallback(tick)
        ..addPostFrameCallback((Duration _) {
          if (wall.isRunning && grid.seen && !finished.isCompleted) {
            wallMs = durationMs(wall.elapsed);
            finished.complete();
          }
        });
    }

    SchedulerBinding.instance
      ..scheduleFrameCallback(tick)
      ..scheduleFrame();
    return finished.future;
  });
  grid.watchRow = null;
  final List<double> sorted = List<double>.of(gaps)..sort();
  _emit(
    summarize(name, frames, <String, Object?>{
      'rows': rows,
      'column': what,
      'wallMs': wallMs,
      'maxGapMs': maxGapMs,
      'vsyncMs': sorted.isEmpty ? null : sorted[sorted.length ~/ 2],
      'capped': capped,
      // A first row already on screen would end the wait before the sort.
      'reliable': first > 64,
    }),
  );
}

/// Sends a hover event per frame, moving across the window, and records the
/// frames. The view is left at the full range.
Future<void> _hover(FrameRecorder recorder, FlutterView view) async {
  if (!_wants('hover')) return;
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
  if (!_wants('stream')) return;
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
  if (!_wants(name)) return;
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
