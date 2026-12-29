import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

class _Day implements LvFormatter<DateTime> {
  const _Day();

  @override
  String format(DateTime value) => '${value.month}/${value.day}';
}

class _Item {
  _Item(this.name, this.qty, this.price, this.active, this.when);

  String name;
  int qty;
  double? price;
  bool active;
  DateTime when;
}

List<_Item> _items() => <_Item>[
  for (int i = 0; i < 30; i++)
    _Item('n$i', i, i + 0.5, i.isEven, DateTime(2026, 1, i + 1)),
];

const double _header = 40;
const double _row = 36;

/// The middle of the cell at display [position], [x] pixels from the left.
Offset _cell(int position, double x) =>
    Offset(x, _header + _row * position + _row / 2);

const double _name = 60, _qty = 160, _price = 240, _active = 320, _note = 410;

Widget _host(Widget grid) => Directionality(
  textDirection: TextDirection.ltr,
  child: Overlay(
    initialEntries: <OverlayEntry>[
      OverlayEntry(
        builder: (BuildContext context) => Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 600, height: 400, child: grid),
        ),
      ),
    ],
  ),
);

Future<void> _doubleTap(
  WidgetTester tester,
  Offset at, {
  PointerDeviceKind kind = PointerDeviceKind.mouse,
}) async {
  await tester.tapAt(at, kind: kind);
  await tester.pump(const Duration(milliseconds: 60));
  await tester.tapAt(at, kind: kind);
  await tester.pump();
  await tester.pump();
}

Future<void> _key(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool shift = false,
}) async {
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
  await tester.pump();
}

/// The text of the editor that is open, or `null` when none is.
String? _editing(WidgetTester tester) {
  final Finder editor = find.byType(EditableText);
  if (editor.evaluate().isEmpty) return null;
  return tester.widget<EditableText>(editor).controller.text;
}

void main() {
  late List<_Item> items;
  late LvGridController controller;
  late List<(int, Object?)> commits;

  setUp(() {
    EditableText.debugDeterministicCursor = true;
    items = _items();
    controller = LvGridController();
    commits = <(int, Object?)>[];
  });
  tearDown(() {
    EditableText.debugDeterministicCursor = false;
    controller.dispose();
  });

  List<LvGridColumn<_Item, Object?>> columns({
    LvGridEditorBuilder<DateTime>? whenEditor,
  }) => <LvGridColumn<_Item, Object?>>[
    LvGridColumn<_Item, String>(
      id: 'name',
      label: 'Name',
      value: (_Item i) => i.name,
      onCommit: (int row, String value) {
        commits.add((row, value));
        items[row].name = value;
      },
    ),
    LvGridColumn<_Item, int>(
      id: 'qty',
      label: 'Qty',
      width: 80,
      value: (_Item i) => i.qty,
      validate: (int value) => value < 0 ? 'No negative counts' : null,
      onCommit: (int row, int value) {
        commits.add((row, value));
        items[row].qty = value;
      },
    ),
    LvGridColumn<_Item, double?>(
      id: 'price',
      label: 'Price',
      width: 80,
      value: (_Item i) => i.price,
      onCommit: (int row, double? value) {
        commits.add((row, value));
        items[row].price = value;
      },
    ),
    LvGridColumn<_Item, bool>(
      id: 'active',
      label: 'Active',
      width: 80,
      value: (_Item i) => i.active,
      onCommit: (int row, bool value) {
        commits.add((row, value));
        items[row].active = value;
      },
    ),
    LvGridColumn<_Item, String>(
      id: 'note',
      label: 'Note',
      width: 100,
      value: (_Item i) => 'x${i.qty}',
    ),
    if (whenEditor != null)
      LvGridColumn<_Item, DateTime>(
        id: 'when',
        label: 'When',
        value: (_Item i) => i.when,
        formatter: const _Day(),
        editorBuilder: whenEditor,
        validate: (DateTime d) => d.year != 2026 ? 'Pick a day in 2026' : null,
        onCommit: (int row, DateTime value) {
          commits.add((row, value));
          items[row].when = value;
        },
      ),
  ];

  Future<void> pumpGrid(
    WidgetTester tester, {
    LvGridEditorBuilder<DateTime>? whenEditor,
    LvGridSelectionBehavior? selection,
  }) => tester.pumpWidget(
    _host(
      LvDataGrid<_Item>(
        rows: items,
        columns: columns(whenEditor: whenEditor),
        controller: controller,
        selection: selection,
      ),
    ),
  );

  testWidgets('a double-click edits a cell, and Enter commits and moves down', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    await tester.tapAt(_cell(2, _name), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(_editing(tester), isNull, reason: 'one tap does not edit');

    await tester.pump(const Duration(milliseconds: 400));
    await _doubleTap(tester, _cell(2, _name));
    expect(_editing(tester), 'n2');
    expect(find.text('n2'), findsOneWidget, reason: 'the editor, not the cell');

    await tester.enterText(find.byType(EditableText), 'Nora');
    await _key(tester, LogicalKeyboardKey.enter);
    expect(commits, <(int, Object?)>[(2, 'Nora')]);
    expect(_editing(tester), isNull);
    expect(find.text('Nora'), findsOneWidget);

    // Focus moved down: F2 edits the next row's name.
    await _key(tester, LogicalKeyboardKey.f2);
    expect(_editing(tester), 'n3');
    await _key(tester, LogicalKeyboardKey.escape);
    expect(_editing(tester), isNull);
    expect(commits, hasLength(1), reason: 'Escape cancels');
    expect(find.text('n3'), findsOneWidget);
  });

  testWidgets('a cell of a column without onCommit does not edit', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    await _doubleTap(tester, _cell(1, _note));
    expect(_editing(tester), isNull);
    await _key(tester, LogicalKeyboardKey.f2);
    await _key(tester, LogicalKeyboardKey.enter);
    expect(_editing(tester), isNull);
  });

  testWidgets('a double-tap edits, and leaves the selection as the first tap '
      'made it', (WidgetTester tester) async {
    await pumpGrid(
      tester,
      selection: const LvGridSelectionBehavior(
        mode: LvGridSelectionMode.multiple,
      ),
    );
    await _doubleTap(tester, _cell(4, _name), kind: PointerDeviceKind.touch);
    expect(_editing(tester), 'n4');
    expect(controller.selectedRows, <int>[4]);
  });

  testWidgets(
    'typing on a cell edits it with what was typed; Space still '
    'selects',
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    (WidgetTester tester) async {
      await pumpGrid(tester, selection: const LvGridSelectionBehavior());
      await tester.tapAt(_cell(1, _name));
      await tester.pump();
      await _key(tester, LogicalKeyboardKey.space);
      expect(_editing(tester), isNull);
      expect(controller.selectedRows, <int>[1]);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyQ, character: 'q');
      await tester.pump();
      await tester.pump();
      expect(_editing(tester), 'q');
      final TextSelection selection = tester
          .widget<EditableText>(find.byType(EditableText))
          .controller
          .selection;
      expect(selection, const TextSelection.collapsed(offset: 1));
      // The next key adds to what was typed.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'qr',
          selection: TextSelection.collapsed(offset: 2),
        ),
      );
      await tester.pump();
      expect(_editing(tester), 'qr');

      // Keys move the cursor in the editor, not focus in the grid.
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.arrowUp);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(commits, <(int, Object?)>[(1, 'qr')]);
      await _key(tester, LogicalKeyboardKey.f2);
      expect(_editing(tester), 'n2');
    },
  );

  testWidgets('numbers parse, and a value not accepted keeps the editor open '
      'with the message', (WidgetTester tester) async {
    await pumpGrid(tester);
    await _doubleTap(tester, _cell(0, _qty));
    expect(_editing(tester), '0');

    await tester.enterText(find.byType(EditableText), '2.5');
    await _key(tester, LogicalKeyboardKey.enter);
    expect(commits, isEmpty);
    expect(_editing(tester), '2.5');
    expect(find.text('Enter a whole number'), findsOneWidget);

    await tester.enterText(find.byType(EditableText), '-3');
    await _key(tester, LogicalKeyboardKey.enter);
    expect(find.text('No negative counts'), findsOneWidget);
    expect(find.text('Enter a whole number'), findsNothing);

    await tester.enterText(find.byType(EditableText), ' 42 ');
    await _key(tester, LogicalKeyboardKey.enter);
    expect(commits, <(int, Object?)>[(0, 42)]);
    expect(find.text('No negative counts'), findsNothing);
    expect(find.text('42'), findsOneWidget);

    // A double; empty is null where the column takes null.
    await _doubleTap(tester, _cell(3, _price));
    expect(_editing(tester), '3.5');
    await tester.enterText(find.byType(EditableText), '7.25');
    await _key(tester, LogicalKeyboardKey.tab);
    expect(commits.last, (3, 7.25));
    // Tab moved focus to the bool column, which takes no typing.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyT, character: 't');
    await tester.pump();
    await tester.pump();
    expect(_editing(tester), isNull, reason: 'a check box takes no typing');
    await _key(tester, LogicalKeyboardKey.arrowLeft);
    await _key(tester, LogicalKeyboardKey.f2);
    expect(_editing(tester), '7.25');
    // Shift+Tab commits and moves back.
    await _key(tester, LogicalKeyboardKey.tab, shift: true);
    expect(commits.last, (3, 7.25));
    await _key(tester, LogicalKeyboardKey.f2);
    expect(_editing(tester), '3');
    await _key(tester, LogicalKeyboardKey.escape);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    await _key(tester, LogicalKeyboardKey.f2);
    await tester.enterText(find.byType(EditableText), '');
    await _key(tester, LogicalKeyboardKey.enter);
    expect(commits.last, (3, null));
    expect(items[3].price, isNull);
  });

  testWidgets('the message is read out and its cell is outlined', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await pumpGrid(tester);
      await _doubleTap(tester, _cell(0, _qty));
      await tester.enterText(find.byType(EditableText), '-1');
      await _key(tester, LogicalKeyboardKey.enter);
      expect(
        tester.getSemantics(find.text('No negative counts')),
        matchesSemantics(label: 'No negative counts', isLiveRegion: true),
      );
      expect(
        tester.takeAnnouncements().map(
          (CapturedAccessibilityAnnouncement a) => a.message,
        ),
        <String>['No negative counts'],
      );
      // The same message again is read out again.
      await _key(tester, LogicalKeyboardKey.enter);
      expect(tester.takeAnnouncements(), hasLength(1));
      // Below the cell.
      final Rect message = tester.getRect(find.text('No negative counts'));
      expect(message.top, greaterThanOrEqualTo(_header + _row));
      expect(message.left, greaterThanOrEqualTo(120));
      final Color error = LvTheme.of(tester.element(find.byType(EditableText)))
          .grid
          .errorColor;
      bool outlined = false;
      expect(
        find.byType(LvDataGrid<_Item>),
        paints..everything((Symbol method, List<dynamic> args) {
          if (method == #drawRect &&
              (args[1] as Paint).color.toARGB32() == error.toARGB32()) {
            outlined = true;
          }
          return true;
        }),
      );
      expect(outlined, isTrue);
    } finally {
      debugDefaultTargetPlatformOverride = null;
      semantics.dispose();
    }
  });

  testWidgets('a tap elsewhere commits, unless the value is not accepted', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester, selection: const LvGridSelectionBehavior());
    await _doubleTap(tester, _cell(0, _name));
    await tester.enterText(find.byType(EditableText), 'Ann');
    await tester.tapAt(_cell(5, _note));
    await tester.pump();
    await tester.pump();
    expect(commits, <(int, Object?)>[(0, 'Ann')]);
    expect(_editing(tester), isNull);
    expect(controller.selectedRows, <int>[5]);

    await tester.pump(const Duration(milliseconds: 400));
    await _doubleTap(tester, _cell(1, _qty));
    await tester.enterText(find.byType(EditableText), 'x');
    await tester.tapAt(_cell(6, _note));
    await tester.pump();
    await tester.pump();
    expect(_editing(tester), 'x');
    expect(find.text('Enter a whole number'), findsOneWidget);
    // The first tap of the double tap selected row 1; the last tap did
    // nothing.
    expect(controller.selectedRows, <int>[1]);
    await _key(tester, LogicalKeyboardKey.escape);
    expect(_editing(tester), isNull);
    expect(commits, hasLength(1));
  });

  testWidgets('focus leaving the grid commits', (WidgetTester tester) async {
    final FocusNode other = FocusNode();
    addTearDown(other.dispose);
    await tester.pumpWidget(
      _host(
        Column(
          children: <Widget>[
            Focus(focusNode: other, child: const SizedBox(height: 10)),
            Expanded(
              child: LvDataGrid<_Item>(rows: items, columns: columns()),
            ),
          ],
        ),
      ),
    );
    await _doubleTap(tester, _cell(0, _name) + const Offset(0, 10));
    await tester.enterText(find.byType(EditableText), 'Bo');
    other.requestFocus();
    await tester.pump();
    await tester.pump();
    expect(commits, <(int, Object?)>[(0, 'Bo')]);
    expect(_editing(tester), isNull);
    expect(other.hasPrimaryFocus, isTrue);
  });

  testWidgets('a bool cell flips with Space or a tap', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    await tester.tapAt(_cell(0, _active));
    await tester.pump();
    final int falses = find.text('false').evaluate().length;
    final Finder box = find.byWidgetPredicate(
      (Widget w) =>
          w is CustomPaint &&
          w.painter.runtimeType.toString() == '_CheckPainter',
    );
    // Typing does not edit a check box.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyT, character: 't');
    await tester.pump();
    expect(box, findsNothing);

    await _key(tester, LogicalKeyboardKey.enter);
    expect(box, findsOneWidget);
    await _key(tester, LogicalKeyboardKey.space);
    await _key(tester, LogicalKeyboardKey.enter);
    expect(commits, <(int, Object?)>[(0, false)]);
    expect(find.text('false'), findsNWidgets(falses + 1));

    await _doubleTap(tester, _cell(3, _active));
    await tester.tap(box);
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.enter);
    expect(commits.last, (3, true));
  });

  testWidgets('an editorBuilder edits other types', (
    WidgetTester tester,
  ) async {
    late LvGridCellEdit<DateTime> seen;
    await pumpGrid(
      tester,
      whenEditor: (BuildContext context, LvGridCellEdit<DateTime> edit) {
        seen = edit;
        return Focus(
          focusNode: edit.focusNode,
          child: GestureDetector(
            onTap: () => edit
              ..value = edit.value.add(const Duration(days: 40))
              ..commit(),
            child: Text('pick ${edit.value.day}'),
          ),
        );
      },
    );
    await tester.tapAt(_cell(2, 520));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.digit9, character: '9');
    await tester.pump();
    await tester.pump();
    expect(seen.row, 2);
    expect(seen.typed, '9');
    expect(seen.initialValue, DateTime(2026, 1, 3));
    expect(seen.focusNode.hasFocus, isTrue);

    await tester.tap(find.text('pick 3'));
    await tester.pump();
    expect(commits, <(int, Object?)>[(2, DateTime(2026, 2, 12))]);
    expect(find.text('2/12'), findsOneWidget);

    // Not accepted: the error reaches the builder.
    await _doubleTap(tester, _cell(0, 520));
    seen
      ..value = DateTime(2027)
      ..commit();
    await tester.pump();
    expect(seen.error, 'Pick a day in 2026');
    expect(find.text('Pick a day in 2026'), findsOneWidget);
    seen.cancel();
    await tester.pump();
    expect(find.text('Pick a day in 2026'), findsNothing);
    expect(commits, hasLength(1));
  });

  testWidgets('a commit sorts and filters the row again', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    controller.sortBy('qty');
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.pump();
    await _doubleTap(tester, _cell(0, _qty));
    await tester.enterText(find.byType(EditableText), '100');
    await _key(tester, LogicalKeyboardKey.enter);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.pump();
    // Row 0 now sorts last; row 1 is first.
    expect(tester.getCenter(find.text('n1')).dy, _cell(0, 0).dy);
    expect(find.text('n0'), findsNothing);

    controller.filterBy('qty', const LvGridFilter.range(max: 50));
    for (int i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(controller.shownRowCount.value, 29);
  });

  testWidgets('screen readers edit through an action on the cell', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpGrid(tester);
    // The note column takes no edits.
    expect(
      tester
          .getSemantics(find.text('x1'))
          .getSemanticsData()
          .customSemanticsActionIds,
      anyOf(isNull, isEmpty),
    );
    tester.semantics.customAction(
      find.semantics.byLabel('n1'),
      const CustomSemanticsAction(label: 'Edit'),
    );
    await tester.pump();
    await tester.pump();
    expect(_editing(tester), 'n1');
    semantics.dispose();
  });

  testWidgets('the indexed form edits through cellValue', (
    WidgetTester tester,
  ) async {
    final List<String> names = <String>['a', 'b', 'c'];
    await tester.pumpWidget(
      _host(
        LvDataGrid<Never>.indexed(
          rowCount: names.length,
          cellValue: (int row, int column) => names[row],
          columns: <LvGridColumn<Never, Object?>>[
            LvGridColumn<Never, String>(
              id: 'name',
              label: 'Name',
              onCommit: (int row, String value) => names[row] = value,
            ),
          ],
        ),
      ),
    );
    await _doubleTap(tester, _cell(1, _name));
    expect(_editing(tester), 'b');
    await tester.enterText(find.byType(EditableText), 'bee');
    await _key(tester, LogicalKeyboardKey.enter);
    expect(names, <String>['a', 'bee', 'c']);
    expect(find.text('bee'), findsOneWidget);
  });

  testWidgets('the edit follows its row as rows come and go, and ends with '
      'it', (WidgetTester tester) async {
    await pumpGrid(tester);
    await _doubleTap(tester, _cell(3, _name));
    items.insert(0, _Item('new', 99, null, false, DateTime(2026)));
    controller.rowsInserted(0, 1);
    await tester.pump();
    await tester.pump();
    expect(_editing(tester), 'n3');
    await tester.enterText(find.byType(EditableText), 'moved');
    await _key(tester, LogicalKeyboardKey.enter);
    expect(commits, <(int, Object?)>[(4, 'moved')]);

    await _doubleTap(tester, _cell(2, _name));
    expect(_editing(tester), 'n1');
    items.removeAt(2);
    controller.rowsRemoved(2, 1);
    await tester.pump();
    await tester.pump();
    expect(_editing(tester), isNull);
    expect(commits, hasLength(1));
  });

  testWidgets('a commit measures a content-sized row again', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Item>(
          rows: items,
          rowSizing: LvGridRowSizing.content,
          columns: <LvGridColumn<_Item, Object?>>[
            LvGridColumn<_Item, String>(
              id: 'name',
              label: 'Name',
              maxLines: null,
              value: (_Item i) => i.name,
              onCommit: (int row, String value) => items[row].name = value,
            ),
          ],
          controller: controller,
        ),
      ),
    );
    final double before = tester.getTopLeft(find.text('n1')).dy;
    await _doubleTap(tester, _cell(0, _name));
    await tester.enterText(
      find.byType(EditableText),
      List<String>.filled(30, 'word').join(' '),
    );
    await _key(tester, LogicalKeyboardKey.enter);
    await tester.pump();
    expect(tester.getTopLeft(find.text('n1')).dy, greaterThan(before + 20));
  });

  testWidgets('scrolling the edited cell away commits it; a value not '
      'accepted waits for the next tap or key', (WidgetTester tester) async {
    final ScrollController vertical = ScrollController();
    addTearDown(vertical.dispose);
    final List<_Item> many = <_Item>[
      for (int i = 0; i < 400; i++)
        _Item('n$i', i, null, false, DateTime(2026)),
    ];
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Item>(
          rows: many,
          columns: <LvGridColumn<_Item, Object?>>[
            LvGridColumn<_Item, String>(
              id: 'name',
              label: 'Name',
              value: (_Item i) => i.name,
              onCommit: (int row, String value) => many[row].name = value,
            ),
            LvGridColumn<_Item, int>(
              id: 'qty',
              label: 'Qty',
              width: 80,
              value: (_Item i) => i.qty,
              onCommit: (int row, int value) => many[row].qty = value,
            ),
          ],
          verticalController: vertical,
        ),
      ),
    );
    await _doubleTap(tester, _cell(0, _name));
    await tester.enterText(find.byType(EditableText), 'far');
    vertical.jumpTo(5000);
    await tester.pump();
    await tester.pump();
    expect(many[0].name, 'far');
    expect(_editing(tester), isNull);

    vertical.jumpTo(0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _doubleTap(tester, _cell(1, _qty));
    await tester.enterText(find.byType(EditableText), 'x');
    vertical.jumpTo(5000);
    await tester.pump();
    await tester.pump();
    expect(find.byType(EditableText), findsNothing);
    // The grid's keys work meanwhile; F2 brings the editor back.
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.f2);
    await tester.pump();
    expect(vertical.offset, lessThan(_row * 2));
    expect(_editing(tester), 'x');
    expect(find.text('Enter a whole number'), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );

    // Again, and Escape on the grid cancels it.
    vertical.jumpTo(5000);
    await tester.pump();
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.escape);
    vertical.jumpTo(0);
    await tester.pump();
    await tester.pump();
    expect(_editing(tester), isNull);
    expect(many[1].qty, 1);
  });

  testWidgets('an edit ends when its row goes without a word', (
    WidgetTester tester,
  ) async {
    final List<String> names = <String>['a', 'b', 'c'];
    final ValueNotifier<int> count = ValueNotifier<int>(3);
    addTearDown(count.dispose);
    // The host's overlay builds its first entry only: the count changes
    // inside it.
    await tester.pumpWidget(
      _host(
        ValueListenableBuilder<int>(
          valueListenable: count,
          builder: (BuildContext context, int rows, Widget? _) =>
              LvDataGrid<Never>.indexed(
                rowCount: rows,
                cellValue: (int row, int column) => names[row],
                columns: <LvGridColumn<Never, Object?>>[
                  LvGridColumn<Never, String>(
                    id: 'name',
                    label: 'Name',
                    onCommit: (int row, String value) => names[row] = value,
                  ),
                ],
              ),
        ),
      ),
    );
    await _doubleTap(tester, _cell(2, _name));
    expect(_editing(tester), 'c');
    count.value = 2;
    await tester.pump();
    await tester.pump();
    expect(_editing(tester), isNull);
    expect(names, <String>['a', 'b', 'c']);
  });
}
