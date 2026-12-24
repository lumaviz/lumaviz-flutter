## 0.1.2

- Docs: the README links to the live playground, where every option can be tried and its code copied.

## 0.1.1

- Links to the documentation site and its live gallery, and a description that says what the package is for.

## 0.1.0

First release.

- `LvCupertinoTheme`: gives the Lumaviz components below it tokens built from the ambient `CupertinoTheme` and Apple's system colours, and follows the theme, light and dark appearance, and increased contrast. `adjust` changes the tokens for the current theme.
- `LvCupertinoTokens`: builds `LvThemeData` from a `CupertinoThemeData` at a given brightness and contrast, or chart and gauge tokens on their own. The chart palette is the primary colour, then system colours not close to it in hue.
