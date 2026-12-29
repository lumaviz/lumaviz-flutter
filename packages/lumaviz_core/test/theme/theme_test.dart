import 'dart:math' as math;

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

  group('LvGaugeThemeData', () {
    const LvGaugeThemeData base = LvGaugeThemeData();
    final LvGaugeThemeData night = base.copyWith(
      axisLineColor: const Color(0xFF374151),
      axisLineWidth: 10,
      tickColor: const Color(0xFFD1D5DB),
      minorTickColor: const Color(0xFF9CA3AF),
      tickLength: 12,
      minorTickLength: 6,
      tickWidth: 2.5,
      minorTickWidth: 2,
      labelStyle: const TextStyle(fontSize: 13, color: Color(0xFFF9FAFB)),
      labelGap: 6,
      rangeColors: const <Color>[Color(0xFF00FF00), Color(0xFFFF0000)],
      pointerColor: const Color(0xFFF9FAFB),
      barColor: const Color(0xFF56B4E9),
      focusColor: const Color(0xFFE69F00),
    );

    test('repeats the range colours', () {
      expect(base.rangeColor(0), LvGaugeThemeData.trafficLight[0]);
      expect(base.rangeColor(4), LvGaugeThemeData.trafficLight[1]);
    });

    test('copyWith replaces only what is given', () {
      expect(base.copyWith(), base);
      expect(base.copyWith(tickLength: 3).tickLength, 3);
      expect(
        base.copyWith(tickLength: 3).minorTickLength,
        base.minorTickLength,
      );
      expect(night.axisLineWidth, 10);
      expect(night.focusColor, const Color(0xFFE69F00));
      expect(night, isNot(base));
    });

    test('has value equality', () {
      expect(base, const LvGaugeThemeData());
      expect(base.hashCode, const LvGaugeThemeData().hashCode);
      expect(
        night,
        base.copyWith(
          axisLineColor: night.axisLineColor,
          axisLineWidth: night.axisLineWidth,
          tickColor: night.tickColor,
          minorTickColor: night.minorTickColor,
          tickLength: night.tickLength,
          minorTickLength: night.minorTickLength,
          tickWidth: night.tickWidth,
          minorTickWidth: night.minorTickWidth,
          labelStyle: night.labelStyle,
          labelGap: night.labelGap,
          rangeColors: <Color>[...night.rangeColors],
          pointerColor: night.pointerColor,
          barColor: night.barColor,
          focusColor: night.focusColor,
        ),
      );
      // Each token takes part in ==.
      final List<LvGaugeThemeData> changed = <LvGaugeThemeData>[
        base.copyWith(axisLineColor: night.axisLineColor),
        base.copyWith(axisLineWidth: night.axisLineWidth),
        base.copyWith(tickColor: night.tickColor),
        base.copyWith(minorTickColor: const Color(0xFF000000)),
        base.copyWith(tickLength: night.tickLength),
        base.copyWith(minorTickLength: night.minorTickLength),
        base.copyWith(tickWidth: night.tickWidth),
        base.copyWith(minorTickWidth: night.minorTickWidth),
        base.copyWith(labelStyle: night.labelStyle),
        base.copyWith(labelGap: night.labelGap),
        base.copyWith(rangeColors: night.rangeColors),
        base.copyWith(pointerColor: night.pointerColor),
        base.copyWith(barColor: night.barColor),
        base.copyWith(focusColor: night.focusColor),
      ];
      for (final LvGaugeThemeData theme in changed) {
        expect(theme, isNot(base));
      }
    });

    test('lerp interpolates every token', () {
      final LvGaugeThemeData mid = LvGaugeThemeData.lerp(base, night, 0.5);
      expect(mid.axisLineWidth, 8);
      expect(mid.tickLength, 10);
      expect(mid.minorTickLength, 5);
      expect(mid.tickWidth, 2);
      expect(mid.minorTickWidth, 1.5);
      expect(mid.labelGap, 5);
      expect(mid.labelStyle.fontSize, 12);
      expect(
        mid.axisLineColor,
        Color.lerp(base.axisLineColor, night.axisLineColor, 0.5),
      );
      expect(mid.tickColor, Color.lerp(base.tickColor, night.tickColor, 0.5));
      expect(
        mid.minorTickColor,
        Color.lerp(base.minorTickColor, night.minorTickColor, 0.5),
      );
      expect(
        mid.pointerColor,
        Color.lerp(base.pointerColor, night.pointerColor, 0.5),
      );
      expect(mid.barColor, Color.lerp(base.barColor, night.barColor, 0.5));
      expect(
        mid.focusColor,
        Color.lerp(base.focusColor, night.focusColor, 0.5),
      );
      expect(LvGaugeThemeData.lerp(base, night, 0), base);
      expect(LvGaugeThemeData.lerp(base, night, 1), night);
      expect(LvGaugeThemeData.lerp(night, night, 0.3), same(night));
    });

    test('lerp blends range colours of the same length, else switches', () {
      final LvGaugeThemeData two = base.copyWith(
        rangeColors: const <Color>[Color(0xFF000000), Color(0xFF000000)],
      );
      expect(LvGaugeThemeData.lerp(two, night, 0.5).rangeColors, <Color>[
        Color.lerp(const Color(0xFF000000), night.rangeColors[0], 0.5)!,
        Color.lerp(const Color(0xFF000000), night.rangeColors[1], 0.5)!,
      ]);
      expect(
        LvGaugeThemeData.lerp(base, night, 0.4).rangeColors,
        base.rangeColors,
      );
      expect(
        LvGaugeThemeData.lerp(base, night, 0.6).rangeColors,
        night.rangeColors,
      );
    });

    test('hangs off LvThemeData', () {
      const LvThemeData data = LvThemeData();
      expect(data.gauge, base);
      expect(data.copyWith(gauge: night).gauge, night);
      expect(data.copyWith(gauge: night).chart, data.chart);
      expect(data.copyWith().gauge, base);
      expect(data.copyWith(gauge: night), isNot(data));
      expect(
        data.copyWith(gauge: night).hashCode,
        LvThemeData(gauge: night).hashCode,
      );
      expect(
        LvThemeData.lerp(data, data.copyWith(gauge: night), 0.5).gauge,
        LvGaugeThemeData.lerp(base, night, 0.5),
      );
    });
  });

  group('LvGridThemeData', () {
    const LvGridThemeData base = LvGridThemeData();
    const LvGridThemeData night = LvGridThemeData(
      headerColor: Color(0xFF1F2937),
      headerTextStyle: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: Color(0xFFF9FAFB),
      ),
      cellTextStyle: TextStyle(fontSize: 14, color: Color(0xFFE5E7EB)),
      stripeColor: Color(0x14FFFFFF),
      gridLineColor: Color(0x33FFFFFF),
      dividerColor: Color(0xFF4B5563),
      cellPadding: EdgeInsetsDirectional.symmetric(horizontal: 8),
      selectionColor: Color(0x3356B4E9),
      focusColor: Color(0xFF56B4E9),
      groupHeaderColor: Color(0xFF374151),
      errorColor: Color(0xFFF87171),
    );

    test('copyWith replaces only what it is given', () {
      expect(base.copyWith(), base);
      expect(base.copyWith().hashCode, base.hashCode);
      final LvGridThemeData striped = base.copyWith(
        stripeColor: night.stripeColor,
      );
      expect(striped.stripeColor, night.stripeColor);
      expect(striped.headerColor, base.headerColor);
      expect(striped, isNot(base));
      expect(
        base.copyWith(
          headerColor: night.headerColor,
          headerTextStyle: night.headerTextStyle,
          cellTextStyle: night.cellTextStyle,
          stripeColor: night.stripeColor,
          gridLineColor: night.gridLineColor,
          dividerColor: night.dividerColor,
          cellPadding: night.cellPadding,
          selectionColor: night.selectionColor,
          focusColor: night.focusColor,
          groupHeaderColor: night.groupHeaderColor,
          errorColor: night.errorColor,
        ),
        night,
      );
    });

    test('lerp blends every token', () {
      final LvGridThemeData mid = LvGridThemeData.lerp(base, night, 0.5);
      expect(
        mid.headerColor,
        Color.lerp(base.headerColor, night.headerColor, 0.5),
      );
      expect(
        mid.headerTextStyle,
        TextStyle.lerp(base.headerTextStyle, night.headerTextStyle, 0.5),
      );
      expect(
        mid.cellTextStyle,
        TextStyle.lerp(base.cellTextStyle, night.cellTextStyle, 0.5),
      );
      expect(
        mid.stripeColor,
        Color.lerp(base.stripeColor, night.stripeColor, 0.5),
      );
      expect(
        mid.gridLineColor,
        Color.lerp(base.gridLineColor, night.gridLineColor, 0.5),
      );
      expect(
        mid.dividerColor,
        Color.lerp(base.dividerColor, night.dividerColor, 0.5),
      );
      expect(
        mid.cellPadding,
        EdgeInsetsGeometry.lerp(base.cellPadding, night.cellPadding, 0.5),
      );
      expect(
        mid.selectionColor,
        Color.lerp(base.selectionColor, night.selectionColor, 0.5),
      );
      expect(
        mid.focusColor,
        Color.lerp(base.focusColor, night.focusColor, 0.5),
      );
      expect(
        mid.groupHeaderColor,
        Color.lerp(base.groupHeaderColor, night.groupHeaderColor, 0.5),
      );
      expect(
        mid.errorColor,
        Color.lerp(base.errorColor, night.errorColor, 0.5),
      );
      expect(LvGridThemeData.lerp(base, night, 0), base);
      expect(LvGridThemeData.lerp(base, night, 1), night);
      expect(LvGridThemeData.lerp(night, night, 0.3), same(night));
    });

    test('hangs off LvThemeData', () {
      const LvThemeData data = LvThemeData();
      expect(data.grid, base);
      expect(data.copyWith(grid: night).grid, night);
      expect(data.copyWith(grid: night).gauge, data.gauge);
      expect(data.copyWith().grid, base);
      expect(data.copyWith(grid: night), isNot(data));
      expect(
        data.copyWith(grid: night).hashCode,
        const LvThemeData(grid: night).hashCode,
      );
      expect(
        LvThemeData.lerp(data, data.copyWith(grid: night), 0.5).grid,
        LvGridThemeData.lerp(base, night, 0.5),
      );
    });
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
  group('contrast on white (WCAG 2.2)', () {
    double luminance(Color c) {
      double channel(double v) => v <= 0.04045
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
      // Blend a translucent colour over white first, as it is seen.
      double over(double v) => v * c.a + (1 - c.a);
      return 0.2126 * channel(over(c.r)) +
          0.7152 * channel(over(c.g)) +
          0.0722 * channel(over(c.b));
    }

    double onWhite(Color c) => 1.05 / (luminance(c) + 0.05);

    test('chart text has 4.5:1, and the marks that carry values 3:1', () {
      const LvChartThemeData chart = LvChartThemeData();
      expect(onWhite(chart.labelStyle.color!), greaterThanOrEqualTo(4.5));
      expect(onWhite(chart.legendTextStyle.color!), greaterThanOrEqualTo(4.5));
      expect(onWhite(chart.axisLineColor), greaterThanOrEqualTo(3));
      expect(onWhite(chart.trackballLineColor), greaterThanOrEqualTo(3));
      // The Okabe–Ito palette is kept for colour-blind readers; its orange
      // and sky blue fall below 3:1 on white (see LvChartThemeData.palette).
    });

    test('gauge labels have 4.5:1, and ticks, pointers and bars 3:1', () {
      const LvGaugeThemeData gauge = LvGaugeThemeData();
      expect(onWhite(gauge.labelStyle.color!), greaterThanOrEqualTo(4.5));
      for (final Color c in <Color>[
        gauge.tickColor,
        gauge.minorTickColor,
        gauge.pointerColor,
        gauge.barColor,
        gauge.focusColor,
      ]) {
        expect(onWhite(c), greaterThanOrEqualTo(3), reason: '$c');
      }
    });

    test('grid text has 4.5:1, on white and on the header', () {
      const LvGridThemeData grid = LvGridThemeData();
      expect(onWhite(grid.cellTextStyle.color!), greaterThanOrEqualTo(4.5));
      expect(onWhite(grid.headerTextStyle.color!), greaterThanOrEqualTo(4.5));
      // Header text sits on the header colour, and cell text on a stripe.
      double ratio(Color a, Color b) {
        final double la = luminance(a), lb = luminance(b);
        return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
      }

      expect(
        ratio(grid.headerTextStyle.color!, grid.headerColor),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        ratio(grid.cellTextStyle.color!, grid.stripeColor),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('grid text reads on a selected row, and the focus ring shows', () {
      const LvGridThemeData grid = LvGridThemeData();
      // A translucent colour over an opaque one, as it is seen.
      Color over(Color top, Color bottom) => Color.from(
        alpha: 1,
        red: top.r * top.a + bottom.r * (1 - top.a),
        green: top.g * top.a + bottom.g * (1 - top.a),
        blue: top.b * top.a + bottom.b * (1 - top.a),
      );
      double ratio(Color a, Color b) {
        final double la = luminance(a), lb = luminance(b);
        return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
      }

      const Color white = Color(0xFFFFFFFF);
      final Color selected = over(grid.selectionColor, white);
      final Color selectedStripe = over(
        grid.selectionColor,
        over(grid.stripeColor, white),
      );
      for (final Color background in <Color>[selected, selectedStripe]) {
        expect(
          ratio(grid.cellTextStyle.color!, background),
          greaterThanOrEqualTo(4.5),
          reason: '$background',
        );
        // The ring is a non-text mark: 3:1 against what it sits on.
        expect(
          ratio(grid.focusColor, background),
          greaterThanOrEqualTo(3),
          reason: '$background',
        );
      }
      expect(onWhite(grid.focusColor), greaterThanOrEqualTo(3));
    });

    test('group header text reads, in both fixtures', () {
      double ratio(Color a, Color b) {
        final double la = luminance(a), lb = luminance(b);
        return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
      }

      // The default, and dark tokens like the copyWith fixture's.
      const LvGridThemeData night = LvGridThemeData(
        headerTextStyle: TextStyle(color: Color(0xFFF9FAFB)),
        focusColor: Color(0xFF56B4E9),
        groupHeaderColor: Color(0xFF374151),
      );
      for (final LvGridThemeData grid in <LvGridThemeData>[
        const LvGridThemeData(),
        night,
      ]) {
        expect(
          ratio(grid.headerTextStyle.color!, grid.groupHeaderColor),
          greaterThanOrEqualTo(4.5),
          reason: '${grid.groupHeaderColor}',
        );
        // The focus ring around a group header still shows.
        expect(
          ratio(grid.focusColor, grid.groupHeaderColor),
          greaterThanOrEqualTo(3),
          reason: '${grid.groupHeaderColor}',
        );
      }
    });

    test('a rejected edit reads, in both fixtures', () {
      double ratio(Color a, Color b) {
        final double la = luminance(a), lb = luminance(b);
        return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
      }

      const Color white = Color(0xFFFFFFFF);
      const LvGridThemeData night = LvGridThemeData(
        headerColor: Color(0xFF1F2937),
        errorColor: Color(0xFFF87171),
      );
      for (final LvGridThemeData grid in <LvGridThemeData>[
        const LvGridThemeData(),
        night,
      ]) {
        // The message is text on the header colour.
        expect(
          ratio(grid.errorColor, grid.headerColor),
          greaterThanOrEqualTo(4.5),
          reason: '${grid.errorColor}',
        );
      }
      // The border around the cell is a mark: 3:1 on white and a stripe.
      const LvGridThemeData day = LvGridThemeData();
      expect(onWhite(day.errorColor), greaterThanOrEqualTo(3));
      expect(
        ratio(day.errorColor, Color.alphaBlend(day.stripeColor, white)),
        greaterThanOrEqualTo(3),
      );
    });
  });
}
