## Unreleased

- Docs: a link to the documentation site.

## 0.1.0

First release.

- `LvMaterialTheme`: gives the Lumaviz components below it tokens built from the ambient Material `Theme`, and follows it through light and dark and animated theme changes. `adjust` changes the tokens for the current theme.
- `LvMaterialTokens`: builds `LvThemeData` from a `ThemeData` (`fromTheme`), or chart and gauge tokens from a `ColorScheme` and `TextTheme`. The chart palette starts with primary and tertiary, and spreads further hues around the colour wheel, each with at least 3:1 contrast against the surface.
