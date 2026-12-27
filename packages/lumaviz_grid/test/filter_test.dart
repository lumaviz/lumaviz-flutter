import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

class _Item {
  _Item(this.id, this.total, {this.name, this.when});

  final String id;
  final double? total;
  final String? name;
  final DateTime? when;
}

Widget _host(Widget grid) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 600, height: 400, child: grid),
  ),
);

List<LvGridColumn<_Item, Object?>> _columns({bool searchTotals = false}) =>
    <LvGridColumn<_Item, Object?>>[
      LvGridColumn<_Item, String>(
        id: 'id',
        label: 'Id',
        width: 80,
        value: (_Item i) => i.id,
      ),
      LvGridColumn<_Item, double?>(
        id: 'total',
        label: 'Total',
        width: 100,
        value: (_Item i) => i.total,
        formatter: const LvNumberFormatter(decimals: 2),
        searchable: searchTotals ? true : null,
      ),
      LvGridColumn<_Item, String?>(
        id: 'name',
        label: 'Name',
        value: (_Item i) => i.name,
      ),
      LvGridColumn<_Item, DateTime?>(
        id: 'when',
        label: 'When',
        value: (_Item i) => i.when,
      ),
    ];

List<_Item> _items() => <_Item>[
  _Item('a', 3.5, name: 'Banana bread', when: DateTime.utc(2026, 3)),
  _Item('b', 1, name: 'apple pie', when: DateTime.utc(2026, 1)),
  _Item('c', null, name: 'Cherry tart'),
  _Item('d', 2, name: '', when: DateTime.utc(2026, 2)),
  _Item('e', 10, name: 'banana split', when: DateTime.utc(2026, 5)),
];

const List<String> _ids = <String>['a', 'b', 'c', 'd', 'e', 'n', 'm'];

/// The ids on screen, top to bottom.
List<String> _shown(WidgetTester tester, [Iterable<String> ids = _ids]) {
  final List<(double, String)> found = <(double, String)>[
    for (final String id in ids)
      if (find.text(id).evaluate().isNotEmpty)
        (tester.getTopLeft(find.text(id)).dy, id),
  ]..sort(((double, String) a, (double, String) b) => a.$1.compareTo(b.$1));
  return <String>[for (final (double, String) f in found) f.$2];
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

void main() {
  late List<_Item> items;
  late LvGridController controller;

  setUp(() {
    items = _items();
    controller = LvGridController();
  });
  tearDown(() => controller.dispose());

  Future<void> pumpGrid(
    WidgetTester tester, {
    bool searchTotals = false,
    LvGridSelectionBehavior? selection,
  }) => tester.pumpWidget(
    _host(
      LvDataGrid<_Item>(
        rows: items,
        columns: _columns(searchTotals: searchTotals),
        controller: controller,
        selection: selection,
      ),
    ),
  );

  Future<List<String>> filtered(
    WidgetTester tester,
    String column,
    LvGridFilter filter,
  ) async {
    controller.filterBy(column, filter);
    await _settle(tester);
    return _shown(tester);
  }

  group('LvGridController filters', () {
    test('set, replace and clear filters and the search', () {
      int calls = 0;
      controller.addListener(() => calls++);
      controller.filterBy('id', const LvGridFilter.text('a'));
      controller.filterBy('id', const LvGridFilter.text('a')); // the same
      expect(calls, 1);
      controller.filterBy('total', const LvGridFilter.range(min: 1));
      expect(controller.filters, <String, LvGridFilter>{
        'id': const LvGridFilter.text('a'),
        'total': const LvGridFilter.range(min: 1),
      });
      expect(
        () => controller.filters['x'] = const LvGridFilter.blank(),
        throwsUnsupportedError,
      );
      controller.clearFilter('id');
      controller.clearFilter('id'); // already gone
      expect(controller.filters.keys, <String>['total']);
      expect(calls, 3);

      controller.search = 'Ba  pie';
      controller.search = ' ba pie '; // the same words
      expect(calls, 4);
      expect(controller.search, ' ba pie ');
      controller.clearFilters();
      expect(controller.filters, isEmpty);
      expect(controller.search, ' ba pie ', reason: 'the search stays');
      expect(calls, 5);
    });

    test('filters compare by value', () {
      expect(
        const LvGridFilter.values(<Object?>{1, 2}),
        LvGridFilter.values(<Object?>{2, 1}),
      );
      expect(
        const LvGridFilter.text('a'),
        isNot(const LvGridFilter.text('a', match: LvGridTextMatch.equals)),
      );
      expect(
        const LvGridFilter.blank(),
        isNot(const LvGridFilter.blank(blank: false)),
      );
      bool test(Object? v) => true;
      expect(LvGridFilter.where(test), LvGridFilter.where(test));
    });
  });

  testWidgets('text matches the shown text without case', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    expect(
      await filtered(tester, 'name', const LvGridFilter.text('BANANA')),
      <String>['a', 'e'],
    );
    expect(
      await filtered(
        tester,
        'name',
        const LvGridFilter.text('banana', match: LvGridTextMatch.startsWith),
      ),
      <String>['a', 'e'],
    );
    expect(
      await filtered(
        tester,
        'name',
        const LvGridFilter.text('Tart', match: LvGridTextMatch.endsWith),
      ),
      <String>['c'],
    );
    expect(
      await filtered(
        tester,
        'name',
        const LvGridFilter.text('apple pie', match: LvGridTextMatch.equals),
      ),
      <String>['b'],
    );
    // The formatter's text: 10 shows as 10.00.
    controller.clearFilter('name');
    expect(
      await filtered(tester, 'total', const LvGridFilter.text('.00')),
      <String>['b', 'd', 'e'],
    );
    // An empty text keeps every row, as an empty search box would.
    controller.clearFilter('total');
    expect(
      await filtered(tester, 'name', const LvGridFilter.text('')),
      <String>['a', 'b', 'c', 'd', 'e'],
    );
  });

  testWidgets('ranges, sets of values, blanks and tests of your own', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    expect(
      await filtered(tester, 'total', const LvGridFilter.range(min: 2, max: 4)),
      <String>['a', 'd'],
    );
    expect(
      await filtered(tester, 'total', const LvGridFilter.range(max: 2)),
      <String>['b', 'd'],
    );
    controller.clearFilter('total');
    expect(
      await filtered(
        tester,
        'when',
        LvGridFilter.range(min: DateTime.utc(2026, 2)),
      ),
      <String>['a', 'd', 'e'],
    );
    controller.clearFilter('when');
    expect(
      await filtered(
        tester,
        'total',
        LvGridFilter.values(<Object?>{1.0, null}),
      ),
      <String>['b', 'c'],
    );
    expect(
      await filtered(tester, 'name', const LvGridFilter.blank()),
      <String>[],
    );
    controller.clearFilter('total');
    expect(await filtered(tester, 'name', const LvGridFilter.blank()), <String>[
      'd',
    ]);
    expect(
      await filtered(tester, 'name', const LvGridFilter.blank(blank: false)),
      <String>['a', 'b', 'c', 'e'],
    );
    expect(
      await filtered(
        tester,
        'name',
        LvGridFilter.where(
          (Object? v) => (v as String?)?.contains(' ') ?? false,
        ),
      ),
      <String>['a', 'b', 'c', 'e'],
    );
  });

  testWidgets('every filter and every word of the search must match', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    controller.search = 'an';
    await _settle(tester);
    expect(_shown(tester), <String>['a', 'e']);

    controller.search = 'banana spl';
    await _settle(tester);
    expect(_shown(tester), <String>['e']);

    // Words may be in different columns: 'c' is the id, 'tart' the name.
    controller.search = 'tart C';
    await _settle(tester);
    expect(_shown(tester), <String>['c']);

    // Number columns are not searched unless they ask to be.
    controller.search = '10.00';
    await _settle(tester);
    expect(_shown(tester), isEmpty);
    await pumpGrid(tester, searchTotals: true);
    await _settle(tester);
    expect(_shown(tester), <String>['e']);

    controller
      ..search = 'banana'
      ..filterBy('total', const LvGridFilter.range(max: 5));
    await _settle(tester);
    expect(_shown(tester), <String>['a']);

    controller
      ..search = '   '
      ..clearFilters();
    await _settle(tester);
    expect(_shown(tester), <String>['a', 'b', 'c', 'd', 'e']);
  });

  testWidgets('the rows that pass are sorted, and the sort keeps the filter', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    controller
      ..filterBy('total', const LvGridFilter.range(min: 1))
      ..sortBy('total', ascending: false);
    await _settle(tester);
    expect(_shown(tester), <String>['e', 'a', 'd', 'b']);

    controller.sortBy('name');
    await _settle(tester);
    expect(_shown(tester), <String>['d', 'b', 'a', 'e']);

    controller.clearFilters();
    await _settle(tester);
    expect(_shown(tester), <String>['d', 'b', 'a', 'e', 'c']);

    controller
      ..clearSort()
      ..filterBy('id', const LvGridFilter.text('c'));
    await _settle(tester);
    expect(_shown(tester), <String>['c']);
  });

  testWidgets('the header shows a funnel, and says it is filtered', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpGrid(tester);
    Finder marks() => find.byWidgetPredicate(
      (Widget w) => w.runtimeType.toString() == '_HeaderMark',
    );
    expect(marks(), findsNothing);
    controller
      ..filterBy('total', const LvGridFilter.range(min: 1))
      ..sortBy('total');
    await _settle(tester);
    expect(marks(), findsNWidgets(2));
    final SemanticsNode header = tester.getSemantics(find.text('Total'));
    expect(header.value, 'sorted ascending, filtered');
    controller.clearSort();
    await _settle(tester);
    expect(tester.getSemantics(find.text('Total')).value, 'filtered');
    semantics.dispose();
  });

  testWidgets('shownRowCount follows the filter', (WidgetTester tester) async {
    expect(controller.shownRowCount.value, isNull);
    await pumpGrid(tester);
    await tester.pump();
    expect(controller.shownRowCount.value, 5);
    controller.filterBy('total', const LvGridFilter.blank(blank: false));
    await _settle(tester);
    expect(controller.shownRowCount.value, 4);
    controller.filterBy('total', const LvGridFilter.range(min: 100));
    await _settle(tester);
    expect(controller.shownRowCount.value, 0);
    expect(find.text('Id'), findsOneWidget, reason: 'the header stays');
  });

  testWidgets('rows that come and go while filtered', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    controller.filterBy('total', const LvGridFilter.range(min: 2));
    await _settle(tester);
    expect(_shown(tester), <String>['a', 'd', 'e']);

    items.removeAt(1); // b, hidden
    controller.rowsRemoved(1, 1);
    await _settle(tester);
    expect(_shown(tester), <String>['a', 'd', 'e']);

    items.insertAll(0, <_Item>[_Item('n', 50), _Item('m', 0)]);
    controller.rowsInserted(0, 2);
    await _settle(tester);
    expect(_shown(tester), <String>['n', 'a', 'd', 'e']);

    items.removeRange(2, items.length); // all but n and m
    controller.reset();
    await _settle(tester);
    expect(_shown(tester), <String>['n']);
  });

  testWidgets('until a large grid has filtered again, shown rows stay', (
    WidgetTester tester,
  ) async {
    // Over 5,000 rows, text is matched in a background isolate, so the
    // frames before it answers show the old rows, brought up to date.
    final List<String> keys = <String>[
      for (int i = 0; i <= 6000; i++) 'k${i.toString().padLeft(5, '0')}',
    ];
    await tester.pumpWidget(
      _host(
        LvDataGrid<String>(
          rows: keys,
          controller: controller,
          columns: <LvGridColumn<String, Object?>>[
            LvGridColumn<String, String>(
              id: 'key',
              label: 'Key',
              value: (String k) => k,
            ),
          ],
        ),
      ),
    );
    controller.filterBy(
      'key',
      const LvGridFilter.text('k0500', match: LvGridTextMatch.startsWith),
    );
    for (int i = 0; i < 50 && find.text('k05000').evaluate().isEmpty; i++) {
      await _settle(tester);
    }
    final List<String> ten = <String>[for (int i = 5000; i < 5010; i++) 'k0$i'];
    expect(_shown(tester, ten), ten);

    // On the web, compute runs on the UI thread and the new rows arrive at
    // once, so there are no frames in between to check.

    // A hidden row removed: every shown row stays, the last one too.
    keys.removeAt(0);
    controller.rowsRemoved(0, 1);
    await tester.pump();
    expect(_shown(tester, ten), ten);

    // Inserted rows go to the end until the new rows arrive.
    keys.insertAll(0, <String>['k05000b', 'zzz']);
    controller.rowsInserted(0, 2);
    await tester.pump();
    await tester.pump();
    if (!kIsWeb) {
      expect(_shown(tester, ten), ten);
      expect(controller.shownRowCount.value, 12);
    }
    for (int i = 0; i < 50 && controller.shownRowCount.value != 11; i++) {
      await _settle(tester);
    }
    expect(controller.shownRowCount.value, 11);
    expect(_shown(tester, <String>['k05000b', 'k05000']), <String>[
      'k05000b',
      'k05000',
    ]);
  });

  testWidgets('keys and select-all work on the rows shown', (
    WidgetTester tester,
  ) async {
    await pumpGrid(
      tester,
      selection: const LvGridSelectionBehavior(
        mode: LvGridSelectionMode.multiple,
      ),
    );
    await tester.tap(find.text('c'), kind: PointerDeviceKind.mouse);
    controller.filterBy('total', const LvGridFilter.range(min: 2));
    await _settle(tester);
    expect(_shown(tester), <String>['a', 'd', 'e']);
    expect(controller.selectedRows, <int>[2], reason: 'c stays selected');

    // Focus was on c, now hidden: it is on the first row shown, a.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(controller.isSelected(3), isTrue); // d

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(controller.selectedRows, <int>[0, 3, 4]);

    // Shift with Down from d reaches e, and no hidden row.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(controller.selectedRows, <int>[3, 4]);

    // With no rows shown, keys do no harm.
    controller.filterBy('total', const LvGridFilter.range(min: 100));
    await _settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(tester.takeException(), isNull);
  });

  testWidgets('content-sized rows: hidden rows take no room', (
    WidgetTester tester,
  ) async {
    final ScrollController vertical = ScrollController();
    addTearDown(vertical.dispose);
    final List<String> rows = <String>[
      for (int i = 0; i < 30; i++) i.isEven ? 'tall ${'word ' * 20}$i' : 'r$i',
    ];
    await tester.pumpWidget(
      _host(
        LvDataGrid<String>(
          rows: rows,
          columns: <LvGridColumn<String, Object?>>[
            LvGridColumn<String, String>(
              id: 'text',
              label: 'Text',
              width: 160,
              maxLines: null,
              value: (String r) => r,
            ),
          ],
          controller: controller,
          rowSizing: LvGridRowSizing.content,
          verticalController: vertical,
        ),
      ),
    );
    controller.filterBy(
      'text',
      const LvGridFilter.text('r', match: LvGridTextMatch.startsWith),
    );
    await _settle(tester);
    // 15 short rows of 36 px under a 40 px header: 580 px of content.
    expect(vertical.position.maxScrollExtent, 15 * 36 + 40 - 400);
    expect(find.textContaining('tall'), findsNothing);
    expect(
      tester.getTopLeft(find.text('r3')).dy -
          tester.getTopLeft(find.text('r1')).dy,
      36,
    );
  });

  testWidgets('a large text filter and search match in a background isolate', (
    WidgetTester tester,
  ) async {
    const int count = 6001;
    await tester.pumpWidget(
      _host(
        LvDataGrid<int>.indexed(
          rowCount: count,
          controller: controller,
          columns: const <LvGridColumn<int, Object?>>[
            LvGridColumn<int, String>(id: 'key', label: 'Key'),
            LvGridColumn<int, int>(id: 'n', label: 'N'),
          ],
          cellValue: (int row, int column) =>
              column == 0 ? 'k${row.toString().padLeft(5, '0')}' : row,
        ),
      ),
    );
    Future<void> waitFor(Finder finder) async {
      for (int i = 0; i < 50 && finder.evaluate().isEmpty; i++) {
        await _settle(tester);
      }
    }

    controller.filterBy(
      'key',
      const LvGridFilter.text('K05', match: LvGridTextMatch.startsWith),
    );
    await waitFor(find.text('k05000'));
    expect(_shown(tester, <String>['k00000', 'k05000']), <String>['k05000']);
    await _settle(tester);
    expect(controller.shownRowCount.value, 1000);

    controller
      ..clearFilters()
      ..search = '6000';
    await waitFor(find.text('k06000'));
    expect(controller.shownRowCount.value, 1);
    expect(find.text('k05000'), findsNothing);
  });
}
