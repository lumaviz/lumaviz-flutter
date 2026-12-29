import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

class _Sale {
  const _Sale(this.name, this.q1, this.q2, this.q3, this.q4, this.note);

  final String name;
  final int q1;
  final int q2;
  final int q3;
  final int q4;
  final String note;
}

List<_Sale> _sales() => <_Sale>[
  for (int i = 0; i < 50; i++)
    _Sale('n$i', 100 + i, 200 + i, 300 + i, 400 + i, 'x$i'),
];

const double _row = 40;

/// 2026 over H1 (Q1, Q2) and H2 (Q3, Q4); Name and Note in no group.
const List<LvGridHeaderGroup> _groups = <LvGridHeaderGroup>[
  LvGridHeaderGroup(
    label: '2026',
    groups: <LvGridHeaderGroup>[
      LvGridHeaderGroup(label: 'H1', columns: <String>['q1', 'q2']),
      LvGridHeaderGroup(label: 'H2', columns: <String>['q3', 'q4']),
    ],
  ),
];

List<LvGridColumn<_Sale, Object?>> _columns({double note = 120}) =>
    <LvGridColumn<_Sale, Object?>>[
      LvGridColumn<_Sale, String>(
        id: 'name',
        label: 'Name',
        width: 100,
        value: (_Sale s) => s.name,
      ),
      LvGridColumn<_Sale, int>(
        id: 'q1',
        label: 'Q1',
        width: 80,
        value: (_Sale s) => s.q1,
      ),
      LvGridColumn<_Sale, int>(
        id: 'q2',
        label: 'Q2',
        width: 80,
        value: (_Sale s) => s.q2,
      ),
      LvGridColumn<_Sale, int>(
        id: 'q3',
        label: 'Q3',
        width: 80,
        value: (_Sale s) => s.q3,
      ),
      LvGridColumn<_Sale, int>(
        id: 'q4',
        label: 'Q4',
        width: 80,
        value: (_Sale s) => s.q4,
      ),
      LvGridColumn<_Sale, String>(
        id: 'note',
        label: 'Note',
        width: note,
        value: (_Sale s) => s.note,
      ),
    ];

const List<String> _labels = <String>['Name', 'Q1', 'Q2', 'Q3', 'Q4', 'Note'];

Widget _host(Widget grid, {LvThemeData? theme}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: 600,
      height: 400,
      child: theme == null ? grid : LvTheme(data: theme, child: grid),
    ),
  ),
);

/// The column headers, from left to right.
List<String> _order(WidgetTester tester) => <String>[..._labels]
  ..sort(
    (String a, String b) => tester
        .getTopLeft(find.text(a))
        .dx
        .compareTo(tester.getTopLeft(find.text(b)).dx),
  );

Rect _rect(WidgetTester tester, String text) => tester.getRect(find.text(text));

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
    int pinned = 0,
    double note = 120,
    List<LvGridHeaderGroup> groups = _groups,
    ScrollController? horizontal,
    LvThemeData? theme,
  }) => tester.pumpWidget(
    _host(
      theme: theme,
      LvDataGrid<_Sale>(
        rows: _sales(),
        columns: _columns(note: note),
        controller: controller,
        pinnedColumns: pinned,
        headerGroups: groups,
        selection: const LvGridSelectionBehavior(),
        horizontalController: horizontal,
      ),
    ),
  );

  testWidgets('groups stack header rows above their columns', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    // 2026 spans Q1 to Q4 in the top row; H1 and H2 the row below.
    expect(_rect(tester, '2026').center.dx, closeTo(100 + 160, 1));
    expect(_rect(tester, '2026').center.dy, closeTo(_row / 2, 1));
    expect(_rect(tester, 'H1').center.dx, closeTo(100 + 80, 1));
    expect(_rect(tester, 'H2').center.dx, closeTo(260 + 80, 1));
    expect(_rect(tester, 'H1').center.dy, closeTo(_row * 1.5, 1));
    // The columns' headers are in the bottom row, or as tall as the whole
    // header when in no group.
    expect(_rect(tester, 'Q1').center.dy, closeTo(_row * 2.5, 1));
    expect(_rect(tester, 'Name').center.dy, closeTo(_row * 1.5, 1));
    // Rows start below the three header rows.
    expect(_rect(tester, 'n0').center.dy, closeTo(_row * 3 + 18, 1));

    // A tap on a row lands on it; one on a group's header doesn't sort.
    await tester.tapAt(Offset(20, _row * 3 + 36 + 18));
    await tester.pump();
    expect(controller.selectedRows, <int>[1]);
    await tester.tap(find.text('2026'));
    await tester.pump();
    expect(controller.sort, isNull);
  });

  testWidgets('without groups the header is one row', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester, groups: const <LvGridHeaderGroup>[]);
    expect(find.text('2026'), findsNothing);
    expect(_rect(tester, 'n0').center.dy, closeTo(_row + 18, 1));
  });

  testWidgets('the pinned edge splits a group into two headers', (
    WidgetTester tester,
  ) async {
    final ScrollController sideways = ScrollController();
    addTearDown(sideways.dispose);
    await pumpGrid(tester, pinned: 2, note: 300, horizontal: sideways);
    expect(find.text('H1'), findsNWidgets(2));
    expect(find.text('2026'), findsNWidgets(2));
    List<double> h1() => <double>[
      for (int i = 0; i < 2; i++)
        tester.getRect(find.text('H1').at(i)).center.dx,
    ]..sort();
    final List<double> before = h1();
    expect(before.first, closeTo(140, 1));
    expect(before.last, closeTo(220, 1));
    sideways.jumpTo(50);
    await tester.pump();
    final List<double> after = h1();
    // The pinned half stays; the other scrolls with its column.
    expect(after.first, before.first);
    expect(after.last, before.last - 50);
  });

  testWidgets('a column moves only among its group\'s columns', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    // Q1 dragged far right stops at the end of H1.
    await _mouseDrag(tester, _rect(tester, 'Q1').center, 400);
    expect(_order(tester), <String>['Name', 'Q2', 'Q1', 'Q3', 'Q4', 'Note']);

    // Note, in no group, moves past the whole of 2026.
    await _mouseDrag(tester, _rect(tester, 'Note').center, -330);
    expect(_order(tester), <String>['Name', 'Note', 'Q2', 'Q1', 'Q3', 'Q4']);
  });

  testWidgets('dragging a group\'s header moves the whole group', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    await _mouseDrag(tester, _rect(tester, 'H2').center, -200);
    expect(_order(tester), <String>['Name', 'Q3', 'Q4', 'Q1', 'Q2', 'Note']);
    expect(controller.columnOrder, <String>[
      'name',
      'q3',
      'q4',
      'q1',
      'q2',
      'note',
    ]);

    await _mouseDrag(tester, _rect(tester, '2026').center, 300);
    expect(_order(tester), <String>['Name', 'Note', 'Q3', 'Q4', 'Q1', 'Q2']);
  });

  testWidgets('keys and screen readers move a column within its group', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpGrid(tester);
    // Focus a cell of Q2.
    await tester.tapAt(Offset(_rect(tester, 'Q2').center.dx, _row * 3 + 18));
    await tester.pump();

    Future<void> move(LogicalKeyboardKey arrow) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(arrow);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
    }

    // Q2 is last in H1: right does nothing, left swaps it with Q1.
    await move(LogicalKeyboardKey.arrowRight);
    expect(_order(tester), _labels);
    await move(LogicalKeyboardKey.arrowLeft);
    expect(_order(tester), <String>['Name', 'Q2', 'Q1', 'Q3', 'Q4', 'Note']);

    void act(String label, String action) => tester.semantics.customAction(
      find.semantics.byLabel(label),
      CustomSemanticsAction(label: action),
    );
    act('H2', 'Move group left');
    await tester.pump();
    expect(_order(tester), <String>['Name', 'Q3', 'Q4', 'Q2', 'Q1', 'Note']);
    act('2026', 'Move group right');
    await tester.pump();
    expect(_order(tester), <String>['Name', 'Note', 'Q3', 'Q4', 'Q2', 'Q1']);
    semantics.dispose();
  });

  testWidgets('a group\'s end edge resizes its last column', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    // H1 ends where Q2 does, 260 px in.
    final Offset edge = Offset(257, _row * 1.5);
    await _mouseDrag(tester, edge, 40);
    expect(controller.columnWidths, <String, double>{'q2': 120});
    expect(controller.sort, isNull);

    // A double-click fits it.
    final Offset moved = Offset(297, _row * 1.5);
    await tester.tapAt(moved, kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(moved, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(controller.columnWidths['q2'], lessThan(120));
  });

  testWidgets('an order that splits a group shows a header over each run', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    controller.columnOrder = <String>['name', 'q1', 'note', 'q2', 'q3', 'q4'];
    await tester.pump();
    expect(find.text('H1'), findsNWidgets(2));
    expect(find.text('2026'), findsNWidgets(2));
    expect(find.text('H2'), findsOneWidget);
  });

  testWidgets('grid lines follow the groups in the header', (
    WidgetTester tester,
  ) async {
    const Color line = Color(0xFF000000);
    await pumpGrid(
      tester,
      theme: const LvThemeData(grid: LvGridThemeData(gridLineColor: line)),
    );
    bool drew(Rect rect) {
      bool found = false;
      expect(
        find.byType(LvDataGrid<_Sale>),
        paints..everything((Symbol method, List<dynamic> args) {
          if (method == #drawRect &&
              args[0] == rect &&
              (args[1] as Paint).color.toARGB32() == line.toARGB32()) {
            found = true;
          }
          return true;
        }),
      );
      return found;
    }

    // Under H1, and between Q1 and Q2 from the top of their headers only.
    expect(drew(const Rect.fromLTWH(100, 79, 160, 1)), isTrue);
    expect(drew(const Rect.fromLTWH(179, 80, 1, 40)), isTrue);
    // At the end of H1, the line starts at the top of H1.
    expect(drew(const Rect.fromLTWH(259, 40, 1, 80)), isTrue);
  });
}
