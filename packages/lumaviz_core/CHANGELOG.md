## Unreleased

- `LvXYData.project` keeps the lowest and highest values of a pixel column that starts with a missing (NaN) one. Before, the whole column came out as NaN.
- `LvLttb` works around missing values: a NaN or infinite y no longer hides a peak beside it, and is picked only when its bucket holds nothing else.

## 0.1.3

- `LvGridThemeData`, the data grid's tokens: header colour and text style, cell text style, stripes, grid lines, dividers, cell padding, the selection colour, the focus ring, the group header colour and the error colour of an edit that was not accepted. `LvThemeData` holds it as `grid`. Cell text keeps 4.5:1 on a selected row, and the focus ring 3:1, on white and on a stripe; header text keeps 4.5:1 on a group header, and the focus ring 3:1; the error colour keeps 4.5:1 on the header colour, and 3:1 on white and on a stripe.

## 0.1.2

- Docs: the README links to the live playground, where every option can be tried and its code copied.

## 0.1.1

- Links to the documentation site and its live gallery, and a description that says what the package is for.

## 0.1.0

First release.

- Scales: `LvLinearScale`, `LvLogScale`, `LvTimeScale` and `LvCategoryScale`, with `LvTicks` for nice numeric ticks and `LvTimeInterval` for calendar ticks.
- X/y data read in place, never copied: `LvXYColumns`, `LvXYMapped` and `LvXYIndexed`, with min-max projection onto the screen. Data in any order is accepted with `sortedByX: false`, for scatter plots. Readers keep facts about the data, such as its bounds, while the data object and its `revision` stay the same: after changing values in place, make a new data object over them.
- `LvFormatter`, `LvNumberFormatter`, and `LvDateTimeFormatter` (patterns such as `'d MMM yyyy'`, plus `LvDateTimeFormatter.auto` for axis ticks), with no locale package needed.
- Theme tokens: `LvTheme`, `LvThemeData` and `LvChartThemeData`, including the tooltip's background and text style, the trackball's line colour and the legend's text style.
- Live series: `LvSeriesController` keeps the newest points of a stream in an `LvXYRingBuffer`, a fixed-capacity ring buffer over two `Float64List`s, with `append`, `appendAll` and `clear`. Listeners hear about changes once per frame, never during build or layout. The buffer keeps its bounds up to date in about `2 * sqrt(capacity)` steps and counts the points it has `dropped`.
- `LvXYData.revision` and `LvXYData.changes`, for readers that cache facts about data that changes. Both are fixed (0 and null) for columns, mapped and indexed data.
- `LvLttb`: Largest-Triangle-Three-Buckets downsampling, returning the kept indices as an `Int32List` (`select`, or `selectInto` a reused list). Typed columns and ring buffers are read straight from their lists.
- Gauge theme tokens: `LvGaugeThemeData`, under `LvThemeData.gauge`, for axis lines, ticks, labels, range colours, pointers, bars and the focus ring.
- Contrast on white, as WCAG 2.2 asks: default text has at least 4.5:1, and the marks that carry values (axis lines, tick marks, the trackball line, gauge ticks, pointers and bars) at least 3:1. Grid lines and gauge tracks stay faint on purpose. The Okabe–Ito palette keeps its orange and sky blue, below 3:1, for colour-blind readers; the docs say how to pass darker colours.
