import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

void main() {
  const LvChartThemeData light = LvChartThemeData();
  final LvChartThemeData dark = light.copyWith(
    palette: const <Color>[Color(0xFFFFFFFF), Color(0xFF888888)],
    axisLineColor: const Color(0xFF555555),
    gridLineColor: const Color(0x33FFFFFF),
    labelStyle: const TextStyle(fontSize: 13, color: Color(0xFFDDDDDD)),
    lineWidth: 3,
    labelGap: 8,
    tooltipColor: const Color(0xF2F9FAFB),
    tooltipTextStyle: const TextStyle(
      fontSize: 14,
      height: 1.4,
      color: Color(0xFF111827),
    ),
    trackballLineColor: const Color(0x99FFFFFF),
    legendTextStyle: const TextStyle(fontSize: 14, color: Color(0xFFE5E7EB)),
  );

  test('repeats the palette for many series', () {
    expect(light.seriesColor(0), LvChartThemeData.okabeIto[0]);
    expect(
      light.seriesColor(LvChartThemeData.okabeIto.length),
      LvChartThemeData.okabeIto[0],
    );
  });

  test('copyWith replaces only what is given', () {
    expect(light.copyWith(), light);
    expect(light.copyWith(lineWidth: 4).lineWidth, 4);
    expect(light.copyWith(lineWidth: 4).labelGap, light.labelGap);
    expect(light.copyWith(lineWidth: 4).tooltipColor, light.tooltipColor);
    expect(light, isNot(dark));
  });

  test('lerp interpolates every token', () {
    final LvChartThemeData two = light.copyWith(
      palette: const <Color>[Color(0xFF000000), Color(0xFF000000)],
    );
    final LvChartThemeData mid = LvChartThemeData.lerp(two, dark, 0.5);
    expect(mid.lineWidth, 2.5);
    expect(mid.labelGap, 7);
    expect(mid.labelStyle.fontSize, 12);
    expect(mid.tooltipTextStyle.fontSize, 13);
    expect(mid.legendTextStyle.fontSize, 13);
    expect(
      mid.tooltipColor,
      Color.lerp(light.tooltipColor, dark.tooltipColor, 0.5),
    );
    expect(
      mid.trackballLineColor,
      Color.lerp(light.trackballLineColor, dark.trackballLineColor, 0.5),
    );
    expect(mid.palette, hasLength(2));
    expect(LvChartThemeData.lerp(two, dark, 0), two);
    expect(LvChartThemeData.lerp(two, dark, 1), dark);
    expect(LvChartThemeData.lerp(light, light, 0.3), same(light));
  });

  test('lerp switches palettes of different lengths halfway', () {
    expect(LvChartThemeData.lerp(light, dark, 0.4).palette, light.palette);
    expect(LvChartThemeData.lerp(light, dark, 0.6).palette, dark.palette);
  });

  test('theme data has value equality, copyWith and lerp', () {
    expect(light, const LvChartThemeData());
    expect(light.hashCode, const LvChartThemeData().hashCode);
    expect(light, isNot(dark));
    const LvThemeData data = LvThemeData();
    expect(data, LvThemeData.fallback);
    expect(data.hashCode, LvThemeData.fallback.hashCode);
    expect(data.copyWith(chart: dark).chart, dark);
    expect(data.copyWith().chart, light);
    expect(
      LvThemeData.lerp(data, data.copyWith(chart: dark), 1).chart,
      LvChartThemeData.lerp(light, dark, 1),
    );
  });

  testWidgets('LvTheme.of finds the nearest theme, or the fallback', (
    WidgetTester tester,
  ) async {
    late LvThemeData outside;
    late LvThemeData inside;
    final LvThemeData custom = LvThemeData(chart: dark);
    await tester.pumpWidget(
      Builder(
        builder: (BuildContext context) {
          outside = LvTheme.of(context);
          return LvTheme(
            data: custom,
            child: Builder(
              builder: (BuildContext context) {
                inside = LvTheme.of(context);
                return const SizedBox();
              },
            ),
          );
        },
      ),
    );
    expect(outside, LvThemeData.fallback);
    expect(inside, custom);
  });

  testWidgets('LvTheme notifies only on change and survives capture', (
    WidgetTester tester,
  ) async {
    final LvTheme a = LvTheme(
      data: LvThemeData.fallback,
      child: const SizedBox(),
    );
    expect(
      a.updateShouldNotify(
        LvTheme(data: LvThemeData.fallback, child: const SizedBox()),
      ),
      isFalse,
    );
    expect(
      a.updateShouldNotify(
        LvTheme(
          data: LvThemeData(chart: dark),
          child: const SizedBox(),
        ),
      ),
      isTrue,
    );

    late CapturedThemes captured;
    await tester.pumpWidget(
      LvTheme(
        data: LvThemeData(chart: dark),
        child: Builder(
          builder: (BuildContext context) {
            captured = InheritedTheme.capture(from: context, to: null);
            return const SizedBox();
          },
        ),
      ),
    );
    late LvThemeData wrapped;
    await tester.pumpWidget(
      captured.wrap(
        Builder(
          builder: (BuildContext context) {
            wrapped = LvTheme.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(wrapped.chart, dark);
  });
}
