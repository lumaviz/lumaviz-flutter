import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

/// Visual tokens for charts.
///
/// The defaults suit a light background. The `lumaviz_material` and
/// `lumaviz_cupertino` adapters fill these from the app's design system.
@immutable
final class LvChartThemeData {
  /// Creates chart tokens.
  const LvChartThemeData({
    this.palette = okabeIto,
    this.axisLineColor = const Color(0xFF9AA1AE),
    this.gridLineColor = const Color(0x1F1F2937),
    this.labelStyle = const TextStyle(fontSize: 11, color: Color(0xFF4B5563)),
    this.lineWidth = 2,
    this.labelGap = 6,
    this.tooltipColor = const Color(0xF2111827),
    this.tooltipTextStyle = const TextStyle(
      fontSize: 12,
      height: 1.4,
      color: Color(0xFFF9FAFB),
    ),
    this.trackballLineColor = const Color(0x994B5563),
    this.legendTextStyle = const TextStyle(
      fontSize: 12,
      color: Color(0xFF374151),
    ),
  });

  /// The Okabe–Ito colour-blind-safe palette without its yellow, which is too
  /// faint for thin lines on white.
  static const List<Color> okabeIto = <Color>[
    Color(0xFF0072B2),
    Color(0xFFE69F00),
    Color(0xFF009E73),
    Color(0xFFCC79A7),
    Color(0xFF56B4E9),
    Color(0xFFD55E00),
    Color(0xFF000000),
  ];

  /// Series colours, used in order and repeated when there are more series.
  final List<Color> palette;

  /// The colour of axis lines and tick marks.
  final Color axisLineColor;

  /// The colour of grid lines.
  final Color gridLineColor;

  /// The style of tick labels.
  final TextStyle labelStyle;

  /// The default stroke width of line series.
  final double lineWidth;

  /// The space between a tick label and its axis.
  final double labelGap;

  /// The background of tooltips and the trackball's box.
  final Color tooltipColor;

  /// The style of text in tooltips and the trackball's box.
  final TextStyle tooltipTextStyle;

  /// The colour of the trackball's vertical line.
  final Color trackballLineColor;

  /// The style of series names in the legend.
  final TextStyle legendTextStyle;

  /// The colour of series [index], repeating the palette.
  Color seriesColor(int index) => palette[index % palette.length];

  /// A copy with the given fields replaced.
  LvChartThemeData copyWith({
    List<Color>? palette,
    Color? axisLineColor,
    Color? gridLineColor,
    TextStyle? labelStyle,
    double? lineWidth,
    double? labelGap,
    Color? tooltipColor,
    TextStyle? tooltipTextStyle,
    Color? trackballLineColor,
    TextStyle? legendTextStyle,
  }) => LvChartThemeData(
    palette: palette ?? this.palette,
    axisLineColor: axisLineColor ?? this.axisLineColor,
    gridLineColor: gridLineColor ?? this.gridLineColor,
    labelStyle: labelStyle ?? this.labelStyle,
    lineWidth: lineWidth ?? this.lineWidth,
    labelGap: labelGap ?? this.labelGap,
    tooltipColor: tooltipColor ?? this.tooltipColor,
    tooltipTextStyle: tooltipTextStyle ?? this.tooltipTextStyle,
    trackballLineColor: trackballLineColor ?? this.trackballLineColor,
    legendTextStyle: legendTextStyle ?? this.legendTextStyle,
  );

  /// Interpolates between [a] and [b], for animated theme changes.
  static LvChartThemeData lerp(
    LvChartThemeData a,
    LvChartThemeData b,
    double t,
  ) {
    if (identical(a, b)) return a;
    final List<Color> palette = a.palette.length == b.palette.length
        ? <Color>[
            for (int i = 0; i < a.palette.length; i++)
              Color.lerp(a.palette[i], b.palette[i], t)!,
          ]
        : (t < 0.5 ? a.palette : b.palette);
    return LvChartThemeData(
      palette: palette,
      axisLineColor: Color.lerp(a.axisLineColor, b.axisLineColor, t)!,
      gridLineColor: Color.lerp(a.gridLineColor, b.gridLineColor, t)!,
      labelStyle: TextStyle.lerp(a.labelStyle, b.labelStyle, t)!,
      lineWidth: lerpDouble(a.lineWidth, b.lineWidth, t)!,
      labelGap: lerpDouble(a.labelGap, b.labelGap, t)!,
      tooltipColor: Color.lerp(a.tooltipColor, b.tooltipColor, t)!,
      tooltipTextStyle: TextStyle.lerp(
        a.tooltipTextStyle,
        b.tooltipTextStyle,
        t,
      )!,
      trackballLineColor: Color.lerp(
        a.trackballLineColor,
        b.trackballLineColor,
        t,
      )!,
      legendTextStyle: TextStyle.lerp(a.legendTextStyle, b.legendTextStyle, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LvChartThemeData &&
      _listEquals(other.palette, palette) &&
      other.axisLineColor == axisLineColor &&
      other.gridLineColor == gridLineColor &&
      other.labelStyle == labelStyle &&
      other.lineWidth == lineWidth &&
      other.labelGap == labelGap &&
      other.tooltipColor == tooltipColor &&
      other.tooltipTextStyle == tooltipTextStyle &&
      other.trackballLineColor == trackballLineColor &&
      other.legendTextStyle == legendTextStyle;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(palette),
    axisLineColor,
    gridLineColor,
    labelStyle,
    lineWidth,
    labelGap,
    tooltipColor,
    tooltipTextStyle,
    trackballLineColor,
    legendTextStyle,
  );
}

/// All of Lumaviz's visual tokens. Grid and gauge tokens join [chart] as
/// those packages arrive.
@immutable
final class LvThemeData {
  /// Creates theme data.
  const LvThemeData({this.chart = const LvChartThemeData()});

  /// The tokens used when no [LvTheme] is above a component.
  static const LvThemeData fallback = LvThemeData();

  /// Chart tokens.
  final LvChartThemeData chart;

  /// A copy with the given fields replaced.
  LvThemeData copyWith({LvChartThemeData? chart}) =>
      LvThemeData(chart: chart ?? this.chart);

  /// Interpolates between [a] and [b].
  static LvThemeData lerp(LvThemeData a, LvThemeData b, double t) =>
      LvThemeData(chart: LvChartThemeData.lerp(a.chart, b.chart, t));

  @override
  bool operator ==(Object other) =>
      other is LvThemeData && other.chart == chart;

  @override
  int get hashCode => chart.hashCode;
}

/// Provides [LvThemeData] to the Lumaviz components below it.
class LvTheme extends InheritedTheme {
  /// Creates a theme.
  const LvTheme({super.key, required this.data, required super.child});

  /// The tokens for components below.
  final LvThemeData data;

  /// The nearest theme's data, or [LvThemeData.fallback].
  static LvThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LvTheme>()?.data ??
      LvThemeData.fallback;

  @override
  Widget wrap(BuildContext context, Widget child) =>
      LvTheme(data: data, child: child);

  @override
  bool updateShouldNotify(LvTheme oldWidget) => data != oldWidget.data;
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
