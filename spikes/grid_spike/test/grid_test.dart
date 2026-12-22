import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_spike/data.dart';
import 'package:grid_spike/harness.dart';

final SpikeData _data = SpikeData.create();

Future<GridHarnessState> _pumpGrid(
  WidgetTester tester,
  Candidate candidate, {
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
        candidate: candidate,
        data: _data,
        showOnStart: true,
        contentSized: contentSized,
      ),
    ),
  );
  return key.currentState!;
}

void main() {
  for (final Candidate candidate in Candidate.values) {
    group(candidate.label, () {
      testWidgets('shows the header and first rows', (
        WidgetTester tester,
      ) async {
        await _pumpGrid(tester, candidate);
        expect(find.text('Col 0'), findsOneWidget);
        expect(find.text('Col 1'), findsOneWidget);
        expect(find.text('Row 0'), findsOneWidget);
        expect(find.text('Row 10'), findsOneWidget);
        expect(find.text('Row 100'), findsNothing);
      });

      testWidgets('jumps to row 900,000 with the header pinned', (
        WidgetTester tester,
      ) async {
        final GridHarnessState grid = await _pumpGrid(tester, candidate);
        grid.vertical.jumpTo(grid.offsetOfRow(900000));
        await tester.pump();
        expect(find.text('Row 900000'), findsOneWidget);
        expect(find.text('Row 0'), findsNothing);
        expect(find.text('Col 1'), findsOneWidget);
        // The first row lines up under the 40 px header.
        expect(
          tester.getTopLeft(find.text('Row 900000')).dy,
          kHeaderHeight + kCellVerticalPadding,
        );
      });

      testWidgets('scrolls columns with the first column pinned', (
        WidgetTester tester,
      ) async {
        final GridHarnessState grid = await _pumpGrid(tester, candidate);
        grid.horizontal.jumpTo(kColumnWidth * 10);
        await tester.pump();
        expect(find.text('Row 0'), findsOneWidget);
        expect(tester.getTopLeft(find.text('Row 0')).dx, 8);
        expect(find.text('Col 1'), findsNothing);
        expect(find.text('Col 11'), findsOneWidget);
      });

      testWidgets('reorders rows', (WidgetTester tester) async {
        final GridHarnessState grid = await _pumpGrid(tester, candidate);
        grid.setOrder(reversedOrder());
        await tester.pump();
        expect(find.text('Row 999999'), findsOneWidget);
        expect(find.text('Row 0'), findsNothing);
      });
    });
  }

  testWidgets('B sizes rows to their content', (WidgetTester tester) async {
    final GridHarnessState grid = await _pumpGrid(
      tester,
      Candidate.b,
      contentSized: true,
    );
    // Row 0's tallest visible cell sets its extent; the header is excluded.
    final double cellHeight =
        tester.getSize(find.text('Row 0')).height + 2 * kCellVerticalPadding;
    expect(grid.extents.extentOf(0), greaterThanOrEqualTo(cellHeight));
    final Iterable<double> measured = <double>[
      for (int row = 0; row < 10; row++) grid.extents.extentOf(row),
    ];
    expect(
      measured.any((double e) => e > kRowHeight),
      isTrue,
      reason: 'some notes wrap onto two or more lines',
    );
    // Rows below row 0 start where row 0 ends.
    expect(
      tester.getTopLeft(find.text('Row 1')).dy,
      kHeaderHeight + grid.extents.extentOf(0) + kCellVerticalPadding,
    );
  });
}
