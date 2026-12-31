# ADR-0004: A value that isn't finite is a missing value

Status: Accepted · Dec 31, 2026

## Context

Real data has holes: a sensor drops out, a division by zero gives infinity, a day has no sales. Dart apps carry these as `double.nan` or an infinity, since `LvXYData` and `LvPointer.value` take a plain `double`.

Until now nothing decided what they mean, and the results were bad:

- One NaN or infinite y in a line, step line, area or sparkline made the **whole series vanish**: the engine drops a path that holds such a coordinate, without an error.
- `NaN.clamp(0, 100)` is `100` in Dart, so a gauge without a reading **pointed at its maximum** in release builds, and a screen reader said so. Debug builds threw while painting.
- Axes fitted to such data ran from infinity to minus infinity, and a log axis with no values threw.

| Option | Verdict |
| --- | --- |
| Throw, or assert in debug builds | Missing readings are normal data, not a mistake. A live chart must not stop for one |
| Join the points on either side | Draws values nobody measured. Fine if asked for, wrong as a default |
| Draw zero | Worse: it draws a value that is false |
| A nullable y (`double?`) | Boxes every value, against RFC-0001, and breaks the public API |
| A gap | Shows what is known and nothing else |

## Decision

A value that isn't finite is missing, in every component that draws numbers.

- **Lines, step lines, areas, sparklines** break at a missing value and start again after it. A point with no neighbour to join to is a dot, twice the line's width across, as a sparkline's single point already was. This includes a line of one point.
- **Bars and scatter** leave the point out, as they did for NaN.
- **The arrow keys** step past a missing point, so that a gap doesn't stop someone reading a chart by keyboard. **The trackball** leaves the series out there.
- **Axes** fit the finite values. A series without any still counts towards the x-axis.
- **Decimation** keeps the lowest and highest finite values of a pixel column that also holds missing ones. A gap narrower than a pixel column may not show, as with any detail that small. LTTB bridges a gap shorter than one of its buckets.
- **Log y-axes** keep their rule for zero and below: such a line drops out of the bottom. Only NaN and infinity are missing.
- **Gauges** draw no pointer for NaN and announce no value for it. An infinite value goes to the axis's end, as any value past the end does.

## Consequences

- No public API changes. Data without missing values draws the same pixels as before.
- `LvXYData.project` and `LvSeriesPaintContext.project` hand missing values on, so a custom renderer that joins points must break its line at them. It had to before, too: the difference is that the documentation now says so.
- To join the points instead, leave the missing ones out of the data. An option on the series can be added later without breaking anyone.
- A NaN **x** in sorted data is still not handled: the visible range is found by binary search, which needs x in order.
- Someone who used NaN to hide a series now sees its other points. `LvChartController.setSeriesHidden` is the way to hide one.
