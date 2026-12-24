import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

class _Order {
  _Order(this.id, this.total);

  final String id;
  double total;
}

List<_Order> _orders(int count, {String prefix = '#'}) =>
    List<_Order>.generate(count, (int i) => _Order('$prefix$i', i * 1.5));

const double _rowHeight = 36;
const double _headerHeight = 40;
const Size _size = Size(400, 300);

Widget _host(Widget grid, {LvThemeData? theme}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox.fromSize(
      size: _size,
      child: theme == null ? grid : LvTheme(data: theme, child: grid),
    ),
  ),
);

List<LvGridColumn<_Order, Object?>> _columns({
  void Function()? onRead,
  LvFormatter<double>? formatter,
}) => <LvGridColumn<_Order, Object?>>[
  LvGridColumn<_Order, String>(
    id: 'id',
    label: 'Order',
    value: (_Order o) {
      onRead?.call();
      return o.id;
    },
  ),
  LvGridColumn<_Order, double>(
    id: 'total',
    label: 'Total',
    value: (_Order o) {
      onRead?.call();
      return o.total;
    },
    formatter: formatter,
    alignment: AlignmentDirectional.centerEnd,
  ),
];

/// Six 120-pixel columns, wider than the 400-pixel grid.
List<LvGridColumn<int, Object?>> _wideColumns({
  LvGridCellBuilder<String>? cellBuilder,
}) => <LvGridColumn<int, Object?>>[
  for (int c = 0; c < 6; c++)
    LvGridColumn<int, String>(
      id: 'c$c',
      label: 'C$c',
      cellBuilder: cellBuilder,
    ),
];

void main() {
  testWidgets('shows the header and the rows in view, reading only those', (
    WidgetTester tester,
  ) async {
    int reads = 0;
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Order>(
          rows: _orders(100000),
          columns: _columns(onRead: () => reads++),
        ),
      ),
    );

    expect(find.text('Order'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('#0'), findsOneWidget);
    expect(find.text('#6'), findsOneWidget);
    expect(find.text('#99999'), findsNothing);
    // About 7 rows in view and 7 in the cache area, 2 columns each.
    expect(reads, lessThanOrEqualTo(40));
  });

  testWidgets('the indexed form reads cells by row and column, at 1M rows', (
    WidgetTester tester,
  ) async {
    final ScrollController vertical = ScrollController();
    addTearDown(vertical.dispose);
    await tester.pumpWidget(
      _host(
        LvDataGrid<int>.indexed(
          rowCount: 1000000,
          verticalController: vertical,
          columns: const <LvGridColumn<int, Object?>>[
            LvGridColumn<int, String>(id: 'a', label: 'A'),
            LvGridColumn<int, String>(id: 'b', label: 'B'),
          ],
          cellValue: (int row, int column) => 'r$row c$column',
        ),
      ),
    );
    expect(find.text('r0 c0'), findsOneWidget);
    expect(find.text('r0 c1'), findsOneWidget);
    expect(
      vertical.position.maxScrollExtent,
      1000000 * _rowHeight + _headerHeight - _size.height,
    );

    vertical.jumpTo(vertical.position.maxScrollExtent);
    await tester.pump();
    expect(find.text('r999999 c0'), findsOneWidget);
    expect(find.text('r0 c0'), findsNothing);
    expect(find.text('A'), findsOneWidget);
  });

  testWidgets('the header stays on top while the rows scroll', (
    WidgetTester tester,
  ) async {
    final ScrollController vertical = ScrollController();
    addTearDown(vertical.dispose);
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Order>(
          rows: _orders(200),
          columns: _columns(),
          verticalController: vertical,
        ),
      ),
    );

    vertical.jumpTo(50 * _rowHeight);
    await tester.pump();
    expect(tester.getTopLeft(find.text('Order')).dy, lessThan(_headerHeight));
    expect(find.text('#0'), findsNothing);
    // Row 50 is the first row under the header.
    expect(
      tester.getRect(find.text('#50')).center.dy,
      closeTo(_headerHeight + _rowHeight / 2, 1),
    );
  });

  testWidgets('pinned columns stay while the others scroll sideways', (
    WidgetTester tester,
  ) async {
    final ScrollController horizontal = ScrollController();
    addTearDown(horizontal.dispose);
    await tester.pumpWidget(
      _host(
        LvDataGrid<int>.indexed(
          rowCount: 20,
          pinnedColumns: 1,
          horizontalController: horizontal,
          columns: _wideColumns(),
          cellValue: (int row, int column) => '$row:$column',
        ),
      ),
    );
    final double pinnedX = tester.getTopLeft(find.text('0:0')).dx;
    final double scrollingX = tester.getTopLeft(find.text('0:2')).dx;

    expect(horizontal.position.maxScrollExtent, 6 * 120 - _size.width);
    horizontal.jumpTo(100);
    await tester.pump();
    expect(tester.getTopLeft(find.text('0:0')).dx, pinnedX);
    expect(tester.getTopLeft(find.text('C0')).dx, pinnedX);
    expect(tester.getTopLeft(find.text('0:2')).dx, scrollingX - 100);
    expect(tester.getTopLeft(find.text('C2')).dx, scrollingX - 100);
  });

  testWidgets('a tap goes to the pinned cell or header over a scrolled cell', (
    WidgetTester tester,
  ) async {
    final List<String> taps = <String>[];
    final ScrollController vertical = ScrollController();
    final ScrollController horizontal = ScrollController();
    addTearDown(vertical.dispose);
    addTearDown(horizontal.dispose);
    await tester.pumpWidget(
      _host(
        LvDataGrid<int>.indexed(
          rowCount: 20,
          pinnedColumns: 1,
          verticalController: vertical,
          horizontalController: horizontal,
          columns: _wideColumns(
            cellBuilder: (BuildContext context, String value, int row) =>
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => taps.add(value),
                  child: Text(value),
                ),
          ),
          cellValue: (int row, int column) => '$row:$column',
        ),
      ),
    );

    // Column 1 now runs from x = 60 to 180, partly under pinned column 0.
    horizontal.jumpTo(60);
    // Row 0 now runs from y = 22 to 58, partly under the header.
    vertical.jumpTo(18);
    await tester.pump();

    await tester.tapAt(const Offset(90, 50));
    expect(taps, <String>['0:0']);
    await tester.tapAt(const Offset(150, 50));
    expect(taps, <String>['0:0', '0:1']);
    await tester.tapAt(const Offset(150, 30));
    expect(taps, <String>['0:0', '0:1'], reason: 'the header covers row 0');
  });

  group('LvGridController', () {
    late List<_Order> rows;
    late LvGridController controller;
    late ScrollController vertical;

    setUp(() {
      rows = _orders(200);
      controller = LvGridController();
      vertical = ScrollController();
    });

    tearDown(() {
      controller.dispose();
      vertical.dispose();
    });

    Future<void> pumpGrid(WidgetTester tester) => tester.pumpWidget(
      _host(
        LvDataGrid<_Order>(
          rows: rows,
          columns: _columns(),
          controller: controller,
          verticalController: vertical,
        ),
      ),
    );

    testWidgets('rows inserted above the first row on screen keep it there', (
      WidgetTester tester,
    ) async {
      await pumpGrid(tester);
      vertical.jumpTo(20 * _rowHeight);
      await tester.pump();

      rows.insertAll(0, _orders(5, prefix: 'new'));
      controller.rowsInserted(0, 5);
      await tester.pump();
      expect(vertical.offset, 25 * _rowHeight);
      expect(
        tester.getRect(find.text('#20')).center.dy,
        closeTo(_headerHeight + _rowHeight / 2, 1),
      );

      // Below the first row, nothing moves.
      rows.insertAll(40, _orders(3, prefix: 'later'));
      controller.rowsInserted(40, 3);
      await tester.pump();
      expect(vertical.offset, 25 * _rowHeight);
    });

    testWidgets('at the top, inserted rows come into view', (
      WidgetTester tester,
    ) async {
      await pumpGrid(tester);
      rows.insertAll(0, _orders(2, prefix: 'new'));
      controller.rowsInserted(0, 2);
      await tester.pump();
      expect(vertical.offset, 0);
      expect(find.text('new0'), findsOneWidget);
      expect(
        vertical.position.maxScrollExtent,
        202 * _rowHeight + _headerHeight - _size.height,
      );
    });

    testWidgets('rows removed above the first row on screen move back', (
      WidgetTester tester,
    ) async {
      await pumpGrid(tester);
      vertical.jumpTo(20 * _rowHeight);
      await tester.pump();

      rows.removeRange(2, 7);
      controller.rowsRemoved(2, 5);
      await tester.pump();
      expect(vertical.offset, 15 * _rowHeight);
      expect(find.text('#20'), findsOneWidget);

      // A removal that takes the first row on screen keeps the rows above
      // it: rows 13 to 17 go, and row 13 was the first on screen.
      rows.removeRange(13, 18);
      controller.rowsRemoved(13, 5);
      await tester.pump();
      expect(vertical.offset, 13 * _rowHeight);
    });

    testWidgets('rows removed at the end, scrolled to it, clamp the position', (
      WidgetTester tester,
    ) async {
      await pumpGrid(tester);
      vertical.jumpTo(vertical.position.maxScrollExtent);
      await tester.pump();

      rows.removeRange(150, 200);
      controller.rowsRemoved(150, 50);
      await tester.pump();
      final double max = 150 * _rowHeight + _headerHeight - _size.height;
      expect(vertical.position.maxScrollExtent, max);
      expect(vertical.offset, max);
      expect(find.text('#149'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('rowChanged shows the new values', (WidgetTester tester) async {
      await pumpGrid(tester);
      rows[0].total = 99.5;
      controller.rowChanged(0);
      await tester.pump();
      expect(find.text('99.5'), findsOneWidget);

      rows[1].total = 77.5;
      controller.reset();
      await tester.pump();
      expect(find.text('77.5'), findsOneWidget);
    });

    testWidgets('a new controller replaces the old one', (
      WidgetTester tester,
    ) async {
      await pumpGrid(tester);
      final LvGridController other = LvGridController();
      addTearDown(other.dispose);
      await tester.pumpWidget(
        _host(
          LvDataGrid<_Order>(
            rows: rows,
            columns: _columns(),
            controller: other,
          ),
        ),
      );
      rows[0].total = 55.5;
      other.rowChanged(0);
      await tester.pump();
      expect(find.text('55.5'), findsOneWidget);
      // The old controller no longer drives the grid.
      controller.reset();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  testWidgets('formatters write the text, and null shows nothing', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Order>(
          rows: _orders(3),
          columns: <LvGridColumn<_Order, Object?>>[
            ..._columns(
              formatter: const LvNumberFormatter(decimals: 2, prefix: r'$'),
            ),
            LvGridColumn<_Order, String?>(
              id: 'note',
              label: 'Note',
              value: (_Order o) => null,
            ),
          ],
        ),
      ),
    );
    expect(find.text(r'$1.50'), findsOneWidget);
    expect(find.text(r'$3.00'), findsOneWidget);
    expect(find.text(''), findsNWidgets(3));
  });

  testWidgets('tokens come from the nearest LvTheme', (
    WidgetTester tester,
  ) async {
    const Color cell = Color(0xFF123456);
    const Color header = Color(0xFF654321);
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Order>(rows: _orders(3), columns: _columns()),
        theme: const LvThemeData(
          grid: LvGridThemeData(
            cellTextStyle: TextStyle(color: cell),
            headerTextStyle: TextStyle(color: header),
            gridLineColor: Color(0xFF000000),
          ),
        ),
      ),
    );
    expect(tester.widget<Text>(find.text('#0')).style?.color, cell);
    expect(tester.widget<Text>(find.text('Order')).style?.color, header);
  });

  testWidgets('with no rows the header shows alone; no columns, nothing', (
    WidgetTester tester,
  ) async {
    final ScrollController vertical = ScrollController();
    addTearDown(vertical.dispose);
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Order>(
          rows: <_Order>[],
          columns: _columns(),
          verticalController: vertical,
        ),
      ),
    );
    expect(find.text('Order'), findsOneWidget);
    expect(vertical.position.maxScrollExtent, 0);

    await tester.pumpWidget(
      _host(
        LvDataGrid<_Order>(
          rows: _orders(3),
          columns: const <LvGridColumn<_Order, Object?>>[],
        ),
      ),
    );
    expect(find.byType(Text), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a rebuild with a new list or new widths shows them', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(LvDataGrid<_Order>(rows: _orders(3), columns: _columns())),
    );
    final double totalX = tester.getTopRight(find.text('Total')).dx;

    await tester.pumpWidget(
      _host(
        LvDataGrid<_Order>(
          rows: _orders(3, prefix: 'b'),
          columns: <LvGridColumn<_Order, Object?>>[
            LvGridColumn<_Order, String>(
              id: 'id',
              label: 'Order',
              value: (_Order o) => o.id,
              width: 200,
            ),
            _columns()[1],
          ],
        ),
      ),
    );
    expect(find.text('b0'), findsOneWidget);
    expect(find.text('#0'), findsNothing);
    expect(tester.getTopRight(find.text('Total')).dx, totalX + 80);
  });

  testWidgets('a header height of zero hides the header', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Order>(
          rows: _orders(3),
          columns: _columns(),
          headerHeight: 0,
        ),
      ),
    );
    expect(find.text('Order'), findsNothing);
    expect(
      tester.getRect(find.text('#0')).center.dy,
      closeTo(_rowHeight / 2, 1),
    );
  });
}
