import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

/// Visual tokens for charts.
///
/// The defaults suit a light background. On white, text has at least 4.5:1
/// contrast, and axis lines, tick marks and the trackball line at least
/// 3:1, as WCAG 2.2 asks of graphics needed to read the chart. Grid lines
/// stay fainter on purpose: they guide the eye but carry no value of their
/// own. The `lumaviz_material` and
/// `lumaviz_cupertino` adapters fill these from the app's design system.
@immutable
final class LvChartThemeData {
  /// Creates chart tokens.
  const LvChartThemeData({
    this.palette = okabeIto,
    this.axisLineColor = const Color(0xFF868D99),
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
    this.trackballLineColor = const Color(0xB34B5563),
    this.legendTextStyle = const TextStyle(
      fontSize: 12,
      color: Color(0xFF374151),
    ),
  });

  /// The Okabe–Ito colour-blind-safe palette without its yellow, which is too
  /// faint for thin lines on white.
  ///
  /// Its orange and sky blue have less than 3:1 contrast on white, the
  /// minimum WCAG 2.2 asks of graphics that carry information. Charts also
  /// give every value through tooltips, the trackball and screen readers,
  /// but an app that needs every series at 3:1 can pass darker colours, as
  /// `lumaviz_material` does from a `ColorScheme`.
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

  /// The colour of grid lines. The default is faint, so the series stand
  /// out; the tick labels carry the values.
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
    return LvChartThemeData(
      palette: _lerpColors(a.palette, b.palette, t),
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

/// Visual tokens for gauges.
///
/// The defaults suit a light background. A gauge's own settings, such as a
/// range's colour or an axis's line width, win over these. On white, labels
/// have at least 4.5:1 contrast, and ticks, pointers and bars at least 3:1,
/// as WCAG 2.2 asks of graphics needed to read a value. The axis line is a
/// light track behind ranges and bars, which carry the value.
@immutable
final class LvGaugeThemeData {
  /// Creates gauge tokens.
  const LvGaugeThemeData({
    this.axisLineColor = const Color(0xFFE5E7EB),
    this.axisLineWidth = 6,
    this.tickColor = const Color(0xFF6B7280),
    this.minorTickColor = const Color(0xFF868D99),
    this.tickLength = 8,
    this.minorTickLength = 4,
    this.tickWidth = 1.5,
    this.minorTickWidth = 1,
    this.labelStyle = const TextStyle(fontSize: 11, color: Color(0xFF4B5563)),
    this.labelGap = 4,
    this.rangeColors = trafficLight,
    this.pointerColor = const Color(0xFF1F2937),
    this.barColor = const Color(0xFF0072B2),
    this.focusColor = const Color(0xFF0072B2),
  });

  /// Green, orange and red from the Okabe–Ito palette, which stay apart for
  /// colour-blind readers: the usual good, warning and danger ranges. The
  /// orange has less than 3:1 contrast on white; the pointer, not the range,
  /// shows the value.
  static const List<Color> trafficLight = <Color>[
    Color(0xFF009E73),
    Color(0xFFE69F00),
    Color(0xFFD55E00),
  ];

  /// The colour of an axis line, the track that ranges and bars sit on.
  final Color axisLineColor;

  /// The width of an axis line.
  final double axisLineWidth;

  /// The colour of major ticks.
  final Color tickColor;

  /// The colour of minor ticks.
  final Color minorTickColor;

  /// The length of major ticks.
  final double tickLength;

  /// The length of minor ticks.
  final double minorTickLength;

  /// The stroke width of major ticks.
  final double tickWidth;

  /// The stroke width of minor ticks.
  final double minorTickWidth;

  /// The style of tick labels.
  final TextStyle labelStyle;

  /// The space between a tick and its label.
  final double labelGap;

  /// Colours for ranges without their own, used in order and repeated.
  final List<Color> rangeColors;

  /// The colour of needles and markers.
  final Color pointerColor;

  /// The colour of bars.
  final Color barColor;

  /// The colour of the ring around a pointer that has keyboard focus.
  final Color focusColor;

  /// The colour of range [index] on its axis, repeating [rangeColors].
  Color rangeColor(int index) => rangeColors[index % rangeColors.length];

  /// A copy with the given fields replaced.
  LvGaugeThemeData copyWith({
    Color? axisLineColor,
    double? axisLineWidth,
    Color? tickColor,
    Color? minorTickColor,
    double? tickLength,
    double? minorTickLength,
    double? tickWidth,
    double? minorTickWidth,
    TextStyle? labelStyle,
    double? labelGap,
    List<Color>? rangeColors,
    Color? pointerColor,
    Color? barColor,
    Color? focusColor,
  }) => LvGaugeThemeData(
    axisLineColor: axisLineColor ?? this.axisLineColor,
    axisLineWidth: axisLineWidth ?? this.axisLineWidth,
    tickColor: tickColor ?? this.tickColor,
    minorTickColor: minorTickColor ?? this.minorTickColor,
    tickLength: tickLength ?? this.tickLength,
    minorTickLength: minorTickLength ?? this.minorTickLength,
    tickWidth: tickWidth ?? this.tickWidth,
    minorTickWidth: minorTickWidth ?? this.minorTickWidth,
    labelStyle: labelStyle ?? this.labelStyle,
    labelGap: labelGap ?? this.labelGap,
    rangeColors: rangeColors ?? this.rangeColors,
    pointerColor: pointerColor ?? this.pointerColor,
    barColor: barColor ?? this.barColor,
    focusColor: focusColor ?? this.focusColor,
  );

  /// Interpolates between [a] and [b], for animated theme changes.
  static LvGaugeThemeData lerp(
    LvGaugeThemeData a,
    LvGaugeThemeData b,
    double t,
  ) {
    if (identical(a, b)) return a;
    return LvGaugeThemeData(
      axisLineColor: Color.lerp(a.axisLineColor, b.axisLineColor, t)!,
      axisLineWidth: lerpDouble(a.axisLineWidth, b.axisLineWidth, t)!,
      tickColor: Color.lerp(a.tickColor, b.tickColor, t)!,
      minorTickColor: Color.lerp(a.minorTickColor, b.minorTickColor, t)!,
      tickLength: lerpDouble(a.tickLength, b.tickLength, t)!,
      minorTickLength: lerpDouble(a.minorTickLength, b.minorTickLength, t)!,
      tickWidth: lerpDouble(a.tickWidth, b.tickWidth, t)!,
      minorTickWidth: lerpDouble(a.minorTickWidth, b.minorTickWidth, t)!,
      labelStyle: TextStyle.lerp(a.labelStyle, b.labelStyle, t)!,
      labelGap: lerpDouble(a.labelGap, b.labelGap, t)!,
      rangeColors: _lerpColors(a.rangeColors, b.rangeColors, t),
      pointerColor: Color.lerp(a.pointerColor, b.pointerColor, t)!,
      barColor: Color.lerp(a.barColor, b.barColor, t)!,
      focusColor: Color.lerp(a.focusColor, b.focusColor, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LvGaugeThemeData &&
      other.axisLineColor == axisLineColor &&
      other.axisLineWidth == axisLineWidth &&
      other.tickColor == tickColor &&
      other.minorTickColor == minorTickColor &&
      other.tickLength == tickLength &&
      other.minorTickLength == minorTickLength &&
      other.tickWidth == tickWidth &&
      other.minorTickWidth == minorTickWidth &&
      other.labelStyle == labelStyle &&
      other.labelGap == labelGap &&
      _listEquals(other.rangeColors, rangeColors) &&
      other.pointerColor == pointerColor &&
      other.barColor == barColor &&
      other.focusColor == focusColor;

  @override
  int get hashCode => Object.hash(
    axisLineColor,
    axisLineWidth,
    tickColor,
    minorTickColor,
    tickLength,
    minorTickLength,
    tickWidth,
    minorTickWidth,
    labelStyle,
    labelGap,
    Object.hashAll(rangeColors),
    pointerColor,
    barColor,
    focusColor,
  );
}

/// Visual tokens for data grids.
///
/// The defaults suit a light background. On white, header and cell text
/// have at least 4.5:1 contrast, as WCAG 2.2 asks of text. Stripes and
/// grid lines stay faint: they guide the eye along a row but carry no value
/// of their own. Rows have no background of their own, so the grid shows
/// what is behind it. The `lumaviz_material` and `lumaviz_cupertino`
/// adapters will fill these from the app's design system.
@immutable
final class LvGridThemeData {
  /// Creates grid tokens.
  const LvGridThemeData({
    this.headerColor = const Color(0xFFF3F4F6),
    this.headerTextStyle = const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: Color(0xFF111827),
    ),
    this.cellTextStyle = const TextStyle(
      fontSize: 13,
      color: Color(0xFF1F2937),
    ),
    this.stripeColor = const Color(0x0A111827),
    this.gridLineColor = const Color(0x00000000),
    this.dividerColor = const Color(0xFFD1D5DB),
    this.cellPadding = const EdgeInsetsDirectional.symmetric(horizontal: 12),
    this.selectionColor = const Color(0x260072B2),
    this.focusColor = const Color(0xFF0072B2),
    this.groupHeaderColor = const Color(0xFFE5E7EB),
    this.errorColor = const Color(0xFFB91C1C),
  });

  /// The background of the header row.
  final Color headerColor;

  /// The style of column labels in the header row.
  final TextStyle headerTextStyle;

  /// The style of text in data cells.
  final TextStyle cellTextStyle;

  /// The background of every second row. Transparent turns stripes off.
  final Color stripeColor;

  /// The colour of the lines between rows and between columns. The default
  /// is transparent: stripes separate the rows.
  final Color gridLineColor;

  /// The colour of the line under the header row and the line after the
  /// pinned columns.
  final Color dividerColor;

  /// The space around the content of a header or data cell.
  final EdgeInsetsGeometry cellPadding;

  /// The background of selected rows, over the stripes. Keep it light
  /// enough that cell text still reads.
  final Color selectionColor;

  /// The colour of the ring around the cell that has keyboard focus.
  final Color focusColor;

  /// The background of a group's header row, under [headerTextStyle].
  final Color groupHeaderColor;

  /// The border of a cell whose edit was not accepted, and the text of the
  /// message that says why, shown on [headerColor].
  final Color errorColor;

  /// A copy with the given fields replaced.
  LvGridThemeData copyWith({
    Color? headerColor,
    TextStyle? headerTextStyle,
    TextStyle? cellTextStyle,
    Color? stripeColor,
    Color? gridLineColor,
    Color? dividerColor,
    EdgeInsetsGeometry? cellPadding,
    Color? selectionColor,
    Color? focusColor,
    Color? groupHeaderColor,
    Color? errorColor,
  }) => LvGridThemeData(
    headerColor: headerColor ?? this.headerColor,
    headerTextStyle: headerTextStyle ?? this.headerTextStyle,
    cellTextStyle: cellTextStyle ?? this.cellTextStyle,
    stripeColor: stripeColor ?? this.stripeColor,
    gridLineColor: gridLineColor ?? this.gridLineColor,
    dividerColor: dividerColor ?? this.dividerColor,
    cellPadding: cellPadding ?? this.cellPadding,
    selectionColor: selectionColor ?? this.selectionColor,
    focusColor: focusColor ?? this.focusColor,
    groupHeaderColor: groupHeaderColor ?? this.groupHeaderColor,
    errorColor: errorColor ?? this.errorColor,
  );

  /// Interpolates between [a] and [b], for animated theme changes.
  static LvGridThemeData lerp(LvGridThemeData a, LvGridThemeData b, double t) {
    if (identical(a, b)) return a;
    return LvGridThemeData(
      headerColor: Color.lerp(a.headerColor, b.headerColor, t)!,
      headerTextStyle: TextStyle.lerp(a.headerTextStyle, b.headerTextStyle, t)!,
      cellTextStyle: TextStyle.lerp(a.cellTextStyle, b.cellTextStyle, t)!,
      stripeColor: Color.lerp(a.stripeColor, b.stripeColor, t)!,
      gridLineColor: Color.lerp(a.gridLineColor, b.gridLineColor, t)!,
      dividerColor: Color.lerp(a.dividerColor, b.dividerColor, t)!,
      cellPadding: EdgeInsetsGeometry.lerp(a.cellPadding, b.cellPadding, t)!,
      selectionColor: Color.lerp(a.selectionColor, b.selectionColor, t)!,
      focusColor: Color.lerp(a.focusColor, b.focusColor, t)!,
      groupHeaderColor: Color.lerp(a.groupHeaderColor, b.groupHeaderColor, t)!,
      errorColor: Color.lerp(a.errorColor, b.errorColor, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LvGridThemeData &&
      other.headerColor == headerColor &&
      other.headerTextStyle == headerTextStyle &&
      other.cellTextStyle == cellTextStyle &&
      other.stripeColor == stripeColor &&
      other.gridLineColor == gridLineColor &&
      other.dividerColor == dividerColor &&
      other.cellPadding == cellPadding &&
      other.selectionColor == selectionColor &&
      other.focusColor == focusColor &&
      other.groupHeaderColor == groupHeaderColor &&
      other.errorColor == errorColor;

  @override
  int get hashCode => Object.hash(
    headerColor,
    headerTextStyle,
    cellTextStyle,
    stripeColor,
    gridLineColor,
    dividerColor,
    cellPadding,
    selectionColor,
    focusColor,
    groupHeaderColor,
    errorColor,
  );
}

/// All of Lumaviz's visual tokens: [chart], [gauge] and [grid].
@immutable
final class LvThemeData {
  /// Creates theme data.
  const LvThemeData({
    this.chart = const LvChartThemeData(),
    this.gauge = const LvGaugeThemeData(),
    this.grid = const LvGridThemeData(),
  });

  /// The tokens used when no [LvTheme] is above a component.
  static const LvThemeData fallback = LvThemeData();

  /// Chart tokens.
  final LvChartThemeData chart;

  /// Gauge tokens.
  final LvGaugeThemeData gauge;

  /// Data grid tokens.
  final LvGridThemeData grid;

  /// A copy with the given fields replaced.
  LvThemeData copyWith({
    LvChartThemeData? chart,
    LvGaugeThemeData? gauge,
    LvGridThemeData? grid,
  }) => LvThemeData(
    chart: chart ?? this.chart,
    gauge: gauge ?? this.gauge,
    grid: grid ?? this.grid,
  );

  /// Interpolates between [a] and [b].
  static LvThemeData lerp(LvThemeData a, LvThemeData b, double t) =>
      LvThemeData(
        chart: LvChartThemeData.lerp(a.chart, b.chart, t),
        gauge: LvGaugeThemeData.lerp(a.gauge, b.gauge, t),
        grid: LvGridThemeData.lerp(a.grid, b.grid, t),
      );

  @override
  bool operator ==(Object other) =>
      other is LvThemeData &&
      other.chart == chart &&
      other.gauge == gauge &&
      other.grid == grid;

  @override
  int get hashCode => Object.hash(chart, gauge, grid);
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

/// Lerps colour lists of the same length colour by colour, and switches
/// lists of different lengths halfway.
List<Color> _lerpColors(List<Color> a, List<Color> b, double t) =>
    a.length == b.length
    ? <Color>[for (int i = 0; i < a.length; i++) Color.lerp(a[i], b[i], t)!]
    : (t < 0.5 ? a : b);
