## 0.1.0-dev.1

- Scales: `LvLinearScale`, `LvLogScale`, `LvTimeScale` and `LvCategoryScale`, with `LvTicks` for nice numeric ticks and `LvTimeInterval` for calendar ticks.
- X/y data read in place, never copied: `LvXYColumns`, `LvXYMapped` and `LvXYIndexed`, with min-max projection onto the screen. Data in any order is accepted with `sortedByX: false`, for scatter plots.
- `LvFormatter`, `LvNumberFormatter`, and `LvDateTimeFormatter` (patterns such as `'d MMM yyyy'`, plus `LvDateTimeFormatter.auto` for axis ticks), with no locale package needed.
- Theme tokens: `LvTheme`, `LvThemeData` and `LvChartThemeData`, including the tooltip's background and text style, the trackball's line colour and the legend's text style.
- Live series: `LvSeriesController` keeps the newest points of a stream in an `LvXYRingBuffer`, a fixed-capacity ring buffer over two `Float64List`s, with `append`, `appendAll` and `clear`. Listeners hear about changes once per frame, never during build or layout. The buffer keeps its bounds up to date in about `2 * sqrt(capacity)` steps and counts the points it has `dropped`.
- `LvXYData.revision` and `LvXYData.changes`, for readers that cache facts about data that changes. Both are fixed (0 and null) for columns, mapped and indexed data.
- `LvLttb`: Largest-Triangle-Three-Buckets downsampling, returning the kept indices as an `Int32List` (`select`, or `selectInto` a reused list). Typed columns and ring buffers are read straight from their lists.
- Gauge theme tokens: `LvGaugeThemeData`, under `LvThemeData.gauge`, for axis lines, ticks, labels, range colours, pointers, bars and the focus ring.
- Contrast: the default chart axis line and tick marks, the trackball line and the gauge's minor ticks are darker, reaching WCAG 2.2's 3:1 on white. Text already reached 4.5:1. The Okabe–Ito palette keeps its orange and sky blue, which stay below 3:1; the docs say how to pass darker colours.
