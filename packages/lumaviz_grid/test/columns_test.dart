import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart'
    show CustomSemanticsAction, SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

class _Item {
  const _Item(this.name, this.city, this.amount, this.note);

  final String name;
  final String city;
  final double amount;
  final String note;
}

const String _long = 'a name much longer than its column';

List<_Item> _items() => <_Item>[
  for (int i = 0; i < 300; i++)
    _Item(
      i == 1 ? _long : 'n$i',
      'c$i',
      i + 0.5,
      i == 0 ? 'a note that wraps over several lines when narrow' : 'x$i',
    ),
  // Far below the screen: a fit doesn't measure it.
  const _Item('$_long and longer still, far longer', 'c', 0, 'x'),
];

Widget _host(Widget grid) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 600, height: 400, child: grid),
  ),
);

List<LvGridColumn<_Item, Object?>> _columns({
  bool resizable = true,
  bool reorderable = true,
  double minWidth = 40,
  double maxWidth = double.infinity,
  int? noteLines = 1,
}) => <LvGridColumn<_Item, Object?>>[
  LvGridColumn<_Item, String>(
    id: 'name',
    label: 'Name',
    width: 100,
    minWidth: minWidth,
    maxWidth: maxWidth,
    resizable: resizable,
    value: (_Item i) => i.name,
  ),
  LvGridColumn<_Item, String>(
    id: 'city',
    label: 'City',
    width: 100,
    reorderable: reorderable,
    value: (_Item i) => i.city,
  ),
  LvGridColumn<_Item, double>(
    id: 'amount',
    label: 'Amount',
    width: 100,
    value: (_Item i) => i.amount,
  ),
  LvGridColumn<_Item, String>(
    id: 'note',
    label: 'Note',
    width: 100,
    maxLines: noteLines,
    value: (_Item i) => i.note,
  ),
];

const List<String> _labels = <String>['Name', 'City', 'Amount', 'Note'];

/// The headers, from left to right.
List<String> _order(WidgetTester tester) {
  final List<String> shown = <String>[
    for (final String label in _labels)
      if (find.text(label).evaluate().isNotEmpty) label,
  ];
  shown.sort(
    (String a, String b) => tester
        .getTopLeft(find.text(a))
        .dx
        .compareTo(tester.getTopLeft(find.text(b)).dx),
  );
  return shown;
}

/// Where a header's text starts.
double _x(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dx;

/// A point on the header row, [x] from the grid's left.
Offset _onHeader(double x) => Offset(x, 20);

Future<void> _mouseDrag(WidgetTester tester, Offset from, double by) async {
  final TestGesture gesture = await tester.startGesture(
    from,
    kind: PointerDeviceKind.mouse,
  );
  for (int i = 0; i < 10; i++) {
    await gesture.moveBy(Offset(by / 10, 0));
    await tester.pump();
  }
  await gesture.up();
  await tester.pump();
}

void main() {
  late LvGridController controller;

  setUp(() => controller = LvGridController());
  tearDown(() => controller.dispose());

  Future<void> pumpGrid(
    WidgetTester tester, {
    List<LvGridColumn<_Item, Object?>>? columns,
    int pinned = 0,
    LvGridRowSizing rowSizing = LvGridRowSizing.fixed,
  }) => tester.pumpWidget(
    _host(
      LvDataGrid<_Item>(
        rows: _items(),
        columns: columns ?? _columns(),
        controller: controller,
        pinnedColumns: pinned,
        rowSizing: rowSizing,
      ),
    ),
  );

  test('the controller keeps widths and an order by column id', () {
    int notified = 0;
    controller.addListener(() => notified++);

    controller.setColumnWidth('name', 150);
    controller.setColumnWidth('name', 150);
    expect(controller.columnWidths, <String, double>{'name': 150});
    expect(notified, 1, reason: 'the same width again changes nothing');
    expect(() => controller.columnWidths['city'] = 1, throwsUnsupportedError);
    controller.setColumnWidth('city', 80);
    controller.clearColumnWidth('name');
    expect(controller.columnWidths, <String, double>{'city': 80});
    controller.clearColumnWidths();
    controller.clearColumnWidths();
    expect(controller.columnWidths, isEmpty);
    expect(notified, 4);

    expect(controller.columnOrder, isNull);
    final List<String> order = <String>['city', 'name'];
    controller.columnOrder = order;
    order.add('note');
    expect(controller.columnOrder, <String>['city', 'name']);
    controller.columnOrder = <String>['city', 'name'];
    expect(notified, 5, reason: 'the same order again changes nothing');
    controller.columnOrder = null;
    expect(controller.columnOrder, isNull);
    expect(notified, 6);
  });

  testWidgets('columns show in the controller order, on their side of the '
      'pinned columns', (WidgetTester tester) async {
    await pumpGrid(tester, pinned: 1);
    expect(_order(tester), _labels);

    // Name stays pinned; ids the grid lacks are passed over, and columns
    // the order leaves out come after the others.
    controller.columnOrder = <String>['amount', 'name', 'ghost'];
    await tester.pump();
    expect(_order(tester), <String>['Name', 'Amount', 'City', 'Note']);
    // Cells follow their header.
    expect(_x(tester, '0.5'), _x(tester, 'Amount'));
    expect(_x(tester, 'c0'), _x(tester, 'City'));

    controller.columnOrder = null;
    await tester.pump();
    expect(_order(tester), _labels);
  });

  testWidgets('the indexed form reads cells by the app column index', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvDataGrid.indexed(
          rowCount: 3,
          controller: controller,
          columns: const <LvGridColumn<Object?, Object?>>[
            LvGridColumn<Object?, String>(id: 'a', label: 'A', width: 100),
            LvGridColumn<Object?, String>(id: 'b', label: 'B', width: 100),
            LvGridColumn<Object?, String>(id: 'c', label: 'C', width: 100),
          ],
          cellValue: (int row, int column) => 'r$row c$column',
        ),
      ),
    );
    controller.columnOrder = <String>['c', 'a', 'b'];
    await tester.pump();
    expect(_x(tester, 'C'), lessThan(_x(tester, 'A')));
    expect(_x(tester, 'r0 c2'), _x(tester, 'C'));
    expect(_x(tester, 'r0 c0'), _x(tester, 'A'));
  });

  testWidgets('widths from the controller stay within minWidth and maxWidth', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester, columns: _columns(minWidth: 60, maxWidth: 200));
    final double city = _x(tester, 'City');

    controller.setColumnWidth('name', 150);
    await tester.pump();
    expect(_x(tester, 'City'), city + 50);
    controller.setColumnWidth('name', 500);
    await tester.pump();
    expect(_x(tester, 'City'), city + 100);
    controller.setColumnWidth('name', 10);
    await tester.pump();
    expect(_x(tester, 'City'), city - 40);
    controller.clearColumnWidths();
    await tester.pump();
    expect(_x(tester, 'City'), city);

    // The app's own width may be outside them.
    await pumpGrid(
      tester,
      columns: <LvGridColumn<_Item, Object?>>[
        LvGridColumn<_Item, String>(
          id: 'name',
          label: 'Name',
          width: 30,
          value: (_Item i) => i.name,
        ),
        ..._columns().skip(1),
      ],
    );
    expect(_x(tester, 'City') - _x(tester, 'Name'), 30);
  });

  testWidgets("dragging a header's end edge resizes its column", (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    final double city = _x(tester, 'City');

    await _mouseDrag(tester, _onHeader(97), 50);
    expect(controller.columnWidths['name'], 150);
    expect(_x(tester, 'City'), city + 50);
    expect(controller.sort, isNull, reason: 'the edge does not sort');

    // Not below minWidth.
    await _mouseDrag(tester, _onHeader(147), -200);
    expect(controller.columnWidths['name'], 40);

    // On touch too.
    await tester.dragFrom(_onHeader(37), const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(controller.columnWidths['name'], 100);
  });

  testWidgets('a column that is not resizable has no edge to drag', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester, columns: _columns(resizable: false));
    await _mouseDrag(tester, _onHeader(97), 40);
    expect(controller.columnWidths, isEmpty);
    expect(_order(tester), _labels);
  });

  testWidgets('a double-click on the edge fits the column to its widest cell '
      'on screen and its header', (WidgetTester tester) async {
    await pumpGrid(tester);
    Future<void> doubleTap() async {
      await tester.tapAt(_onHeader(97), kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(_onHeader(97), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
    }

    await doubleTap();
    final EdgeInsetsGeometry padding = LvTheme.of(
      tester.element(find.text(_long)),
    ).grid.cellPadding;
    final double text = tester
        .renderObject<RenderBox>(find.text(_long))
        .getMaxIntrinsicWidth(double.infinity);
    expect(
      controller.columnWidths['name'],
      (text + padding.horizontal).ceilToDouble(),
    );
    expect(controller.sort, isNull, reason: 'the edge does not sort');

    // Within maxWidth.
    await pumpGrid(tester, columns: _columns(maxWidth: 90));
    controller.clearColumnWidths();
    await tester.pump();
    await doubleTap();
    expect(controller.columnWidths['name'], 90);
  });

  testWidgets('dragging a header with a mouse moves its column, on its side '
      'of the pinned columns', (WidgetTester tester) async {
    await pumpGrid(tester, pinned: 1);

    // City, from its middle, past the middle of Amount.
    await _mouseDrag(tester, _onHeader(150), 180);
    expect(_order(tester), <String>['Name', 'Amount', 'City', 'Note']);
    expect(controller.columnOrder, <String>['name', 'amount', 'city', 'note']);
    expect(controller.sort, isNull, reason: 'a drag does not sort');

    // Over the pinned column, it goes no further than the first place after
    // it.
    await _mouseDrag(tester, _onHeader(250), -240);
    expect(_order(tester), <String>['Name', 'City', 'Amount', 'Note']);

    // The pinned column stays.
    await _mouseDrag(tester, _onHeader(50), 300);
    expect(_order(tester), <String>['Name', 'City', 'Amount', 'Note']);
  });

  testWidgets('the dragged header is marked, and a line shows where it goes', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    ColoredBox? mark() => tester
        .widgetList<ColoredBox>(
          find.ancestor(
            of: find.text('City'),
            matching: find.byType(ColoredBox),
          ),
        )
        .firstOrNull;
    expect(mark(), isNull);

    final TestGesture gesture = await tester.startGesture(
      _onHeader(150),
      kind: PointerDeviceKind.mouse,
    );
    for (int i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(18, 0));
      await tester.pump();
    }
    final LvGridThemeData theme = LvTheme.of(tester.element(find.text('City')))
        .grid;
    expect(mark()?.color, theme.selectionColor);
    // The line sits on the edge after Amount.
    expect(
      find.byType(LvDataGrid<_Item>),
      paints..something(
        (Symbol method, List<dynamic> args) =>
            method == #drawRect &&
            args[0] == const Rect.fromLTWH(299, 0, 2, 400) &&
            (args[1] as Paint).color.toARGB32() == theme.focusColor.toARGB32(),
      ),
    );
    await gesture.up();
    await tester.pump();
    expect(mark(), isNull);
    expect(_order(tester), <String>['Name', 'Amount', 'City', 'Note']);
  });

  testWidgets('on touch, a header moves after a long press', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);

    // A quick drag doesn't move it.
    await tester.dragFrom(_onHeader(150), const Offset(180, 0));
    await tester.pumpAndSettle();
    expect(_order(tester), _labels);

    final TestGesture gesture = await tester.startGesture(_onHeader(150));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    for (int i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
    }
    await gesture.up();
    await tester.pump();
    expect(_order(tester), <String>['Name', 'Amount', 'City', 'Note']);
  });

  testWidgets('a column that is not reorderable stays in place', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester, columns: _columns(reorderable: false));
    await _mouseDrag(tester, _onHeader(150), 180);
    expect(_order(tester), _labels);
    // Others still move past it.
    await _mouseDrag(tester, _onHeader(250), -180);
    expect(_order(tester), <String>['Name', 'Amount', 'City', 'Note']);
  });

  testWidgets('keys move and resize the column with focus, and focus stays '
      'on it', (WidgetTester tester) async {
    await pumpGrid(tester);
    await tester.tap(find.text('c0'));
    await tester.pump();

    Future<void> press(
      LogicalKeyboardKey key,
      List<LogicalKeyboardKey> mods,
    ) async {
      for (final LogicalKeyboardKey mod in mods) {
        await tester.sendKeyDownEvent(mod);
      }
      await tester.sendKeyEvent(key);
      for (final LogicalKeyboardKey mod in mods.reversed) {
        await tester.sendKeyUpEvent(mod);
      }
      await tester.pump();
    }

    const List<LogicalKeyboardKey> move = <LogicalKeyboardKey>[
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.shiftLeft,
    ];
    await press(LogicalKeyboardKey.arrowRight, move);
    expect(_order(tester), <String>['Name', 'Amount', 'City', 'Note']);
    await press(LogicalKeyboardKey.arrowRight, move);
    expect(_order(tester), <String>['Name', 'Amount', 'Note', 'City']);
    await press(LogicalKeyboardKey.arrowRight, move);
    expect(_order(tester), <String>['Name', 'Amount', 'Note', 'City']);

    // Focus went with City.
    await press(LogicalKeyboardKey.arrowRight, <LogicalKeyboardKey>[
      LogicalKeyboardKey.altLeft,
    ]);
    expect(controller.columnWidths, <String, double>{'city': 116});
    await press(LogicalKeyboardKey.arrowLeft, <LogicalKeyboardKey>[
      LogicalKeyboardKey.altLeft,
    ]);
    expect(controller.columnWidths, <String, double>{'city': 100});

    await press(LogicalKeyboardKey.arrowLeft, <LogicalKeyboardKey>[
      LogicalKeyboardKey.metaLeft,
      LogicalKeyboardKey.shiftLeft,
    ]);
    expect(_order(tester), <String>['Name', 'Amount', 'City', 'Note']);
  });

  testWidgets('screen readers can move, resize and fit a column', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpGrid(tester, pinned: 1);
    void act(String label, String action) => tester.semantics.customAction(
      find.semantics.byLabel(label),
      CustomSemanticsAction(label: action),
    );

    act('City', 'Move column right');
    await tester.pump();
    expect(_order(tester), <String>['Name', 'Amount', 'City', 'Note']);
    act('City', 'Move column left');
    await tester.pump();
    expect(_order(tester), _labels);

    act('City', 'Widen column');
    await tester.pump();
    expect(controller.columnWidths['city'], 116);
    act('City', 'Narrow column');
    act('Name', 'Fit column to its content');
    await tester.pump();
    expect(controller.columnWidths['city'], 100);
    expect(controller.columnWidths['name'], greaterThan(100));

    // City can't move left past the pinned column.
    final SemanticsNode city = tester.getSemantics(find.text('City'));
    final List<int> ids = city.getSemanticsData().customSemanticsActionIds!;
    expect(
      ids,
      isNot(
        contains(
          CustomSemanticsAction.getIdentifier(
            const CustomSemanticsAction(label: 'Move column left'),
          ),
        ),
      ),
    );
    semantics.dispose();
  });

  testWidgets('narrowing a column of wrapped text makes content-sized rows '
      'taller', (WidgetTester tester) async {
    await pumpGrid(
      tester,
      rowSizing: LvGridRowSizing.content,
      columns: _columns(noteLines: null),
    );
    final double before = tester.getTopLeft(find.text('n2')).dy;
    controller.setColumnWidth('note', 60);
    await tester.pump();
    expect(tester.getTopLeft(find.text('n2')).dy, greaterThan(before));
    controller.clearColumnWidths();
    await tester.pump();
    expect(tester.getTopLeft(find.text('n2')).dy, before);
  });

  testWidgets('a moved column sorts, filters and keeps its id', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    controller.columnOrder = <String>['amount', 'name', 'city', 'note'];
    await tester.pump();
    await tester.tap(find.text('City'));
    await tester.pump();
    expect(controller.sort, const LvGridSort('city'));

    // Its filter reads its own values, now in the third place.
    controller.filterBy(
      'city',
      const LvGridFilter.text('c12', match: LvGridTextMatch.equals),
    );
    await tester.pumpAndSettle();
    expect(controller.shownRowCount.value, 1);
    expect(_x(tester, 'c12'), _x(tester, 'City'));
    expect(_x(tester, 'n12'), _x(tester, 'Name'));
  });
}
