import 'dart:math' as math;

import 'package:lumaviz_core/lumaviz_core.dart';
import 'package:material_ui/material_ui.dart';

/// Builds Lumaviz theme tokens from a Material [ColorScheme] and [TextTheme].
///
/// [LvMaterialTheme] does this for the ambient [Theme]. Call these directly
/// to build an [LvThemeData] for an [LvTheme] of your own, for example to
/// theme one subtree from a different scheme.
///
/// Every colour comes from a colour role, so light and dark schemes, and
/// schemes made with [ColorScheme.fromSeed], map without further settings:
///
/// | Token | Colour role |
/// | --- | --- |
/// | Chart palette | [palette]: primary, tertiary, then hues spread around the colour wheel |
/// | Axis lines, trackball line | outline |
/// | Grid lines | outlineVariant |
/// | Tick labels | onSurfaceVariant, in the body small style |
/// | Tooltip | inverseSurface, with onInverseSurface text |
/// | Legend text | onSurface, in the label medium style |
/// | Gauge axis line | surfaceContainerHighest |
/// | Gauge ticks | onSurfaceVariant; minor ticks outline |
/// | Gauge ranges | green and orange, legible on the surface, then error |
/// | Gauge needles and markers | onSurface |
/// | Gauge bars | primary |
/// | Gauge focus ring | secondary |
/// | Grid header | surfaceContainerHigh, with onSurface text in the title small style |
/// | Grid cells | onSurface text, in the body medium style |
/// | Grid stripes | onSurface at 4% |
/// | Grid dividers | outlineVariant |
/// | Grid selection | primary at 12% |
/// | Grid focus ring, drop line | secondary |
/// | Grid group headers | surfaceContainerHighest |
/// | Grid edit errors | error |
///
/// Schemes that leave outlineVariant, surfaceContainerHigh or
/// surfaceContainerHighest unset, such as ones from [ColorScheme.light], get
/// onSurface at low opacity for those instead. Sizes such as line widths and
/// tick lengths keep [LvChartThemeData]'s and [LvGaugeThemeData]'s defaults;
/// the grid keeps [LvGridThemeData]'s padding and its look: stripes, no grid
/// lines (set [LvGridThemeData.gridLineColor], to outlineVariant for one,
/// to draw them).
abstract final class LvMaterialTokens {
  /// Tokens for [theme], from its [ThemeData.colorScheme] and
  /// [ThemeData.textTheme].
  static LvThemeData fromTheme(ThemeData theme) => LvThemeData(
    chart: chart(theme.colorScheme, textTheme: theme.textTheme),
    gauge: gauge(theme.colorScheme, textTheme: theme.textTheme),
    grid: grid(theme.colorScheme, textTheme: theme.textTheme),
  );

  /// Series colours for [scheme], seven of them.
  ///
  /// The first two are the scheme's primary and tertiary colours, as they
  /// are. The others spread around the colour wheel from the primary's hue,
  /// each as far as possible from the hues already taken, with the primary's
  /// lightness (kept between 35% and 80%) and at least its saturation (and
  /// no less than 50%). Where one has less than 3:1 contrast against the
  /// surface, the WCAG minimum for graphics, it is made darker (on a light
  /// surface) or lighter (on a dark one) until it reaches it. The secondary
  /// colour is left out: in Material schemes it shares the primary's hue,
  /// which makes two series hard to tell apart.
  ///
  /// A tertiary colour that is grey, or within 30° of the primary's hue, is
  /// replaced by a spread hue as well.
  static List<Color> palette(ColorScheme scheme) {
    final Color surface = scheme.surface;
    final HSLColor primary = HSLColor.fromColor(scheme.primary);
    final HSLColor tertiary = HSLColor.fromColor(scheme.tertiary);
    final List<Color> colors = <Color>[scheme.primary];
    final List<double> hues = <double>[
      if (primary.saturation >= _grey) primary.hue,
    ];
    if (tertiary.saturation >= _grey &&
        (hues.isEmpty || _hueGap(tertiary.hue, primary.hue) >= 30)) {
      colors.add(scheme.tertiary);
      hues.add(tertiary.hue);
    }
    final double saturation = math.max(primary.saturation, 0.5);
    final double lightness = primary.lightness.clamp(0.35, 0.8).toDouble();
    while (colors.length < _paletteLength) {
      final double hue = _farthestHue(primary.hue, hues);
      hues.add(hue);
      colors.add(
        _legible(
          HSLColor.fromAHSL(1, hue, saturation, lightness).toColor(),
          surface,
        ),
      );
    }
    return colors;
  }

  /// Chart tokens for [scheme], with text styles from [textTheme].
  ///
  /// A [textTheme] without the styles used here, such as the default empty
  /// one, gives plain 12-pixel text in the scheme's colours.
  static LvChartThemeData chart(
    ColorScheme scheme, {
    TextTheme textTheme = const TextTheme(),
  }) {
    final TextStyle small = textTheme.bodySmall ?? _plain;
    return LvChartThemeData(
      palette: palette(scheme),
      axisLineColor: scheme.outline,
      gridLineColor: _subtleLine(scheme),
      labelStyle: small.copyWith(color: scheme.onSurfaceVariant),
      tooltipColor: scheme.inverseSurface,
      tooltipTextStyle: small.copyWith(color: scheme.onInverseSurface),
      trackballLineColor: scheme.outline,
      legendTextStyle: (textTheme.labelMedium ?? _plain).copyWith(
        color: scheme.onSurface,
      ),
    );
  }

  /// Gauge tokens for [scheme], with text styles from [textTheme].
  ///
  /// The ranges' good and warning colours are Okabe–Ito green and orange
  /// (as in [LvGaugeThemeData.trafficLight]), made darker or lighter where
  /// needed for 3:1 contrast against the surface. The danger colour is the
  /// scheme's error colour.
  static LvGaugeThemeData gauge(
    ColorScheme scheme, {
    TextTheme textTheme = const TextTheme(),
  }) => LvGaugeThemeData(
    axisLineColor: scheme.surfaceContainerHighest == scheme.surface
        ? scheme.onSurface.withValues(alpha: 0.12)
        : scheme.surfaceContainerHighest,
    tickColor: scheme.onSurfaceVariant,
    minorTickColor: scheme.outline,
    labelStyle: (textTheme.bodySmall ?? _plain).copyWith(
      color: scheme.onSurfaceVariant,
    ),
    rangeColors: <Color>[
      _legible(LvGaugeThemeData.trafficLight[0], scheme.surface),
      _legible(LvGaugeThemeData.trafficLight[1], scheme.surface),
      scheme.error,
    ],
    pointerColor: scheme.onSurface,
    barColor: scheme.primary,
    focusColor: scheme.secondary,
  );

  /// Data grid tokens for [scheme], with text styles from [textTheme].
  ///
  /// Colours and text come from the scheme; the padding, the stripes and
  /// the absence of grid lines stay as in [LvGridThemeData]. A [textTheme]
  /// without the styles used here gives plain 12-pixel text, as for charts.
  static LvGridThemeData grid(
    ColorScheme scheme, {
    TextTheme textTheme = const TextTheme(),
  }) => LvGridThemeData(
    headerColor: _container(scheme, scheme.surfaceContainerHigh, 0.06),
    headerTextStyle: (textTheme.titleSmall ?? _plain).copyWith(
      color: scheme.onSurface,
    ),
    cellTextStyle: (textTheme.bodyMedium ?? _plain).copyWith(
      color: scheme.onSurface,
    ),
    stripeColor: scheme.onSurface.withValues(alpha: 0.04),
    dividerColor: _subtleLine(scheme),
    selectionColor: scheme.primary.withValues(alpha: 0.12),
    focusColor: scheme.secondary,
    groupHeaderColor: _container(scheme, scheme.surfaceContainerHighest, 0.1),
    errorColor: scheme.error,
  );
}

const int _paletteLength = 7;

/// Below this HSL saturation a colour reads as grey and its hue means little.
const double _grey = 0.15;

/// The WCAG 2 minimum contrast for graphics (success criterion 1.4.11).
const double _minContrast = 3;

const TextStyle _plain = TextStyle(fontSize: 12);

/// outlineVariant, or onSurface at low opacity where the scheme left
/// outlineVariant unset (it then falls back to the same colour as outline).
Color _subtleLine(ColorScheme scheme) => scheme.outlineVariant == scheme.outline
    ? scheme.onSurface.withValues(alpha: 0.12)
    : scheme.outlineVariant;

/// [container], or onSurface at [alpha] where the scheme left it unset (it
/// then falls back to the surface colour).
Color _container(ColorScheme scheme, Color container, double alpha) =>
    container == scheme.surface
    ? scheme.onSurface.withValues(alpha: alpha)
    : container;

/// The WCAG contrast ratio of [a] and [b], from 1 to 21.
double _contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// [color], or where it has less than 3:1 contrast against [surface], the
/// nearest colour of its hue and saturation that has.
Color _legible(Color color, Color surface) {
  if (_contrast(color, surface) >= _minContrast) return color;
  final HSLColor hsl = HSLColor.fromColor(color);
  return _withContrast(hsl.hue, hsl.saturation, surface, _minContrast);
}

/// The distance between two hues around the colour wheel, from 0 to 180.
double _hueGap(double a, double b) {
  final double d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

/// The hue, in 15° steps from [start], that is farthest from every hue in
/// [taken]; the first such step on a tie.
double _farthestHue(double start, List<double> taken) {
  double best = start;
  double bestGap = -1;
  for (int step = 1; step < 24; step++) {
    final double hue = (start + step * 15) % 360;
    double gap = 180;
    for (final double other in taken) {
      gap = math.min(gap, _hueGap(hue, other));
    }
    if (gap > bestGap) {
      best = hue;
      bestGap = gap;
    }
  }
  return best;
}

/// The colour of [hue] and [saturation] whose lightness gives at least
/// [target] contrast against [surface], as close to it as 8-bit channels
/// allow: darker on a light surface, lighter on a dark one. Where even black
/// or white falls short, that extreme.
Color _withContrast(
  double hue,
  double saturation,
  Color surface,
  double target,
) {
  Color at(double lightness) =>
      HSLColor.fromAHSL(1, hue, saturation, lightness).toColor();
  // Black and white contrast equally with a surface of luminance 0.179.
  final bool darken = surface.computeLuminance() > 0.179;
  double lo = 0;
  double hi = 1;
  for (int i = 0; i < 24; i++) {
    final double mid = (lo + hi) / 2;
    final bool enough = _contrast(at(mid), surface) >= target;
    // Contrast falls as lightness rises on a light surface, and rises on a
    // dark one, so each test halves the range.
    if (enough == darken) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return at(darken ? lo : hi);
}
