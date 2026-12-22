## 0.1.0-dev.1

- Scales: `LvLinearScale`, `LvLogScale`, `LvTimeScale` and `LvCategoryScale`, with `LvTicks` for nice numeric ticks and `LvTimeInterval` for calendar ticks.
- X/y data read in place, never copied: `LvXYColumns`, `LvXYMapped` and `LvXYIndexed`, with min-max projection onto the screen. Data in any order is accepted with `sortedByX: false`, for scatter plots.
- `LvFormatter`, `LvNumberFormatter`, and `LvDateTimeFormatter` (patterns such as `'d MMM yyyy'`, plus `LvDateTimeFormatter.auto` for axis ticks), with no locale package needed.
- Theme tokens: `LvTheme`, `LvThemeData` and `LvChartThemeData`, including the tooltip's background and text style, the trackball's line colour and the legend's text style.
