import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:lumaviz_material/lumaviz_material.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

double hueGap(Color a, Color b) {
  final double d =
      (HSLColor.fromColor(a).hue - HSLColor.fromColor(b).hue).abs() % 360;
  return d > 180 ? 360 - d : d;
}

void main() {
  const List<Color> seeds = <Color>[
    Color(0xFF6750A4),
    Color(0xFF009688),
    Color(0xFFFF9800),
    Color(0xFF2196F3),
    Color(0xFFE91E63),
    Color(0xFF9E9E9E),
  ];

  for (final Brightness brightness in Brightness.values) {
    group('$brightness', () {
      final ThemeData theme = ThemeData(
        colorSchemeSeed: const Color(0xFF6750A4),
        brightness: brightness,
      );
      final ColorScheme scheme = theme.colorScheme;
      final TextTheme text = theme.textTheme;
      final LvThemeData tokens = LvMaterialTokens.fromTheme(theme);

      test('maps chart tokens onto colour roles and text styles', () {
        final LvChartThemeData chart = tokens.chart;
        expect(chart.axisLineColor, scheme.outline);
        expect(chart.gridLineColor, scheme.outlineVariant);
        expect(chart.trackballLineColor, scheme.outline);
        expect(chart.tooltipColor, scheme.inverseSurface);
        expect(chart.labelStyle.color, scheme.onSurfaceVariant);
        expect(chart.labelStyle.fontSize, text.bodySmall!.fontSize);
        expect(chart.labelStyle.fontFamily, text.bodySmall!.fontFamily);
        expect(chart.tooltipTextStyle.color, scheme.onInverseSurface);
        expect(chart.legendTextStyle.color, scheme.onSurface);
        expect(chart.legendTextStyle.fontSize, text.labelMedium!.fontSize);
        expect(chart.lineWidth, const LvChartThemeData().lineWidth);
      });

      test('maps gauge tokens onto colour roles and text styles', () {
        final LvGaugeThemeData gauge = tokens.gauge;
        expect(gauge.axisLineColor, scheme.surfaceContainerHighest);
        expect(gauge.tickColor, scheme.onSurfaceVariant);
        expect(gauge.minorTickColor, scheme.outline);
        expect(gauge.labelStyle.color, scheme.onSurfaceVariant);
        expect(gauge.pointerColor, scheme.onSurface);
        expect(gauge.barColor, scheme.primary);
        expect(gauge.focusColor, scheme.secondary);
        expect(gauge.rangeColors, hasLength(3));
        expect(gauge.rangeColors.last, scheme.error);
        for (final Color range in gauge.rangeColors) {
          expect(contrast(range, scheme.surface), greaterThanOrEqualTo(3));
        }
        expect(gauge.axisLineWidth, const LvGaugeThemeData().axisLineWidth);
      });

      test('maps grid tokens onto colour roles and text styles', () {
        final LvGridThemeData grid = tokens.grid;
        expect(grid.headerColor, scheme.surfaceContainerHigh);
        expect(grid.headerTextStyle.color, scheme.onSurface);
        expect(grid.headerTextStyle.fontSize, text.titleSmall!.fontSize);
        expect(grid.headerTextStyle.fontWeight, text.titleSmall!.fontWeight);
        expect(grid.cellTextStyle.color, scheme.onSurface);
        expect(grid.cellTextStyle.fontSize, text.bodyMedium!.fontSize);
        expect(grid.cellTextStyle.fontFamily, text.bodyMedium!.fontFamily);
        expect(grid.stripeColor, scheme.onSurface.withValues(alpha: 0.04));
        expect(grid.dividerColor, scheme.outlineVariant);
        expect(grid.selectionColor, scheme.primary.withValues(alpha: 0.12));
        expect(grid.focusColor, scheme.secondary);
        expect(grid.groupHeaderColor, scheme.surfaceContainerHighest);
        expect(grid.errorColor, scheme.error);
        // The grid keeps core's look: its padding, and no grid lines.
        const LvGridThemeData core = LvGridThemeData();
        expect(grid.cellPadding, core.cellPadding);
        expect(grid.gridLineColor, core.gridLineColor);
      });

      test('grid text and edit errors read at 4.5:1', () {
        for (final Color seed in seeds) {
          final ColorScheme s = ColorScheme.fromSeed(
            seedColor: seed,
            brightness: brightness,
          );
          final LvGridThemeData grid = LvMaterialTokens.grid(s);
          final Color header = grid.headerTextStyle.color!;
          expect(contrast(header, grid.headerColor), greaterThanOrEqualTo(4.5));
          expect(
            contrast(header, grid.groupHeaderColor),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contrast(grid.cellTextStyle.color!, s.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contrast(grid.errorColor, grid.headerColor),
            greaterThanOrEqualTo(4.5),
            reason: 'seed $seed',
          );
        }
      });

      test('the palette starts with primary and tertiary', () {
        final List<Color> palette = tokens.chart.palette;
        expect(palette, hasLength(7));
        expect(palette[0], scheme.primary);
        expect(palette[1], scheme.tertiary);
        expect(palette.toSet(), hasLength(7));
      });

      test('every palette colour is legible and hues stay apart', () {
        for (final Color seed in seeds) {
          final ColorScheme s = ColorScheme.fromSeed(
            seedColor: seed,
            brightness: brightness,
          );
          final List<Color> palette = LvMaterialTokens.palette(s);
          for (final Color color in palette) {
            expect(
              contrast(color, s.surface),
              greaterThanOrEqualTo(3),
              reason: '$color on ${s.surface}, seed $seed',
            );
          }
          for (int i = 0; i < palette.length; i++) {
            for (int j = i + 1; j < palette.length; j++) {
              expect(
                hueGap(palette[i], palette[j]),
                greaterThan(25),
                reason: 'colours $i and $j, seed $seed',
              );
            }
          }
        }
      });
    });
  }

  test('light and dark schemes give different tokens', () {
    final LvThemeData light = LvMaterialTokens.fromTheme(
      ThemeData(colorSchemeSeed: Colors.teal),
    );
    final LvThemeData dark = LvMaterialTokens.fromTheme(
      ThemeData(colorSchemeSeed: Colors.teal, brightness: Brightness.dark),
    );
    expect(light, isNot(dark));
    expect(light.chart.palette.first, isNot(dark.chart.palette.first));
    expect(
      light.gauge.pointerColor.computeLuminance(),
      lessThan(dark.gauge.pointerColor.computeLuminance()),
    );
  });

  test('the same theme gives equal tokens', () {
    final ThemeData theme = ThemeData(colorSchemeSeed: Colors.indigo);
    expect(
      LvMaterialTokens.fromTheme(theme),
      LvMaterialTokens.fromTheme(theme),
    );
  });

  test('a grey or near-primary tertiary is replaced in the palette', () {
    final ColorScheme base = ColorScheme.fromSeed(seedColor: Colors.blue);
    for (final Color tertiary in <Color>[
      const Color(0xFF777777),
      HSLColor.fromColor(base.primary)
          .withHue((HSLColor.fromColor(base.primary).hue + 10) % 360)
          .toColor(),
    ]) {
      final ColorScheme scheme = base.copyWith(tertiary: tertiary);
      final List<Color> palette = LvMaterialTokens.palette(scheme);
      expect(palette, hasLength(7));
      expect(palette, isNot(contains(tertiary)));
      expect(hueGap(palette[0], palette[1]), greaterThan(25));
    }
  });

  test('schemes without newer roles get subtle lines from onSurface', () {
    const ColorScheme scheme = ColorScheme.light();
    final LvThemeData tokens = LvThemeData(
      chart: LvMaterialTokens.chart(scheme),
      gauge: LvMaterialTokens.gauge(scheme),
    );
    final Color subtle = scheme.onSurface.withValues(alpha: 0.12);
    expect(tokens.chart.gridLineColor, subtle);
    expect(tokens.gauge.axisLineColor, subtle);
    final LvGridThemeData grid = LvMaterialTokens.grid(scheme);
    expect(grid.dividerColor, subtle);
    expect(grid.headerColor, scheme.onSurface.withValues(alpha: 0.06));
    expect(grid.groupHeaderColor, scheme.onSurface.withValues(alpha: 0.1));
  });

  test('an empty text theme gives plain 12-pixel text', () {
    final LvChartThemeData chart = LvMaterialTokens.chart(
      ColorScheme.fromSeed(seedColor: Colors.green),
    );
    expect(chart.labelStyle.fontSize, 12);
    expect(chart.legendTextStyle.fontSize, 12);
    expect(chart.tooltipTextStyle.fontSize, 12);
    final LvGridThemeData grid = LvMaterialTokens.grid(
      ColorScheme.fromSeed(seedColor: Colors.green),
    );
    expect(grid.headerTextStyle.fontSize, 12);
    expect(grid.cellTextStyle.fontSize, 12);
  });
}
