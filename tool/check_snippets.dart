// Fails if a Dart snippet in the documentation doesn't compile.
//
// Snippets are parts of a program: a widget, a few statements, a class. Each
// is wrapped in every way below, all of it is analyzed at once, and a snippet
// passes if one of its wrappings has no errors. The names it takes from the
// reader's app, such as `orders`, come from tool/snippet_context/.
//
// Run from the root: dart run tool/check_snippets.dart
import 'dart:convert';
import 'dart:io';

const Map<String, (String before, String after)>
_wrappings = <String, (String, String)>{
  'declarations': ('', ''),
  'statements': ('Future<void> snippet(BuildContext context) async {', '}'),
  // A part of a renderer's paint method.
  'painting': (
    'void snippet(Canvas canvas, LvSeriesPaintContext context) {',
    '}',
  ),
  // A page can show some of a widget's arguments alone.
  'arguments': (
    'final Widget snippet = LvDataGrid<Order>(rows: orders, columns: columns,',
    ');',
  ),
};

/// The end of an expression at the top of a snippet, such as a widget: the
/// documentation leaves out its semicolon.
final RegExp _openEnd = RegExp(r'^(?:\S.*)?\)$', multiLine: true);

final RegExp _fence = RegExp(
  r'^( *)```dart[^\n]*\n(.*?)^ *```',
  multiLine: true,
  dotAll: true,
);

typedef _Snippet = ({String page, int line, List<String> code});

Future<void> main() async {
  final List<_Snippet> snippets = <_Snippet>[
    for (final File page in _pages()) ..._snippetsOf(page),
  ];
  // In the workspace, so that its package config applies.
  final Directory out = Directory('build/snippets');
  if (out.existsSync()) out.deleteSync(recursive: true);
  out.createSync(recursive: true);
  try {
    File('${out.path}/analysis_options.yaml').writeAsStringSync('');
    for (final FileSystemEntity f in Directory(
      'tool/snippet_context',
    ).listSync()) {
      if (f is File) f.copySync('${out.path}/${f.uri.pathSegments.last}');
    }
    // The first line of the snippet in each file written.
    final Map<String, int> starts = <String, int>{};
    for (int i = 0; i < snippets.length; i++) {
      _wrappings.forEach((String kind, (String, String) wrapping) {
        final (String text, int start) = _wrap(snippets[i], wrapping);
        final String name = 's${i}_$kind.dart';
        File('${out.path}/$name').writeAsStringSync(text);
        starts[name] = start;
      });
    }

    final Map<String, List<(int, String)>> errors = await _analyze(out);
    int failed = 0;
    for (int i = 0; i < snippets.length; i++) {
      final List<String> names = <String>[
        for (final String kind in _wrappings.keys) 's${i}_$kind.dart',
      ];
      if (names.any((String n) => !errors.containsKey(n))) continue;
      failed++;
      // The wrapping that comes closest says best what is wrong.
      names.sort((String a, String b) => _cost(errors[a]!) - _cost(errors[b]!));
      for (final (int line, String message) in errors[names.first]!) {
        final int at = snippets[i].line + line - starts[names.first]!;
        stdout.writeln('${snippets[i].page}:$at: $message');
      }
    }
    for (final String name in errors.keys) {
      if (!starts.containsKey(name)) {
        failed++;
        stdout.writeln('tool/snippet_context/$name: ${errors[name]!.first.$2}');
      }
    }
    stdout.writeln('Doc snippets: ${snippets.length}, $failed failing');
    if (failed > 0 || snippets.isEmpty) exitCode = 1;
  } finally {
    out.deleteSync(recursive: true);
  }
}

/// The site's pages and the READMEs.
List<File> _pages() => <File>[
  File('README.md'),
  for (final FileSystemEntity p in Directory('packages').listSync())
    if (File('${p.path}/README.md').existsSync()) File('${p.path}/README.md'),
  for (final FileSystemEntity f in Directory(
    'website/docs',
  ).listSync(recursive: true))
    if (f is File && f.path.endsWith('.md')) f,
]..sort((File a, File b) => a.path.compareTo(b.path));

Iterable<_Snippet> _snippetsOf(File page) sync* {
  final String text = page.readAsStringSync().replaceAll('\r\n', '\n');
  for (final RegExpMatch m in _fence.allMatches(text)) {
    yield (
      page: page.path.replaceAll(r'\', '/'),
      line: '\n'.allMatches(text.substring(0, m.start)).length + 2,
      code: m.group(2)!.trimRight().split('\n'),
    );
  }
}

/// The library that wraps [snippet], and the line its code starts on.
(String, int) _wrap(_Snippet snippet, (String, String) wrapping) {
  final (String before, String after) = wrapping;
  // Imports go to the top. An empty line keeps their place, so that the
  // lines of errors are right.
  bool isImport(String line) => line.startsWith('import ');
  final List<String> imports = snippet.code.where(isImport).toList();
  final List<String> code = <String>[
    for (final String line in snippet.code) isImport(line) ? '' : line,
  ];
  // Classes can't be in a function, so it starts after the last one.
  final int lastClass = code.lastIndexWhere(
    (String line) => line.contains(RegExp('^(abstract |final )?class ')),
  );
  final int classes = before.endsWith('{') && lastClass >= 0
      ? code.indexOf('}', lastClass)
      : -1;
  final String text = <String>[
    ...code.take(classes + 1),
    before,
    code
        .skip(classes + 1)
        .join('\n')
        .replaceAllMapped(_openEnd, (Match m) => '${m[0]};'),
    after,
  ].join('\n');
  final String area = snippet.page.contains('grid') ? 'grid' : 'charts';
  final String head = <String>[
    ...imports,
    "import 'dart:math' as math;",
    "import 'dart:typed_data';",
    "import 'package:flutter/widgets.dart';",
    // Pages show these apps without their imports.
    if (text.contains('MaterialApp('))
      "import 'package:material_ui/material_ui.dart';",
    if (text.contains('CupertinoApp('))
      "import 'package:cupertino_ui/cupertino_ui.dart';",
    for (final String p in _packages)
      "import 'package:lumaviz_$p/lumaviz_$p.dart';",
    "import 'app.dart';",
    "import '$area.dart';",
    '',
  ].join('\n');
  final int start = '\n'.allMatches(head).length + (classes < 0 ? 2 : 1);
  return ('$head$text\n', start);
}

const List<String> _packages = <String>[
  'core',
  'charts',
  'gauges',
  'grid',
  'material',
  'cupertino',
];

/// The errors in each file of [directory], as lines and messages.
Future<Map<String, List<(int, String)>>> _analyze(Directory directory) async {
  final ProcessResult result = await Process.run(
    Platform.resolvedExecutable,
    <String>['analyze', '--format=json', directory.path],
    stdoutEncoding: utf8,
    stderrEncoding: utf8,
  );
  final String json = (result.stdout as String)
      .split('\n')
      .firstWhere(
        (String line) => line.startsWith('{'),
        orElse: () => throw StateError(
          'dart analyze gave no result:\n${result.stdout}${result.stderr}',
        ),
      );
  final Map<String, List<(int, String)>> errors =
      <String, List<(int, String)>>{};
  for (final Object? d
      in (jsonDecode(json) as Map<String, Object?>)['diagnostics']! as List) {
    if (d case {
      'severity': 'ERROR',
      'problemMessage': final String message,
      'location': {
        'file': final String file,
        'range': {'start': {'line': final int line}},
      },
    }) {
      final String name = file.split(RegExp(r'[/\\]')).last;
      (errors[name] ??= <(int, String)>[]).add((line, message));
    }
  }
  return errors;
}

final RegExp _syntax = RegExp('^Expected|curly braces|keyword|function body');

/// Ranks wrappings: errors in syntax say that it is the wrong one.
int _cost(List<(int, String)> errors) => errors.fold(
  0,
  (int sum, (int, String) e) => sum + (_syntax.hasMatch(e.$2) ? 20 : 1),
);
