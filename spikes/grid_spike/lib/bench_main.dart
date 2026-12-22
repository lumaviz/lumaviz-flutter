// Runs the week-1 grid scenarios for one candidate and prints one JSON line
// per result, prefixed with `@@SPIKE@@`. Run it in profile mode:
//
//   flutter run --profile -d <device> -t lib/bench_main.dart --dart-define=CANDIDATE=a
//
// tool/run_bench.sh runs both candidates and collects the lines.
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'bench/timing.dart';
import 'data.dart';
import 'grid_config.dart';
import 'harness.dart';

const String _candidateName = String.fromEnvironment(
  'CANDIDATE',
  defaultValue: 'b',
);
const bool _autoExit = bool.fromEnvironment('AUTO_EXIT', defaultValue: true);
const String _cellsName = String.fromEnvironment('CELLS', defaultValue: 'text');

/// Rows the jump scenario scrolls to, in order.
const List<int> _jumpTargets = <int>[900000, 100000, 500000, 999000, 0];

double _mb(int bytes) => (bytes / (1024 * 1024) * 10).roundToDouble() / 10;

void _emit(Map<String, Object?> result) =>
    print('@@SPIKE@@ ${jsonEncode(result)}');

Future<void> _nextFrame() => SchedulerBinding.instance.endOfFrame;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final FrameRecorder recorder = FrameRecorder()..attach();
  final Candidate candidate = Candidate.parse(_candidateName);

  final int rssStart = ProcessInfo.currentRss;
  final SpikeData data = SpikeData.create();
  final List<Int32List> orders = <Int32List>[
    reversedOrder(),
    shuffledOrder(42),
    data.order,
  ];
  final int rssWithData = ProcessInfo.currentRss;

  final GlobalKey<GridHarnessState> key = GlobalKey<GridHarnessState>();
  runApp(
    SpikeApp(
      child: GridHarness(
        key: key,
        candidate: candidate,
        data: data,
        cellMode: CellMode.parse(_cellsName),
      ),
    ),
  );
  await _nextFrame();
  final GridHarnessState grid = key.currentState!;
  final FlutterView view = PlatformDispatcher.instance.views.first;

  _emit(<String, Object?>{
    'type': 'meta',
    'candidate': candidate.name,
    'label': candidate.label,
    'cells': CellMode.parse(_cellsName).name,
    'os': Platform.operatingSystem,
    'osVersion': Platform.operatingSystemVersion,
    'cpus': Platform.numberOfProcessors,
    'rows': kRowCount,
    'columns': kColumnCount,
    'viewport': <double>[
      (view.physicalSize.width / view.devicePixelRatio).roundToDouble(),
      (view.physicalSize.height / view.devicePixelRatio).roundToDouble(),
    ],
    'rssStartMB': _mb(rssStart),
    'rssWithDataMB': _mb(rssWithData),
  });

  for (final bool contentSized in <bool>[false, true]) {
    final String mode = contentSized ? 'content' : 'fixed';

    // First frame of a fresh grid, including any up-front row work.
    double firstFrameMs = 0;
    final List<FrameTiming> first = await recorder.record(() async {
      final Stopwatch wall = Stopwatch()..start();
      grid.show(contentSized: contentSized);
      await _nextFrame();
      firstFrameMs = durationMs(wall.elapsed);
    });
    _emit(
      summarize('first_frame_$mode', first, <String, Object?>{
        'wallMs': firstFrameMs,
        'rssMB': _mb(ProcessInfo.currentRss),
      }),
    );

    // Four flings down with the platform's own scroll physics.
    _emit(
      summarize(
        'fling_$mode',
        await recorder.record(() async {
          for (int i = 0; i < 4; i++) {
            await _fling(grid.vertical, 8000);
          }
        }),
      ),
    );

    // Constant 20,000 px/s for 3 s.
    _emit(
      summarize(
        'sustained_$mode',
        await recorder.record(() async {
          await grid.vertical.animateTo(
            grid.vertical.offset + 60000,
            duration: const Duration(seconds: 3),
            curve: Curves.linear,
          );
        }),
      ),
    );

    // Jumps far across the grid.
    final List<double> jumpMs = <double>[];
    final List<FrameTiming> jumpFrames = <FrameTiming>[];
    for (final int target in _jumpTargets) {
      final double offset = grid.offsetOfRow(target);
      jumpFrames.addAll(
        await recorder.record(() async {
          final Stopwatch wall = Stopwatch()..start();
          grid.vertical.jumpTo(offset);
          await _nextFrame();
          jumpMs.add(durationMs(wall.elapsed));
        }),
      );
    }
    _emit(
      summarize('jump_$mode', jumpFrames, <String, Object?>{'wallMs': jumpMs}),
    );

    // Flings up from the middle: B measures rows above its anchor here.
    final double middle = grid.offsetOfRow(500000);
    await recorder.record(() async {
      grid.vertical.jumpTo(middle);
      await _nextFrame();
    });
    _emit(
      summarize(
        'fling_up_$mode',
        await recorder.record(() async {
          for (int i = 0; i < 2; i++) {
            await _fling(grid.vertical, -8000);
          }
        }),
      ),
    );

    // A new row order, as a sort result would bring.
    final List<double> reorderMs = <double>[];
    final List<FrameTiming> reorderFrames = <FrameTiming>[];
    for (final Int32List order in orders) {
      reorderFrames.addAll(
        await recorder.record(() async {
          final Stopwatch wall = Stopwatch()..start();
          grid.setOrder(order);
          await _nextFrame();
          reorderMs.add(durationMs(wall.elapsed));
        }),
      );
    }
    _emit(
      summarize('reorder_$mode', reorderFrames, <String, Object?>{
        'wallMs': reorderMs,
      }),
    );

    _emit(<String, Object?>{
      'type': 'memory',
      'scenario': 'memory_$mode',
      'rssMB': _mb(ProcessInfo.currentRss),
      'maxRssMB': _mb(ProcessInfo.maxRss),
    });
  }

  _emit(<String, Object?>{'type': 'done'});
  if (_autoExit) exit(0);
}

/// Starts a fling at [velocity] px/s (positive scrolls down) and waits until
/// the scroll comes to rest.
Future<void> _fling(ScrollController controller, double velocity) async {
  final ScrollPositionWithSingleContext position =
      controller.position as ScrollPositionWithSingleContext;
  position.goBallistic(velocity);
  final Stopwatch waited = Stopwatch()..start();
  await Future<void>.delayed(const Duration(milliseconds: 50));
  while (position.isScrollingNotifier.value &&
      waited.elapsed < const Duration(seconds: 10)) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}
