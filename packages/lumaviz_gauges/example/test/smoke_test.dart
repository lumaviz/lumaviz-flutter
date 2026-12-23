import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_gauges_example/main.dart';

/// The example builds at phone and desktop sizes, and its controls work,
/// without exceptions or overflow.
void main() {
  for (final Size size in <Size>[const Size(400, 800), const Size(1200, 900)]) {
    testWidgets('builds at $size', (WidgetTester tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const GaugesExample());
      await tester.pump(const Duration(seconds: 3));
      await tester.drag(
        find.bySemanticsLabel('Target speed'),
        const Offset(30, 0),
      );
      await tester.pump();
      await tester.drag(
        find.bySemanticsLabel('Fuel level'),
        const Offset(-40, 0),
      );
      await tester.pump();
      expect(find.textContaining('Fuel: '), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
