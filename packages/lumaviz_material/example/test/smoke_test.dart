import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_material_example/main.dart';
import 'package:material_ui/material_ui.dart';

/// The example builds at phone and desktop sizes, and its controls work,
/// without exceptions or overflow.
void main() {
  for (final Size size in <Size>[const Size(400, 800), const Size(1200, 900)]) {
    testWidgets('builds at $size', (WidgetTester tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialExample());
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.text('Teal'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
    });
  }
}
