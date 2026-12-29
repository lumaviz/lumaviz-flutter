import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

enum _Size { small, large }

final class _SizeName implements LvFormatter<_Size> {
  const _SizeName();

  @override
  String format(_Size value) => value == _Size.small ? 'S' : 'L';
}

class _Item {
  _Item(
    this.name,
    this.qty,
    this.price, {
    this.active = true,
    this.due,
    this.note,
    this.size = _Size.small,
    this.kind = 'tool',
  });

  final String name;
  final int? qty;
  final double price;
  final bool active;
  final DateTime? due;
  final String? note;
  final _Size size;
  final String kind;
}

List<_Item> _items() => <_Item>[
  _Item(
    'saw',
    3,
    1234.5,
    due: DateTime(2026, 12, 29, 9, 30),
    note: 'He said "sharp"',
    size: _Size.large,
  ),
  _Item('nail', null, double.nan, active: false, note: 'a, b', kind: 'part'),
  _Item('glue', 12, 0.25, note: 'two\nlines', kind: 'part'),
  _Item('rope', 7, 3, kind: 'cord'),
];

int _qtyCalls = 0;

List<LvGridColumn<_Item, Object?>> _columns() => <LvGridColumn<_Item, Object?>>[
  LvGridColumn<_Item, String>(
    id: 'name',
    label: 'Name',
    value: (_Item i) => i.name,
  ),
  LvGridColumn<_Item, int?>(
    id: 'qty',
    label: 'Qty',
    value: (_Item i) => i.qty,
    csv: (int? v) {
      _qtyCalls++;
      return '#$v';
    },
  ),
  LvGridColumn<_Item, double>(
    id: 'price',
    label: 'Price, EUR',
    value: (_Item i) => i.price,
    formatter: const LvNumberFormatter(decimals: 2),
  ),
  LvGridColumn<_Item, bool>(
    id: 'active',
    label: 'Active',
    value: (_Item i) => i.active,
  ),
  LvGridColumn<_Item, DateTime?>(
    id: 'due',
    label: 'Due',
    value: (_Item i) => i.due,
  ),
  LvGridColumn<_Item, String?>(
    id: 'note',
    label: 'Note',
    value: (_Item i) => i.note,
  ),
  LvGridColumn<_Item, _Size>(
    id: 'size',
    label: 'Size',
    value: (_Item i) => i.size,
    formatter: const _SizeName(),
  ),
  LvGridColumn<_Item, String>(
    id: 'kind',
    label: 'Kind',
    value: (_Item i) => i.kind,
  ),
];

const String _header = 'Name,Qty,"Price, EUR",Active,Due,Note,Size,Kind\r\n';

/// Each item's line, by name.
const Map<String, String> _line = <String, String>{
  'saw':
      'saw,#3,1234.5,true,2026-12-29T09:30:00.000,'
      '"He said ""sharp""",L,tool\r\n',
  'nail': 'nail,,,false,,"a, b",S,part\r\n',
  'glue': 'glue,#12,0.25,true,,"two\nlines",S,part\r\n',
  'rope': 'rope,#7,3,true,,,S,cord\r\n',
};

String _csvOf(List<String> names) =>
    _header + names.map((String n) => _line[n]!).join();

Widget _host(Widget grid) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 800, height: 400, child: grid),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

/// Joins [controller]'s export, letting frames and background work run
/// until it is done.
Future<String> _export(
  WidgetTester tester,
  LvGridController controller, {
  bool selectedOnly = false,
}) async {
  String? text;
  Object? error;
  unawaited(
    controller
        .csv(selectedOnly: selectedOnly)
        .join()
        .then((String t) => text = t, onError: (Object e) => error = e),
  );
  for (int i = 0; i < 50 && text == null && error == null; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  if (error != null) throw error!;
  expect(text, isNotNull, reason: 'the export did not finish');
  return text!;
}

void main() {
  late List<_Item> items;
  late LvGridController controller;

  setUp(() {
    items = _items();
    controller = LvGridController();
    _qtyCalls = 0;
  });

  tearDown(() => controller.dispose());

  Widget grid({int pinned = 0}) => _host(
    LvDataGrid<_Item>(
      rows: items,
      columns: _columns(),
      controller: controller,
      pinnedColumns: pinned,
    ),
  );

  testWidgets('writes a header line and every row, with raw values', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(grid());
    final String csv = await _export(tester, controller);
    expect(csv, _csvOf(<String>['saw', 'nail', 'glue', 'rope']));
    // The column's own text is used, and never asked for a blank value.
    expect(_qtyCalls, 3);
  });

  testWidgets('exports the rows as shown: sorted, filtered, reordered', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(grid(pinned: 1));
    controller
      ..sortBy('price', ascending: false)
      ..filterBy('kind', const LvGridFilter.text('o'));
    await _settle(tester);
    // The pinned column stays first; the others follow the order given.
    controller.columnOrder = <String>[
      'kind',
      'name',
      'note',
      'size',
      'due',
      'active',
      'price',
      'qty',
    ];
    await tester.pump();
    final String csv = await _export(tester, controller);
    expect(
      csv,
      'Name,Kind,Note,Size,Due,Active,"Price, EUR",Qty\r\n'
      'saw,tool,"He said ""sharp""",L,2026-12-29T09:30:00.000,true,1234.5,#3\r\n'
      'rope,cord,,S,,true,3,#7\r\n',
    );

    controller
      ..clearFilters()
      ..columnOrder = null
      ..search = 'gl';
    await _settle(tester);
    expect(await _export(tester, controller), _csvOf(<String>['glue']));
  });

  testWidgets('waits for a sort or filter still being worked out', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(grid());
    controller.sortBy('qty');
    // Called before the sort has run: the export still comes sorted, with
    // the blank quantity last.
    expect(
      await _export(tester, controller),
      _csvOf(<String>['saw', 'rope', 'glue', 'nail']),
    );

    controller
      ..clearSort()
      ..filterBy('active', const LvGridFilter.values(<Object?>{false}));
    expect(await _export(tester, controller), _csvOf(<String>['nail']));
  });

  testWidgets('grouped: every row of every group, without header rows', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(grid());
    controller
      ..groupBy('kind')
      ..sortBy('name');
    await _settle(tester);
    controller.setGroupCollapsed('part', true);
    await tester.pump();
    expect(
      await _export(tester, controller),
      _csvOf(<String>['rope', 'glue', 'nail', 'saw']),
    );
    controller.collapseAllGroups();
    await tester.pump();
    expect(
      await _export(tester, controller),
      _csvOf(<String>['rope', 'glue', 'nail', 'saw']),
    );
  });

  testWidgets('selectedOnly exports the selected rows as shown', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(grid());
    controller
      ..sortBy('name')
      ..selectRows(<int>[0, 2, 3]);
    await _settle(tester);
    expect(
      await _export(tester, controller, selectedOnly: true),
      _csvOf(<String>['glue', 'rope', 'saw']),
    );
    controller.clearSelection();
    expect(await _export(tester, controller, selectedOnly: true), _header);
  });

  testWidgets('the indexed form reads through cellValue', (
    WidgetTester tester,
  ) async {
    final List<List<Object?>> data = <List<Object?>>[
      <Object?>['b', 2],
      <Object?>['a', null],
    ];
    await tester.pumpWidget(
      _host(
        LvDataGrid<Never>.indexed(
          rowCount: data.length,
          cellValue: (int row, int column) => data[row][column],
          controller: controller,
          columns: <LvGridColumn<Never, Object?>>[
            const LvGridColumn<Never, String>(id: 'name', label: 'Name'),
            const LvGridColumn<Never, int?>(id: 'n', label: 'N'),
          ],
        ),
      ),
    );
    controller.sortBy('name');
    expect(await _export(tester, controller), 'Name,N\r\na,\r\nb,2\r\n');
  });

  testWidgets('numbers read the same on the VM and the web', (
    WidgetTester tester,
  ) async {
    final List<double> values = <double>[
      100,
      -0.0,
      0.1 + 0.2,
      -2.5,
      1e21,
      2.5e-7,
      1.2345678901234567e19,
      double.infinity,
    ];
    await tester.pumpWidget(
      _host(
        LvDataGrid<Never>.indexed(
          rowCount: values.length,
          cellValue: (int row, int column) => values[row],
          controller: controller,
          columns: <LvGridColumn<Never, Object?>>[
            const LvGridColumn<Never, double>(id: 'x', label: 'X'),
          ],
        ),
      ),
    );
    expect((await _export(tester, controller)).split('\r\n'), <String>[
      'X',
      '100',
      '0',
      '0.30000000000000004',
      '-2.5',
      '1e+21',
      '2.5e-7',
      '12345678901234567000',
      'Infinity',
      '',
    ]);
  });

  group('a long export', () {
    late List<_Item> many;

    setUp(() {
      // Far more than one slice of work, even in a fast build.
      many = <_Item>[
        for (int i = 0; i < 100000; i++) _Item('item$i', i, i / 4),
      ];
    });

    Widget manyGrid() => _host(
      LvDataGrid<_Item>(
        rows: many,
        columns: _columns(),
        controller: controller,
      ),
    );

    testWidgets('comes a chunk a frame, each ending a line', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(manyGrid());
      final List<String> chunks = <String>[];
      bool done = false;
      controller.csv().listen(chunks.add, onDone: () => done = true);
      await tester.idle();
      // The first slice runs at once; each frame lets one more run.
      expect(chunks, hasLength(1));
      for (int i = 0; i < 2000 && !done; i++) {
        final int before = chunks.length;
        await tester.pump();
        expect(chunks.length - before, lessThanOrEqualTo(1));
      }
      expect(done, isTrue);
      expect(chunks.length, greaterThan(2));
      for (final String chunk in chunks) {
        expect(chunk, endsWith('\r\n'));
      }
      final List<String> lines = chunks.join().split('\r\n');
      expect(lines.first, _header.trim());
      expect(lines, hasLength(100002));
      expect(lines[1], 'item0,#0,0,true,,,S,tool');
      expect(lines[100000], 'item99999,#99999,24999.75,true,,,S,tool');
      expect(lines.last, '');
    });

    testWidgets('a changed row goes on; rows removed end it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(manyGrid());
      int chunks = 0;
      Object? error;
      bool done = false;
      controller.csv().listen(
        (String _) {
          if (++chunks == 1) controller.rowChanged(5);
          if (chunks == 2) {
            many.removeLast();
            controller.rowsRemoved(many.length, 1);
          }
        },
        onError: (Object e) => error = e,
        onDone: () => done = true,
      );
      for (int i = 0; i < 2000 && !done; i++) {
        await tester.pump();
      }
      expect(chunks, 2);
      expect(
        error,
        isA<StateError>().having(
          (StateError e) => e.message,
          'message',
          contains('inserted or removed'),
        ),
      );
    });

    testWidgets('the grid going away ends it', (WidgetTester tester) async {
      await tester.pumpWidget(manyGrid());
      Object? error;
      bool done = false;
      controller.csv().listen(
        (String _) {},
        onError: (Object e) => error = e,
        onDone: () => done = true,
      );
      // Pumping a widget lets no time pass, so the export has not finished.
      await tester.pumpWidget(const SizedBox());
      for (int i = 0; i < 10 && !done; i++) {
        await tester.pump();
      }
      expect(
        error,
        isA<StateError>().having(
          (StateError e) => e.message,
          'message',
          contains('disposed'),
        ),
      );
      expect(() => controller.csv(), throwsStateError);
    });

    testWidgets('pausing the subscription pauses it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(manyGrid());
      int chunks = 0;
      bool done = false;
      late final StreamSubscription<String> sub;
      sub = controller.csv().listen((String _) {
        if (++chunks == 1) sub.pause();
      }, onDone: () => done = true);
      for (int i = 0; i < 10; i++) {
        await tester.pump();
      }
      expect(chunks, 1);
      sub.resume();
      for (int i = 0; i < 2000 && !done; i++) {
        await tester.pump();
      }
      expect(done, isTrue);
      expect(chunks, greaterThan(2));
    });
  });

  testWidgets('without a grid, csv throws a StateError', (
    WidgetTester tester,
  ) async {
    expect(() => controller.csv(), throwsStateError);
    await tester.pumpWidget(grid());
    expect(controller.csv(), isA<Stream<String>>());
    // A controller the grid no longer uses has no grid to read.
    final LvGridController other = LvGridController();
    addTearDown(other.dispose);
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Item>(rows: items, columns: _columns(), controller: other),
      ),
    );
    expect(() => controller.csv(), throwsStateError);
    expect(await _export(tester, other), startsWith(_header));
  });
}
