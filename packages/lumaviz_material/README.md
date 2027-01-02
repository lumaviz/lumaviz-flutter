# lumaviz_material

[![Lumaviz: charts, a data grid and gauges for Flutter](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/banner.webp)](https://lumaviz.github.io/lumaviz-flutter/)

Maps Material themes (`material_ui`) onto Lumaviz theme tokens, so Lumaviz charts, gauges and data grids follow a Material app's colours and type, in light and dark.

Part of [Lumaviz](https://github.com/lumaviz/lumaviz-flutter): free under BSD-3-Clause, with no licence key, and built on Flutter's widgets layer.

```sh
flutter pub add lumaviz_material
```

**[Documentation](https://lumaviz.github.io/lumaviz-flutter/theming/#material-apps)** · **[Live demo](https://lumaviz.github.io/lumaviz-flutter/demo/)** · **[Playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart)** · **[Example](https://pub.dev/packages/lumaviz_material/example)**

## Usage

Wrap the app's navigator in `LvMaterialTheme`, below the Material theme:

```dart
import 'package:lumaviz_material/lumaviz_material.dart';
import 'package:material_ui/material_ui.dart';

MaterialApp(
  theme: ThemeData(colorSchemeSeed: Colors.teal),
  darkTheme: ThemeData(colorSchemeSeed: Colors.teal, brightness: Brightness.dark),
  builder: (BuildContext context, Widget? child) => LvMaterialTheme(child: child!),
  home: const Dashboard(),
)
```

Every Lumaviz chart, gauge and data grid below it now takes its colours and text styles from `Theme.of(context)`. When the theme changes (light to dark, a new seed colour) the tokens follow, through each frame of the app's theme animation.

`adjust` changes the tokens before the components get them. It receives the tokens for the current theme, so the change follows light and dark:

```dart
LvMaterialTheme(
  adjust: (LvThemeData tokens) => tokens.copyWith(
    chart: tokens.chart.copyWith(lineWidth: 3),
  ),
  child: chart,
)
```

`LvMaterialTokens` builds the same tokens without a widget: `LvMaterialTokens.fromTheme(theme)`, or `chart(scheme)`, `gauge(scheme)` and `palette(scheme)` from a `ColorScheme`, for an `LvTheme` of your own.

## How the theme maps

| Token | From |
| --- | --- |
| Chart palette | primary, tertiary, then five hues spread around the colour wheel at the primary's lightness, each with at least 3:1 contrast against the surface |
| Axis and trackball lines | outline |
| Grid lines | outlineVariant |
| Tick labels | bodySmall in onSurfaceVariant |
| Tooltip | inverseSurface, with bodySmall text in onInverseSurface |
| Legend text | labelMedium in onSurface |
| Gauge axis line | surfaceContainerHighest |
| Gauge ticks | onSurfaceVariant; minor ticks outline |
| Gauge ranges | green and orange with 3:1 contrast against the surface, then error |
| Needles and markers | onSurface |
| Gauge bars | primary |
| Focus ring | secondary |

The secondary colour isn't in the palette: in Material schemes it shares the primary's hue, so two series would be hard to tell apart. Sizes such as line widths keep Lumaviz's defaults; change them with `adjust`.

## Requirements

The adapter reads the theme of `material_ui`, the Material library that left the Flutter SDK in 3.47. Apps still importing `package:flutter/material.dart` have a different `Theme` and should move to `material_ui` first (`dart fix --apply --code=migrate_design_widgets`). The Lumaviz components themselves don't depend on Material.

## Help and licence

Ask in [Discussions](https://github.com/lumaviz/lumaviz-flutter/discussions), or report a bug in [Issues](https://github.com/lumaviz/lumaviz-flutter/issues). [BSD-3-Clause](https://github.com/lumaviz/lumaviz-flutter/blob/main/LICENSE), free for any use.
