import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_cupertino/lumaviz_cupertino.dart';

/// The variant of [color] for a brightness and contrast.
Color pick(CupertinoDynamicColor color, {bool dark = false, bool hc = false}) =>
    switch ((dark, hc)) {
      (false, false) => color.color,
      (false, true) => color.highContrastColor,
      (true, false) => color.darkColor,
      (true, true) => color.darkHighContrastColor,
    };

double contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  const CupertinoThemeData theme = CupertinoThemeData();

  for (final (bool dark, bool hc) in <(bool, bool)>[
    (false, false),
    (false, true),
    (true, false),
    (true, true),
  ]) {
    group('dark: $dark, high contrast: $hc', () {
      final LvThemeData tokens = LvCupertinoTokens.fromTheme(
        theme,
        brightness: dark ? Brightness.dark : Brightness.light,
        highContrast: hc,
      );
      Color resolved(CupertinoDynamicColor color) =>
          pick(color, dark: dark, hc: hc);

      test('the palette is the primary colour, then system colours', () {
        expect(tokens.chart.palette, <Color>[
          resolved(CupertinoColors.systemBlue),
          resolved(CupertinoColors.systemGreen),
          resolved(CupertinoColors.systemOrange),
          resolved(CupertinoColors.systemPurple),
          resolved(CupertinoColors.systemRed),
          resolved(CupertinoColors.systemPink),
          resolved(CupertinoColors.systemIndigo),
          resolved(CupertinoColors.systemMint),
          resolved(CupertinoColors.systemBrown),
        ]);
      });

      test('maps chart tokens onto system colours', () {
        final LvChartThemeData chart = tokens.chart;
        expect(chart.axisLineColor, resolved(CupertinoColors.systemGrey2));
        expect(chart.gridLineColor, resolved(CupertinoColors.separator));
        expect(chart.trackballLineColor, resolved(CupertinoColors.systemGrey));
        expect(chart.tooltipColor, resolved(CupertinoColors.systemGrey5));
        expect(
          chart.labelStyle.color,
          resolved(CupertinoColors.secondaryLabel),
        );
        expect(chart.tooltipTextStyle.color, resolved(CupertinoColors.label));
        expect(
          chart.legendTextStyle.color,
          resolved(CupertinoColors.secondaryLabel),
        );
      });

      test('maps gauge tokens onto system colours', () {
        final LvGaugeThemeData gauge = tokens.gauge;
        expect(gauge.axisLineColor, resolved(CupertinoColors.systemGrey5));
        expect(gauge.tickColor, resolved(CupertinoColors.systemGrey));
        expect(gauge.minorTickColor, resolved(CupertinoColors.systemGrey3));
        expect(
          gauge.labelStyle.color,
          resolved(CupertinoColors.secondaryLabel),
        );
        expect(gauge.rangeColors, <Color>[
          resolved(CupertinoColors.systemGreen),
          resolved(CupertinoColors.systemOrange),
          resolved(CupertinoColors.systemRed),
        ]);
        expect(gauge.pointerColor, resolved(CupertinoColors.label));
        expect(gauge.barColor, resolved(CupertinoColors.systemBlue));
      });

      test('maps grid tokens onto system colours', () {
        final LvGridThemeData grid = tokens.grid;
        expect(
          grid.headerColor,
          resolved(CupertinoColors.secondarySystemBackground),
        );
        expect(grid.headerTextStyle.color, resolved(CupertinoColors.label));
        expect(grid.headerTextStyle.fontWeight, FontWeight.w600);
        expect(grid.cellTextStyle.color, resolved(CupertinoColors.label));
        expect(
          grid.stripeColor,
          resolved(CupertinoColors.quaternarySystemFill),
        );
        expect(grid.dividerColor, resolved(CupertinoColors.separator));
        expect(
          grid.selectionColor,
          resolved(CupertinoColors.systemBlue).withValues(alpha: 0.15),
        );
        expect(grid.focusColor, tokens.gauge.focusColor);
        expect(grid.groupHeaderColor, resolved(CupertinoColors.systemGrey5));
        expect(
          grid.errorColor,
          pick(CupertinoColors.systemRed, dark: dark, hc: true),
        );
        // The grid keeps core's look: its padding, and no grid lines.
        const LvGridThemeData core = LvGridThemeData();
        expect(grid.cellPadding, core.cellPadding);
        expect(grid.gridLineColor, core.gridLineColor);
      });

      test('grid text and edit errors read at 4.5:1 on the header', () {
        final LvGridThemeData grid = tokens.grid;
        final Color label = grid.headerTextStyle.color!;
        expect(contrast(label, grid.headerColor), greaterThanOrEqualTo(4.5));
        expect(
          contrast(label, grid.groupHeaderColor),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrast(grid.errorColor, grid.headerColor),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('colours are plain, so equal tokens compare equal', () {
        final List<Color> colors = <Color>[
          ...tokens.chart.palette,
          tokens.chart.axisLineColor,
          tokens.chart.gridLineColor,
          tokens.gauge.pointerColor,
          ...tokens.gauge.rangeColors,
          tokens.grid.headerColor,
          tokens.grid.stripeColor,
          tokens.grid.dividerColor,
          tokens.grid.groupHeaderColor,
          tokens.grid.errorColor,
          tokens.grid.cellTextStyle.color!,
        ];
        expect(colors.whereType<CupertinoDynamicColor>(), isEmpty);
        expect(
          LvCupertinoTokens.fromTheme(
            theme,
            brightness: dark ? Brightness.dark : Brightness.light,
            highContrast: hc,
          ),
          tokens,
        );
      });
    });
  }

  test('brightness defaults to the theme, then to light', () {
    expect(
      LvCupertinoTokens.fromTheme(theme),
      LvCupertinoTokens.fromTheme(theme, brightness: Brightness.light),
    );
    const CupertinoThemeData darkTheme = CupertinoThemeData(
      brightness: Brightness.dark,
    );
    expect(
      LvCupertinoTokens.fromTheme(darkTheme),
      LvCupertinoTokens.fromTheme(theme, brightness: Brightness.dark),
    );
    // An explicit brightness wins over the theme's.
    expect(
      LvCupertinoTokens.fromTheme(darkTheme, brightness: Brightness.light),
      LvCupertinoTokens.fromTheme(theme, brightness: Brightness.light),
    );
  });

  test('system colours close to a custom primary are left out', () {
    const Color brand = Color(0xFFE91E63);
    final List<Color> palette = LvCupertinoTokens.palette(
      const CupertinoThemeData(primaryColor: brand),
    );
    expect(palette.first, brand);
    expect(palette, isNot(contains(CupertinoColors.systemPink.color)));
    expect(palette, contains(CupertinoColors.systemBlue.color));
    expect(palette, contains(CupertinoColors.systemCyan.color));
  });

  test('a dynamic primary resolves, and a grey one keeps every colour', () {
    final List<Color> indigo = LvCupertinoTokens.palette(
      const CupertinoThemeData(primaryColor: CupertinoColors.systemIndigo),
      brightness: Brightness.dark,
    );
    expect(indigo.first, CupertinoColors.systemIndigo.darkColor);
    expect(
      indigo.where((Color c) => c == CupertinoColors.systemIndigo.darkColor),
      hasLength(1),
    );
    expect(indigo, contains(CupertinoColors.systemBlue.darkColor));

    final List<Color> grey = LvCupertinoTokens.palette(
      const CupertinoThemeData(primaryColor: Color(0xFF8E8E93)),
    );
    expect(grey, hasLength(11));
  });

  test('text follows the theme font at caption, footnote and subheadline '
      'sizes', () {
    const CupertinoThemeData custom = CupertinoThemeData(
      textTheme: CupertinoTextThemeData(
        textStyle: TextStyle(fontFamily: 'Brand', fontSize: 17),
      ),
    );
    final LvThemeData tokens = LvCupertinoTokens.fromTheme(custom);
    expect(tokens.chart.labelStyle.fontFamily, 'Brand');
    expect(tokens.chart.labelStyle.fontSize, 11);
    expect(tokens.chart.legendTextStyle.fontSize, 12);
    expect(tokens.chart.tooltipTextStyle.fontSize, 13);
    expect(tokens.gauge.labelStyle.fontFamily, 'Brand');
    expect(tokens.gauge.labelStyle.fontSize, 11);
    expect(tokens.grid.headerTextStyle.fontFamily, 'Brand');
    expect(tokens.grid.headerTextStyle.fontSize, 13);
    expect(tokens.grid.cellTextStyle.fontFamily, 'Brand');
    expect(tokens.grid.cellTextStyle.fontSize, 15);
  });

  test('the focus ring is a lighter, translucent primary', () {
    final LvGaugeThemeData gauge = LvCupertinoTokens.gauge(theme);
    final HSLColor ring = HSLColor.fromColor(gauge.focusColor);
    expect(gauge.focusColor.a, closeTo(kCupertinoFocusColorOpacity, 0.01));
    expect(ring.lightness, closeTo(kCupertinoFocusColorBrightness, 0.01));
    expect(
      ring.hue,
      closeTo(HSLColor.fromColor(CupertinoColors.systemBlue.color).hue, 1),
    );
  });
}
