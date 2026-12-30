import 'package:flutter/widgets.dart';
import 'package:lumaviz_core/lumaviz_core.dart';

/// The gallery's own colours, around the components, for one brightness.
@immutable
class GalleryColors {
  const GalleryColors._({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.text,
    required this.muted,
    required this.border,
    required this.accent,
    required this.selection,
    required this.components,
  });

  static const GalleryColors light = GalleryColors._(
    brightness: Brightness.light,
    background: Color(0xFFF9FAFB),
    surface: Color(0xFFFFFFFF),
    text: Color(0xFF111827),
    muted: Color(0xFF4B5563),
    border: Color(0xFFE5E7EB),
    accent: Color(0xFF0072B2),
    selection: Color(0x1A0072B2),
    components: LvThemeData.fallback,
  );

  static const GalleryColors dark = GalleryColors._(
    brightness: Brightness.dark,
    background: Color(0xFF0B1120),
    surface: Color(0xFF111827),
    text: Color(0xFFF3F4F6),
    muted: Color(0xFFB4BCC8),
    border: Color(0xFF1F2937),
    accent: Color(0xFF56B4E9),
    selection: Color(0x3356B4E9),
    components: _darkComponents,
  );

  static GalleryColors of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color text;
  final Color muted;
  final Color border;
  final Color accent;
  final Color selection;

  /// The Lumaviz tokens for this brightness. The `lumaviz_material` and
  /// `lumaviz_cupertino` adapters derive these from an app's own theme.
  final LvThemeData components;
}

/// Lumaviz tokens for a dark background, written out by hand: the palette
/// keeps the Okabe–Ito hues, with the black swapped for white.
const LvThemeData _darkComponents = LvThemeData(
  chart: LvChartThemeData(
    palette: <Color>[
      Color(0xFF56B4E9),
      Color(0xFFE69F00),
      Color(0xFF009E73),
      Color(0xFFCC79A7),
      Color(0xFF0072B2),
      Color(0xFFD55E00),
      Color(0xFFF3F4F6),
    ],
    axisLineColor: Color(0xFF6B7280),
    gridLineColor: Color(0x26F3F4F6),
    labelStyle: TextStyle(fontSize: 11, color: Color(0xFFB4BCC8)),
    tooltipColor: Color(0xF2F3F4F6),
    tooltipTextStyle: TextStyle(
      fontSize: 12,
      height: 1.4,
      color: Color(0xFF111827),
    ),
    trackballLineColor: Color(0x99B4BCC8),
    legendTextStyle: TextStyle(fontSize: 12, color: Color(0xFFE5E7EB)),
  ),
  gauge: LvGaugeThemeData(
    axisLineColor: Color(0xFF374151),
    tickColor: Color(0xFFB4BCC8),
    minorTickColor: Color(0xFF6B7280),
    labelStyle: TextStyle(fontSize: 11, color: Color(0xFFB4BCC8)),
    pointerColor: Color(0xFFF3F4F6),
    barColor: Color(0xFF56B4E9),
    focusColor: Color(0xFF56B4E9),
  ),
  grid: LvGridThemeData(
    headerColor: Color(0xFF1F2937),
    headerTextStyle: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: Color(0xFFF3F4F6),
    ),
    cellTextStyle: TextStyle(fontSize: 13, color: Color(0xFFE5E7EB)),
    stripeColor: Color(0x0AF3F4F6),
    dividerColor: Color(0xFF374151),
    selectionColor: Color(0x3356B4E9),
    focusColor: Color(0xFF56B4E9),
    groupHeaderColor: Color(0xFF273244),
    errorColor: Color(0xFFF87171),
  ),
);
