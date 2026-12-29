import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

class _Item {
  const _Item(this.name, this.region, this.amount, this.note);

  final String name;
  final String region;
  final double amount;
  final String note;
}

List<_Item> _items(int count, {String prefix = 'n'}) => <_Item>[
  for (int i = 0; i < count; i++)
    _Item('$prefix$i', i.isEven ? 'North' : 'South', i + 0.5, 'x$i'),
];

const double _header = 40;
const double _row = 36;
const Size _size = Size(600, 400);

Widget _host(Widget grid) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox.fromSize(size: _size, child: grid),
  ),
);

/// Where the middle of a cell's text is, from the grid's top.
double _y(WidgetTester tester, String text) =>
    tester.getRect(find.text(text)).center.dy;

/// The middle of the row at [slot] rows below the header.
double _slot(int slot) => _header + slot * _row + _row / 2;

/// Lets a sort, a filter or a grouping finish, background isolate
/// included.
Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 30; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

void main() {
  late LvGridController controller;
  late ScrollController vertical;
  late ScrollController horizontal;
  late List<_Item> rows;

  setUp(() {
    controller = LvGridController();
    vertical = ScrollController();
    horizontal = ScrollController();
    rows = _items(200);
  });
  tearDown(() {
    controller.dispose();
    vertical.dispose();
    horizontal.dispose();
  });

  List<LvGridColumn<_Item, Object?>> columns({int? noteLines = 1}) =>
      <LvGridColumn<_Item, Object?>>[
        LvGridColumn<_Item, String>(
          id: 'name',
          label: 'Name',
          width: 150,
          value: (_Item i) => i.name,
        ),
        LvGridColumn<_Item, String>(
          id: 'region',
          label: 'Region',
          width: 150,
          value: (_Item i) => i.region,
        ),
        LvGridColumn<_Item, double>(
          id: 'amount',
          label: 'Amount',
          width: 150,
          value: (_Item i) => i.amount,
        ),
        LvGridColumn<_Item, String>(
          id: 'note',
          label: 'Note',
          width: 300,
          maxLines: noteLines,
          value: (_Item i) => i.note,
        ),
      ];

  Future<void> pumpGrid(
    WidgetTester tester, {
    int frozen = 2,
    int pinned = 0,
    LvGridRowSizing rowSizing = LvGridRowSizing.fixed,
    int? noteLines = 1,
  }) => tester.pumpWidget(
    _host(
      LvDataGrid<_Item>(
        rows: rows,
        columns: columns(noteLines: noteLines),
        controller: controller,
        frozenRows: frozen,
        pinnedColumns: pinned,
        rowSizing: rowSizing,
        selection: const LvGridSelectionBehavior(),
        verticalController: vertical,
        horizontalController: horizontal,
      ),
    ),
  );

  testWidgets('the first rows stay under the header while the others '
      'scroll', (WidgetTester tester) async {
    await pumpGrid(tester, pinned: 1);
    // Freezing rows doesn't change how far the grid scrolls.
    expect(
      vertical.position.maxScrollExtent,
      200 * _row + _header - _size.height,
    );

    vertical.jumpTo(10 * _row);
    await tester.pump();
    expect(_y(tester, 'n0'), _slot(0));
    expect(_y(tester, 'n1'), _slot(1));
    // Rows 10 and 11 are under the frozen ones; row 12 shows below them.
    expect(_y(tester, 'n12'), _slot(2));

    // Frozen rows scroll sideways with their columns, and pin with them.
    final double name = tester.getTopLeft(find.text('n0')).dx;
    final double amount = tester.getTopLeft(find.text('0.5')).dx;
    horizontal.jumpTo(100);
    await tester.pump();
    expect(tester.getTopLeft(find.text('n0')).dx, name);
    expect(tester.getTopLeft(find.text('0.5')).dx, amount - 100);
    expect(_y(tester, '0.5'), _slot(0));
  });

  testWidgets('frozen rows are the first rows shown, after a sort or a '
      'filter', (WidgetTester tester) async {
    await pumpGrid(tester);
    vertical.jumpTo(10 * _row);
    controller.sortBy('amount', ascending: false);
    await _settle(tester);
    expect(_y(tester, 'n199'), _slot(0));
    expect(_y(tester, 'n198'), _slot(1));

    controller.clearSort();
    controller.filterBy(
      'name',
      const LvGridFilter.text('n1', match: LvGridTextMatch.startsWith),
    );
    await _settle(tester);
    expect(_y(tester, 'n1'), _slot(0));
    expect(_y(tester, 'n10'), _slot(1));
  });

  testWidgets('only as many rows freeze as fit in half the height', (
    WidgetTester tester,
  ) async {
    // Half of the 360 px below the header holds five rows.
    await pumpGrid(tester, frozen: 8);
    vertical.jumpTo(10 * _row);
    await tester.pump();
    expect(_y(tester, 'n4'), _slot(4));
    expect(_y(tester, 'n15'), _slot(5));
    expect(find.text('n5'), findsNothing);
  });

  testWidgets('taps and keys reach the frozen rows and the rows below them', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    vertical.jumpTo(10 * _row);
    await tester.pump();

    await tester.tapAt(Offset(20, _slot(0)));
    await tester.pump();
    expect(controller.selectedRows, <int>[0]);
    await tester.tapAt(Offset(20, _slot(2)));
    await tester.pump();
    expect(controller.selectedRows, <int>[12]);

    // Up from row 12 reaches row 11, under the frozen rows: it scrolls
    // into view below them.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(vertical.offset, 11 * _row - 2 * _row);
    for (int i = 0; i < 9; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    }
    await tester.pump();
    expect(vertical.offset, 0);
    // A frozen row is always in view.
    vertical.jumpTo(5 * _row);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(vertical.offset, 5 * _row);

    // A page is the height of the rows that scroll: eight rows.
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(controller.selectedRows, <int>[9]);
  });

  testWidgets('rows inserted above the first row below the frozen ones '
      'keep it in place', (WidgetTester tester) async {
    await pumpGrid(tester);
    vertical.jumpTo(10 * _row);
    await tester.pump();
    expect(_y(tester, 'n12'), _slot(2));

    // Under the frozen rows.
    rows.insertAll(5, _items(5, prefix: 'under'));
    controller.rowsInserted(5, 5);
    await tester.pump();
    expect(_y(tester, 'n12'), _slot(2));

    // Among them: the new rows freeze.
    rows.insertAll(0, _items(2, prefix: 'new'));
    controller.rowsInserted(0, 2);
    await tester.pump();
    expect(_y(tester, 'new0'), _slot(0));
    expect(_y(tester, 'new1'), _slot(1));
    expect(_y(tester, 'n12'), _slot(2));
  });

  testWidgets('content-sized rows freeze at their own heights', (
    WidgetTester tester,
  ) async {
    rows[0] = const _Item(
      'n0',
      'North',
      0.5,
      'a note long enough to wrap over two lines in its column',
    );
    await pumpGrid(
      tester,
      frozen: 1,
      rowSizing: LvGridRowSizing.content,
      noteLines: null,
    );
    // The first row is taller than the others.
    final double tall = _y(tester, 'n1') - _row / 2 - _header;
    expect(tall, greaterThan(_row));

    vertical.jumpTo(10 * _row);
    await tester.pump();
    expect(_y(tester, 'n0'), _header + tall / 2);
    // Rows 1 to 10 are under the frozen row; row 11 shows below it.
    expect(_y(tester, 'n11'), _header + tall + _row / 2);

    // The frozen row grows, and the rows below move with its edge: row 11
    // still shows first below it.
    rows[0] = _Item('n0', 'North', 0.5, '${rows[0].note}, and then more');
    controller.rowChanged(0);
    await tester.pump();
    final double taller = 2 * (_y(tester, 'n0') - _header);
    expect(taller, greaterThan(tall));
    expect(_y(tester, 'n11'), _header + taller + _row / 2);
  });

  testWidgets('a content-sized row too tall for half the height scrolls', (
    WidgetTester tester,
  ) async {
    rows[1] = _Item(
      'n1',
      'South',
      1.5,
      List<String>.filled(80, 'word').join(' '),
    );
    await pumpGrid(
      tester,
      frozen: 3,
      rowSizing: LvGridRowSizing.content,
      noteLines: null,
    );
    expect(
      tester.getRect(find.textContaining('word word')).height,
      greaterThan(_size.height / 2),
    );

    vertical.jumpTo(30 * _row);
    await tester.pump();
    // Only the first row froze; the tall one and the one after scrolled
    // away. The tall one is still measured, far above the grid.
    expect(_y(tester, 'n0'), _slot(0));
    expect(_y(tester, 'n1'), lessThan(0));
    expect(find.text('n2'), findsNothing);
  });

  testWidgets('a grouped grid freezes its first rows, group headers '
      'included', (WidgetTester tester) async {
    await pumpGrid(tester);
    controller.groupBy('region');
    await _settle(tester);
    vertical.jumpTo(10 * _row);
    await tester.pump();
    expect(_y(tester, 'North (100)'), _slot(0));
    expect(_y(tester, 'n0'), _slot(1));

    await tester.tapAt(Offset(20, _slot(0)));
    await tester.pump();
    expect(controller.isGroupCollapsed('North'), isTrue);
    expect(_y(tester, 'South (100)'), _slot(1));
  });

  testWidgets('a divider ends the frozen rows', (WidgetTester tester) async {
    await pumpGrid(tester);
    final LvGridThemeData theme = LvTheme.of(tester.element(find.text('Name')))
        .grid;
    expect(
      find.byType(LvDataGrid<_Item>),
      paints..something(
        (Symbol method, List<dynamic> args) =>
            method == #drawRect &&
            args[0] ==
                Rect.fromLTWH(0, _header + 2 * _row - 1, _size.width, 1) &&
            (args[1] as Paint).color.toARGB32() ==
                theme.dividerColor.toARGB32(),
      ),
    );
  });
}
