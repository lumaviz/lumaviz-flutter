import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_bench/src/app.dart';
import 'package:lumaviz_bench/src/stream.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

void main() {
  testWidgets('prefill fills every series up to time 0', (
    WidgetTester tester,
  ) async {
    final StreamFeed feed = StreamFeed(capacity: 3000)..prefill();
    addTearDown(feed.dispose);
    expect(feed.controllers.length, kStreamSeries);
    for (final LvSeriesController c in feed.controllers) {
      final LvXYRingBuffer data = c.data;
      expect(data.length, 3000);
      expect(data.xAt(0), -3);
      expect(data.xAt(2999), closeTo(-0.001, 1e-12));
    }
    expect(feed.sent, 0);
  });

  testWidgets('advance appends the points due, one batch per series', (
    WidgetTester tester,
  ) async {
    final StreamFeed feed = StreamFeed(capacity: 3000)..prefill();
    addTearDown(feed.dispose);
    expect(feed.advance(const Duration(milliseconds: 16)), 16);
    expect(feed.advance(const Duration(milliseconds: 16)), 0);
    expect(feed.advance(const Duration(milliseconds: 33)), 17);
    // A long stall sends more than a buffer holds; the newest stay.
    expect(feed.advance(const Duration(seconds: 5)), 5000 - 33);
    for (final LvSeriesController c in feed.controllers) {
      final LvXYRingBuffer data = c.data;
      expect(data.length, 3000);
      expect(data.xAt(2999), closeTo(4.999, 1e-9));
      expect(data.revision, 4, reason: 'prefill and three batches');
    }
  });

  testWidgets('the chart follows the newest points', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final StreamFeed feed = StreamFeed(capacity: 20000)..prefill();
    addTearDown(feed.dispose);
    await tester.pumpWidget(BenchApp(child: StreamChart(feed: feed)));
    final RenderLvCartesianChart chart = tester.allRenderObjects
        .whereType<RenderLvCartesianChart>()
        .single;
    expect(chart.xRange.$1, closeTo(-kStreamSpan - 0.001, 1e-9));
    feed.advance(const Duration(seconds: 2));
    await tester.pump();
    expect(chart.xRange.$2, closeTo(1.999, 1e-9));
    expect(chart.xRange.$2 - chart.xRange.$1, closeTo(kStreamSpan, 1e-9));
    expect(tester.takeException(), isNull);
  });
}
