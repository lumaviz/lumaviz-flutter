---
title: Theme a Flutter data grid
description: Colours, text styles, stripes, grid lines and padding of a Lumaviz Flutter data grid through LvGridThemeData, or taken from a Material 3 or Cupertino theme by an adapter.
image: grid-rtl-dark.png
---

# Theming

The grid follows the nearest `LvTheme` and its `LvGridThemeData`, from `lumaviz_core`:

```dart
LvTheme(
  data: LvThemeData.fallback.copyWith(
    grid: const LvGridThemeData(
      headerColor: Color(0xFF1F2937),
      headerTextStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFFF3F4F6)),
      cellTextStyle: TextStyle(fontSize: 13, color: Color(0xFFE5E7EB)),
      stripeColor: Color(0x0AF3F4F6),
      dividerColor: Color(0xFF374151),
      selectionColor: Color(0x3356B4E9),
      focusColor: Color(0xFF56B4E9),
    ),
  ),
  child: grid,
)
```

| Token | What it colours |
| --- | --- |
| `headerColor`, `headerTextStyle` | The header rows |
| `cellTextStyle` | The default text cell |
| `stripeColor` | Every other row |
| `gridLineColor` | Lines between cells; transparent by default |
| `dividerColor` | Under the header, and where pinned columns and frozen rows end |
| `cellPadding` | Around each cell's content |
| `selectionColor` | Selected rows |
| `focusColor` | The focus ring, and the drop line of a column being moved |
| `groupHeaderColor` | Group header rows |
| `errorColor` | An editor's outline and message when a value isn't accepted |

![The grid right to left, in a dark theme](../assets/images/grid-rtl-dark.png)

## From a Material or Cupertino theme

The adapters fill the grid's tokens from your app's theme, with the charts' and gauges':

```dart
// flutter pub add lumaviz_material
MaterialApp(
  theme: ThemeData(colorSchemeSeed: Colors.teal),
  builder: (BuildContext context, Widget? child) => LvMaterialTheme(child: child!),
  home: const Orders(),
)
```

Under `LvMaterialTheme`, the header takes `surfaceContainerHigh` and `titleSmall`, cells `bodyMedium`, selection the primary colour, the focus ring the secondary, group headers `surfaceContainerHighest`, and errors the scheme's error colour.

```dart
// flutter pub add lumaviz_cupertino
CupertinoApp(
  builder: (BuildContext context, Widget? child) => LvCupertinoTheme(child: child!),
  home: const Orders(),
)
```

Under `LvCupertinoTheme`, the header takes the secondary system background, lines the system separator, selection the primary colour, and errors system red, at iOS text sizes (13 points for headers, 15 for cells), following dark appearance and increased contrast.

Both keep text on the header and the rows at 4.5:1 contrast or more. To change a token, pass `adjust`:

```dart
LvMaterialTheme(
  adjust: (LvThemeData tokens) => tokens.copyWith(
    grid: tokens.grid.copyWith(gridLineColor: const Color(0x1F000000)),
  ),
  child: child,
)
```

See [Theming](../theming.md) for the rest.
