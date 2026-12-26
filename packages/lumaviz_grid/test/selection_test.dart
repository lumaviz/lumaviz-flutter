import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

const LvGridThemeData _theme = LvGridThemeData();

List<String> _ids(int n) => <String>[for (int i = 0; i < n; i++) 'r$i'];

Widget _host(Widget grid, {double height = 400}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: 400, height: height, child: grid),
  ),
);

List<LvGridColumn<String, Object?>> _columns() =>
    <LvGridColumn<String, Object?>>[
      LvGridColumn<String, String>(
        id: 'id',
        label: 'Id',
        value: (String r) => r,
      ),
      LvGridColumn<String, int>(
        id: 'len',
        label: 'Len',
        value: (String r) => r.length,
      ),
    ];

Future<void> _mouseTap(WidgetTester tester, String text) =>
    tester.tap(find.text(text), kind: PointerDeviceKind.mouse);

Future<void> _withKey(
  WidgetTester tester,
  LogicalKeyboardKey key,
  Future<void> Function() action,
) async {
  await tester.sendKeyDownEvent(key);
  await action();
  await tester.sendKeyUpEvent(key);
}

/// Whether a rectangle was drawn in [color], filled or as a ring.
PaintPattern _drewRect(
  Color color, {
  PaintingStyle style = PaintingStyle.fill,
}) => paints
  ..something((Symbol method, List<dynamic> arguments) {
    if (method != #drawRect) return false;
    final Paint paint = arguments[1] as Paint;
    // Paint keeps its colour as floats: compare the 8-bit channels.
    return paint.color.toARGB32() == color.toARGB32() && paint.style == style;
  });

RenderObject _viewport(WidgetTester tester) => tester.renderObject(
  find.byWidgetPredicate(
    (Widget w) => w.runtimeType.toString() == '_GridViewport',
  ),
);

void main() {
  late LvGridController controller;

  setUp(() => controller = LvGridController());
  tearDown(() => controller.dispose());

  Future<void> pumpGrid(
    WidgetTester tester, {
    List<String>? rows,
    LvGridSelectionMode? mode = LvGridSelectionMode.single,
    ScrollController? vertical,
  }) => tester.pumpWidget(
    _host(
      LvDataGrid<String>(
        rows: rows ?? _ids(5),
        columns: _columns(),
        controller: controller,
        selection: mode == null ? null : LvGridSelectionBehavior(mode: mode),
        verticalController: vertical,
      ),
    ),
  );

  group('LvGridController selection', () {
    test('selects, ranges and clears', () {
      controller.selectRows(<int>[3, 1]);
      expect(controller.selectedRows, <int>[1, 3]);
      controller.setSelected(2, true);
      controller.setSelected(1, false);
      expect(controller.selectedRows, <int>[2, 3]);
      controller.selectRange(30, 70);
      expect(controller.selectedCount, 40);
      expect(controller.isSelected(29), isFalse);
      expect(controller.isSelected(30), isTrue);
      expect(controller.isSelected(69), isTrue);
      expect(controller.isSelected(70), isFalse);
      controller.clearSelection();
      expect(controller.selectedCount, 0);
    });

    test('moves with inserted and removed rows, and reset clears it', () {
      controller.selectRows(<int>[1, 5, 9]);
      controller.rowsInserted(3, 2);
      expect(controller.selectedRows, <int>[1, 7, 11]);
      controller.rowsRemoved(6, 3); // rows 6, 7 and 8
      expect(controller.selectedRows, <int>[1, 8]);
      controller.reset();
      expect(controller.selectedCount, 0);
    });

    test('every row of a million costs a bit each', () {
      controller.selectRange(0, 1000000);
      expect(controller.selectedCount, 1000000);
      controller.rowsRemoved(0, 1);
      expect(controller.selectedCount, 999999);
      expect(controller.isSelected(999998), isTrue);
      expect(controller.isSelected(999999), isFalse);
    });
  });

  testWidgets('a tap selects one row', (WidgetTester tester) async {
    await pumpGrid(tester);
    await _mouseTap(tester, 'r1');
    expect(controller.selectedRows, <int>[1]);
    await tester.tap(find.text('r3')); // a touch, in single mode
    expect(controller.selectedRows, <int>[3]);
    // A tap on the header sorts and leaves the selection alone.
    await _mouseTap(tester, 'Id');
    expect(controller.selectedRows, <int>[3]);
    expect(controller.sort, const LvGridSort('id'));
  });

  testWidgets('Ctrl adds and removes, Shift selects a range, touch adds', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester, mode: LvGridSelectionMode.multiple);
    await _mouseTap(tester, 'r1');
    await _withKey(
      tester,
      LogicalKeyboardKey.controlLeft,
      () => _mouseTap(tester, 'r3'),
    );
    expect(controller.selectedRows, <int>[1, 3]);
    await _withKey(
      tester,
      LogicalKeyboardKey.metaLeft,
      () => _mouseTap(tester, 'r1'),
    );
    expect(controller.selectedRows, <int>[3]);
    // The row last picked, r1, is where a Shift range starts.
    await _withKey(
      tester,
      LogicalKeyboardKey.shiftLeft,
      () => _mouseTap(tester, 'r4'),
    );
    expect(controller.selectedRows, <int>[1, 2, 3, 4]);
    await _mouseTap(tester, 'r0');
    expect(controller.selectedRows, <int>[0]);
    await tester.tap(find.text('r2'));
    expect(controller.selectedRows, <int>[0, 2]);
  });

  testWidgets('without a behaviour, taps select nothing', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester, mode: null);
    await _mouseTap(tester, 'r1');
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(controller.selectedCount, 0);
  });

  testWidgets('the selection follows data rows through a sort', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpGrid(tester);
    await _mouseTap(tester, 'r1');
    controller.sortBy('id', ascending: false);
    for (int i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(controller.selectedRows, <int>[1]);
    expect(
      tester.getSemantics(find.text('r1')),
      matchesSemantics(label: 'r1', isSelected: true, hasSelectedState: true),
    );
    expect(
      tester.getSemantics(find.text('r2')),
      matchesSemantics(label: 'r2', hasSelectedState: true),
    );
    semantics.dispose();
  });

  testWidgets('keys move focus and select', (WidgetTester tester) async {
    await pumpGrid(tester, mode: LvGridSelectionMode.multiple);
    await _mouseTap(tester, 'r0');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(controller.selectedRows, <int>[0, 1]);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(controller.selectedRows, <int>[0]);

    // Shift with Down grows the selection from the last row picked.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _withKey(tester, LogicalKeyboardKey.shiftLeft, () async {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    });
    expect(controller.selectedRows, <int>[1, 2, 3]);

    await _withKey(
      tester,
      LogicalKeyboardKey.controlLeft,
      () => tester.sendKeyEvent(LogicalKeyboardKey.keyA),
    );
    expect(controller.selectedCount, 5);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(controller.selectedCount, 0);
  });

  testWidgets('keys the grid has no use for go on to others', (
    WidgetTester tester,
  ) async {
    int outer = 0;
    await tester.pumpWidget(
      _host(
        Shortcuts(
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          },
          child: Actions(
            actions: <Type, Action<Intent>>{
              DismissIntent: CallbackAction<DismissIntent>(
                onInvoke: (DismissIntent _) => outer++,
              ),
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (ActivateIntent _) => outer++,
              ),
            },
            child: LvDataGrid<String>(
              rows: _ids(5),
              columns: _columns(),
              controller: controller,
              selection: const LvGridSelectionBehavior(),
            ),
          ),
        ),
      ),
    );
    await _mouseTap(tester, 'r0');
    controller.clearSelection();
    // Nothing is selected, so Escape is not the grid's; nor is Enter on a
    // data row.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(outer, 2);
  });

  testWidgets('the cell with focus scrolls into view', (
    WidgetTester tester,
  ) async {
    final ScrollController vertical = ScrollController();
    addTearDown(vertical.dispose);
    await pumpGrid(tester, rows: _ids(100), vertical: vertical);
    await _mouseTap(tester, 'r0');

    for (int i = 0; i < 12; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    }
    await tester.pump();
    // Row 12's bottom meets the bottom edge: 40 + 13 × 36 − 400.
    expect(vertical.offset, 108);
    expect(tester.getRect(find.text('r12')).top, greaterThan(40));

    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    expect(find.text('r22'), findsOneWidget);

    await _withKey(
      tester,
      LogicalKeyboardKey.controlLeft,
      () => tester.sendKeyEvent(LogicalKeyboardKey.end),
    );
    await tester.pump();
    expect(vertical.offset, vertical.position.maxScrollExtent);

    await _withKey(
      tester,
      LogicalKeyboardKey.controlLeft,
      () => tester.sendKeyEvent(LogicalKeyboardKey.home),
    );
    await tester.pump();
    expect(vertical.offset, 0);
  });

  testWidgets('focus and the Shift anchor follow inserted and removed rows', (
    WidgetTester tester,
  ) async {
    final List<String> rows = _ids(6);
    await pumpGrid(tester, rows: rows, mode: LvGridSelectionMode.multiple);
    await _mouseTap(tester, 'r2'); // focus and anchor on r2
    rows.insertAll(0, <String>['n0', 'n1']);
    controller.rowsInserted(0, 2);
    await tester.pump();
    expect(controller.selectedRows, <int>[4]);
    // Shift with Down goes from r2, now at 4, to r3.
    await _withKey(
      tester,
      LogicalKeyboardKey.shiftLeft,
      () => tester.sendKeyEvent(LogicalKeyboardKey.arrowDown),
    );
    expect(controller.selectedRows, <int>[4, 5]);
    // Remove r2 and r3: focus goes to the row that takes their place, r4.
    rows.removeRange(4, 6);
    controller.rowsRemoved(4, 2);
    await tester.pump();
    expect(controller.selectedCount, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(controller.selectedRows, <int>[4]);
    expect(rows[4], 'r4');
  });

  testWidgets('a content-sized row with focus scrolls fully into view', (
    WidgetTester tester,
  ) async {
    final ScrollController vertical = ScrollController();
    addTearDown(vertical.dispose);
    final List<String> rows = <String>[
      for (int i = 0; i < 40; i++) i == 20 ? 'tall ${'word ' * 24}' : 'r$i',
    ];
    await tester.pumpWidget(
      _host(
        LvDataGrid<String>(
          rows: rows,
          columns: <LvGridColumn<String, Object?>>[
            LvGridColumn<String, String>(
              id: 'id',
              label: 'Id',
              width: 200,
              maxLines: null,
              value: (String r) => r,
            ),
          ],
          controller: controller,
          selection: const LvGridSelectionBehavior(),
          rowSizing: LvGridRowSizing.content,
          verticalController: vertical,
        ),
      ),
    );
    await _mouseTap(tester, 'r0');
    // Row 20 is past the rows built ahead, so it is first measured when
    // focus lands on it, and grows.
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    expect(find.textContaining('tall'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    final Rect tall = tester.getRect(find.textContaining('tall'));
    expect(
      tall.height,
      greaterThan(100),
    ); // taller than estimated, shorter than the body
    expect(tall.bottom, lessThanOrEqualTo(400));
    expect(tall.top, greaterThanOrEqualTo(40));
  });

  testWidgets('Up from the first row reaches the header, where keys sort', (
    WidgetTester tester,
  ) async {
    await pumpGrid(tester);
    await _mouseTap(tester, 'r0');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(controller.sort, const LvGridSort('len'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(controller.sort, const LvGridSort('len', ascending: false));
    // Down goes back to the rows.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(controller.selectedCount, 1);
  });

  testWidgets('the ring shows for keyboard users, and selected rows tint', (
    WidgetTester tester,
  ) async {
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTouch;
    await pumpGrid(tester);
    await _mouseTap(tester, 'r1');
    await tester.pump();
    expect(_viewport(tester), _drewRect(_theme.selectionColor));
    expect(
      _viewport(tester),
      isNot(_drewRect(_theme.focusColor, style: PaintingStyle.stroke)),
    );

    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    await tester.pump();
    expect(
      _viewport(tester),
      _drewRect(_theme.focusColor, style: PaintingStyle.stroke),
    );
  });
}
