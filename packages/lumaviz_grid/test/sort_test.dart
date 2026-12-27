import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

class _Item {
  _Item(this.id, this.total, {this.name, this.when});

  final String id;
  double? total;
  final String? name;
  final DateTime? when;
}

Widget _host(Widget grid) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 400, height: 400, child: grid),
  ),
);

List<LvGridColumn<_Item, Object?>> _columns({
  bool sortable = true,
  int Function(String a, String b)? compareIds,
}) => <LvGridColumn<_Item, Object?>>[
  LvGridColumn<_Item, String>(
    id: 'id',
    label: 'Id',
    value: (_Item i) => i.id,
    compare: compareIds,
  ),
  LvGridColumn<_Item, double?>(
    id: 'total',
    label: 'Total',
    value: (_Item i) => i.total,
    sortable: sortable,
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

/// The ids on screen, top to bottom.
List<String> _shown(WidgetTester tester, Iterable<String> ids) {
  final List<(double, String)> found = <(double, String)>[
    for (final String id in ids)
      if (find.text(id).evaluate().isNotEmpty)
        (tester.getTopLeft(find.text(id)).dy, id),
  ]..sort(((double, String) a, (double, String) b) => a.$1.compareTo(b.$1));
  return <String>[for (final (double, String) f in found) f.$2];
}

/// Lets a sort finish, background isolate included.
Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 30; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

void main() {
  late List<_Item> items;

  setUp(() {
    items = <_Item>[
      _Item('a', 3.5, name: 'banana', when: DateTime.utc(2026, 3)),
      _Item('b', 1.5, name: 'Apple', when: DateTime.utc(2026, 1)),
      _Item('c', null, when: DateTime.utc(2026, 2)),
      _Item('d', 2.5, name: 'cherry'),
    ];
  });

  testWidgets('a header tap sorts ascending, then descending, then not', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(LvDataGrid<_Item>(rows: items, columns: _columns())),
    );
    const List<String> ids = <String>['a', 'b', 'c', 'd'];
    expect(_shown(tester, ids), <String>['a', 'b', 'c', 'd']);

    await tester.tap(find.text('Total'));
    await _settle(tester);
    // Null totals go last.
    expect(_shown(tester, ids), <String>['b', 'd', 'a', 'c']);

    await tester.tap(find.text('Total'));
    await _settle(tester);
    expect(_shown(tester, ids), <String>['a', 'd', 'b', 'c']);

    await tester.tap(find.text('Total'));
    await _settle(tester);
    expect(_shown(tester, ids), <String>['a', 'b', 'c', 'd']);
    // The app's list is never reordered.
    expect(items.map((_Item i) => i.id), ids);
  });

  testWidgets('strings sort without case, dates by time, nulls last', (
    WidgetTester tester,
  ) async {
    final LvGridController controller = LvGridController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Item>(
          rows: items,
          columns: _columns(),
          controller: controller,
        ),
      ),
    );
    const List<String> ids = <String>['a', 'b', 'c', 'd'];

    controller.sortBy('name');
    await _settle(tester);
    expect(_shown(tester, ids), <String>['b', 'a', 'd', 'c']);
    controller.sortBy('name', ascending: false);
    await _settle(tester);
    expect(_shown(tester, ids), <String>['d', 'a', 'b', 'c']);

    controller.sortBy('when');
    await _settle(tester);
    expect(_shown(tester, ids), <String>['b', 'c', 'a', 'd']);
  });

  testWidgets('ties keep the data order, in both directions', (
    WidgetTester tester,
  ) async {
    final List<_Item> tied = <_Item>[
      _Item('p', 2),
      _Item('q', 1),
      _Item('r', 2),
      _Item('s', 1),
    ];
    final LvGridController controller = LvGridController(
      sort: const LvGridSort('total'),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Item>(
          rows: tied,
          columns: _columns(),
          controller: controller,
        ),
      ),
    );
    await _settle(tester);
    const List<String> ids = <String>['p', 'q', 'r', 's'];
    expect(_shown(tester, ids), <String>['q', 's', 'p', 'r']);

    controller.sortBy('total', ascending: false);
    await _settle(tester);
    expect(_shown(tester, ids), <String>['p', 'r', 'q', 's']);
  });

  testWidgets('numbers sort by value across signs, zeros and infinities', (
    WidgetTester tester,
  ) async {
    final List<double> values = <double>[
      7,
      -1.5,
      double.infinity,
      3e300,
      -0.0,
      double.nan,
      -2e-300,
      0,
      double.negativeInfinity,
      7,
      5e-324,
    ];
    final LvGridController controller = LvGridController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        LvDataGrid<int>.indexed(
          rowCount: values.length,
          controller: controller,
          rowHeight: 20,
          columns: <LvGridColumn<int, Object?>>[
            LvGridColumn<int, int>(
              id: 'row',
              label: 'Row',
              cellBuilder: (BuildContext context, int value, int row) =>
                  Text('r$row'),
            ),
            const LvGridColumn<int, double>(id: 'v', label: 'V'),
          ],
          cellValue: (int row, int column) => column == 0 ? row : values[row],
        ),
      ),
    );
    final List<String> rows = <String>[
      for (int i = 0; i < values.length; i++) 'r$i',
    ];

    controller.sortBy('v');
    await _settle(tester);
    // -0.0 sorts before 0.0, as double.compareTo has it; NaN goes last.
    expect(_shown(tester, rows), <String>[
      'r8', 'r1', 'r6', 'r4', 'r7', 'r10', 'r0', 'r9', 'r3', 'r2', 'r5', //
    ]);

    controller.sortBy('v', ascending: false);
    await _settle(tester);
    expect(_shown(tester, rows), <String>[
      'r2', 'r3', 'r0', 'r9', 'r10', 'r7', 'r4', 'r6', 'r1', 'r8', 'r5', //
    ]);
  });

  testWidgets('a column\'s own compare decides its order', (
    WidgetTester tester,
  ) async {
    final List<_Item> words = <_Item>[
      _Item('ccc', 0),
      _Item('a', 0),
      _Item('bb', 0),
    ];
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Item>(
          rows: words,
          columns: _columns(
            compareIds: (String x, String y) => y.length.compareTo(x.length),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Id'));
    await _settle(tester);
    expect(_shown(tester, <String>['a', 'bb', 'ccc']), <String>[
      'ccc',
      'bb',
      'a',
    ]);
  });

  testWidgets('the header shows the sort, and sortable: false ignores taps', (
    WidgetTester tester,
  ) async {
    final LvGridController controller = LvGridController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Item>(
          rows: items,
          columns: _columns(sortable: false),
          controller: controller,
        ),
      ),
    );
    Finder arrow() => find.byWidgetPredicate(
      (Widget w) => w.runtimeType.toString() == '_HeaderMark',
    );
    expect(arrow(), findsNothing);

    await tester.tap(find.text('Total'));
    await _settle(tester);
    expect(controller.sort, isNull);

    await tester.tap(find.text('Id'));
    await _settle(tester);
    expect(controller.sort, const LvGridSort('id'));
    expect(arrow(), findsOneWidget);
    final SemanticsNode header = tester.getSemantics(find.text('Id'));
    expect(header.value, 'sorted ascending');

    await tester.tap(find.text('Name'));
    await _settle(tester);
    expect(controller.sort, const LvGridSort('name'));
  });

  testWidgets('a large string column sorts in a background isolate', (
    WidgetTester tester,
  ) async {
    const int count = 6001;
    final LvGridController controller = LvGridController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        LvDataGrid<int>.indexed(
          rowCount: count,
          controller: controller,
          columns: const <LvGridColumn<int, Object?>>[
            LvGridColumn<int, String>(id: 'key', label: 'Key'),
          ],
          cellValue: (int row, int column) =>
              'k${(count - 1 - row).toString().padLeft(6, '0')}',
        ),
      ),
    );
    expect(find.text('k006000'), findsOneWidget);

    controller.sortBy('key');
    for (int i = 0; i < 100 && find.text('k000000').evaluate().isEmpty; i++) {
      await _settle(tester);
    }
    expect(find.text('k000000'), findsOneWidget);
    expect(find.text('k006000'), findsNothing);
  });

  group('changes while sorted', () {
    late LvGridController controller;

    setUp(() {
      controller = LvGridController(sort: const LvGridSort('total'));
    });

    tearDown(() => controller.dispose());

    Future<void> pumpGrid(WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          LvDataGrid<_Item>(
            rows: items,
            columns: _columns(),
            controller: controller,
          ),
        ),
      );
      await _settle(tester);
    }

    testWidgets('inserted rows take their place at the next sort', (
      WidgetTester tester,
    ) async {
      await pumpGrid(tester);
      items.add(_Item('e', 0.5));
      controller.rowsInserted(4, 1);
      // Until the sort arrives, the new row is shown at the end. (On the
      // web, compute runs on this thread and the sort is there at once.)
      await tester.pump();
      if (!kIsWeb) {
        expect(_shown(tester, <String>['a', 'b', 'c', 'd', 'e']).last, 'e');
      }
      await _settle(tester);
      expect(_shown(tester, <String>['a', 'b', 'c', 'd', 'e']), <String>[
        'e',
        'b',
        'd',
        'a',
        'c',
      ]);
    });

    testWidgets('removed rows drop out, and the rest stay sorted', (
      WidgetTester tester,
    ) async {
      await pumpGrid(tester);
      items.removeAt(1); // b
      controller.rowsRemoved(1, 1);
      await tester.pump();
      expect(_shown(tester, <String>['a', 'b', 'c', 'd']), <String>[
        'd',
        'a',
        'c',
      ]);
      expect(tester.takeException(), isNull);
      await _settle(tester);
      expect(_shown(tester, <String>['a', 'b', 'c', 'd']), <String>[
        'd',
        'a',
        'c',
      ]);
    });

    testWidgets('a changed value, a reset or a new list sorts again', (
      WidgetTester tester,
    ) async {
      await pumpGrid(tester);
      items[0].total = 0; // a
      controller.rowChanged(0);
      await _settle(tester);
      expect(_shown(tester, <String>['a', 'b', 'c', 'd']).first, 'a');

      items[3].total = -1; // d
      controller.reset();
      await _settle(tester);
      expect(_shown(tester, <String>['a', 'b', 'c', 'd']).first, 'd');

      await tester.pumpWidget(
        _host(
          LvDataGrid<_Item>(
            rows: <_Item>[_Item('y', 9), _Item('x', 8)],
            columns: _columns(),
            controller: controller,
          ),
        ),
      );
      await _settle(tester);
      expect(_shown(tester, <String>['x', 'y']), <String>['x', 'y']);
    });

    testWidgets('only the last of several quick sorts is shown', (
      WidgetTester tester,
    ) async {
      await pumpGrid(tester);
      controller
        ..sortBy('total', ascending: false)
        ..sortBy('name')
        ..sortBy('total', ascending: false);
      await _settle(tester);
      expect(_shown(tester, <String>['a', 'b', 'c', 'd']), <String>[
        'a',
        'd',
        'b',
        'c',
      ]);
    });

    testWidgets('a cell builder gets the data row, not the place on screen', (
      WidgetTester tester,
    ) async {
      final Map<String, int> rowOf = <String, int>{};
      await tester.pumpWidget(
        _host(
          LvDataGrid<_Item>(
            rows: items,
            controller: controller,
            columns: <LvGridColumn<_Item, Object?>>[
              LvGridColumn<_Item, String>(
                id: 'id',
                label: 'Id',
                value: (_Item i) => i.id,
                cellBuilder: (BuildContext context, String id, int row) {
                  rowOf[id] = row;
                  return Text(id);
                },
              ),
              _columns()[1],
            ],
          ),
        ),
      );
      await _settle(tester);
      expect(_shown(tester, <String>['a', 'b', 'c', 'd']).first, 'b');
      expect(rowOf, <String, int>{'a': 0, 'b': 1, 'c': 2, 'd': 3});
    });
  });
}
