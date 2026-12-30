import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

// Plain-text cells: the grid draws them itself, laid out as Text would lay
// them out, and falls back to Text where text can be selected.

Widget _host(
  Widget grid, {
  TextDirection direction = TextDirection.ltr,
  LvGridThemeData? theme,
  TextScaler textScaler = TextScaler.noScaling,
}) => MediaQuery(
  data: MediaQueryData(textScaler: textScaler),
  child: Directionality(
    textDirection: direction,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 400,
        height: 300,
        child: theme == null
            ? grid
            : LvTheme(
                data: LvThemeData(grid: theme),
                child: grid,
              ),
      ),
    ),
  ),
);

LvDataGrid<int> _grid({double nameWidth = 200}) => LvDataGrid<int>.indexed(
  rowCount: 3,
  columns: <LvGridColumn<int, Object?>>[
    LvGridColumn<int, String>(id: 'name', label: 'Name', width: nameWidth),
    const LvGridColumn<int, int>(
      id: 'n',
      label: 'N',
      width: 200,
      alignment: AlignmentDirectional.centerEnd,
    ),
  ],
  cellValue: (int row, int column) => column == 0 ? 'name $row' : row * 100,
);

/// The cell around [text]: the box that pads and aligns it.
Rect _cell(WidgetTester tester, String text) {
  final RenderBox box =
      tester.renderObject<RenderBox>(find.text(text)).parent! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

Rect _text(WidgetTester tester, String text) => tester.getRect(find.text(text));

void main() {
  testWidgets('text sits at its start or end after the padding, centred', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_grid()));
    final Rect name = _cell(tester, 'name 1');
    final Rect number = _cell(tester, '100');
    expect(_text(tester, 'name 1').left, name.left + 12);
    expect(_text(tester, '100').right, number.right - 12);
    expect(_text(tester, 'name 1').center.dy, closeTo(name.center.dy, 0.5));
    expect(_text(tester, '100').center.dy, closeTo(number.center.dy, 0.5));
  });

  testWidgets('right to left, the start is the right', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_grid(), direction: TextDirection.rtl));
    final Rect name = _cell(tester, 'name 1');
    final Rect number = _cell(tester, '100');
    expect(_text(tester, 'name 1').right, name.right - 12);
    expect(_text(tester, '100').left, number.left + 12);
  });

  testWidgets('the theme\'s style and the text scale size the text', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        _grid(),
        theme: const LvGridThemeData(cellTextStyle: TextStyle(fontSize: 10)),
        textScaler: const TextScaler.linear(2),
      ),
    );
    // The test font's glyphs are as wide as they are tall.
    expect(tester.getSize(find.text('name 1')), const Size(120, 20));
  });

  testWidgets('text too long for its cell stays inside it', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_grid(nameWidth: 60)));
    final Rect name = _cell(tester, 'name 1');
    final Rect text = _text(tester, 'name 1');
    expect(text.left, name.left + 12);
    expect(text.right, lessThanOrEqualTo(name.right - 12));
  });

  testWidgets('screen readers read a cell\'s text', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await tester.pumpWidget(_host(_grid()));
    expect(find.bySemanticsLabel('name 1'), findsOneWidget);
    expect(find.bySemanticsLabel('200'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('inside a selectable region cells are Text, so their text can '
      'be selected', (WidgetTester tester) async {
    await tester.pumpWidget(_host(_grid()));
    expect(
      find.descendant(of: find.text('name 1'), matching: find.byType(RichText)),
      findsNothing,
    );

    final FocusNode focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      _host(
        Overlay(
          initialEntries: <OverlayEntry>[
            OverlayEntry(
              builder: (BuildContext context) => SelectableRegion(
                focusNode: focus,
                selectionControls: emptyTextSelectionControls,
                child: _grid(),
              ),
            ),
          ],
        ),
      ),
    );
    expect(
      find.descendant(of: find.text('name 1'), matching: find.byType(RichText)),
      findsOneWidget,
    );
    expect(_text(tester, 'name 1').left, _cell(tester, 'name 1').left + 12);
  });
}
