import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_charts/lumaviz_charts.dart';
import 'package:lumaviz_gallery/previews.dart' as previews;
import 'package:lumaviz_gallery/samples/charts/live.dart';
import 'package:lumaviz_gallery/src/app.dart';
import 'package:lumaviz_gallery/src/catalog.dart';
import 'package:lumaviz_gallery/src/demos/grid.dart';
import 'package:lumaviz_gallery/src/home.dart';
import 'package:lumaviz_gallery/src/sample_page.dart';
import 'package:lumaviz_gallery/src/theme.dart';
import 'package:lumaviz_gallery/src/widgets.dart';
import 'package:lumaviz_grid/lumaviz_grid.dart';

void main() {
  void sizeView(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  // Not pumpAndSettle: live samples never settle.
  Future<void> pumpFrames(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  group('catalogue', () {
    test('ids are unique', () {
      final Set<String> ids = <String>{for (final Sample s in allSamples) s.id};
      expect(ids, hasLength(allSamples.length));
    });

    test('finds a sample by its address', () {
      expect(sampleAt('/charts/line')?.title, 'Line');
      expect(sampleAt('/charts/nothing'), isNull);
    });

    test('searches titles, summaries and keywords', () {
      List<String> find(String query) => <String>[
        for (final Sample s in allSamples)
          if (s.matches(query)) s.id,
      ];
      expect(find('candlestick'), <String>['charts/candlestick']);
      expect(find('OHLC'), <String>['charts/candlestick']);
      expect(find('pagination'), <String>['grid/pages']);
      expect(find('no such thing'), isEmpty);
    });

    testWidgets('every file shown as code is an asset without doc marks', (
      WidgetTester tester,
    ) async {
      for (final Sample sample in allSamples) {
        for (final String path in sample.sources) {
          final String? source = await tester.runAsync(
            () => rootBundle.loadString(path),
          );
          expect(source, isNotEmpty, reason: path);
          expect(shownSource(source!), isNot(contains('--8<--')), reason: path);
        }
      }
    }, skip: kIsWeb); // loading assets never ends in a browser test

    test('every sample file is in the catalogue', () {
      final Set<String> listed = <String>{
        for (final Sample s in allSamples) ...s.sources,
      };
      final List<String> files = <String>[
        for (final FileSystemEntity f in Directory(
          'lib/samples',
        ).listSync(recursive: true))
          if (f is File && !f.path.endsWith('sample_button.dart'))
            f.path.replaceAll(r'\', '/'),
      ];
      expect(listed, containsAll(files));
    }, testOn: 'vm');
  });

  for (final Sample sample in allSamples) {
    testWidgets('${sample.id} builds, wide and narrow', (
      WidgetTester tester,
    ) async {
      sizeView(tester, const Size(1440, 1100));
      await tester.pumpWidget(GalleryApp(initialRoute: sample.route));
      await pumpFrames(tester);
      expect(find.text(sample.summary), findsOneWidget);
      expect(tester.takeException(), isNull);

      sizeView(tester, const Size(390, 1600));
      await pumpFrames(tester);
      expect(tester.takeException(), isNull);
      // Stop live data and animations before the test ends.
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('${sample.id} embeds alone', (WidgetTester tester) async {
      sizeView(tester, Size(800, sample.height));
      await tester.pumpWidget(
        GalleryApp(initialRoute: '/embed${sample.route}?theme=dark'),
      );
      await pumpFrames(tester);
      expect(find.text('Lumaviz'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('the home page shows every sample as a card', (
    WidgetTester tester,
  ) async {
    // Tall enough for the lazy list to build them all.
    sizeView(tester, const Size(1440, 9000));
    await tester.pumpWidget(const GalleryApp());
    await pumpFrames(tester);
    expect(find.byType(SampleCard), findsNWidgets(allSamples.length));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('cards open samples, and the address follows', (
    WidgetTester tester,
  ) async {
    sizeView(tester, const Size(1440, 2400));
    final List<String> addresses = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.navigation,
      (MethodCall call) async {
        if (call.method == 'routeInformationUpdated') {
          final Map<Object?, Object?> to =
              call.arguments as Map<Object?, Object?>;
          addresses.add(to['uri']! as String);
        }
        return null;
      },
    );
    await tester.pumpWidget(const GalleryApp());
    await pumpFrames(tester);
    await tester.tap(find.widgetWithText(SampleCard, 'Scatter'));
    await pumpFrames(tester);
    expect(find.byType(SamplePage), findsOneWidget);
    expect(addresses.last, '/charts/scatter');
  });

  testWidgets('the address bar and the back button change the page', (
    WidgetTester tester,
  ) async {
    sizeView(tester, const Size(1440, 1000));
    await tester.pumpWidget(const GalleryApp(initialRoute: '/charts/bar'));
    await pumpFrames(tester);
    await tester.binding.handlePushRoute('/charts/area');
    await pumpFrames(tester);
    expect(
      tester.widget<SamplePage>(find.byType(SamplePage)).sample.id,
      'charts/area',
    );
    await tester.binding.handlePopRoute();
    await pumpFrames(tester);
    expect(find.byType(HomePage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the search finds samples and opens one', (
    WidgetTester tester,
  ) async {
    sizeView(tester, const Size(1440, 1000));
    await tester.pumpWidget(const GalleryApp(initialRoute: '/charts/bar'));
    await pumpFrames(tester);
    await tester.enterText(find.byType(EditableText), 'thermometer');
    await pumpFrames(tester);
    expect(find.text('1 sample for "thermometer"'), findsOneWidget);
    await tester.tap(find.byType(SampleCard));
    await pumpFrames(tester);
    expect(
      tester.widget<SamplePage>(find.byType(SamplePage)).sample.id,
      'gauges/thermometer',
    );
  });

  testWidgets('the theme button switches light and dark', (
    WidgetTester tester,
  ) async {
    // A browser test starts from the computer's own setting.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    sizeView(tester, const Size(1440, 1000));
    await tester.pumpWidget(const GalleryApp(initialRoute: '/charts/bar'));
    await pumpFrames(tester);
    Brightness brightness() =>
        GalleryTheme.of(tester.element(find.byType(SamplePage))).brightness;
    expect(brightness(), Brightness.light);
    await tester.tap(find.text('Dark'));
    await pumpFrames(tester);
    expect(brightness(), Brightness.dark);
  });

  testWidgets('the menu works from the keyboard', (WidgetTester tester) async {
    sizeView(tester, const Size(1440, 2200));
    await tester.pumpWidget(const GalleryApp(initialRoute: '/charts/bar'));
    await pumpFrames(tester);
    Focus.of(tester.element(find.text('Thermostat'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await pumpFrames(tester);
    expect(
      tester.widget<SamplePage>(find.byType(SamplePage)).sample.id,
      'gauges/thermostat',
    );
  });

  testWidgets('a narrow window keeps the menu behind a button', (
    WidgetTester tester,
  ) async {
    sizeView(tester, const Size(390, 800));
    await tester.pumpWidget(const GalleryApp(initialRoute: '/charts/bar'));
    await pumpFrames(tester);
    expect(find.text('Step line'), findsNothing);
    await tester.tap(find.text('Menu'));
    await pumpFrames(tester);
    await tester.tap(find.text('Step line'));
    await pumpFrames(tester);
    expect(
      tester.widget<SamplePage>(find.byType(SamplePage)).sample.id,
      'charts/step',
    );
  });

  testWidgets('the live sample streams into the chart', (
    WidgetTester tester,
  ) async {
    sizeView(tester, const Size(1280, 900));
    await tester.pumpWidget(
      const GalleryTheme(
        colors: GalleryColors.light,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: LiveSample(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    final RenderLvCartesianChart chart = tester.allRenderObjects
        .whereType<RenderLvCartesianChart>()
        .single;
    expect(chart.xRange.$2, greaterThan(12.4));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('older links to #/grid still open the grid', (
    WidgetTester tester,
  ) async {
    sizeView(tester, const Size(1440, 1000));
    await tester.pumpWidget(const GalleryApp(initialRoute: '/grid'));
    await pumpFrames(tester);
    expect(find.byType(GridDemo), findsOneWidget);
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
    sizeView(tester, const Size(1440, 1000));
    await tester.pumpWidget(const GalleryApp(initialRoute: '/grid/million'));
    await pumpFrames(tester);
    expect(find.text('100,000 orders'), findsOneWidget);
    await tester.tap(find.text('10K rows'));
    await tester.pump();
    expect(find.text('10,000 orders'), findsOneWidget);

    await tester.tap(find.text('Pages of 100'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(LvGridPager), findsOneWidget);
    expect(find.text('Page 1 of 100'), findsOneWidget);

    await tester.tap(find.widgetWithText(GalleryButton, 'Right to left'));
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
