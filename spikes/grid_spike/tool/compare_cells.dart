// Prints a Markdown comparison of candidate B's cell modes, from
// results/<prefix>-<mode>-b.jsonl (written by `CELLS=<mode> tool/run_bench.sh`).
//
//   dart run tool/compare_cells.dart [prefix]     (default prefix: mac-cells)
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

const List<String> _modes = <String>[
  'text',
  'textNoBoundary',
  'leaf',
  'leafBoundary',
  'canvas',
];

Map<String, Map<String, dynamic>> _load(File file) {
  final Map<String, Map<String, dynamic>> byScenario =
      <String, Map<String, dynamic>>{};
  for (final String line in file.readAsLinesSync()) {
    if (line.trim().isEmpty) continue;
    final Map<String, dynamic> r = jsonDecode(line) as Map<String, dynamic>;
    byScenario[(r['scenario'] ?? r['type']) as String] = r;
  }
  return byScenario;
}

String _ms(Object? v) => v == null ? '–' : (v as num).toStringAsFixed(1);

/// Wall time of a one-shot scenario, or the worst of a repeated one.
String _wall(Map<String, dynamic>? r) {
  final Object? wall = r?['wallMs'];
  if (wall is List) {
    return _ms(wall.cast<num>().reduce((num a, num b) => a > b ? a : b));
  }
  return _ms(wall);
}

String _p95(Map<String, dynamic>? r) =>
    _ms((r?['frame'] as Map<String, dynamic>?)?['p95']);

void main(List<String> args) {
  final String prefix = args.isEmpty ? 'mac-cells' : args.first;
  final Map<String, Map<String, Map<String, dynamic>>> runs =
      <String, Map<String, Map<String, dynamic>>>{
        for (final String m in _modes)
          if (File('results/$prefix-$m-b.jsonl').existsSync())
            m: _load(File('results/$prefix-$m-b.jsonl')),
      };
  if (runs.isEmpty) {
    stderr.writeln('No results/$prefix-<mode>-b.jsonl files.');
    exitCode = 1;
    return;
  }
  final List<String> modes = runs.keys.toList();
  final Map<String, Map<String, dynamic>> first = runs[modes.first]!;
  final String header = modes.join(' | ');
  final String rule = List<String>.filled(modes.length, '---').join(' | ');

  print('Wall ms (worst run for repeated scenarios):\n');
  print('| Scenario | $header |\n| --- | $rule |');
  for (final String s in first.keys) {
    if (first[s]!['frames'] == null) continue;
    print(
      '| $s | ${modes.map((String m) => _wall(runs[m]![s])).join(' | ')} |',
    );
  }

  print('\nFrame p95 ms:\n');
  print('| Scenario | $header |\n| --- | $rule |');
  for (final String s in first.keys) {
    if (first[s]!['frames'] == null) continue;
    print('| $s | ${modes.map((String m) => _p95(runs[m]![s])).join(' | ')} |');
  }

  print('\nMemory, RSS MB added over "with data":\n');
  print('| Point | $header |\n| --- | $rule |');
  for (final String point in <String>[
    'first_frame_fixed',
    'memory_fixed',
    'first_frame_content',
    'memory_content',
  ]) {
    final String cells = modes
        .map((String m) {
          final num? base = runs[m]!['meta']?['rssWithDataMB'] as num?;
          final num? rss = runs[m]![point]?['rssMB'] as num?;
          return base == null || rss == null ? '–' : _ms(rss - base);
        })
        .join(' | ');
    print('| $point | $cells |');
  }
  print(
    '| peak (maxRss) | ${modes.map((String m) => _ms(runs[m]!['memory_content']?['maxRssMB'])).join(' | ')} |',
  );
}
