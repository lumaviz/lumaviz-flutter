## 0.1.0-dev.1

- `LvCartesianChart`: a chart with numeric x and y axes, tick labels and grid lines, drawn by one render object. It follows `LvTheme` and the platform text size, and describes itself to screen readers.
- `LvLineSeries`, reading its points in place through `lumaviz_core`'s `LvXYData`, min-max decimated per pixel column.
- `LvStepLineSeries`, `LvAreaSeries`, `LvBarSeries` and `LvScatterSeries`. Scatter takes points in any order and draws at most one marker per pixel.
- Axes: `LvNumericAxis`, `LvLogAxis`, `LvDateTimeAxis` (calendar ticks, local or UTC) and `LvCategoryAxis` (one band per category). An axis fits the data or takes a fixed range, and labels that would overlap are thinned.
- Zoom and pan: `LvZoomBehavior` (pinch, trackpad, mouse wheel) and `LvPanBehavior` (drag, trackpad, sideways wheel) on any axis, within the axes' own ranges, with screen reader actions. `LvChartController` holds the visible ranges, for apps to set, follow or share between charts.
- Trackball and tooltip: `LvTrackballBehavior` shows every series' value at the pointer's x (mouse hover, or a long press on touch), and `LvTooltipBehavior` the point under the pointer (hover or tap). Both take a builder; the default box is `LvChartTooltip`, styled by `LvTheme`. They draw on a layer above the chart, so moving the pointer never repaints the series.
- `LvLegend`: an item per series, on any side of the chart, with swatches drawn like the series. Tapping an item (or Enter or Space) hides and shows its series, and the axes refit. `LvChartController` keeps the hidden series (`toggleSeries`, `setSeriesHidden`, `showAllSeries`). `itemBuilder` replaces items; `LvLegendTile` is the default.
