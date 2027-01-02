## Unreleased

- **Missing values draw as gaps.** A NaN or infinite y in a line, step line, area or sparkline made the whole series vanish. The line now breaks there and starts again, and a point with no neighbours is a dot. The axes fit the finite values, and bars leave out an infinite value as they did NaN. See [Missing values](https://lumaviz.github.io/lumaviz-flutter/charts/series/#missing-values) in the documentation, also for custom renderers.
- An x-axis with a `min` above its `max` is an error that says so, in debug builds. It drew an empty plot. Release builds draw the axis from the smaller value to the larger. An `xRange` on the controller works with its ends in either order.
- The Left and Right keys step past missing values. Before, landing on one hid the trackball or tooltip and sent the next press back to the middle.
- A line, step line or area of a single point draws a dot, as a sparkline does. Before, it drew nothing.
- Axis labels stay inside the chart. A label at the edge, such as the first x label of a chart without y labels, was drawn partly outside it; it now moves in just enough to fit. The plot and the other labels keep their places. An x label wider than the whole chart ends in an ellipsis.
- `title` on every axis says what it measures: under the x labels, and beside the y labels, reading upwards. Screen readers read it with the chart.
- Category names too long for their bands end in an ellipsis. Before, names that would overlap were left out, sometimes all but one. A chart whose names overlapped looks different; one whose names fit does not.
- A log y-axis no longer throws when a series has no values.
- Docs: a page for each chart type, with its picture, code and every option, and samples that run in the page. The README shows what there is and how to start; the long reference moved to the documentation. The main classes show a picture and an example in the API reference.

## 0.1.2

- `fitVisible` on `LvNumericAxis` and `LvLogAxis`: as the y-axis, the range fits the shown series' points in view, rather than all of the data, as x zooms, pans or follows live data. A y range on the controller wins, and `min` and `max` still fix their ends. Sorted data is searched, and large `LvXYColumns` read through their block summary, so a million points cost about a hundred reads a frame; data in any order keeps its whole range.
- Docs: the README links to the live playground, where every option can be tried and its code copied.

## 0.1.1

- Docs: screenshots on pub.dev, and images and clips in the README that link to their pages in the documentation.
- Links to the documentation site and its live gallery, and a description that says what the package is for.

## 0.1.0

First release.

- `LvCartesianChart`: a chart with numeric x and y axes, tick labels and grid lines, drawn by one render object. It follows `LvTheme` and the platform text size, and describes itself to screen readers.
- `LvLineSeries`, reading its points in place through `lumaviz_core`'s `LvXYData`, min-max decimated per pixel column.
- `LvStepLineSeries`, `LvAreaSeries`, `LvBarSeries` and `LvScatterSeries`. Scatter takes points in any order and draws at most one marker per pixel.
- Axes: `LvNumericAxis`, `LvLogAxis`, `LvDateTimeAxis` (calendar ticks, local or UTC) and `LvCategoryAxis` (one band per category). An axis fits the data or takes a fixed range, and labels that would overlap are thinned.
- Zoom and pan: `LvZoomBehavior` (pinch, trackpad, mouse wheel) and `LvPanBehavior` (drag, trackpad, sideways wheel) on any axis, within the axes' own ranges, with screen reader actions. `LvChartController` holds the visible ranges, for apps to set, follow or share between charts.
- Trackball and tooltip: `LvTrackballBehavior` shows every series' value at the pointer's x (mouse hover, or a long press on touch), and `LvTooltipBehavior` the point under the pointer (hover or tap). Both take a builder; the default box is `LvChartTooltip`, styled by `LvTheme`. They draw on a layer above the chart, so moving the pointer never repaints the series.
- `LvLegend`: an item per series, on any side of the chart, with swatches drawn like the series. Tapping an item (or Enter or Space) hides and shows its series, and the axes refit. `LvChartController` keeps the hidden series (`toggleSeries`, `setSeriesHidden`, `showAllSeries`). `itemBuilder` replaces items; `LvLegendTile` is the default.
- `LvSparkline`: a small chart with no axes, for table cells, KPI tiles and inline text. It draws a line, an area or bars (`LvSparklineKind`) over any `LvXYData`, or over a list of y values with `LvSparkline.values`, read in place. Options: markers on the first, last, high and low points (`LvSparklineMarkers`), a reference line at a value or the average (`LvSparklineReferenceLine`), a baseline and a fixed y range. Screen readers hear a summary by default. It takes 100 by 24 along an unbounded axis, and decimates per pixel column like the line series.
- Live streaming: a series whose data is an `LvSeriesController`'s ring buffer redraws once per frame as points arrive, and its caches (bounds, bar gaps, log views) follow the data's `revision`. `LvFollowBehavior` keeps the newest `span` of the data in view while the controller's x range is null; a zoom or pan stops it, and `reset()` follows again. A shown tooltip stays on its point as old points drop.
- `LvDownsampling.lttb` on `LvLineSeries` and `LvAreaSeries`: LTTB keeps about one point per pixel column, next to the default min-max decimation (`LvDownsampling.minMax`).
- Legend items that toggle are at least the platform's minimum touch target (48 on Android, 44 on iOS, 24 on desktops), drawn at their own size in the middle, and Enter toggles them on every platform, the web included.
- Tick label painters are reused between layouts when their text and style stay the same, so a following or panning chart lays out less text each frame.
- `LvSeriesRenderer`: a painter slot on every series (`renderer:`), and `LvCustomSeries`, a series that only its renderer draws. The renderer paints with an `LvSeriesPaintContext`: the series and its resolved colour, the plot and the visible ranges, `mapX` and `mapY` (log axes included), the visible index range found by binary search, `project()` with the built-ins' min-max or LTTB decimation per pixel column, `smallestXGap` and `paintDefault`. The axes, trackball, tooltip and legend treat the series as its type does; `paintSwatch` draws its legend swatch. Series with equal renderers compare equal, and series without one paint as before.
- Keyboard: a chart with a zoom, pan, trackball or tooltip behaviour takes focus with Tab and shows a focus ring. + and - zoom, the arrow keys pan, Home or 0 resets (and resumes following); with a trackball or tooltip, Left and Right step through the points (Shift pans) and Escape hides them, and screen readers hear each point. Keys follow the plot, which stays unmirrored in right-to-left text. Screen readers hear the chart as focusable. `RenderLvCartesianChart` gains `zoomBy`, `panBy`, `stepHit`, `focused` and `onFocus`.
- `LvFollowBehavior` follows again when a pan (drag, wheel, arrow key or screen reader scroll) brings the view back to the newest points, its right edge within a pixel of them, at the behaviour's span. Zooms, and pans away from the newest points, stop following.
- Large sorted `LvXYColumns` are decimated through a min-max block summary rather than by reading every visible point: for each block of 32 points (and of 1024), the first lowest and highest y and where they are, built once per data object and revision (about 1 MB at 1M points). Line, step, area and bar series and `project()` for renderers use it; live data, LTTB and sparklines read the visible points.
- Live bar series and log y-axes don't read every point each frame. For an `LvSeriesController`'s data, the smallest x gap (bar widths, and the gaps a renderer's `smallestXGap` reports, on linear and log x-axes) and the smallest positive y (where a log y-axis starts) are kept up to date from the points that arrived, with a full read only when the smallest value leaves the buffer. When every y is above zero, the smallest positive y is the bounds' least, with no read at all.
