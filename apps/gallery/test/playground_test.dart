import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_gallery/src/app.dart';
import 'package:lumaviz_gallery/src/playground/chart_model.dart';
import 'package:lumaviz_gallery/src/playground/code.dart';
import 'package:lumaviz_gallery/src/playground/gauge_model.dart';
import 'package:lumaviz_gallery/src/playground/model.dart';
import 'package:lumaviz_gallery/src/playground/sparkline_model.dart';

void main() {
  void sizeView(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('printCode', () {
    test('leaves out null arguments and puts const outermost', () {
      const Code code = Call(
        'LvLegend',
        named: <String, Code?>{
          'position': Lit('LvLegendPosition.top'),
          'toggleSeries': null,
        },
      );
      expect(printCode(code), 'const LvLegend(position: LvLegendPosition.top)');
    });

    test('keeps const off calls with a variable inside', () {
      const Code code = Call(
        'LvCartesianChart',
        named: <String, Code?>{
          'yAxis': Call('LvLogAxis'),
          'series': ListOf('LvCartesianSeries', <Code>[
            Call(
              'LvLineSeries',
              named: <String, Code?>{'data': Lit.variable('data1')},
            ),
          ]),
        },
      );
      expect(printCode(code), '''
LvCartesianChart(
  yAxis: const LvLogAxis(),
  series: <LvCartesianSeries>[LvLineSeries(data: data1)],
)''');
    });

    test('writes numbers without a trailing .0', () {
      expect(Lit.number(2).text, '2');
      expect(Lit.number(0.75).text, '0.75');
      expect(Lit.number(-50).text, '-50');
      expect(Lit.number(0.1 + 0.2).text, '0.3');
    });

    test('quotes strings', () {
      expect(Lit.string("It's").text, r"'It\'s'");
    });
  });

  test('default code names only what differs from the defaults', () {
    final ChartModel chart = ChartModel();
    expect(chart.code(), contains('LvLineSeries(data: data1'));
    expect(chart.code(), isNot(contains('xAxis')));
    expect(chart.code(), contains('zoomBehavior: const LvZoomBehavior()'));
    expect(chart.code(), contains('legend: const LvLegend()'));
    chart.presets['Log scale']!();
    expect(chart.code(), contains('yAxis: const LvLogAxis()'));
    expect(chart.code(), contains('LvAreaSeries('));

    final RadialModel radial = RadialModel()..presets['Progress ring']!();
    expect(radial.code(), contains('sweepAngle: 360'));
    expect(radial.code(), contains('strokeCap: StrokeCap.round'));
    expect(radial.code(), isNot(contains('LvGaugeNeedle')));

    final LinearModel linear = LinearModel()..presets['Thermometer']!();
    expect(linear.code(), contains('orientation: Axis.vertical'));
    expect(linear.code(), contains('min: -50'));

    final SparklineModel sparkline = SparklineModel();
    expect(sparkline.code(), contains('LvSparkline.values('));
    expect(sparkline.code(), contains('markers: const LvSparklineMarkers('));
  });

  test('changing the range keeps the value inside it', () {
    final RadialModel radial = RadialModel()..value = 90;
    radial.presets['Thermostat']!();
    expect(radial.value, inInclusiveRange(10, 30));
  });

  testWidgets('every component and preset builds, wide and narrow', (
    WidgetTester tester,
  ) async {
    for (final String slug in <String>[
      'chart',
      'sparkline',
      'radial-gauge',
      'linear-gauge',
    ]) {
      sizeView(tester, const Size(1280, 900));
      await tester.pumpWidget(
        GalleryApp(key: UniqueKey(), initialRoute: '/playground/$slug'),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(PlaygroundPage), findsOneWidget);
      // Each preset is a button in the controls panel.
      final PlaygroundModel model = _model(slug);
      for (final String preset in model.presets.keys) {
        // The menu has items with some of the same names.
        final Finder button = find.descendant(
          of: find.byType(PlaygroundPage),
          matching: find.text(preset),
        );
        await tester.ensureVisible(button.first);
        await tester.tap(button.first);
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull, reason: '$slug: $preset');
      }
      sizeView(tester, const Size(400, 800));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull, reason: '$slug, narrow');
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a link opens its component', (WidgetTester tester) async {
    sizeView(tester, const Size(1280, 900));
    await tester.pumpWidget(
      const GalleryApp(initialRoute: '/playground/radial-gauge'),
    );
    await tester.pump();
    expect(find.text(RadialModel().summary), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a control changes the preview and the code', (
    WidgetTester tester,
  ) async {
    sizeView(tester, const Size(1280, 900));
    await tester.pumpWidget(const GalleryApp(initialRoute: '/playground'));
    await tester.pump();
    String code() => tester
        .widgetList<RichText>(find.byType(RichText))
        .map((RichText t) => t.text.toPlainText())
        .firstWhere((String s) => s.contains('LvCartesianChart('));
    expect(code(), isNot(contains('LvTooltipBehavior')));
    await tester.ensureVisible(find.text('Tooltip'));
    await tester.tap(find.text('Tooltip'));
    await tester.pump();
    expect(code(), contains('tooltipBehavior: const LvTooltipBehavior()'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Copy puts the code on the clipboard', (
    WidgetTester tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    sizeView(tester, const Size(1280, 900));
    await tester.pumpWidget(
      const GalleryApp(initialRoute: '/playground/sparkline'),
    );
    await tester.pump();
    await tester.tap(find.text('Copy'));
    await tester.pump();
    expect(copied, SparklineModel().code());
    expect(find.text('Copied'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Copy'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

PlaygroundModel _model(String slug) => switch (slug) {
  'chart' => ChartModel(),
  'sparkline' => SparklineModel(),
  'radial-gauge' => RadialModel(),
  _ => LinearModel(),
};
