import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_bench/src/app.dart';
import 'package:lumaviz_bench/src/candidates.dart';
import 'package:lumaviz_bench/src/series.dart';

void main() {
  final BenchSeries series = BenchSeries.generate(5000);

  for (final Candidate candidate in Candidate.values) {
    testWidgets('${candidate.id} paints and follows the range', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(800, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final PreparedData data = PreparedData.of(candidate, series);
      final ValueNotifier<XRange> range = ValueNotifier<XRange>(
        series.fullRange,
      );
      final GlobalKey<BenchHostState> host = GlobalKey<BenchHostState>();
      await tester.pumpWidget(
        BenchApp(
          child: BenchHost(
            key: host,
            builder: () => buildChart(candidate, data, range),
          ),
        ),
      );
      host.currentState!.show();
      await tester.pump();
      range.value = const XRange(100, 600);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
}
