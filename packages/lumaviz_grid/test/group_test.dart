import 'dart:ui' show Tristate;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

class _Sale {
  _Sale(this.id, this.region, this.amount);

  final String id;
  final String? region;
  final double amount;
}

List<_Sale> _sales() => <_Sale>[
  _Sale('a', 'North', 5),
  _Sale('b', 'South', 2),
  _Sale('c', 'North', 1),
  _Sale('d', null, 4),
  _Sale('e', 'East', 3),
  _Sale('f', 'South', 6),
  _Sale('g', '', 7),
];

Widget _host(Widget grid) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 600, height: 400, child: grid),
  ),
);

List<LvGridColumn<_Sale, Object?>> _columns({
  double width = 120,
  bool wrapIds = false,
}) => <LvGridColumn<_Sale, Object?>>[
  LvGridColumn<_Sale, String>(
    id: 'id',
    label: 'Id',
    width: width,
    maxLines: wrapIds ? null : 1,
    value: (_Sale s) => s.id,
  ),
  LvGridColumn<_Sale, String?>(
    id: 'region',
    label: 'Region',
    width: width,
    value: (_Sale s) => s.region,
  ),
  LvGridColumn<_Sale, double>(
    id: 'amount',
    label: 'Amount',
    width: width,
    value: (_Sale s) => s.amount,
    formatter: const LvNumberFormatter(decimals: 1),
  ),
];

const List<String> _headers = <String>[
  'East (1)',
  'North (2)',
  'South (2)',
  '(blank) (2)',
];

/// The ids and group headers on screen, top to bottom.
List<String> _shown(WidgetTester tester, {List<String> headers = _headers}) {
  final List<(double, String)> found = <(double, String)>[
    for (final String text in <String>[
      ...<String>['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'],
      ...headers,
    ])
      if (find.text(text).evaluate().isNotEmpty)
        (tester.getTopLeft(find.text(text)).dy, text),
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
  late List<_Sale> sales;
  late LvGridController controller;

  setUp(() {
    sales = _sales();
    controller = LvGridController();
  });
  tearDown(() => controller.dispose());

  Future<void> pumpGrid(
    WidgetTester tester, {
    double width = 120,
    LvGridSelectionBehavior? selection,
    ScrollController? horizontal,
    LvGridRowSizing rowSizing = LvGridRowSizing.fixed,
  }) => tester.pumpWidget(
    _host(
      LvDataGrid<_Sale>(
        rows: sales,
        columns: _columns(
          width: width,
          wrapIds: rowSizing == LvGridRowSizing.content,
        ),
        controller: controller,
        selection: selection,
        horizontalController: horizontal,
        rowSizing: rowSizing,
      ),
    ),
  );

  test('group by a column, and collapse and expand groups', () {
    int notified = 0;
    controller.addListener(() => notified++);
    expect(controller.groupedBy, isNull);
    controller.groupBy('region');
    expect(controller.groupedBy, 'region');
    controller.groupBy('region');
    expect(notified, 1, reason: 'the same column again changes nothing');

    expect(controller.isGroupCollapsed('North'), isFalse);
    controller.setGroupCollapsed('North', true);
    expect(controller.isGroupCollapsed('North'), isTrue);
    controller.setGroupCollapsed('North', true);
    expect(notified, 2);

    // Blank values share one group.
    controller.setGroupCollapsed(null, true);
    expect(controller.isGroupCollapsed(''), isTrue);
    expect(controller.isGroupCollapsed(double.nan), isTrue);

    controller.expandAllGroups();
    expect(controller.isGroupCollapsed('North'), isFalse);
    expect(controller.isGroupCollapsed(null), isFalse);
    controller.collapseAllGroups();
    expect(controller.isGroupCollapsed('North'), isTrue);
    expect(controller.isGroupCollapsed('a group to come'), isTrue);
    controller.setGroupCollapsed('South', false);
    expect(controller.isGroupCollapsed('South'), isFalse);
    expect(controller.isGroupCollapsed('North'), isTrue);

    // A new grouping starts expanded.
    controller.groupBy('amount');
    expect(controller.isGroupCollapsed('North'), isFalse);
    controller.clearGroup();
    expect(controller.groupedBy, isNull);
    final int before = notified;
    controller.clearGroup();
    expect(notified, before);
  });

  testWidgets('groups show their value and count, in order, blanks last', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    controller.groupBy('region');
    await _settle(tester);
    expect(_shown(tester), <String>[
      'East (1)',
      'e',
      'North (2)',
      'a',
      'c',
      'South (2)',
      'b',
      'f',
      '(blank) (2)',
      'd',
      'g',
    ]);
    expect(controller.shownRowCount.value, 7);

    // Grouped by another column, the frames before the new groups arrive
    // (numbers sort in a background isolate) show the old ones.
    controller.groupBy('amount');
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    if (!kIsWeb) expect(find.text('North (2)'), findsOneWidget);

    // Labels are the column's text for the value.
    await _settle(tester);
    expect(find.text('5.0 (1)'), findsOneWidget);

    controller.clearGroup();
    await _settle(tester);
    expect(_shown(tester), <String>['a', 'b', 'c', 'd', 'e', 'f', 'g']);
    expect(find.text('5.0 (1)'), findsNothing);
  });

  testWidgets('rows keep the sort in their group; sorted by it, groups turn', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    controller
      ..groupBy('region')
      ..sortBy('amount', ascending: false);
    await _settle(tester);
    expect(_shown(tester), <String>[
      'East (1)',
      'e',
      'North (2)',
      'a',
      'c',
      'South (2)',
      'f',
      'b',
      '(blank) (2)',
      'g',
      'd',
    ]);

    controller.sortBy('region', ascending: false);
    await _settle(tester);
    expect(_shown(tester), <String>[
      'South (2)',
      'b',
      'f',
      'North (2)',
      'a',
      'c',
      'East (1)',
      'e',
      '(blank) (2)',
      'd',
      'g',
    ]);
  });

  testWidgets('collapsed groups show their header only', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpGrid(tester);
    controller.groupBy('region');
    await _settle(tester);

    controller.setGroupCollapsed('North', true);
    await tester.pump();
    expect(_shown(tester), <String>[
      'East (1)',
      'e',
      'North (2)',
      'South (2)',
      'b',
      'f',
      '(blank) (2)',
      'd',
      'g',
    ]);
    await tester.pump();
    expect(controller.shownRowCount.value, 7, reason: 'rows still pass');

    final SemanticsNode north = tester.getSemantics(
      find.bySemanticsLabel('North, 2 rows'),
    );
    expect(north.flagsCollection.isButton, isTrue);
    expect(north.flagsCollection.isExpanded, Tristate.isFalse);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('East, 1 row'))
          .flagsCollection
          .isExpanded,
      Tristate.isTrue,
    );

    // A screen reader's tap toggles too.
    tester.semantics.tap(find.semantics.byLabel('North, 2 rows'));
    await tester.pump();
    expect(controller.isGroupCollapsed('North'), isFalse);

    // A tap on a header toggles its group.
    await tester.tap(find.text('South (2)'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(controller.isGroupCollapsed('South'), isTrue);
    expect(find.text('b'), findsNothing);

    controller.collapseAllGroups();
    await tester.pump();
    expect(_shown(tester), _headers);

    // Groups opened after collapsing them all, the blank one by another
    // blank value.
    controller.setGroupCollapsed('South', false);
    controller.setGroupCollapsed('', false);
    controller.setGroupCollapsed('no such group', false);
    await tester.pump();
    expect(_shown(tester), <String>[
      'East (1)',
      'North (2)',
      'South (2)',
      'b',
      'f',
      '(blank) (2)',
      'd',
      'g',
    ]);

    controller.expandAllGroups();
    await tester.pump();
    expect(_shown(tester).length, 11);
    semantics.dispose();
  });

  testWidgets('filters drop rows from groups, and empty groups go', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    controller
      ..groupBy('region')
      ..filterBy('amount', const LvGridFilter.range(min: 4));
    await _settle(tester);
    expect(
      _shown(
        tester,
        headers: <String>['North (1)', 'South (1)', '(blank) (2)'],
      ),
      <String>['North (1)', 'a', 'South (1)', 'f', '(blank) (2)', 'd', 'g'],
    );
    expect(find.text('East (1)'), findsNothing);
    expect(controller.shownRowCount.value, 4);
  });

  testWidgets('rows that come, go and change move between groups', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    controller.groupBy('region');
    await _settle(tester);

    sales.add(_Sale('h', 'East', 8));
    controller.rowsInserted(7, 1);
    await _settle(tester);
    expect(find.text('East (2)'), findsOneWidget);
    expect(
      _shown(tester, headers: <String>['East (2)', 'North (2)']).sublist(0, 4),
      <String>['East (2)', 'e', 'h', 'North (2)'],
    );

    sales.removeAt(0); // a, from North
    controller.rowsRemoved(0, 1);
    await _settle(tester);
    expect(find.text('North (1)'), findsOneWidget);

    sales[0] = _Sale('b', 'East', 2); // b moves from South to East
    controller.rowChanged(0);
    await _settle(tester);
    expect(find.text('East (3)'), findsOneWidget);
    expect(find.text('South (1)'), findsOneWidget);

    controller.setGroupCollapsed('East', true);
    sales.add(_Sale('i', 'East', 9));
    controller.rowsInserted(sales.length - 1, 1);
    await _settle(tester);
    expect(find.text('East (4)'), findsOneWidget);
    expect(find.text('i'), findsNothing, reason: 'its group stays collapsed');
    expect(tester.takeException(), isNull);
  });

  testWidgets('keys move onto group headers and open and close them', (
    WidgetTester tester,
  ) async {
    await pumpGrid(
      tester,
      selection: const LvGridSelectionBehavior(
        mode: LvGridSelectionMode.multiple,
      ),
    );
    controller.groupBy('region');
    await _settle(tester);

    await tester.tap(find.text('a'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(controller.selectedRows, <int>[0]);

    // Up from a reaches North's header; Space closes it, Enter opens it.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(controller.isGroupCollapsed('North'), isTrue);
    expect(controller.selectedRows, <int>[0], reason: 'selection is kept');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(controller.isGroupCollapsed('North'), isFalse);

    // Left closes, Right opens.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(controller.isGroupCollapsed('North'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(controller.isGroupCollapsed('North'), isFalse);
    await tester.pump();

    // Down to c, a data row again: Space selects it.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(controller.selectedRows, <int>[0, 2]);

    // Shift with Down past South's header selects b and no header.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(controller.selectedRows, <int>[1, 2]);

    // Ctrl+A selects every data row.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(controller.selectedRows, <int>[0, 1, 2, 3, 4, 5, 6]);

    // Focus on b, in South: closing South puts focus on its header, so
    // Space opens it again.
    controller.setGroupCollapsed('South', true);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(controller.isGroupCollapsed('South'), isFalse);

    // A filter hides the group with focus: focus is on the first group's
    // header, and Space closes that one.
    controller.filterBy('region', const LvGridFilter.values(<Object?>{'East'}));
    await _settle(tester);
    expect(find.text('East (1)'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(controller.isGroupCollapsed('East'), isTrue);
    expect(controller.isGroupCollapsed('South'), isFalse);
    controller.clearFilters();
    await _settle(tester);

    // Ungrouped, focus goes to the first row, and keys work as before.
    controller.clearGroup();
    await _settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a group header spans the grid and stays as it scrolls aside', (
    WidgetTester tester,
  ) async {
    final ScrollController horizontal = ScrollController();
    addTearDown(horizontal.dispose);
    await pumpGrid(tester, width: 300, horizontal: horizontal);
    controller.groupBy('region');
    await _settle(tester);

    Finder box(String label) => find
        .ancestor(of: find.text(label), matching: find.byType(ColoredBox))
        .first;
    const LvGridThemeData theme = LvGridThemeData();
    expect(
      tester.widget<ColoredBox>(box('North (2)')).color,
      theme.groupHeaderColor,
    );
    expect(tester.getSize(box('North (2)')), const Size(600, 36));
    final Offset before = tester.getTopLeft(find.text('North (2)'));
    horizontal.jumpTo(200);
    await tester.pump();
    expect(tester.getTopLeft(find.text('North (2)')), before);
    expect(tester.getTopLeft(box('North (2)')).dx, 0);

    // Taps anywhere along it reach it, past the pinned edge too.
    await tester.tapAt(
      tester.getTopRight(box('North (2)')) + const Offset(-20, 10),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    expect(controller.isGroupCollapsed('North'), isTrue);

    // Narrower columns: the header is as wide as they are.
    await pumpGrid(tester, width: 100);
    await tester.pump();
    expect(tester.getSize(box('South (2)')).width, 300);
  });

  testWidgets('content-sized rows: group headers keep the fixed height', (
    WidgetTester tester,
  ) async {
    sales[0] = _Sale('a ${'long word ' * 12}', 'North', 5);
    await pumpGrid(tester, rowSizing: LvGridRowSizing.content);
    controller.groupBy('region');
    await _settle(tester);
    final double north = tester.getTopLeft(find.text('North (2)')).dy;
    final double south = tester.getTopLeft(find.text('South (2)')).dy;
    final double tall = tester.getSize(find.textContaining('long word')).height;
    // North's header, the tall row a, and c, each with its own height.
    expect(south - north, greaterThan(3 * 36));
    expect(tall, greaterThan(36));
    expect(
      tester.getTopLeft(find.text('North (2)')).dy -
          tester.getTopLeft(find.text('e')).dy,
      36,
    );

    controller.setGroupCollapsed('North', true);
    await tester.pump();
    expect(
      tester.getTopLeft(find.text('South (2)')).dy -
          tester.getTopLeft(find.text('North (2)')).dy,
      36,
    );
  });

  testWidgets('many rows are grouped between frames', (
    WidgetTester tester,
  ) async {
    // Over 32,768 rows, values are read in more than one chunk.
    final List<int> rows = <int>[for (int i = 0; i < 40000; i++) i];
    await tester.pumpWidget(
      _host(
        LvDataGrid<int>(
          rows: rows,
          controller: controller,
          columns: <LvGridColumn<int, Object?>>[
            LvGridColumn<int, int>(id: 'n', label: 'N', value: (int n) => n),
            LvGridColumn<int, String>(
              id: 'kind',
              label: 'Kind',
              value: (int n) => const <String>['x', 'y', 'z'][n % 3],
            ),
          ],
        ),
      ),
    );
    controller.groupBy('kind');
    // Chunks yield to a zero timer, or to a 1 ms one while a frame waits,
    // which only a pump with a duration runs in a test.
    for (int i = 0; i < 50 && find.text('x (13334)').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 1));
      await _settle(tester);
    }
    expect(find.text('x (13334)'), findsOneWidget);
    controller.collapseAllGroups();
    await tester.pump();
    expect(find.text('y (13333)'), findsOneWidget);
    expect(find.text('z (13333)'), findsOneWidget);
    expect(controller.shownRowCount.value, 40000);
  });
}
