---
title: Theming Flutter charts and gauges, with dark mode
description: Style Lumaviz Flutter charts and gauges with theme tokens. Dark mode, custom palettes, and adapters that follow a Material or Cupertino app theme.
image: line-area-step-dark.png
---

# Theming

!!! tip "Try it live"
    Change every option of the chart, palettes included, and copy the code in the [playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart).

Every chart and gauge takes its colours, line widths and text styles from the nearest `LvTheme`. Without one, they use light defaults whose text has at least 4.5:1 contrast on white, and whose value-carrying marks have at least 3:1.

```dart
LvTheme(
  data: LvThemeData(
    chart: LvChartThemeData(
      palette: <Color>[Color(0xFF6366F1), Color(0xFFF59E0B), Color(0xFF10B981)],
      lineWidth: 2,
    ),
    gauge: LvGaugeThemeData(barColor: Color(0xFF6366F1)),
  ),
  child: dashboard,
)
```

`LvChartThemeData` holds the palette, axis, grid and trackball colours, label, tooltip and legend text styles, and line width. `LvGaugeThemeData` holds the axis line, tick, label, range, pointer, bar and focus ring styles. `LvGridThemeData` holds the data grid's header, cell, stripe, grid line, divider, selection, focus, group header and error styles, and its cell padding ([grid theming](grid/theming.md)). Every theme class has `copyWith`, `lerp` and value equality, so a theme animates smoothly. A series, axis or pointer can still override its own colour.

## Dark mode

![A chart in a dark theme](assets/images/line-area-step-dark.png)

Give the components dark tokens when your app is dark, for example by picking `LvThemeData` from the platform brightness:

```dart
final bool dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;

LvTheme(data: dark ? myDarkTokens : LvThemeData.fallback, child: child)
```

Or let an adapter build both from your app's theme.

## Material apps

```sh
flutter pub add lumaviz_material
```

```dart
MaterialApp(
  theme: ThemeData(colorSchemeSeed: Colors.teal),
  darkTheme: ThemeData(colorSchemeSeed: Colors.teal, brightness: Brightness.dark),
  builder: (BuildContext context, Widget? child) => LvMaterialTheme(child: child!),
  home: const Dashboard(),
)
```

Charts, gauges and data grids below `LvMaterialTheme` take their colours and text from the `ColorScheme` and `TextTheme`, and follow light, dark and animated theme changes. The palette starts with primary and tertiary, then spreads further hues around the colour wheel, each with at least 3:1 contrast against the surface.

The adapter reads the theme of `material_ui`, the Material library that left the Flutter SDK in 3.47. An app still importing `package:flutter/material.dart` has a different `Theme` class; move to `material_ui` first (`dart fix --apply --code=migrate_design_widgets`).

## Cupertino apps

```sh
flutter pub add lumaviz_cupertino
```

```dart
CupertinoApp(
  theme: const CupertinoThemeData(primaryColor: CupertinoColors.systemIndigo),
  builder: (BuildContext context, Widget? child) => LvCupertinoTheme(child: child!),
  home: const Dashboard(),
)
```

The tokens follow the Cupertino theme, light and dark appearance, and the increased-contrast setting, using Apple's system colours.

## Adjusting adapter tokens

Both adapters take `adjust`, which changes the tokens for the current theme, so the change follows light and dark:

```dart
LvMaterialTheme(
  adjust: (LvThemeData tokens) => tokens.copyWith(
    chart: tokens.chart.copyWith(lineWidth: 3),
  ),
  child: child,
)
```

## Colour and contrast

The default palette is the Okabe–Ito palette, chosen so its colours stay apart for colour-blind readers. Its orange and sky blue have less than 3:1 contrast on white; every value is also available through the trackball, tooltip and screen readers, but if each series must reach 3:1, pass darker colours.
