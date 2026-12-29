import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

class _Row {
  _Row(this.id, this.kind);

  final int id;
  final String kind;
}

List<_Row> _rows(int n, {String Function(int i)? kind}) => <_Row>[
  for (int i = 0; i < n; i++) _Row(i, kind?.call(i) ?? 'k'),
];

List<LvGridColumn<_Row, Object?>> _columns() => <LvGridColumn<_Row, Object?>>[
  LvGridColumn<_Row, String>(
    id: 'name',
    label: 'Name',
    value: (_Row r) => 'r${r.id}',
  ),
  LvGridColumn<_Row, int>(id: 'id', label: 'Id', value: (_Row r) => r.id),
  LvGridColumn<_Row, String>(
    id: 'kind',
    label: 'Kind',
    value: (_Row r) => r.kind,
  ),
];

Widget _host(Widget child, {double height = 400}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 600, height: height, child: child),
  ),
);

/// The names and group headers on screen below the header and inside the
/// grid's [height], top to bottom. Cells scrolled under the header are
/// still built, so they are left out.
List<String> _shown(WidgetTester tester, {double height = 400}) {
  final RegExp shown = RegExp(r'^(r\d+|[a-z] \(\d+\))$');
  final List<(double, String)> found = <(double, String)>[
    for (final Element e
        in find
            .byWidgetPredicate(
              (Widget w) => w is Text && shown.hasMatch(w.data ?? ''),
            )
            .evaluate())
      if (tester.getTopLeft(find.byWidget(e.widget)).dy case final double y
          when y >= 40 && y < height)
        (y, (e.widget as Text).data!),
  ]..sort(((double, String) a, (double, String) b) => a.$1.compareTo(b.$1));
  return <String>[for (final (double, String) f in found) f.$2];
}

List<String> _names(Iterable<int> ids) => <String>[
  for (final int i in ids) 'r$i',
];

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

Future<String> _export(
  WidgetTester tester,
  LvGridController controller, {
  bool pageOnly = false,
}) async {
  String? text;
  unawaited(
    controller.csv(pageOnly: pageOnly).join().then((String t) => text = t),
  );
  for (int i = 0; i < 100 && text == null; i++) {
    await tester.pump();
  }
  return text!;
}

void main() {
  late List<_Row> rows;
  late LvGridController controller;

  setUp(() {
    rows = _rows(23);
    controller = LvGridController();
  });

  tearDown(() => controller.dispose());

  Widget grid({
    int frozen = 0,
    double height = 400,
    LvGridSelectionBehavior? selection,
    ScrollController? vertical,
  }) => _host(
    LvDataGrid<_Row>(
      rows: rows,
      columns: _columns(),
      controller: controller,
      frozenRows: frozen,
      selection: selection,
      verticalController: vertical,
    ),
    height: height,
  );

  testWidgets('shows one page at a time', (WidgetTester tester) async {
    controller.pageSize = 5;
    await tester.pumpWidget(grid());
    expect(_shown(tester), _names(<int>[0, 1, 2, 3, 4]));
    await tester.pump();
    expect(controller.pageCount.value, 5);
    expect(controller.shownRowCount.value, 23, reason: 'every page counts');

    controller.nextPage();
    await tester.pump();
    expect(controller.page, 1);
    expect(_shown(tester), _names(<int>[5, 6, 7, 8, 9]));

    controller.lastPage();
    await tester.pump();
    expect(_shown(tester), _names(<int>[20, 21, 22]));
    controller.nextPage();
    expect(controller.page, 4, reason: 'there is no page after the last');

    // A page past the last shows the last, and the controller hears so.
    controller.page = 9;
    await tester.pump();
    expect(_shown(tester), _names(<int>[20, 21, 22]));
    await tester.pump();
    expect(controller.page, 4);

    controller.previousPage();
    await tester.pump();
    expect(_shown(tester), _names(<int>[15, 16, 17, 18, 19]));

    controller.pageSize = null;
    await tester.pump();
    expect(_shown(tester).take(3), _names(<int>[0, 1, 2]));
    await tester.pump();
    expect(controller.pageCount.value, 1);
    expect(controller.page, 0);
  });

  testWidgets('a new view goes back to the first page; changed rows do not', (
    WidgetTester tester,
  ) async {
    controller.pageSize = 5;
    await tester.pumpWidget(grid());
    await tester.pump();

    controller.page = 2;
    controller.sortBy('id', ascending: false);
    expect(controller.page, 0);
    await _settle(tester);
    expect(_shown(tester), _names(<int>[22, 21, 20, 19, 18]));

    controller
      ..clearSort()
      ..page = 2;
    await _settle(tester);
    expect(_shown(tester), _names(<int>[10, 11, 12, 13, 14]));
    rows.insert(0, _Row(99, 'k'));
    controller.rowsInserted(0, 1);
    await tester.pump();
    expect(controller.page, 2);
    expect(_shown(tester), _names(<int>[9, 10, 11, 12, 13]));

    for (final void Function() change in <void Function()>[
      () => controller.filterBy('kind', const LvGridFilter.text('k')),
      () => controller.search = 'r1',
      () => controller.groupBy('kind'),
      () => controller.pageSize = 4,
    ]) {
      controller.page = 1;
      change();
      expect(controller.page, 0);
    }

    // Rows removed from the end take the last page with them.
    controller
      ..clearGroup()
      ..clearFilters()
      ..search = ''
      ..pageSize = 5;
    await _settle(tester);
    controller.page = 4;
    await tester.pump();
    rows.removeRange(10, 24);
    controller.rowsRemoved(10, 14);
    await _settle(tester);
    expect(controller.pageCount.value, 2);
    expect(controller.page, 1);
    expect(_shown(tester), _names(<int>[4, 5, 6, 7, 8]));
  });

  testWidgets('grouped, a header counts as a row; collapsed rows take none', (
    WidgetTester tester,
  ) async {
    rows = _rows(9, kind: (int i) => i < 3 ? 'a' : (i < 6 ? 'b' : 'c'));
    controller
      ..pageSize = 4
      ..groupBy('kind');
    await tester.pumpWidget(grid());
    await _settle(tester);
    expect(_shown(tester), <String>['a (3)', 'r0', 'r1', 'r2']);
    expect(controller.pageCount.value, 3);
    controller.page = 2;
    await tester.pump();
    expect(_shown(tester), <String>['c (3)', 'r6', 'r7', 'r8']);

    controller
      ..page = 0
      ..setGroupCollapsed('a', true);
    await tester.pump();
    expect(_shown(tester), <String>['a (3)', 'b (3)', 'r3', 'r4']);
    controller.page = 2;
    await tester.pump();
    expect(_shown(tester), <String>['r8']);
    await tester.pump();
    expect(controller.pageCount.value, 3);

    // The export takes every row of every page, or the page's data rows.
    expect(
      (await _export(tester, controller)).split('\r\n'),
      hasLength(11),
      reason: 'a header line, nine rows and the end',
    );
    controller.page = 0;
    await tester.pump();
    expect(
      await _export(tester, controller, pageOnly: true),
      'Name,Id,Kind\r\nr3,3,b\r\nr4,4,b\r\n',
    );
  });

  testWidgets('frozen rows are the first rows of the page', (
    WidgetTester tester,
  ) async {
    controller.pageSize = 10;
    final ScrollController vertical = ScrollController();
    addTearDown(vertical.dispose);
    // The header and about four rows fit.
    await tester.pumpWidget(grid(frozen: 1, height: 200, vertical: vertical));
    controller.page = 1;
    await tester.pump();
    expect(_shown(tester, height: 200).first, 'r10');
    vertical.jumpTo(vertical.position.maxScrollExtent);
    await tester.pump();
    final List<String> shown = _shown(tester, height: 200);
    expect(shown.first, 'r10');
    expect(shown.last, 'r19');
    expect(shown, isNot(contains('r11')));

    // Another page starts at its top.
    controller.nextPage();
    await tester.pump();
    expect(vertical.offset, 0);
    expect(_shown(tester, height: 200).take(2), _names(<int>[20, 21]));
  });

  testWidgets('Ctrl+A selects the rows of the page', (
    WidgetTester tester,
  ) async {
    controller
      ..pageSize = 5
      ..page = 1;
    await tester.pumpWidget(
      grid(
        selection: const LvGridSelectionBehavior(
          mode: LvGridSelectionMode.multiple,
        ),
      ),
    );
    await tester.tap(find.text('r6'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(controller.selectedRows, <int>[5, 6, 7, 8, 9]);
  });

  testWidgets('the indexed form pages too', (WidgetTester tester) async {
    controller.pageSize = 3;
    await tester.pumpWidget(
      _host(
        LvDataGrid<Never>.indexed(
          rowCount: 7,
          cellValue: (int row, int column) => 'r$row',
          controller: controller,
          columns: <LvGridColumn<Never, Object?>>[
            const LvGridColumn<Never, String>(id: 'name', label: 'Name'),
          ],
        ),
      ),
    );
    controller.page = 2;
    await tester.pump();
    expect(_shown(tester), _names(<int>[6]));
  });

  group('LvGridPager', () {
    Widget paged({LvGridPagerLabel? label, TextDirection? direction}) =>
        Directionality(
          textDirection: direction ?? TextDirection.ltr,
          child: Column(
            children: <Widget>[
              SizedBox(
                height: 300,
                child: LvDataGrid<_Row>(
                  rows: rows,
                  columns: _columns(),
                  controller: controller,
                ),
              ),
              LvGridPager(controller: controller, label: label),
            ],
          ),
        );

    Finder button(String label) => find.bySemanticsLabel(label);

    testWidgets('turns the pages, and stays at the ends', (
      WidgetTester tester,
    ) async {
      controller.pageSize = 5;
      await tester.pumpWidget(paged());
      await tester.pump();
      expect(find.text('Page 1 of 5'), findsOneWidget);

      await tester.tap(button('Next page'));
      await tester.pump();
      expect(find.text('Page 2 of 5'), findsOneWidget);
      expect(_shown(tester, height: 300).first, 'r5');

      await tester.tap(button('Last page'));
      await tester.pump();
      expect(find.text('Page 5 of 5'), findsOneWidget);
      await tester.tap(button('Next page'));
      await tester.pump();
      expect(controller.page, 4);

      await tester.tap(button('Previous page'));
      await tester.pump();
      expect(find.text('Page 4 of 5'), findsOneWidget);
      await tester.tap(button('First page'));
      await tester.pump();
      expect(find.text('Page 1 of 5'), findsOneWidget);
      await tester.tap(button('Previous page'));
      await tester.pump();
      expect(controller.page, 0);

      // Fewer rows, fewer pages.
      controller.filterBy('id', const LvGridFilter.range(max: 6));
      await _settle(tester);
      expect(find.text('Page 1 of 2'), findsOneWidget);
    });

    testWidgets('keys press its buttons; screen readers hear them', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      controller.pageSize = 5;
      await tester.pumpWidget(paged());
      await tester.pump();

      SemanticsNode node(String label) => tester.getSemantics(button(label));
      expect(node('Next page').flagsCollection.isButton, isTrue);
      expect(node('Next page').flagsCollection.isEnabled, Tristate.isTrue);
      expect(node('First page').flagsCollection.isEnabled, Tristate.isFalse);
      expect(
        tester
            .getSemantics(find.text('Page 1 of 5'))
            .flagsCollection
            .isLiveRegion,
        isTrue,
      );

      // A screen reader's tap presses it.
      tester.semantics.tap(find.semantics.byLabel('Next page'));
      await tester.pump();
      expect(controller.page, 1);

      // Enter and Space, on the button with focus.
      Focus.of(
        tester.element(
          find.descendant(
            of: button('Next page'),
            matching: find.byType(GestureDetector),
          ),
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(controller.page, 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(controller.page, 4);
      // At the end it keeps focus, and does nothing.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(controller.page, 4);
      expect(node('Next page').flagsCollection.isEnabled, Tristate.isFalse);
      expect(node('Next page').flagsCollection.isFocused, Tristate.isTrue);
      // The keyboard shows where focus is.
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).border != null,
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('takes a label of the app\'s, and mirrors right to left', (
      WidgetTester tester,
    ) async {
      controller.pageSize = 10;
      await tester.pumpWidget(
        paged(
          label: (int page, int count) => '${page + 1} / $count',
          direction: TextDirection.rtl,
        ),
      );
      await tester.pump();
      expect(find.text('1 / 3'), findsOneWidget);
      // The first page is at the start, which is on the right.
      expect(
        tester.getCenter(button('First page')).dx,
        greaterThan(tester.getCenter(button('Last page')).dx),
      );
      expect(
        tester.getCenter(button('Previous page')).dx,
        greaterThan(tester.getCenter(button('Next page')).dx),
      );
    });
  });
}
