import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// Builds Lumaviz theme tokens from a [CupertinoThemeData] and Apple's system
/// colours.
///
/// [LvCupertinoTheme] does this for the ambient [CupertinoTheme]. Call these
/// directly to build an [LvThemeData] for an [LvTheme] of your own.
///
/// Apple's system colours change with brightness and with the
/// increased-contrast setting, so each method takes both. [brightness]
/// defaults to the theme's own and then to light; [CupertinoTheme.brightnessOf]
/// and [MediaQuery.highContrastOf] give the values a widget would use.
///
/// | Token | Colour |
/// | --- | --- |
/// | Chart palette | [palette]: the primary colour, then system colours |
/// | Axis lines | systemGrey2 |
/// | Grid lines | separator |
/// | Tick labels | secondaryLabel, 11 pt |
/// | Tooltip | systemGrey5, with label text at 13 pt |
/// | Trackball line | systemGrey |
/// | Legend text | secondaryLabel, 12 pt |
/// | Gauge axis line | systemGrey5 |
/// | Gauge ticks | systemGrey; minor ticks systemGrey3 |
/// | Gauge ranges | systemGreen, systemOrange, systemRed |
/// | Gauge needles and markers | label |
/// | Gauge bars | the primary colour |
/// | Gauge focus ring | the primary colour, lightened as Cupertino's own focus halo is |
///
/// Text takes the theme's [CupertinoTextThemeData.textStyle] (its font, for
/// one), at the sizes and letter spacing Apple uses for captions and
/// footnotes. Sizes such as line widths and tick lengths keep
/// [LvChartThemeData]'s and [LvGaugeThemeData]'s defaults.
abstract final class LvCupertinoTokens {
  /// Tokens for [theme] at [brightness] and, if [highContrast], with Apple's
  /// increased-contrast colours.
  static LvThemeData fromTheme(
    CupertinoThemeData theme, {
    Brightness? brightness,
    bool highContrast = false,
  }) => LvThemeData(
    chart: chart(theme, brightness: brightness, highContrast: highContrast),
    gauge: gauge(theme, brightness: brightness, highContrast: highContrast),
  );

  /// Series colours: the theme's primary colour, then systemBlue,
  /// systemGreen, systemOrange, systemPurple, systemRed, systemCyan,
  /// systemPink, systemIndigo, systemMint and systemBrown, leaving out any
  /// whose hue is within 20° of the primary's. The hues compared are those of
  /// the light, standard-contrast variants, so the same colours are left out
  /// in every appearance and each series keeps its colour when it changes.
  ///
  /// The default primary colour is systemBlue, so the palette then starts
  /// blue, green, orange, purple, red. systemYellow is left out: it is too
  /// faint for thin lines on a light background.
  static List<Color> palette(
    CupertinoThemeData theme, {
    Brightness? brightness,
    bool highContrast = false,
  }) {
    final _Resolver resolve = _Resolver(theme, brightness, highContrast);
    final HSLColor primary = HSLColor.fromColor(
      _lightVariant(theme.primaryColor),
    );
    final bool primaryIsGrey = primary.saturation < 0.15;
    return <Color>[
      resolve(theme.primaryColor),
      for (final CupertinoDynamicColor system in _systemColors)
        if (primaryIsGrey ||
            _hueGap(HSLColor.fromColor(system.color).hue, primary.hue) >= 20)
          resolve(system),
    ];
  }

  /// Chart tokens for [theme] at [brightness], with increased-contrast
  /// colours if [highContrast].
  static LvChartThemeData chart(
    CupertinoThemeData theme, {
    Brightness? brightness,
    bool highContrast = false,
  }) {
    final _Resolver resolve = _Resolver(theme, brightness, highContrast);
    final TextStyle text = theme.textTheme.textStyle;
    return LvChartThemeData(
      palette: palette(
        theme,
        brightness: brightness,
        highContrast: highContrast,
      ),
      axisLineColor: resolve(CupertinoColors.systemGrey2),
      gridLineColor: resolve(CupertinoColors.separator),
      labelStyle: _caption2(text, resolve(CupertinoColors.secondaryLabel)),
      tooltipColor: resolve(CupertinoColors.systemGrey5),
      tooltipTextStyle: text.copyWith(
        fontSize: 13,
        letterSpacing: -0.08,
        color: resolve(CupertinoColors.label),
      ),
      trackballLineColor: resolve(CupertinoColors.systemGrey),
      legendTextStyle: text.copyWith(
        fontSize: 12,
        letterSpacing: 0,
        color: resolve(CupertinoColors.secondaryLabel),
      ),
    );
  }

  /// Gauge tokens for [theme] at [brightness], with increased-contrast
  /// colours if [highContrast].
  static LvGaugeThemeData gauge(
    CupertinoThemeData theme, {
    Brightness? brightness,
    bool highContrast = false,
  }) {
    final _Resolver resolve = _Resolver(theme, brightness, highContrast);
    final Color primary = resolve(theme.primaryColor);
    return LvGaugeThemeData(
      axisLineColor: resolve(CupertinoColors.systemGrey5),
      tickColor: resolve(CupertinoColors.systemGrey),
      minorTickColor: resolve(CupertinoColors.systemGrey3),
      labelStyle: _caption2(
        theme.textTheme.textStyle,
        resolve(CupertinoColors.secondaryLabel),
      ),
      rangeColors: <Color>[
        resolve(CupertinoColors.systemGreen),
        resolve(CupertinoColors.systemOrange),
        resolve(CupertinoColors.systemRed),
      ],
      pointerColor: resolve(CupertinoColors.label),
      barColor: primary,
      focusColor:
          HSLColor.fromColor(
                primary.withValues(alpha: kCupertinoFocusColorOpacity),
              )
              .withLightness(kCupertinoFocusColorBrightness)
              .withSaturation(kCupertinoFocusColorSaturation)
              .toColor(),
    );
  }
}

const List<CupertinoDynamicColor> _systemColors = <CupertinoDynamicColor>[
  CupertinoColors.systemBlue,
  CupertinoColors.systemGreen,
  CupertinoColors.systemOrange,
  CupertinoColors.systemPurple,
  CupertinoColors.systemRed,
  CupertinoColors.systemCyan,
  CupertinoColors.systemPink,
  CupertinoColors.systemIndigo,
  CupertinoColors.systemMint,
  CupertinoColors.systemBrown,
];

/// Apple's caption 2 size (11 pt) and its letter spacing.
TextStyle _caption2(TextStyle text, Color color) =>
    text.copyWith(fontSize: 11, letterSpacing: 0.07, color: color);

/// The light, standard-contrast variant of a dynamic colour, or [color].
Color _lightVariant(Color color) =>
    color is CupertinoDynamicColor ? color.color : color;

/// The distance between two hues around the colour wheel, from 0 to 180.
double _hueGap(double a, double b) {
  final double d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

/// Picks the variant of a [CupertinoDynamicColor] for a brightness and
/// contrast, without a [BuildContext]. Plain colours pass through.
final class _Resolver {
  _Resolver(CupertinoThemeData theme, Brightness? brightness, this.highContrast)
    : dark =
          (brightness ?? theme.brightness ?? Brightness.light) ==
          Brightness.dark;

  final bool dark;
  final bool highContrast;

  Color call(Color color) {
    if (color is! CupertinoDynamicColor) return color;
    return switch ((dark, highContrast)) {
      (false, false) => color.color,
      (false, true) => color.highContrastColor,
      (true, false) => color.darkColor,
      (true, true) => color.darkHighContrastColor,
    };
  }
}
