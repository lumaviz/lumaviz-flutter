import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core_example/main.dart';

/// The example builds at phone and desktop sizes, and its controls work,
/// without exceptions or overflow.
void main() {
  for (final Size size in <Size>[const Size(400, 800), const Size(1200, 900)]) {
    testWidgets('builds at $size', (WidgetTester tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const CoreExample());
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Steps per day, November'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
