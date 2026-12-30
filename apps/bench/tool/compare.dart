// Prints a Markdown comparison of results/<label>-<candidate>.jsonl.
//
//   dart run tool/compare.dart <label>      e.g. mac-1m
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

const List<String> _candidates = <String>[
  'lumaviz',
  'lumaviz_bar',
  'lumaviz_area',
  'lumaviz_time',
  'lumaviz_scatter',
  'lumaviz_zoom',
  'lumaviz_stream',
  'lumaviz_sparkline',
  'lumaviz_sparklines',
  'lumaviz_grid',
  'lumaviz_grid_content',
  'columns',
  'mapped',
  'naive',
  'fl_chart',
];

const List<String> _scenarios = <String>[
  'pan',
  'zoom',
  'full_redraw',
  'stream',
  'scroll',
  'fling',
  'scroll_x',
  'resize',
  'scroll_frozen',
  'scroll_x_groups',
  'scroll_editable',
  'page_turn',
  'scroll_rtl',
  'refresh',
  'hover',
];

const List<String> _sorts = <String>[
  'sort_number_100k',
  'sort_text_100k',
  'sort_number',
  'sort_text',
  'filter_number_100k',
  'filter_text_100k',
  'search_100k',
  'filter_number',
  'filter_text',
  'search',
  'group_kinds_100k',
  'group_text_100k',
  'group_kinds',
  'group_text',
  'csv_100k',
  'csv',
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

String _stat(Map<String, dynamic>? r, String series, String stat) =>
    _ms((r?[series] as Map<String, dynamic>?)?[stat]);

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('usage: dart run tool/compare.dart <label>');
    exitCode = 64;
    return;
  }
  final String label = args.first;
  final Map<String, Map<String, Map<String, dynamic>>> runs =
      <String, Map<String, Map<String, dynamic>>>{
        for (final String c in _candidates)
          if (File('results/$label-$c.jsonl').existsSync())
            c: _load(File('results/$label-$c.jsonl')),
      };
  if (runs.isEmpty) {
    stderr.writeln('No results/$label-<candidate>.jsonl files.');
    exitCode = 1;
    return;
  }
  final List<String> names = runs.keys.toList();
  final Map<String, dynamic>? meta = runs[names.first]!['meta'];
  print(
    '## $label: ${meta?['points']} points, viewport ${meta?['viewport']} '
    '@${meta?['devicePixelRatio']}x, ${meta?['os']} ${meta?['osVersion']}\n',
  );
  final String header = names.join(' | ');
  final String rule = List<String>.filled(names.length, '---').join(' | ');

  print('Frame time p95, ms (the larger of UI and raster thread):\n');
  print('| Scenario | $header |\n| --- | $rule |');
  for (final String s in _scenarios) {
    final String cells = names
        .map((String c) {
          final Map<String, dynamic>? r = runs[c]![s];
          if (r == null) return '–';
          String note = '';
          if (r['stalled'] == true) {
            note = ' (stalled)';
          } else if (r['capped'] == true) {
            note =
                ' (${r['steps']} of ${r['planned'] ?? 120} frames in '
                '${meta?['capSeconds']} s)';
          }
          return '${_stat(r, 'frame', 'p95')}$note';
        })
        .join(' | ');
    print('| $s | $cells |');
  }

  print('\nUI thread / raster thread p95, ms:\n');
  print('| Scenario | $header |\n| --- | $rule |');
  for (final String s in _scenarios) {
    final String cells = names
        .map(
          (String c) =>
              '${_stat(runs[c]![s], 'build', 'p95')} / '
              '${_stat(runs[c]![s], 'raster', 'p95')}',
        )
        .join(' | ');
    print('| $s | $cells |');
  }

  if (names.any((String c) => _sorts.any((String s) => runs[c]![s] != null))) {
    print(
      '\nSort, filter and group, from the call to the frame that shows it: wall ms / '
      'longest '
      'gap between frames ms (vsync period in brackets):\n',
    );
    print('| Scenario | $header |\n| --- | $rule |');
    for (final String s in _sorts) {
      final String cells = names
          .map((String c) {
            final Map<String, dynamic>? r = runs[c]![s];
            if (r == null) return '–';
            final String note = r['reliable'] == false ? ' (unreliable)' : '';
            return '${_ms(r['wallMs'])} / ${_ms(r['maxGapMs'])} '
                '[${_ms(r['vsyncMs'])}], ${r['rows']} rows$note';
          })
          .join(' | ');
      print('| $s | $cells |');
    }
  }

  print('\nFirst paint and memory:\n');
  print('| | $header |\n| --- | $rule |');
  String row(String Function(Map<String, Map<String, dynamic>> r) cell) =>
      names.map((String c) => cell(runs[c]!)).join(' | ');
  print(
    '| First paint, vsync to raster end (ms) | '
    '${row((r) => _stat(r['first_paint'], 'total', 'max'))} |',
  );
  print(
    '| Converting the series for the chart (ms) | '
    '${row((r) => _ms(r['meta']?['prepareMs']))} |',
  );
  num? added(Map<String, Map<String, dynamic>> r, String key) {
    final num? base = r['meta']?['rssSeriesMB'] as num?;
    final Object? at;
    if (key == 'prepared') {
      at = r['meta']?['rssPreparedMB'];
    } else {
      at = r['memory']?['rssMB'];
    }
    if (at is! num) return null;
    return base == null ? null : at - base;
  }

  print(
    '| RSS added by converting (MB) | '
    '${row((r) => _ms(added(r, 'prepared')))} |',
  );
  print(
    '| RSS added by the end (MB) | '
    '${row((r) => _ms(added(r, 'memory')))} |',
  );
  print('| Peak RSS (MB) | ${row((r) => _ms(r['memory']?['maxRssMB']))} |');
}
