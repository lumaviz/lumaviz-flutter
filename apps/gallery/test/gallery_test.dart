import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_gallery/previews.dart' as previews;
import 'package:lumaviz_gallery/src/app.dart';
import 'package:lumaviz_gallery/src/demos/grid.dart';
import 'package:lumaviz_gallery/src/demos/live.dart';
import 'package:lumaviz_gallery/src/theme.dart';
import 'package:lumaviz_gallery/src/widgets.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

void main() {
  void sizeView(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  for (int i = 0; i < demos.length; i++) {
    testWidgets('"${demos[i].title}" builds, wide and narrow', (
      WidgetTester tester,
    ) async {
      sizeView(tester, const Size(1280, 900));
      await tester.pumpWidget(GalleryApp(initialDemo: i));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(demos[i].summary), findsOneWidget);
      expect(tester.takeException(), isNull);

      sizeView(tester, const Size(400, 800));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      // Stop live data and animations before the test ends.
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('the menu switches pages and the theme', (
    WidgetTester tester,
  ) async {
    final Demo linearGauge = demos.firstWhere(
      (Demo d) => d.title == 'Linear gauge',
    );
    sizeView(tester, const Size(1280, 900));
    await tester.pumpWidget(const GalleryApp());
    await tester.tap(find.text('Linear gauge'));
    await tester.pump();
    expect(find.text(linearGauge.summary), findsOneWidget);

    final GalleryColors before = GalleryTheme.of(
      tester.element(find.text(linearGauge.summary)),
    );
    await tester.tap(
      find.text(
        before.brightness == Brightness.dark ? 'Light theme' : 'Dark theme',
      ),
    );
    await tester.pump();
    final GalleryColors after = GalleryTheme.of(
      tester.element(find.text(linearGauge.summary)),
    );
    expect(after.brightness, isNot(before.brightness));
  });

  testWidgets('the menu works from the keyboard', (WidgetTester tester) async {
    sizeView(tester, const Size(1280, 900));
    await tester.pumpWidget(const GalleryApp());
    // Focus the second menu item and press Enter.
    Focus.of(tester.element(find.text(demos[1].title))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.text(demos[1].summary), findsOneWidget);
  });

  testWidgets('the live page streams into the chart', (
    WidgetTester tester,
  ) async {
    sizeView(tester, const Size(1280, 900));
    await tester.pumpWidget(
      GalleryTheme(
        colors: GalleryColors.light,
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: LiveDemo(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    final RenderLvCartesianChart chart = tester.allRenderObjects
        .whereType<RenderLvCartesianChart>()
        .single;
    expect(chart.xRange.$2, greaterThan(0.4));
    await tester.pumpWidget(const SizedBox());
  });

  test('#/grid opens the data grid', () {
    expect(demos[parseRoute('/grid').demo].title, 'Data grid');
    expect(parseRoute('/grid').component, isNull);
  });

  test('orders are the same every time, with no row objects', () {
    final OrderData a = OrderData(1000);
    final OrderData b = OrderData(1000);
    expect(a.prices, b.prices);
    expect(a.customerOf(7), b.customerOf(7));
    for (int row = 0; row < a.length; row++) {
      expect(a.quantities[row], inInclusiveRange(1, 24));
      expect(a.totalOf(row), a.quantities[row] * a.prices[row]);
    }
    expect(a.cellValue(0, 0), 1);
    expect(a.cellValue(0, 4), isA<DateTime>());
  });

  testWidgets('the grid page switches sizes, pages and direction', (
    WidgetTester tester,
  ) async {
    sizeView(tester, const Size(1280, 900));
    await tester.pumpWidget(
      GalleryApp(
        initialDemo: demos.indexWhere((Demo d) => d.title == 'Data grid'),
      ),
    );
    expect(find.text('100,000 orders'), findsOneWidget);
    await tester.tap(find.text('10K rows'));
    await tester.pump();
    expect(find.text('10,000 orders'), findsOneWidget);

    await tester.tap(find.text('Pages of 100'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(LvGridPager), findsOneWidget);
    expect(find.text('Page 1 of 100'), findsOneWidget);

    await tester.tap(find.text('Right to left'));
    await tester.pump();
    expect(
      Directionality.of(tester.element(find.byType(LvDataGrid<int>))),
      TextDirection.rtl,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('every preview builds', (WidgetTester tester) async {
    sizeView(tester, const Size(420, 280));
    for (final Widget Function() preview in <Widget Function()>[
      previews.lineChart,
      previews.lineChartLargeText,
      () => previews.rightToLeft(previews.lineChartRtl()),
      previews.barChart,
      previews.sparkline,
      previews.radialGauge,
      () => previews.rightToLeft(previews.radialGaugeRtl()),
      previews.linearGauge,
      previews.linearGaugeLargeText,
      () => previews.rightToLeft(previews.linearGaugeRtl()),
    ]) {
      await tester.pumpWidget(
        Directionality(textDirection: TextDirection.ltr, child: preview()),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    }
  });
}
