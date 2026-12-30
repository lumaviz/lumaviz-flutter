import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';
import 'package:lumaviz_grid_example/main.dart';

/// The example builds at phone and desktop sizes, and its grid sorts,
/// searches and groups, without exceptions or overflow.
void main() {
  for (final Size size in <Size>[const Size(400, 800), const Size(1200, 900)]) {
    testWidgets('builds at $size', (WidgetTester tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const GridExample());
      await tester.pump();
      expect(find.byType(LvDataGrid<Order>), findsOneWidget);

      // A tap on the header sorts by the column, on the UI isolate below
      // 5,000 rows' worth of text.
      await tester.tap(find.text('Customer'));
      await tester.pump();
      await tester.pump();

      // Searching keeps the rows that contain every word.
      await tester.enterText(find.byType(EditableText), 'lima paid');
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('of 5000 rows'), findsOneWidget);

      await tester.tap(find.text('Group by status'));
      await tester.pump();
      expect(find.text('Ungroup'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
