import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_spike/candidate_b/grid_b.dart';
import 'package:grid_spike/candidate_b/leaf_cell.dart';
import 'package:grid_spike/data.dart';
import 'package:grid_spike/grid_config.dart';
import 'package:grid_spike/harness.dart';

final SpikeData _data = SpikeData.create();

Future<GridHarnessState> _pumpGrid(
  WidgetTester tester,
  CellMode mode, {
  bool contentSized = false,
}) async {
  tester.view.physicalSize = const Size(800, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final GlobalKey<GridHarnessState> key = GlobalKey<GridHarnessState>();
  await tester.pumpWidget(
    SpikeApp(
      child: GridHarness(
        key: key,
        candidate: Candidate.b,
        data: _data,
        showOnStart: true,
        contentSized: contentSized,
        cellMode: mode,
      ),
    ),
  );
  return key.currentState!;
}

/// The data-cell texts on screen, whatever the mode builds them with.
Set<String> _cellTexts(WidgetTester tester, CellMode mode) {
  switch (mode) {
    case CellMode.text:
    case CellMode.textNoBoundary:
      return tester
          .widgetList<SpikeCell>(find.byType(SpikeCell))
          .where((SpikeCell c) => !c.header)
          .map((SpikeCell c) => c.text)
          .toSet();
    case CellMode.leaf:
    case CellMode.leafBoundary:
      return tester
          .widgetList<LeafCell>(find.byType(LeafCell))
          .map((LeafCell c) => c.text)
          .toSet();
    case CellMode.canvas:
      return tester.allRenderObjects
          .whereType<RenderGridB>()
          .single
          .debugCanvasTexts
          .toSet();
  }
}

void main() {
  for (final CellMode mode in CellMode.values) {
    group(mode.name, () {
      testWidgets('shows the first rows, then the sorted rows', (
        WidgetTester tester,
      ) async {
        final GridHarnessState grid = await _pumpGrid(tester, mode);
        expect(
          _cellTexts(tester, mode),
          containsAll(<String>['Row 0', 'Row 10']),
        );
        expect(find.text('Col 1'), findsOneWidget);

        grid.setOrder(reversedOrder());
        await tester.pump();
        final Set<String> texts = _cellTexts(tester, mode);
        expect(texts, contains('Row 999999'));
        expect(texts, isNot(contains('Row 0')));
      });

      testWidgets('builds no data-cell widgets only in canvas mode', (
        WidgetTester tester,
      ) async {
        await _pumpGrid(tester, mode);
        final int dataWidgets =
            tester
                .widgetList<SpikeCell>(find.byType(SpikeCell))
                .where((SpikeCell c) => !c.header)
                .length +
            find.byType(LeafCell).evaluate().length;
        if (mode == CellMode.canvas) {
          expect(dataWidgets, 0);
        } else {
          expect(dataWidgets, greaterThan(100));
        }
      });
    });
  }

  testWidgets('every mode measures content-sized rows the same', (
    WidgetTester tester,
  ) async {
    List<double> extentsFor(GridHarnessState grid) => <double>[
      for (int row = 0; row < 12; row++) grid.extents.extentOf(row),
    ];
    final List<double> expected = extentsFor(
      await _pumpGrid(tester, CellMode.text, contentSized: true),
    );
    expect(expected.any((double e) => e > kRowHeight), isTrue);
    for (final CellMode mode in CellMode.values.skip(1)) {
      final GridHarnessState grid = await _pumpGrid(
        tester,
        mode,
        contentSized: true,
      );
      expect(extentsFor(grid), expected, reason: mode.name);
    }
  });
}
