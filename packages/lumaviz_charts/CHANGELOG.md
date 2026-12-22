## 0.1.0-dev.1

- `LvCartesianChart`: a chart with numeric x and y axes, tick labels and grid lines, drawn by one render object. It follows `LvTheme` and the platform text size, and describes itself to screen readers.
- `LvLineSeries`, reading its points in place through `lumaviz_core`'s `LvXYData`, min-max decimated per pixel column.
- `LvStepLineSeries`, `LvAreaSeries`, `LvBarSeries` and `LvScatterSeries`. Scatter takes points in any order and draws at most one marker per pixel.
- `LvNumericAxis`: fits the data with round ticks, or a fixed range; label formatter and visibility options.
