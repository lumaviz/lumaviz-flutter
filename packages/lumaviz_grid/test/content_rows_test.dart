import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

class _Note {
  _Note(this.id, this.text);

  final String id;
  String text;
}

// In tests every glyph is a square as wide as the font size (13), and the
// notes column leaves 76 px for text: one four-letter word a line.
const String _long = 'aaaa bbbb cccc dddd'; // four lines: 4 × 13 + 16 = 68
const double _tall = 68;
const double _least = 36;

Widget _host(Widget grid, {double width = 400, double scale = 1}) => MediaQuery(
  data: MediaQueryData(textScaler: TextScaler.linear(scale)),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: width, height: 400, child: grid),
    ),
  ),
);

List<LvGridColumn<_Note, Object?>> _columns({
  bool notesSizeRow = true,
  double gap = 0,
}) => <LvGridColumn<_Note, Object?>>[
  LvGridColumn<_Note, String>(id: 'id', label: 'Id', value: (_Note n) => n.id),
  if (gap > 0)
    LvGridColumn<_Note, String>(
      id: 'gap',
      label: 'Gap',
      width: gap,
      value: (_Note n) => '',
    ),
  LvGridColumn<_Note, String>(
    id: 'notes',
    label: 'Notes',
    width: 100,
    maxLines: null,
    sizesRow: notesSizeRow,
    value: (_Note n) => n.text,
  ),
];

/// The rectangle of the first cell that shows [text]: the box its text is
/// padded and aligned in.
Rect _cell(WidgetTester tester, String text) {
  final RenderBox cell =
      tester.renderObject<RenderBox>(find.text(text).first).parent!
          as RenderBox;
  return cell.localToGlobal(Offset.zero) & cell.size;
}

/// The rectangle of the row that shows [id], from its id cell, which
/// fills the row.
Rect _row(WidgetTester tester, String id) => _cell(tester, id);

void main() {
  late List<_Note> notes;

  setUp(() {
    notes = <_Note>[
      _Note('r0', 'short'),
      _Note('r1', _long),
      _Note('r2', 'short'),
    ];
  });

  testWidgets('a wrapping column makes its rows taller, the rest stay least', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Note>(
          rows: notes,
          columns: _columns(),
          rowSizing: LvGridRowSizing.content,
          pinnedColumns: 1,
        ),
      ),
    );
    expect(_row(tester, 'r0').height, _least);
    expect(_row(tester, 'r1').height, _tall);
    expect(_row(tester, 'r1').top, _row(tester, 'r0').bottom);
    expect(_row(tester, 'r2').top, _row(tester, 'r1').bottom);
    expect(_row(tester, 'r2').height, _least);
    // The notes cell fills its row too.
    expect(_cell(tester, 'short').height, _least);
  });

  testWidgets('a row keeps its height as the grid scrolls sideways', (
    WidgetTester tester,
  ) async {
    final ScrollController horizontal = ScrollController();
    addTearDown(horizontal.dispose);
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Note>(
          rows: notes,
          // The notes column starts 1,120 px in: out of view and cache.
          columns: _columns(gap: 1000),
          rowSizing: LvGridRowSizing.content,
          pinnedColumns: 1,
          horizontalController: horizontal,
        ),
      ),
    );
    // Built to measure the row, but out of view.
    expect(find.text(_long).hitTestable(), findsNothing);
    expect(_row(tester, 'r1').height, _tall);

    horizontal.jumpTo(horizontal.position.maxScrollExtent);
    await tester.pump();
    expect(find.text(_long).hitTestable(), findsOneWidget);
    expect(_row(tester, 'r1').height, _tall);
    expect(_row(tester, 'r2').top, _least + _tall + 40);
  });

  testWidgets('a column with sizesRow: false takes the row\'s height', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Note>(
          rows: notes,
          columns: _columns(notesSizeRow: false),
          rowSizing: LvGridRowSizing.content,
        ),
      ),
    );
    expect(_row(tester, 'r1').height, _least);
    expect(_row(tester, 'r2').top, 40 + 2 * _least);
  });

  testWidgets('fixed rows ignore content', (WidgetTester tester) async {
    await tester.pumpWidget(
      _host(LvDataGrid<_Note>(rows: notes, columns: _columns())),
    );
    expect(_row(tester, 'r1').height, _least);
  });

  testWidgets('a sorted grid lays rows out at their own heights', (
    WidgetTester tester,
  ) async {
    final LvGridController controller = LvGridController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Note>(
          rows: notes,
          columns: _columns(),
          controller: controller,
          rowSizing: LvGridRowSizing.content,
        ),
      ),
    );
    controller.sortBy('id', ascending: false);
    for (int i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(_row(tester, 'r2').top, 40);
    expect(_row(tester, 'r1').top, 40 + _least);
    expect(_row(tester, 'r1').height, _tall);
    expect(_row(tester, 'r0').top, 40 + _least + _tall);
  });

  testWidgets('a changed row is measured again, and can shrink', (
    WidgetTester tester,
  ) async {
    final LvGridController controller = LvGridController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        LvDataGrid<_Note>(
          rows: notes,
          columns: _columns(),
          controller: controller,
          rowSizing: LvGridRowSizing.content,
        ),
      ),
    );
    expect(_row(tester, 'r1').height, _tall);
    notes[1].text = 'short';
    controller.rowChanged(1);
    await tester.pump();
    expect(_row(tester, 'r1').height, _least);
    notes[0].text = _long;
    controller.rowChanged(0);
    await tester.pump();
    expect(_row(tester, 'r0').height, _tall);
    expect(_row(tester, 'r1').top, 40 + _tall);
  });

  testWidgets('a new text scale measures the rows again', (
    WidgetTester tester,
  ) async {
    Widget grid(double scale) => _host(
      LvDataGrid<_Note>(
        rows: notes,
        columns: _columns(),
        rowSizing: LvGridRowSizing.content,
      ),
      scale: scale,
    );
    await tester.pumpWidget(grid(1));
    expect(_row(tester, 'r1').height, _tall);
    // At 1.5× a word no longer fits a line: the row grows.
    await tester.pumpWidget(grid(1.5));
    expect(_row(tester, 'r1').height, greaterThan(_tall));
    await tester.pumpWidget(grid(1));
    expect(_row(tester, 'r1').height, _tall);
  });

  group('many rows', () {
    late List<_Note> many;
    late ScrollController vertical;
    late LvGridController controller;

    setUp(() {
      many = <_Note>[for (int i = 0; i < 300; i++) _Note('n$i', _long)];
      vertical = ScrollController();
      controller = LvGridController();
    });

    tearDown(() {
      vertical.dispose();
      controller.dispose();
    });

    Future<void> pumpMany(WidgetTester tester) => tester.pumpWidget(
      _host(
        LvDataGrid<_Note>(
          rows: many,
          columns: _columns(),
          controller: controller,
          rowSizing: LvGridRowSizing.content,
          verticalController: vertical,
        ),
      ),
    );

    /// The first row whose top is on screen below the header.
    String firstShown(WidgetTester tester) {
      for (int i = 0; i < many.length; i++) {
        final Finder f = find.text('n$i');
        if (f.evaluate().isNotEmpty && _row(tester, 'n$i').top >= 40) {
          return 'n$i';
        }
      }
      throw StateError('no row on screen');
    }

    testWidgets('rows measured taller above the screen don\'t move it', (
      WidgetTester tester,
    ) async {
      await pumpMany(tester);
      // Far down, the rows above have not been laid out: they count as
      // 36 px until they are.
      vertical.jumpTo(5000);
      await tester.pump();
      final String id = firstShown(tester);
      final double top = _row(tester, id).top;

      // Scrolling up brings unmeasured rows into the cache area, where they
      // grow; the rows on screen move by the scroll and no more.
      for (int step = 1; step <= 5; step++) {
        vertical.jumpTo(vertical.position.pixels - 30);
        await tester.pump();
        expect(_row(tester, id).top, top + 30 * step);
      }
    });

    testWidgets('rows inserted above the screen don\'t move it', (
      WidgetTester tester,
    ) async {
      await pumpMany(tester);
      vertical.jumpTo(2000);
      await tester.pump();
      final String id = firstShown(tester);
      final double top = _row(tester, id).top;

      many.insertAll(0, <_Note>[
        for (int i = 0; i < 5; i++) _Note('x$i', _long),
      ]);
      controller.rowsInserted(0, 5);
      await tester.pump();
      expect(_row(tester, id).top, top);

      many.removeRange(0, 8);
      controller.rowsRemoved(0, 8);
      await tester.pump();
      expect(_row(tester, id).top, top);
    });

    testWidgets('the scroll extent grows as rows are measured', (
      WidgetTester tester,
    ) async {
      await pumpMany(tester);
      final double before = vertical.position.maxScrollExtent;
      vertical.jumpTo(before);
      await tester.pump();
      expect(vertical.position.maxScrollExtent, greaterThan(before));
      // Scrolled to the end, the grid stays at the end as the last rows
      // are measured.
      expect(_row(tester, 'n299').bottom, 400);
      expect(vertical.position.pixels, vertical.position.maxScrollExtent);
    });
  });
}
