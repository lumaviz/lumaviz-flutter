## Unreleased

- Data grids: `LvMaterialTokens.grid` maps a `ColorScheme` and `TextTheme` onto `LvGridThemeData`, and `fromTheme` (so `LvMaterialTheme`) now fills `LvThemeData.grid`. The header takes surfaceContainerHigh with onSurface text in the title small style, cells onSurface in the body medium style, stripes onSurface at 4%, dividers outlineVariant, the selection primary at 12%, the focus ring and drop line secondary, group headers surfaceContainerHighest and edit errors error. Padding, stripes and the absence of grid lines stay as in core. Needs the `lumaviz_core` release that adds `LvGridThemeData`.

## 0.1.2

- Docs: the README links to the live playground, where every option can be tried and its code copied.

## 0.1.1

- Links to the documentation site and its live gallery, and a description that says what the package is for.

## 0.1.0

First release.

- `LvMaterialTheme`: gives the Lumaviz components below it tokens built from the ambient Material `Theme`, and follows it through light and dark and animated theme changes. `adjust` changes the tokens for the current theme.
- `LvMaterialTokens`: builds `LvThemeData` from a `ThemeData` (`fromTheme`), or chart and gauge tokens from a `ColorScheme` and `TextTheme`. The chart palette starts with primary and tertiary, and spreads further hues around the colour wheel, each with at least 3:1 contrast against the surface.
