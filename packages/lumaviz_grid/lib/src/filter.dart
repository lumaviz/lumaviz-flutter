part of 'data_grid.dart';

/// A condition on the values of one column of an [LvDataGrid], for
/// [LvGridController.filterBy].
///
/// A row is shown when it meets the condition of every filtered column and
/// contains every word of [LvGridController.search]. The grid keeps the
/// rows that pass as an `Int32List` of row indices, and sorts only those;
/// the app's data is never copied or changed.
///
/// The built-in conditions are plain data. Values are read on the UI
/// isolate a slice at a time between frames, as for a sort; text is matched
/// there up to 5,000 rows and in a background isolate above that.
/// [LvGridFilter.where] runs your own test on the UI isolate.
@immutable
sealed class LvGridFilter {
  const LvGridFilter._();

  /// Rows whose cell text matches [text], ignoring case: by default, the
  /// text contains it. The cell text is what the column shows, through its
  /// [LvGridColumn.formatter]. Blank cells never match, and an empty [text]
  /// matches every row.
  const factory LvGridFilter.text(String text, {LvGridTextMatch match}) =
      _TextFilter;

  /// Rows whose value lies from [min] to [max], both included. Leave either
  /// out for no bound. Pass numbers for a number column and `DateTime`s for
  /// a date column; blank values and values of other kinds don't match.
  const factory LvGridFilter.range({Object? min, Object? max}) = _RangeFilter;

  /// Rows whose value is one of [values], compared with `==`. Put `null` in
  /// it to keep the rows with no value too.
  const factory LvGridFilter.values(Set<Object?> values) = _ValuesFilter;

  /// Rows whose cell is blank: `null`, an empty string or NaN. With
  /// `blank: false`, the rows whose cell is not.
  const factory LvGridFilter.blank({bool blank}) = _BlankFilter;

  /// Rows for which [test] returns true. It is called with the cell's
  /// value, once per row each time the grid filters, on the UI isolate a
  /// slice at a time between frames.
  const factory LvGridFilter.where(bool Function(Object? value) test) =
      _WhereFilter;
}

/// How [LvGridFilter.text] compares a cell's text with its text. Both are
/// compared without case.
enum LvGridTextMatch {
  /// The cell's text contains the filter's text.
  contains,

  /// The cell's text is the filter's text.
  equals,

  /// The cell's text starts with the filter's text.
  startsWith,

  /// The cell's text ends with the filter's text.
  endsWith,
}

final class _TextFilter extends LvGridFilter {
  const _TextFilter(this.text, {this.match = LvGridTextMatch.contains})
    : super._();

  final String text;
  final LvGridTextMatch match;

  @override
  bool operator ==(Object other) =>
      other is _TextFilter && other.text == text && other.match == match;

  @override
  int get hashCode => Object.hash(text, match);

  @override
  String toString() => "LvGridFilter.text('$text', match: ${match.name})";
}

final class _RangeFilter extends LvGridFilter {
  const _RangeFilter({this.min, this.max}) : super._();

  final Object? min;
  final Object? max;

  @override
  bool operator ==(Object other) =>
      other is _RangeFilter && other.min == min && other.max == max;

  @override
  int get hashCode => Object.hash(min, max);

  @override
  String toString() => 'LvGridFilter.range(min: $min, max: $max)';
}

final class _ValuesFilter extends LvGridFilter {
  const _ValuesFilter(this.values) : super._();

  final Set<Object?> values;

  @override
  bool operator ==(Object other) =>
      other is _ValuesFilter && setEquals(other.values, values);

  @override
  int get hashCode => Object.hashAllUnordered(values);

  @override
  String toString() => 'LvGridFilter.values($values)';
}

final class _BlankFilter extends LvGridFilter {
  const _BlankFilter({this.blank = true}) : super._();

  final bool blank;

  @override
  bool operator ==(Object other) =>
      other is _BlankFilter && other.blank == blank;

  @override
  int get hashCode => blank.hashCode;

  @override
  String toString() => 'LvGridFilter.blank(blank: $blank)';
}

final class _WhereFilter extends LvGridFilter {
  const _WhereFilter(this.test) : super._();

  final bool Function(Object? value) test;

  @override
  bool operator ==(Object other) =>
      other is _WhereFilter && identical(other.test, test);

  @override
  int get hashCode => identityHashCode(test);

  @override
  String toString() => 'LvGridFilter.where(...)';
}

bool _isBlank(Object? value) =>
    value == null ||
    (value is String && value.isEmpty) ||
    (value is double && value.isNaN);

/// The words of a search, in lower case.
List<String> _searchTerms(String search) => <String>[
  for (final String word in search.toLowerCase().split(RegExp(r'\s+')))
    if (word.isNotEmpty) word,
];

/// How the grid reads one filtered column.
final class _FilterSpec {
  _FilterSpec(this.filter, this.valueAt, this.textOf);

  final LvGridFilter filter;
  final Object? Function(int row) valueAt;
  final String? Function(Object? value) textOf;

  /// A text filter with something to match, which goes to [_matchText].
  bool get matchesText => switch (filter) {
    _TextFilter(:final String text) => text.isNotEmpty,
    _ => false,
  };

  /// Whether the condition filters anything at all.
  bool get filters => filter is! _TextFilter || matchesText;

  /// The test for every condition but text, run as values are read.
  bool Function(Object? value) get test => switch (filter) {
    _RangeFilter(:final Object? min, :final Object? max) => _rangeTest(
      min,
      max,
    ),
    _ValuesFilter(:final Set<Object?> values) => values.contains,
    _BlankFilter(:final bool blank) => (Object? v) => _isBlank(v) == blank,
    _WhereFilter(:final bool Function(Object? value) test) => test,
    _TextFilter() => (Object? v) => true,
  };

  static bool Function(Object? value) _rangeTest(Object? min, Object? max) {
    final double lo = min == null ? double.negativeInfinity : _numericKey(min);
    final double hi = max == null ? double.infinity : _numericKey(max);
    return (Object? v) {
      if (v is! num && v is! DateTime) return false;
      final double key = _numericKey(v!);
      return key >= lo && key <= hi; // NaN fails both
    };
  }
}

/// How the grid reads one column that [LvGridController.search] looks in.
final class _SearchSpec {
  _SearchSpec(this.valueAt, this.textOf);

  final Object? Function(int row) valueAt;
  final String? Function(Object? value) textOf;
}

/// One text condition for [_matchText]: the cell texts by data row (`null`
/// where the cell is blank or the row is already out), and the pattern in
/// lower case.
final class _TextTest {
  _TextTest(this.texts, this.pattern, this.match);

  final List<String?> texts;
  final String pattern;
  final LvGridTextMatch match;
}

/// What [_matchText] needs; sent as is to a background isolate.
final class _TextJob {
  _TextJob(this.keep, this.tests, this.searchTexts, this.terms);

  /// 1 for each data row still in.
  final Uint8List keep;
  final List<_TextTest> tests;

  /// The texts of each searched column, by data row.
  final List<List<String?>> searchTexts;

  /// The search's words, in lower case; empty for no search.
  final List<String> terms;
}

bool _textMatches(String text, String pattern, LvGridTextMatch match) =>
    switch (match) {
      LvGridTextMatch.contains => text.contains(pattern),
      LvGridTextMatch.equals => text == pattern,
      LvGridTextMatch.startsWith => text.startsWith(pattern),
      LvGridTextMatch.endsWith => text.endsWith(pattern),
    };

/// Takes out the rows whose text fails a condition or misses a word of the
/// search, and returns the data rows left, in order.
Int32List _matchText(_TextJob job) {
  final Uint8List keep = job.keep;
  final int rowCount = keep.length;
  for (final _TextTest test in job.tests) {
    for (int row = 0; row < rowCount; row++) {
      if (keep[row] == 0) continue;
      final String? text = test.texts[row];
      if (text == null ||
          !_textMatches(text.toLowerCase(), test.pattern, test.match)) {
        keep[row] = 0;
      }
    }
  }
  final List<String> terms = job.terms;
  if (terms.isNotEmpty) {
    final List<List<String?>> columns = job.searchTexts;
    final List<String?> lower = List<String?>.filled(columns.length, null);
    for (int row = 0; row < rowCount; row++) {
      if (keep[row] == 0) continue;
      lower.fillRange(0, lower.length, null);
      for (final String term in terms) {
        bool found = false;
        for (int c = 0; c < columns.length && !found; c++) {
          final String? text = lower[c] ??= columns[c][row]?.toLowerCase();
          found = text != null && text.contains(term);
        }
        if (!found) {
          keep[row] = 0;
          break;
        }
      }
    }
  }
  return _keptRows(keep);
}

Int32List _keptRows(Uint8List keep) {
  int count = 0;
  for (int row = 0; row < keep.length; row++) {
    count += keep[row];
  }
  final Int32List kept = Int32List(count);
  int n = 0;
  for (int row = 0; row < keep.length; row++) {
    if (keep[row] != 0) kept[n++] = row;
  }
  return kept;
}

/// The data rows that meet every filter and contain every search term, in
/// data order. Returns `null` once [cancelled] says newer work has started.
///
/// Values are read once each, on the UI isolate, a slice at a time between
/// frames ([_Slices]). Conditions other than text are tested as they are
/// read, and a row that fails one is not read further. Text is matched on
/// the UI isolate up to [_textOnUiLimit] rows and in a background isolate
/// above that.
Future<Int32List?> _filterRows({
  required int rowCount,
  required List<_FilterSpec> filters,
  required List<_SearchSpec> search,
  required List<String> terms,
  required bool Function() cancelled,
  required _Slices slices,
}) async {
  final List<_FilterSpec> direct = <_FilterSpec>[
    for (final _FilterSpec f in filters)
      if (f.filter is! _TextFilter) f,
  ];
  final List<bool Function(Object? value)> tests = <bool Function(Object?)>[
    for (final _FilterSpec f in direct) f.test,
  ];
  final List<_FilterSpec> text = <_FilterSpec>[
    for (final _FilterSpec f in filters)
      if (f.matchesText) f,
  ];
  final List<List<String?>> texts = <List<String?>>[
    for (int i = 0; i < text.length; i++) List<String?>.filled(rowCount, null),
  ];
  final List<_SearchSpec> searched = terms.isEmpty ? <_SearchSpec>[] : search;
  final List<List<String?>> searchTexts = <List<String?>>[
    for (int i = 0; i < searched.length; i++)
      List<String?>.filled(rowCount, null),
  ];
  final Uint8List keep = Uint8List(rowCount)..fillRange(0, rowCount, 1);

  for (int start = 0; start < rowCount; start += _sliceRows) {
    if (slices.due) {
      await slices.next();
      if (cancelled()) return null;
    }
    final int end = math.min(rowCount, start + _sliceRows);
    rows:
    for (int row = start; row < end; row++) {
      for (int i = 0; i < direct.length; i++) {
        if (!tests[i](direct[i].valueAt(row))) {
          keep[row] = 0;
          continue rows;
        }
      }
      for (int i = 0; i < text.length; i++) {
        texts[i][row] = text[i].textOf(text[i].valueAt(row));
      }
      for (int i = 0; i < searched.length; i++) {
        searchTexts[i][row] = searched[i].textOf(searched[i].valueAt(row));
      }
    }
  }
  if (text.isEmpty && terms.isEmpty) return _keptRows(keep);

  final _TextJob job = _TextJob(
    keep,
    <_TextTest>[
      for (int i = 0; i < text.length; i++)
        _TextTest(
          texts[i],
          (text[i].filter as _TextFilter).text.toLowerCase(),
          (text[i].filter as _TextFilter).match,
        ),
    ],
    searchTexts,
    terms,
  );
  final Int32List kept;
  if (rowCount <= _textOnUiLimit) {
    kept = _matchText(job);
  } else {
    kept = await compute(_matchText, job);
    slices.restart();
  }
  return cancelled() ? null : kept;
}
