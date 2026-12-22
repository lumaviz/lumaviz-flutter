// Prints a Markdown comparison of results/<label>-a.jsonl and -b.jsonl for
// every label found in results/.
//
//   dart run tool/compare.dart
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

Map<String, Map<String, dynamic>> _load(File file) {
  final Map<String, Map<String, dynamic>> byScenario =
      <String, Map<String, dynamic>>{};
  for (final String line in file.readAsLinesSync()) {
    if (line.trim().isEmpty) continue;
    final Map<String, dynamic> result =
        jsonDecode(line) as Map<String, dynamic>;
    final String key = (result['scenario'] ?? result['type']) as String;
    byScenario[key] = result;
  }
  return byScenario;
}

String _ms(Object? v) => v == null ? '–' : (v as num).toStringAsFixed(1);

String _stat(Map<String, dynamic>? result, String series, String stat) {
  final Map<String, dynamic>? stats = result?[series] as Map<String, dynamic>?;
  return _ms(stats?[stat]);
}

String _wall(Map<String, dynamic>? result) {
  final Object? wall = result?['wallMs'];
  if (wall == null) return '–';
  if (wall is List) {
    final List<num> values = wall.cast<num>();
    final num worst = values.reduce((num a, num b) => a > b ? a : b);
    return 'max ${_ms(worst)}';
  }
  return _ms(wall);
}

void main() {
  final Directory dir = Directory('results');
  final Set<String> labels = <String>{
    for (final FileSystemEntity f in dir.listSync())
      if (f.path.endsWith('-a.jsonl') || f.path.endsWith('-b.jsonl'))
        f.uri.pathSegments.last.replaceFirst(RegExp(r'-[ab]\.jsonl$'), ''),
  };
  for (final String label in labels.toList()..sort()) {
    final File fileA = File('results/$label-a.jsonl');
    final File fileB = File('results/$label-b.jsonl');
    if (!fileA.existsSync() || !fileB.existsSync()) continue;
    final Map<String, Map<String, dynamic>> a = _load(fileA);
    final Map<String, Map<String, dynamic>> b = _load(fileB);
    final Map<String, dynamic>? meta = a['meta'];
    print(
      '## $label (${meta?['os']} ${meta?['osVersion']}, viewport ${meta?['viewport']})\n',
    );
    print(
      '| Scenario | Frames A / B | p95 frame ms A / B | p99 frame ms A / B | max build ms A / B | wall ms A / B | >8.3 ms frames A / B |',
    );
    print('| --- | --- | --- | --- | --- | --- | --- |');
    final List<String> scenarios = <String>[
      for (final String key in a.keys)
        if (a[key]!['frames'] != null) key,
    ];
    for (final String s in scenarios) {
      final Map<String, dynamic>? ra = a[s];
      final Map<String, dynamic>? rb = b[s];
      print(
        '| $s | ${ra?['frames']} / ${rb?['frames']} '
        '| ${_stat(ra, 'frame', 'p95')} / ${_stat(rb, 'frame', 'p95')} '
        '| ${_stat(ra, 'frame', 'p99')} / ${_stat(rb, 'frame', 'p99')} '
        '| ${_stat(ra, 'build', 'max')} / ${_stat(rb, 'build', 'max')} '
        '| ${_wall(ra)} / ${_wall(rb)} '
        '| ${ra?['over8ms']} / ${rb?['over8ms']} |',
      );
    }
    print('');
    print('| Memory (RSS MB) | A | B |');
    print('| --- | --- | --- |');
    print(
      '| With data, before grid | ${meta?['rssWithDataMB']} | ${b['meta']?['rssWithDataMB']} |',
    );
    for (final String m in <String>[
      'first_frame_fixed',
      'memory_fixed',
      'first_frame_content',
      'memory_content',
    ]) {
      print('| $m | ${a[m]?['rssMB']} | ${b[m]?['rssMB']} |');
    }
    print(
      '| Peak (maxRss) | ${a['memory_content']?['maxRssMB']} | ${b['memory_content']?['maxRssMB']} |',
    );
    print('');
  }
}
