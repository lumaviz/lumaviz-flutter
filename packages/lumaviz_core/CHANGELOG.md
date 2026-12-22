## 0.1.0-dev.1

- Scales: `LvLinearScale`, `LvLogScale`, `LvTimeScale` and `LvCategoryScale`, with `LvTicks` for nice numeric ticks and `LvTimeInterval` for calendar ticks.
- X/y data read in place, never copied: `LvXYColumns`, `LvXYMapped` and `LvXYIndexed`, with min-max projection onto the screen. Data in any order is accepted with `sortedByX: false`, for scatter plots.
- `LvFormatter` and `LvNumberFormatter`.
- Theme tokens: `LvTheme`, `LvThemeData` and `LvChartThemeData`.
