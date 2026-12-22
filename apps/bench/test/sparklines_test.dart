import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_bench/src/app.dart';
import 'package:lumaviz_bench/src/series.dart';
import 'package:lumaviz_bench/src/sparklines.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';

void main() {
  final BenchSeries series = BenchSeries.generate(50000);

  void sizeView(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('the sparkline reads the visible part of the y column', (
    WidgetTester tester,
  ) async {
    sizeView(tester);
    final ValueNotifier<XRange> range = ValueNotifier<XRange>(series.fullRange);
    await tester.pumpWidget(
      BenchApp(
        child: SparklineChart(series: series, range: range),
      ),
    );
    final RenderLvSparkline spark = tester.renderObject(
      find.byType(LvSparkline),
    );
    expect(spark.values!.length, series.length);
    range.value = const XRange(100, 600);
    await tester.pump();
    expect(spark.values!.length, 501);
    expect(spark.values!.first, series.ys[100]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the list scrolls and every row takes new data', (
    WidgetTester tester,
  ) async {
    sizeView(tester);
    final SparklineListFeed feed = SparklineListFeed(series);
    addTearDown(feed.dispose);
    await tester.pumpWidget(BenchApp(child: SparklineList(feed: feed)));
    expect(feed.chunk, series.length ~/ kSparklineRows);
    expect(find.text('Sensor 0'), findsOneWidget);
    final double extent = feed.scroll.position.maxScrollExtent;
    expect(extent, kSparklineRows * kSparklineRowHeight - 600);

    feed.scroll.jumpTo(extent);
    await tester.pump();
    expect(find.text('Sensor ${kSparklineRows - 1}'), findsOneWidget);

    final RenderLvSparkline last = tester.renderObject(
      find.byType(LvSparkline).last,
    );
    final double before = last.values!.first;
    feed.shift.value = 1;
    await tester.pump();
    expect(last.values!.first, isNot(before));
    expect(last.values!.length, feed.chunk - 1);
    expect(tester.takeException(), isNull);
  });
}
