# lumaviz_cupertino

[![Lumaviz: charts, a data grid and gauges for Flutter](https://raw.githubusercontent.com/lumaviz/lumaviz-flutter/main/website/docs/assets/samples/banner.webp)](https://lumaviz.github.io/lumaviz-flutter/)

Maps Cupertino themes (`cupertino_ui`) onto Lumaviz theme tokens, so Lumaviz charts, gauges and data grids follow an iOS-style app's look: its primary colour, Apple's system colours, light and dark appearance, and increased contrast.

Part of [Lumaviz](https://github.com/lumaviz/lumaviz-flutter): free under BSD-3-Clause, with no licence key, and built on Flutter's widgets layer.

```sh
flutter pub add lumaviz_cupertino
```

**[Documentation](https://lumaviz.github.io/lumaviz-flutter/theming/#cupertino-apps)** · **[Live demo](https://lumaviz.github.io/lumaviz-flutter/demo/)** · **[Playground](https://lumaviz.github.io/lumaviz-flutter/demo/#/playground/chart)** · **[Example](https://pub.dev/packages/lumaviz_cupertino/example)**

## Usage

Wrap the app's navigator in `LvCupertinoTheme`, below the Cupertino theme:

```dart
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:lumaviz_cupertino/lumaviz_cupertino.dart';

CupertinoApp(
  theme: const CupertinoThemeData(primaryColor: CupertinoColors.systemIndigo),
  builder: (BuildContext context, Widget? child) => LvCupertinoTheme(child: child!),
  home: const Dashboard(),
)
```

Every Lumaviz chart, gauge and data grid below it now takes its colours and text styles from `CupertinoTheme.of(context)` and the system colours. The tokens follow the theme's brightness, or the platform's when the theme leaves it unset, and switch to Apple's increased-contrast colours when that accessibility setting is on.

`adjust` changes the tokens before the components get them. It receives the tokens for the current theme and appearance:

```dart
LvCupertinoTheme(
  adjust: (LvThemeData tokens) => tokens.copyWith(
    gauge: tokens.gauge.copyWith(axisLineWidth: 12),
  ),
  child: gauge,
)
```

`LvCupertinoTokens` builds the same tokens without a widget, for an `LvTheme` of your own: `LvCupertinoTokens.fromTheme(theme, brightness: Brightness.dark, highContrast: false)`, or `chart`, `gauge` and `palette`.

## How the theme maps

| Token | From |
| --- | --- |
| Chart palette | the primary colour, then systemBlue, Green, Orange, Purple, Red, Cyan, Pink, Indigo, Mint and Brown, without those close in hue to the primary |
| Axis lines | systemGrey2 |
| Grid lines | separator |
| Tick labels | secondaryLabel, 11 pt |
| Tooltip | systemGrey5, with label text at 13 pt |
| Trackball line | systemGrey |
| Legend text | secondaryLabel, 12 pt |
| Gauge axis line | systemGrey5 |
| Gauge ticks | systemGrey; minor ticks systemGrey3 |
| Gauge ranges | systemGreen, systemOrange, systemRed |
| Needles and markers | label |
| Gauge bars | the primary colour |
| Focus ring | the primary colour, lightened like Cupertino's focus halo |

Text uses the theme's text style, so a custom font carries over. With the default systemBlue primary, the palette starts blue, green, orange, purple, red, and the same colours are left out in every appearance, so a series keeps its colour when the appearance changes. Sizes such as line widths keep Lumaviz's defaults; change them with `adjust`.

## Requirements

The adapter reads the theme of `cupertino_ui`, the Cupertino library that left the Flutter SDK in 3.47. Apps still importing `package:flutter/cupertino.dart` should move to `cupertino_ui` first (`dart fix --apply --code=migrate_design_widgets`). The Lumaviz components themselves don't depend on Cupertino.

## Help and licence

Ask in [Discussions](https://github.com/lumaviz/lumaviz-flutter/discussions), or report a bug in [Issues](https://github.com/lumaviz/lumaviz-flutter/issues). [BSD-3-Clause](https://github.com/lumaviz/lumaviz-flutter/blob/main/LICENSE), free for any use.
