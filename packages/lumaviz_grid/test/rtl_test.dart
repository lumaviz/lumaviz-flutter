import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

// A right-to-left grid: the columns run from the right edge, and what the
// grid draws, hit tests and keys follow the screen. The left-to-right
// tests in the other files stay as they are.

class _Item {
  const _Item(this.name, this.city, this.amount, this.kind);

  final String name;
  final String city;
  final double amount;
  final String kind;
}

List<_Item> _items() => <_Item>[
  for (int i = 0; i < 300; i++) _Item('n$i', 'c$i', i + 0.5, i < 2 ? 'x' : 'y'),
];

/// The grid's width: a column 100 wide at place `p` from the start spans
/// `500 - 100p` to `600 - 100p` on screen while nothing scrolls.
const double _width = 600;

const LvGridThemeData _lines = LvGridThemeData(
  gridLineColor: Color(0xFF000000),
);

Widget _host(Widget grid, {LvGridThemeData? theme}) => Directionality(
  textDirection: TextDirection.rtl,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: _width,
      height: 400,
      child: theme == null
          ? grid
          : LvTheme(
              data: LvThemeData(grid: theme),
              child: grid,
            ),
    ),
  ),
);

/// Name, City, Amount and Note, then [extra] more, all 100 wide.
List<LvGridColumn<_Item, Object?>> _columns({int extra = 0}) =>
    <LvGridColumn<_Item, Object?>>[
      LvGridColumn<_Item, String>(
        id: 'name',
        label: 'Name',
        width: 100,
        value: (_Item i) => i.name,
      ),
      LvGridColumn<_Item, String>(
        id: 'city',
        label: 'City',
        width: 100,
        value: (_Item i) => i.city,
      ),
      LvGridColumn<_Item, double>(
        id: 'amount',
        label: 'Amount',
        width: 100,
        value: (_Item i) => i.amount,
      ),
      LvGridColumn<_Item, String>(
        id: 'kind',
        label: 'Kind',
        width: 100,
        value: (_Item i) => i.kind,
      ),
      for (int e = 0; e < extra; e++)
        LvGridColumn<_Item, String>(
          id: 'e$e',
          label: 'E$e',
          width: 100,
          value: (_Item i) => '${i.name}-$e',
        ),
    ];

double _center(WidgetTester tester, String text) =>
    tester.getCenter(find.text(text)).dx;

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

Future<void> _press(
  WidgetTester tester,
  LogicalKeyboardKey key, [
  List<LogicalKeyboardKey> mods = const <LogicalKeyboardKey>[],
]) async {
  for (final LogicalKeyboardKey mod in mods) {
    await tester.sendKeyDownEvent(mod);
  }
  await tester.sendKeyEvent(key);
  for (final LogicalKeyboardKey mod in mods.reversed) {
    await tester.sendKeyUpEvent(mod);
  }
  await tester.pump();
}

/// Whether the grid drew [rect] in [color], filled or as a ring.
bool _drew(
  WidgetTester tester,
  Rect rect,
  Color color, {
  PaintingStyle style = PaintingStyle.fill,
}) {
  bool found = false;
  expect(
    find.byType(LvDataGrid<_Item>),
    paints..everything((Symbol method, List<dynamic> args) {
      if (method == #drawRect &&
          args[0] == rect &&
          (args[1] as Paint).color.toARGB32() == color.toARGB32() &&
          (args[1] as Paint).style == style) {
        found = true;
      }
      return true;
    }),
  );
  return found;
}

/// The marks drawn in the header or group header holding [text], in the
/// order of their row.
Finder _marks(String text) => find.descendant(
  of: find.ancestor(of: find.text(text), matching: find.byType(Row)).first,
  matching: find.byWidgetPredicate(
    (Widget w) => w.runtimeType.toString() == '_HeaderMark',
  ),
);

/// Lets a sort, filter or grouping finish, background isolate included.
Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

void main() {
  late LvGridController controller;
  const LvGridThemeData theme = LvGridThemeData();

  setUp(() => controller = LvGridController());
  tearDown(() => controller.dispose());

  Future<void> pumpGrid(
    WidgetTester tester, {
    int pinned = 0,
    int extra = 0,
    List<LvGridHeaderGroup> headerGroups = const <LvGridHeaderGroup>[],
    LvGridSelectionBehavior? selection,
    ScrollController? horizontal,
    LvGridThemeData? theme,
  }) => tester.pumpWidget(
    _host(
      LvDataGrid<_Item>(
        rows: _items(),
        columns: _columns(extra: extra),
        controller: controller,
        pinnedColumns: pinned,
        headerGroups: headerGroups,
        selection: selection,
        horizontalController: horizontal,
      ),
      theme: theme,
    ),
  );

  testWidgets('columns run from the right edge, the pinned ones there', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester, pinned: 1, extra: 3);

    expect(_center(tester, 'Name'), inExclusiveRange(500, 600));
    expect(_center(tester, 'City'), inExclusiveRange(400, 500));
    expect(_center(tester, 'Amount'), inExclusiveRange(300, 400));
    expect(_center(tester, 'n0'), inExclusiveRange(500, 600));
    expect(_center(tester, '0.5'), inExclusiveRange(300, 400));
    // Text starts at the start edge, inside the cell's padding.
    expect(tester.getTopRight(find.text('Name')).dx, _width - 12);
    expect(tester.getTopRight(find.text('c0')).dx, 500 - 12);
  });

  testWidgets('sideways scrolling starts from the right; the pinned columns '
      'stay', (WidgetTester tester) async {
    final ScrollController horizontal = ScrollController();
    addTearDown(horizontal.dispose);
    await pumpGrid(tester, pinned: 1, extra: 3, horizontal: horizontal);

    expect(horizontal.position.axisDirection, AxisDirection.left);
    expect(horizontal.offset, 0);
    expect(horizontal.position.maxScrollExtent, 100);
    expect(_center(tester, 'E2'), lessThan(0), reason: 'past the left edge');

    horizontal.jumpTo(100);
    await tester.pump();
    expect(_center(tester, 'Amount'), inExclusiveRange(400, 500));
    expect(_center(tester, 'E2'), inExclusiveRange(0, 100));
    expect(_center(tester, 'Name'), inExclusiveRange(500, 600));

    // A drag to the right brings the columns at the end into view.
    horizontal.jumpTo(0);
    await tester.pump();
    await tester.dragFrom(const Offset(250, 200), const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(horizontal.offset, greaterThan(0));
  });

  testWidgets('header groups and their lines sit over their columns', (
    WidgetTester tester,
  ) async {
    await pumpGrid(
      tester,
      pinned: 1,
      theme: _lines,
      headerGroups: const <LvGridHeaderGroup>[
        LvGridHeaderGroup(label: 'Where', columns: <String>['city', 'amount']),
      ],
    );

    expect(_center(tester, 'Where'), closeTo(400, 0.5));
    expect(_center(tester, 'City'), inExclusiveRange(400, 500));
    const Color line = Color(0xFF000000);
    // Under the group, and at the end (left) edges of City and Amount: at
    // the group's end from the top, inside it from City's own header.
    expect(_drew(tester, const Rect.fromLTWH(300, 39, 200, 1), line), isTrue);
    expect(_drew(tester, const Rect.fromLTWH(300, 0, 1, 80), line), isTrue);
    expect(_drew(tester, const Rect.fromLTWH(400, 40, 1, 40), line), isTrue);
    // The divider after the pinned column, on its left.
    expect(
      _drew(tester, const Rect.fromLTWH(500, 0, 1, 80), theme.dividerColor),
      isTrue,
    );

    // The group's edge is on its left too: dragging it left widens Amount.
    await _mouseDrag(tester, const Offset(303, 20), -40);
    expect(controller.columnWidths, <String, double>{'amount': 140});
    await tester.pumpAndSettle();
  });

  testWidgets('a header resizes from its left edge: dragging it left widens', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    // City spans 400 to 500; its edge is on the left.
    await _mouseDrag(tester, const Offset(403, 20), -50);
    expect(controller.columnWidths['city'], 150);
    expect(_center(tester, 'Amount'), closeTo(300, 30));
    expect(tester.getTopRight(find.text('Amount')).dx, 350 - 12);
    expect(controller.sort, isNull, reason: 'the edge does not sort');

    await _mouseDrag(tester, const Offset(353, 20), 30);
    expect(controller.columnWidths['city'], 120);
    // The edge's double-click timer runs out.
    await tester.pumpAndSettle();
  });

  testWidgets('a dragged header drops on the edge under the pointer, with '
      'the line there', (WidgetTester tester) async {
    await pumpGrid(tester);
    final TestGesture gesture = await tester.startGesture(
      const Offset(450, 20),
      kind: PointerDeviceKind.mouse,
    );
    for (int i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(-25, 0));
      await tester.pump();
    }
    // The edge after Kind, 200 from the left.
    expect(
      _drew(tester, const Rect.fromLTWH(199, 0, 2, 400), theme.focusColor),
      isTrue,
    );
    await gesture.up();
    await tester.pump();
    expect(controller.columnOrder, <String>['name', 'amount', 'kind', 'city']);
    expect(_center(tester, 'City'), inExclusiveRange(200, 300));
  });

  testWidgets('the sort arrow and the funnel follow the label, on its left', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    controller
      ..sortBy('city')
      ..filterBy('city', const LvGridFilter.text('c'));
    await _settle(tester);

    final Finder marks = _marks('City');
    expect(marks, findsNWidgets(2));
    final Rect label = tester.getRect(find.text('City'));
    final Rect arrow = tester.getRect(marks.at(0));
    final Rect funnel = tester.getRect(marks.at(1));
    expect(label.right, 500 - 12);
    expect(arrow.right, lessThanOrEqualTo(label.left));
    expect(funnel.right, lessThanOrEqualTo(arrow.left));
  });

  testWidgets('group headers span the columns from the right; the chevron '
      'points left when closed, and keys follow the screen', (
    WidgetTester tester,
  ) async {
    await pumpGrid(
      tester,
      selection: const LvGridSelectionBehavior(
        mode: LvGridSelectionMode.multiple,
      ),
    );
    controller.groupBy('kind');
    await _settle(tester);

    final Finder header = find.ancestor(
      of: find.text('x (2)'),
      matching: find.byType(ColoredBox),
    );
    expect(tester.getRect(header.first), const Rect.fromLTWH(200, 40, 400, 36));
    final Finder chevron = _marks('x (2)');
    expect(tester.getRect(chevron).right, _width - 12);
    expect(
      tester.getRect(chevron).left,
      greaterThan(tester.getRect(find.text('x (2)')).right),
    );
    String shape() =>
        ((tester.widget(_marks('x (2)')) as dynamic).shape as Enum).name;
    expect(shape(), 'down');

    // From n0 up to x's header: Right, towards the start, closes it, and
    // Left opens it.
    await tester.tap(find.text('n0'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    await _press(tester, LogicalKeyboardKey.arrowUp);
    await _press(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.isGroupCollapsed('x'), isTrue);
    expect(shape(), 'left');
    await _press(tester, LogicalKeyboardKey.arrowLeft);
    expect(controller.isGroupCollapsed('x'), isFalse);
  });

  testWidgets('taps reach the cell under them, pinned over scrolled', (
    WidgetTester tester,
  ) async {
    final ScrollController horizontal = ScrollController();
    addTearDown(horizontal.dispose);
    await pumpGrid(
      tester,
      pinned: 1,
      extra: 3,
      horizontal: horizontal,
      selection: const LvGridSelectionBehavior(),
    );
    bool hits(Offset at, String text) {
      final RenderObject target = tester.renderObject(find.text(text));
      return tester
          .hitTestOnBinding(at)
          .path
          .any((HitTestEntry e) => e.target == target);
    }

    // Scrolled by a column, City sits under the pinned Name.
    horizontal.jumpTo(100);
    await tester.pump();
    final Offset name = tester.getCenter(find.text('n1'));
    expect(hits(name, 'n1'), isTrue);
    expect(hits(name, 'c1'), isFalse);
    await tester.tapAt(name, kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(controller.selectedRows, <int>[1]);

    await tester.tapAt(const Offset(450, 60), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(controller.selectedRows, <int>[0]);
  });

  testWidgets('the focus ring is drawn around the cell, and arrows move it '
      'on screen', (WidgetTester tester) async {
    await pumpGrid(tester);
    await tester.tap(find.text('c0'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    await _press(tester, LogicalKeyboardKey.arrowDown);

    bool ring(Rect rect) =>
        _drew(tester, rect, theme.focusColor, style: PaintingStyle.stroke);
    // City, row 1: 400 to 500 on screen, inside its edges.
    expect(ring(const Rect.fromLTWH(401, 77, 98, 34)), isTrue);
    // Left goes to Amount, on the left.
    await _press(tester, LogicalKeyboardKey.arrowLeft);
    expect(ring(const Rect.fromLTWH(301, 77, 98, 34)), isTrue);
    // Right twice reaches Name, at the right edge.
    await _press(tester, LogicalKeyboardKey.arrowRight);
    await _press(tester, LogicalKeyboardKey.arrowRight);
    expect(ring(const Rect.fromLTWH(501, 77, 98, 34)), isTrue);
    // Home goes to the start of the row, the same Name.
    await _press(tester, LogicalKeyboardKey.arrowLeft);
    await _press(tester, LogicalKeyboardKey.home);
    expect(ring(const Rect.fromLTWH(501, 77, 98, 34)), isTrue);
  });

  testWidgets('End brings the last column into view on the left', (
    WidgetTester tester,
  ) async {
    final ScrollController horizontal = ScrollController();
    addTearDown(horizontal.dispose);
    await pumpGrid(tester, pinned: 1, extra: 3, horizontal: horizontal);
    await tester.tap(find.text('c0'), kind: PointerDeviceKind.mouse);
    await tester.pump();

    await _press(tester, LogicalKeyboardKey.end);
    expect(horizontal.offset, 100);
    expect(_center(tester, 'E2'), inExclusiveRange(0, 100));
    // Right, towards the start, back to City brings it back into view.
    for (int i = 0; i < 5; i++) {
      await _press(tester, LogicalKeyboardKey.arrowRight);
    }
    expect(horizontal.offset, 0);
  });

  testWidgets('the keys that move and resize a column follow the screen', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    await tester.tap(find.text('c0'));
    await tester.pump();

    const List<LogicalKeyboardKey> move = <LogicalKeyboardKey>[
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.shiftLeft,
    ];
    await _press(tester, LogicalKeyboardKey.arrowLeft, move);
    expect(controller.columnOrder, <String>['name', 'amount', 'city', 'kind']);
    expect(_center(tester, 'City'), inExclusiveRange(300, 400));

    // Alt+Left moves City's end edge, on its left, to the left: wider.
    await _press(tester, LogicalKeyboardKey.arrowLeft, <LogicalKeyboardKey>[
      LogicalKeyboardKey.altLeft,
    ]);
    expect(controller.columnWidths, <String, double>{'city': 116});
    await _press(tester, LogicalKeyboardKey.arrowRight, <LogicalKeyboardKey>[
      LogicalKeyboardKey.altLeft,
    ]);
    expect(controller.columnWidths, <String, double>{'city': 100});

    await _press(tester, LogicalKeyboardKey.arrowRight, move);
    expect(controller.columnOrder, <String>['name', 'city', 'amount', 'kind']);
  });

  testWidgets('screen readers read in reading order, and move columns left '
      'and right on screen', (WidgetTester tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpGrid(tester, pinned: 1);

    final List<String> read = <String>[
      for (final SemanticsNode node
          in tester.semantics.simulatedAccessibilityTraversal())
        if (node.label.isNotEmpty) node.label,
    ];
    expect(read.take(8), <String>[
      'Name',
      'City',
      'Amount',
      'Kind',
      'n0',
      'c0',
      '0.5',
      'x',
    ]);

    tester.semantics.customAction(
      find.semantics.byLabel('City'),
      const CustomSemanticsAction(label: 'Move column left'),
    );
    await tester.pump();
    expect(controller.columnOrder, <String>['name', 'amount', 'city', 'kind']);
    tester.semantics.customAction(
      find.semantics.byLabel('City'),
      const CustomSemanticsAction(label: 'Move column right'),
    );
    await tester.pump();
    expect(controller.columnOrder, <String>['name', 'city', 'amount', 'kind']);
    semantics.dispose();
  });
}
