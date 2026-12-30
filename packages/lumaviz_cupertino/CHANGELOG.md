## Unreleased

- Data grids: `LvCupertinoTokens.grid` maps a `CupertinoThemeData`, brightness and increased contrast onto `LvGridThemeData`, and `fromTheme` (so `LvCupertinoTheme`) now fills `LvThemeData.grid`. The header takes secondarySystemBackground with label text at 13 pt semibold, cells label text at 15 pt, stripes quaternarySystemFill, dividers separator, the selection the primary colour at 15%, the focus ring and drop line the gauge's focus halo, group headers systemGrey5, and edit errors systemRed's increased-contrast variant, which reads at 4.5:1 on the header in every appearance. Padding, stripes and the absence of grid lines stay as in core. Needs the `lumaviz_core` release that adds `LvGridThemeData`.

## 0.1.2

- Docs: the README links to the live playground, where every option can be tried and its code copied.

## 0.1.1

- Links to the documentation site and its live gallery, and a description that says what the package is for.

## 0.1.0

First release.

- `LvCupertinoTheme`: gives the Lumaviz components below it tokens built from the ambient `CupertinoTheme` and Apple's system colours, and follows the theme, light and dark appearance, and increased contrast. `adjust` changes the tokens for the current theme.
- `LvCupertinoTokens`: builds `LvThemeData` from a `CupertinoThemeData` at a given brightness and contrast, or chart and gauge tokens on their own. The chart palette is the primary colour, then system colours not close to it in hue.
