# RFC-0003: Grouped and stacked bars, and stacked areas

Status: Draft · Author: @uveshm003 · Date: Dec 31, 2026

## Summary

Let several bar series share an x: side by side (grouped), on top of each other (stacked), or both. Let area series stack too. Two additions to `lumaviz_charts` do it: a `stack` name on `LvBarSeries` and `LvAreaSeries`, and a `barPlacement` on `LvCartesianChart`. Bars group by default, which changes what two bar series in one chart look like today. This widens the Charts v1 scope in `docs/plan.md`, whose "bar/column" doesn't say whether series combine. `lumaviz_core` doesn't change.

## Motivation

- **Two bar series are broken today.** Each is centred on its x, so the later one paints over the earlier one. "This year against last year" can't be drawn, and nothing says why.
- **It is among the most common charts there are.** Actual against budget, sales by region per quarter, traffic by source over time.
- **There is no good way round it.** An app can shift its x values by hand, but then the category labels, the tooltip and the bar width are wrong. A custom renderer sees one series at a time, so it can't know where the others are.

## Design

### 1. API

```dart
LvCartesianChart(
  xAxis: const LvCategoryAxis(labels: <String>['Q1', 'Q2', 'Q3', 'Q4']),
  barPlacement: LvBarPlacement.grouped, // the default
  series: <LvCartesianSeries>[
    LvBarSeries(name: 'Web 2025', data: web25, stack: '2025'),
    LvBarSeries(name: 'Shop 2025', data: shop25, stack: '2025'),
    LvBarSeries(name: 'Web 2026', data: web26, stack: '2026'),
    LvBarSeries(name: 'Shop 2026', data: shop26, stack: '2026'),
  ],
)
```

That draws two bars per quarter, each made of two parts.

| Addition | Meaning |
| --- | --- |
| `LvBarSeries.stack`, `LvAreaSeries.stack` | A `String?`. Series of the same type with the same name stack, in list order, the first at the bottom. Null (the default) doesn't stack |
| `LvCartesianChart.barPlacement` | `LvBarPlacement.grouped`: each stack, and each bar series without one, gets a slot of its own at each x. `overlaid`: all are centred on x, as today, for a narrow bar in front of a wide one |
| `LvHitPoint.stackedY` | A `double?`: the running total up to this point, for a tooltip. Null when the series doesn't stack |

One name does both jobs, so no widget, series type or enum value is needed per combination.

### 2. Where bars go

- The slots at an x share the width one bar has now: `widthFactor` of the smallest x gap, taken over **all** the chart's bar series together. With *n* slots, each is 1/*n* of it, with a 1-pixel gap between slots that are at least 4 pixels wide.
- Slots follow list order from left to right. A right-to-left chart keeps that order, because the plot isn't mirrored.
- `widthFactor` is then each series' share of its slot. The widest one decides the group's width.
- A hidden series gives up its slot or its part of a stack, and the others close up. The axes refit, as they do now.
- One bar series with no stack draws exactly the pixels it draws today.

### 3. How values stack

- Points stack where their x is **equal**. Series needn't have the same points: a series without a point at an x adds nothing there. Series that share one x list, the usual case, are matched by index.
- Positive values stack up from the baseline and negative ones down from it, separately, so that a loss doesn't hide a gain.
- A missing value ([ADR-0004](https://github.com/lumaviz/lumaviz-flutter/pull/65)) adds nothing to a bar. In a stacked area it leaves a gap in its own series, and the series above rest on the ones below.
- Stacked series must share a `baseline`, and can't be on a log y-axis, where lengths don't add up. Both are errors that say what to change, in debug builds. Release builds use the first series' baseline, and leave the log stack unstacked.
- The y-axis fits the totals. `fitVisible` fits the totals in view.

### 4. Everything around it

- **Trackball and tooltip.** A hit on a bar uses its own slot and part, so the pointer finds the part under it. `yText` stays the series' own value, not the total.
- **Legend.** No change.
- **Custom renderers.** `LvSeriesPaintContext` gains `barRect(int i)`, the slot and part of point *i*, so a rounded or patterned bar works in a group. `mapY` is unchanged.
- **Keyboard and screen readers.** Stepping goes through the points of a series, as now. The announcement of a stacked point adds its total.

## Performance

Nothing is copied. For a stacked series the value below point *i* is the sum of the matching points of the series under it, read when it is needed. Where the x lists differ, one `Int32List` per series holds the matches, made once per data revision: 4 MB at 1M points.

| Case, 1M points in total | Gate |
| --- | --- |
| Four grouped series, pan and zoom | 8 ms p95, as for one bar series |
| Four stacked series, pan and zoom | 8 ms p95 |
| One series, no stack | No more than 10% slower than today |
| Four live stacked series, 1,000 points a second each | 8 ms p95 |

The hard case is a dense stack. A pixel column that holds many bars shows the range each series covers in it, and that needs the totals of every point, so the block summary for typed columns has to be built over totals. It is built once per data revision and dropped when any series in the stack changes. Live stacks read the visible points, as live bars do. If this misses its gate, stacks past two points per pixel column fall back to drawing each series' range without the others', and the documentation says so.

## Compatibility

Two bar series in one chart will look different after an upgrade. That is the point, but it is still a change: it goes in a minor version (0.2.0), at the top of the changelog, and `barPlacement: LvBarPlacement.overlaid` brings back today's drawing. Everything else is additive.

## Testing

Goldens for grouped, stacked, both, negative values, missing values, unequal x and a hidden series. A randomised test compares stacked totals, and the decimated drawing, with a plain reference. The edge cases of ADR-0004 run on each.

## Alternatives

| Option | Why not |
| --- | --- |
| New series types, `LvStackedBarSeries` and so on | A type for each combination, and switching between them means rebuilding the series |
| One `LvBarGroup` series holding several | Legend, colours, hiding and the trackball all work per series today, and would need a second level |
| Overlaid as the default | Safe, but keeps the broken result for everyone who doesn't find the option |
| The app stacks its own values | Works for areas with a baseline per point, which we don't have. For bars, the tooltip shows the wrong value |

## Open questions

1. **Grouped by default?** Recommended: yes, in 0.2.0.
2. **Stacks scaled to 100%.** Recommended: leave out for now. An app can divide its values, and a `stackMode` can come later without breaking anything.
3. **Horizontal bars.** Out of scope. They need an x-axis that can stand upright, which is a wider change to the axes.
4. **Stacked lines and steps.** Recommended: leave out. A stacked line is read as its own value.
5. **`String` names, or any `Object`?** Recommended: `String`, which shows up in debug output and errors.
