// Fails if the working tree is more than 10% slower than another commit.
//
//   dart run tool/gate.dart [--base main] [--runs 5] [--points 1000000]
//                           [candidate ...]            default: lumaviz
//
// Builds the bench app of both in profile mode, then runs them in turn, so
// that a machine that warms up or slows down affects both alike.
//
// The same build varies by more than 10% from one run to the next, so a
// scenario counts as slower only if both its median and its fastest run are
// over the limit, and it takes two such scenarios to fail. On 10 runs each of
// a 1M-point line chart and of one made 0.1 ms a frame slower, resampled, that
// caught 93% and gave a false alarm 2% of the time; the median alone gave 42%.
// A smaller slowdown, or one in a single scenario, can pass: read the table.
//
// macOS only. Keep the windows visible and the machine idle.
// ignore_for_file: avoid_print

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

/// The slowdown that fails: docs/plan.md, "Measure before merge".
const double _limit = 1.10;

/// Differences under this many milliseconds a frame are left out.
const double _floor = 0.05;

/// The times of one scenario in each run, by measure.
typedef _Times = Map<String, List<double>>;

Future<void> main(List<String> arguments) async {
  String base = 'main';
  int runs = 5;
  int points = 1000000;
  final List<String> candidates = <String>[];
  for (int i = 0; i < arguments.length; i++) {
    String value() => i + 1 < arguments.length
        ? arguments[++i]
        : _fail('${arguments[i]} needs a value');
    switch (arguments[i]) {
      case '--base':
        base = value();
      case '--runs':
        runs = int.tryParse(value()) ?? 0;
      case '--points':
        points = int.tryParse(value()) ?? 0;
      case final String a when a.startsWith('-'):
        _fail('Unknown option $a');
      case final String a:
        candidates.add(a);
    }
  }
  if (candidates.isEmpty) candidates.add('lumaviz');
  if (runs < 3) _fail('--runs must be at least 3');
  if (points < 1) _fail('--points must be at least 1');
  if (!Platform.isMacOS) _fail('The gate runs on macOS only');

  final String root = (await _run('git', <String>[
    'rev-parse',
    '--show-toplevel',
  ], '.')).trim();
  final Directory scratch = Directory.systemTemp.createTempSync('lv_gate_');
  final String tree = '${scratch.path}/base';
  final List<String> slower = <String>[];
  bool fails = false;
  try {
    await _run('git', <String>[
      'worktree',
      'add',
      '--detach',
      tree,
      base,
    ], root);
    await _run('flutter', <String>['pub', 'get'], tree);
    for (final String candidate in candidates) {
      final Map<bool, String> apps = <bool, String>{
        // One at a time: two builds at once fight over Xcode's caches.
        true: await _build(tree, candidate, points, '${scratch.path}/b.app'),
        false: await _build(root, candidate, points, '${scratch.path}/h.app'),
      };
      final Map<bool, Map<String, _Times>> times = <bool, Map<String, _Times>>{
        true: <String, _Times>{},
        false: <String, _Times>{},
      };
      for (int run = 0; run < runs; run++) {
        for (final bool isBase in <bool>[run.isEven, run.isOdd]) {
          int tries = 3;
          while (!await _measure(apps[isBase]!, times[isBase]!)) {
            if (--tries == 0) {
              throw StateError('No frames: keep the window visible');
            }
            print('A window got no frames; running it again');
          }
        }
      }
      final List<String> found = _report(
        candidate,
        base,
        times[true]!,
        times[false]!,
      );
      slower.addAll(found);
      // Some candidates have one scenario only.
      final int scenarios = times[true]!.keys.where(_isGated).length;
      fails = fails || found.length >= math.min(2, math.max(1, scenarios));
    }
  } finally {
    await Process.run('git', <String>[
      'worktree',
      'remove',
      '--force',
      tree,
    ], workingDirectory: root);
    scratch.deleteSync(recursive: true);
  }
  if (fails) {
    print('Slower than $base: ${slower.join(', ')}.');
    exitCode = 1;
  } else if (slower.isNotEmpty) {
    print('Maybe slower than $base: ${slower.join(', ')}. Run it again.');
  } else {
    print('No slower than $base, within the noise.');
  }
}

Never _fail(String message) {
  stderr.writeln(message);
  exit(64);
}

Future<String> _run(String program, List<String> arguments, String at) async {
  final ProcessResult result = await Process.run(
    program,
    arguments,
    workingDirectory: at,
  );
  if (result.exitCode != 0) {
    throw ProcessException(
      program,
      arguments,
      '${result.stdout}${result.stderr}',
      result.exitCode,
    );
  }
  return result.stdout as String;
}

/// Builds the bench app of the repo at [root] and moves it to [to].
Future<String> _build(
  String root,
  String candidate,
  int points,
  String to,
) async {
  print('Building $candidate in $root');
  final String bench = '$root/apps/bench';
  await _run('flutter', <String>[
    'build',
    'macos',
    '--profile',
    '--dart-define=CANDIDATE=$candidate',
    '--dart-define=POINTS=$points',
    '--dart-define=CAP_SECONDS=8',
    '--dart-define=STEPS=120',
  ], bench);
  if (Directory(to).existsSync()) Directory(to).deleteSync(recursive: true);
  await _run('cp', <String>[
    '-R',
    '$bench/build/macos/Build/Products/Profile/lumaviz_bench.app',
    to,
  ], bench);
  return '$to/Contents/MacOS/lumaviz_bench';
}

/// Runs [app] once and adds what it measures to [times]. Returns false, and
/// adds nothing, if it got no frames, as a hidden window doesn't.
Future<bool> _measure(String app, Map<String, _Times> times) async {
  final Process process = await Process.start(app, const <String>[]);
  final Timer limit = Timer(const Duration(minutes: 5), process.kill);
  unawaited(process.stderr.drain<void>());
  bool done = false;
  bool stalled = false;
  final List<(String, double, double)> measured = <(String, double, double)>[];
  await for (final String line
      in process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
    final int at = line.indexOf('@@BENCH@@ ');
    if (at < 0) continue;
    final Object? record = jsonDecode(line.substring(at + 10));
    if (record case {'type': 'done'}) {
      done = true;
      break;
    }
    if (record case {'stalled': true}) {
      stalled = true;
      break;
    }
    if (record case {
      'scenario': final String scenario,
      'build': {'p50': final num p50, 'p95': final num p95},
    }) {
      measured.add((scenario, p50.toDouble(), p95.toDouble()));
    }
  }
  limit.cancel();
  process.kill();
  await process.exitCode;
  if (stalled) return false;
  if (!done) throw StateError('The bench app stopped before it was done');
  for (final (String scenario, double p50, double p95) in measured) {
    final _Times t = times[scenario] ??= <String, List<double>>{};
    (t['p50'] ??= <double>[]).add(p50);
    (t['p95'] ??= <double>[]).add(p95);
  }
  return true;
}

/// The first paint is one frame a run, too few to judge.
bool _isGated(String scenario) => scenario != 'first_paint';

/// Prints a table for the pull request. Returns the scenarios that are slower.
List<String> _report(
  String candidate,
  String base,
  Map<String, _Times> before,
  Map<String, _Times> after,
) {
  if (before.isEmpty) throw StateError('$candidate measured nothing');
  final List<String> slower = <String>[];
  print('\n| $candidate, build ms | $base | this | Change | Runs of $base |');
  print('| --- | ---: | ---: | ---: | ---: |');
  for (final MapEntry<String, _Times> s in before.entries) {
    for (final MapEntry<String, List<double>> m in s.value.entries) {
      final List<double> old = m.value..sort();
      final List<double>? now = after[s.key]?[m.key]?..sort();
      if (now == null) {
        print('| ${s.key} ${m.key} | ${_ms(_median(old))} | none | | |');
        continue;
      }
      final double a = _median(old);
      final double b = _median(now);
      final bool isSlower =
          _isGated(s.key) &&
          m.key == 'p50' &&
          b > a * _limit &&
          b - a > _floor &&
          now.first > old.first * _limit;
      if (isSlower) slower.add('$candidate ${s.key}');
      print(
        '| ${s.key} ${m.key} | ${_ms(a)} | ${_ms(b)} '
        '| ${_change(a, b)}${isSlower ? ' **slower**' : ''} '
        '| ${_ms(old.first)} to ${_ms(old.last)} |',
      );
    }
  }
  print('');
  return slower;
}

String _ms(double value) => value.toStringAsFixed(2);

String _change(double a, double b) {
  if (a == 0) return '–';
  final int percent = (100 * (b / a - 1)).round();
  return '${percent > 0 ? '+' : ''}$percent%';
}

double _median(List<double> sorted) {
  final int half = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[half]
      : (sorted[half - 1] + sorted[half]) / 2;
}
