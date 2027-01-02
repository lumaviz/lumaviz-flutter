# RFC-0002: Pie and donut charts

Status: Draft · Author: @uveshm003 · Date: Dec 24, 2026

## Summary

Add pie and donut charts to `lumaviz_charts`: an `LvPieChart` widget with one `LvPieSeries`, read in place from the app's data. The series takes slice labels inside or outside with connector lines, a donut hole with a widget in the centre, start angle and direction, gaps between slices, and grouping of small slices into "Other". Tapping a slice selects it and pulls it out, through an `LvPieController`. The chart reuses the legend, the tooltip box, the palette and the formatters from the Cartesian chart. It is accessible by keyboard and screen reader, with a node per slice. This moves pie and donut charts into the Charts v1 scope, which `docs/plan.md` lists as "Not in v1". Funnel and pyramid charts stay out.

## Motivation

- **People search for them.** After line and bar charts, pie and donut charts are among the chart types people search for most in Flutter. A library without them is passed over for dashboards that need one pie next to their line charts, and an app then carries two chart libraries with two looks.
- **Lumaviz has none.** v1 covers Cartesian charts and sparklines only. A pie or donut can't be built from those today, and a custom series can't help, because a Cartesian series draws inside axes.
- **One look per dashboard.** A pie in the same package shares the palette, legend, tooltip and theme tokens with the line and bar charts beside it, and follows the Material and Cupertino adapters without extra work.

A pie is small data, so this RFC is about API shape, labels and accessibility rather than speed.

## Design

### 1. Widgets and types

```dart
LvPieChart(
  semanticLabel: 'Sales by region, 2026',
  series: LvPieSeries(
    data: LvPieMapped<Sale>(
      sales,
      value: (Sale s) => s.amount,
      label: (Sale s) => s.region,
    ),
    holeRadius: 0.6, // 0 is a pie; up to 0.9 of the radius is a donut
    startAngle: 0, // degrees clockwise from 12 o'clock, as on the gauges
    direction: LvPieDirection.clockwise,
    padAngle: 1, // degrees of gap between slices
    labels: const LvPieLabels(
      position: LvPieLabelPosition.outside,
      content: LvPieLabelContent.labelAndPercent,
    ),
    grouping: const LvPieGrouping(belowPercent: 3, label: 'Other'),
  ),
  center: const Text('€1.24M'), // a widget in the donut hole
  selectionBehavior: const LvPieSelectionBehavior(explodeOffset: 8),
  tooltipBehavior: const LvPieTooltipBehavior(),
  legend: const LvLegend(position: LvLegendPosition.right),
  controller: controller, // an LvPieController: selected and hidden slices
)
```

| Type | Role |
| --- | --- |
| `LvPieChart` | The widget: one series, an optional centre widget, behaviours, legend, controller, `semanticLabel`, `animationDuration` and `animationCurve`. |
| `LvPieSeries` | Immutable: the data, hole radius, start angle, direction, pad angle, corner radius, labels, grouping, an optional `colors` mapper and a `renderer` slot. |
| `LvPieData` | Sealed: `LvPieValues` and `LvPieMapped<T>`, read in place (section 2). |
| `LvPieLabels` | Where labels go and what they say (section 4). |
| `LvPieGrouping` | Merges small slices into one (section 5). |
| `LvPieSelectionBehavior` | Tap or Enter selects a slice and pulls it out by `explodeOffset`; `multiple` allows more than one. |
| `LvPieTooltipBehavior` | The slice under the pointer, with a `builder`. The default box is `LvChartTooltip`. |
| `LvPieController` | `selected` and `hidden` slice indices, with `select`, `toggleSlice`, `showAllSlices`; a `ChangeNotifier` like `LvChartController`. |
| `LvPieSliceRenderer` | Paints a slice in place of the built-in fill: gradients, patterns, rounded ends. |
| `LvPieDirection`, `LvPieLabelPosition`, `LvPieLabelContent` | Enums. |

One series per chart. Nested rings (several series) and sunbursts are out of scope (see Open questions).

**Why a widget of its own**, not a series inside `LvCartesianChart`: a pie has no axes, no zoom and no pan, its layout reserves room for outside labels, and its hit test is by angle. Putting it in the Cartesian render object would make that object carry branches it never needs for its own series.

### 2. Data, read in place

Following RFC-0001, data is a separate object, never an object per slice, and is read where it lives:

```dart
// A list of values, with optional labels and colours, by index.
LvPieData data = LvPieValues(<double>[480, 310, 220], labels: <String>['North', 'South', 'West']);

// The app's own models, through mappers.
LvPieData data = LvPieMapped<Sale>(sales, value: (Sale s) => s.amount, label: (Sale s) => s.region);
```

- `LvPieMapped<T>` also takes an optional `color: Color? Function(T)`, so a category keeps its colour across charts.
- **Values** must be finite and not negative. Debug builds assert this when the data object is made. A zero value draws no slice but keeps its legend item and its screen reader entry, at 0%.
- **Updates:** the app passes a new data object. Slices animate from their old angles to the new ones, matched by index, or by label when both have labels.
- **Where it lives:** in `lumaviz_charts`, because only pies read it. If funnel, pyramid or treemap charts come later, the form can move to `lumaviz_core` then (Open questions).

`LvXYData` was considered and rejected (see Alternatives).

### 3. Geometry

- **Angles** are in degrees, clockwise from 12 o'clock, as on `LvArcAxis`. `direction: LvPieDirection.counterClockwise` reverses the order.
- **`holeRadius`** is a fraction of the outer radius, from 0 (a pie) to 0.9. `center` is laid out in the hole's inscribed square, or over the pie's middle when there's no hole.
- **`padAngle`** puts a gap between slices. `LvPieThemeData.sliceBorderColor` and `sliceBorderWidth` draw a separator instead, in the background colour by default. A separator keeps neighbouring slices apart even when their colours are close.
- **`cornerRadius`** rounds slice corners. It is clamped to what each slice can hold.
- **Size:** the chart fills its box and centres the pie. Along an unbounded axis it is square. Outside labels and the selection offset take room from the radius, never from the box.

### 4. Labels

```dart
const LvPieLabels(
  position: LvPieLabelPosition.outside, // inside, outside, or none
  content: LvPieLabelContent.labelAndPercent, // label, value, percent, or two of them
  formatter: LvNumberFormatter(suffix: ' t'), // for values; percents have their own
  connectors: true, // lines from outside labels to their slices
  minAngle: 6, // smaller slices get no label; the legend and tooltip still name them
  builder: null, // or a widget per slice, in place of the text
)
```

- **Inside labels** take black or white text, whichever reaches 4.5:1 against the slice's colour. A label that doesn't fit its slice moves outside, unless `position` forbids it.
- **Outside labels** sit in two columns, left and right of the pie, ordered by angle and spread out so none overlap. This is the usual approach for pie label layout. A connector line runs from each label to its slice's outer edge. Labels that can't fit, even spread out, are dropped from smallest slice up. The legend and tooltip still carry them.
- **Percents** use largest-remainder rounding, so the labels shown add up to 100%.
- **Formatting** goes through `LvFormatter<double>`, as on the Cartesian axes. That formatter also formats the values screen readers hear.
- Text follows the platform's text scale. Bigger text means a smaller pie, not overlapping labels.

### 5. Grouping small slices

`LvPieGrouping(belowPercent: 3, label: 'Other', maxSlices: 8)` merges slices under 3% of the total, or beyond the eighth largest, into one slice. It keeps the merged indices, so the tooltip on "Other" lists what's inside, and screen readers hear it. Grouping is off by default. Hidden slices aren't counted.

### 6. Selection, legend and tooltip

- **Selection.** With an `LvPieSelectionBehavior`, a tap, a click, or Enter or Space on the focused slice selects it. A selected slice moves out along its middle angle by `explodeOffset` and gets a focus-style outline. `multiple: false` (the default) selects one slice at a time. The selection lives in `LvPieController.selected`, so apps can drive it and listen to it.
- **Legend.** `LvLegend` is reused as it is, with its position, `toggleSeries` (here: hide and show slices) and `itemBuilder`. Hiding a slice removes it from the angles, and the others re-normalise with an animation. To reuse `itemBuilder`, `LvLegendItem` needs to describe a slice as well as a series. This RFC proposes `LvLegendItem.series` becoming nullable, with a new `index` field. Its name, colour and hidden state stay as they are. This is a breaking change for code that reads `item.series`, so it comes in 0.2.0 with a CHANGELOG note (Open questions).
- **Tooltip.** `LvPieTooltipBehavior` shows the slice under the pointer: hover, a tap, or keyboard focus. Its `builder` gets an `LvPieHit` (slice index, label, value, percent, colour, and the merged slices for "Other"). The default box is `LvChartTooltip`, with the chart's tooltip tokens. It draws on the overlay layer, as on the Cartesian chart.

### 7. Theme tokens

Pies use `LvChartThemeData` (palette, label style, tooltip and legend styles) and add a few tokens of their own in a nested `LvPieThemeData`, at `LvChartThemeData.pie`:

| Token | Default |
| --- | --- |
| `sliceBorderColor` | null: the gap shows what's behind |
| `sliceBorderWidth` | 1 |
| `connectorColor` | the axis line colour |
| `insideLabelStyle` | label style, with colour picked per slice for 4.5:1 |
| `centerTextStyle` | a larger label style, for the default centre text |
| `selectedOutlineColor` | the gauge focus colour |

**Why nested under `LvChartThemeData`, rather than a new `LvThemeData.pie`:** a pie on a dashboard must take the same palette, tooltip and legend styles as the line chart next to it. A separate top-level class would copy those tokens, and they would drift. Nesting keeps the pie-only tokens together, and they `lerp` and compare as one. The adapters (`lumaviz_material`, `lumaviz_cupertino`) map two new tokens: `connectorColor` and `selectedOutlineColor`. This adds a field to a core public class, which is why this RFC covers core as well.

### 8. Animation

- **First paint:** slices sweep from the start angle over `animationDuration`, 500 ms by default with `Curves.easeOutCubic`.
- **Data changes and hiding:** slices animate between their old and new angles.
- **Selection:** a selected slice moves out over 150 ms.
- `Duration.zero`, or the platform's reduce-motion setting, makes every change jump, as on the gauges.

### 9. Accessibility

- **Screen readers.** The chart reads as its `semanticLabel` and a summary, such as "Pie chart, 5 slices, total 1,240. Largest: North, 39%." Each slice is a semantics node in drawing order, such as "North, 480, 39%", with its selected state and, when selection is on, a tap action. Hidden slices aren't announced. "Other" lists the slices it holds.
- **Keyboard.** Tab focuses the chart. Left and Right (and Up and Down) step through slices in drawing order. Home and End go to the first and last. Enter or Space selects the slice. Escape clears the selection and the tooltip. The focused slice gets a focus ring and shows its tooltip. Legend items take focus and toggle, as today.
- **Touch targets.** Small slices are hard to hit by touch. The legend gives every slice a target of at least the platform minimum (48, 44 or 24), and grouping keeps the smallest slices out of the way.
- **Contrast.** The default palette is Okabe–Ito, chosen for colour-blind readers. Two of its colours fall below 3:1 against white. Neighbouring slices stay apart through the separator, so colour isn't the only cue. Every slice is named in the legend, the tooltip and the semantics tree, and inside labels pick a text colour that reaches 4.5:1. The docs show how to pass darker colours where each slice must reach 3:1 against the background.
- **Text scale** grows labels and the legend (section 4).

### 10. Right to left

The legend and the label text follow the text direction. The pie itself is not mirrored: it starts at `startAngle` and runs `direction`, as the Cartesian plot doesn't mirror. Whether right-to-left should default to counterclockwise is an open question.

### 11. Layers

The chart paints in three layers:
1. Slices and separators.
2. Labels and connectors.
3. An overlay with the selection outline, the focus ring and the tooltip.

Hover, focus and the tooltip repaint only the overlay. Selecting a slice repaints the slices and moves its label, without laying the others out again. Labels are laid out only when data, size, text scale or label settings change.

### 12. Docs, gallery and playground

- **Docs:** a new page, "Flutter pie chart and donut chart", with images and a clip of selection and of a donut with a centre total.
- **Gallery:** a "Pie and donut" page.
- **Playground:** a "Pie" component, with controls for hole radius, start angle, direction, pad angle, corner radius, labels (position, content, connectors), grouping, selection, legend and palette, and code to copy.
- **pub.dev:** a screenshot, and a README grid entry.

## Performance

A pie draws tens of slices, not millions of points, so the costs to watch are layout and repaint:

- **Layout** is O(n log n) in the slices, from sorting each label column. It runs only when data, size, text scale or label settings change.
- **Hit testing** is an `atan2` and a binary search over the slices' cumulative angles, O(log n).
- **Gates in `apps/bench`** for a 50-slice donut with outside labels:
  - first paint under 16 ms on the Pixel 7 Pro;
  - hover and focus repaint only the overlay layer, checked as the gauge pointer gate is;
  - a selection animation stays under 4 ms UI p95 a frame at 120 Hz.
- **Memory:** no object per slice beyond the laid-out geometry. That is a `Float64List` of angles and a label layout per visible label.

## Alternatives

- **A pie series inside `LvCartesianChart`.** Rejected: no axes, zoom or pan apply, and the Cartesian render object would carry pie-only layout and hit testing.
- **Reading `LvXYData`, with y as the values.** Rejected: slices need labels and x means nothing. Apps would pass dummy x values, and the label would need a second source.
- **A separate `lumaviz_pie` package.** Rejected: it shares the palette, legend, tooltip, formatters and theme with the charts, and is small.
- **Building on the gauges' arcs.** Rejected: a gauge shows one value on a scale, a pie shows parts of a whole. A dependency from charts on gauges would also tie the two packages' releases together.
- **A top-level `LvThemeData.pie`.** Rejected: it would duplicate the chart palette and tooltip and legend tokens (section 7).
- **A separate legend type for pies.** It would avoid the breaking change in section 6, but apps would then write two `itemBuilder`s for one look. Kept as the fallback if the breaking change is turned down.

## Open questions

1. **Scope:** pie and donut charts join the Charts v1 scope and ship in 0.2.0, while funnel and pyramid charts stay out. Is that agreed?
2. **Legend:** should `LvLegendItem.series` become nullable, with a new `index` field? That is a breaking change in 0.2.0. Or should pies get a separate `LvPieLegendItem` and builder?
3. **Nested rings and sunbursts:** out of scope for now, or planned as a second series in a later RFC?
4. **Right to left:** should a right-to-left layout default to counterclockwise, or keep clockwise as this RFC proposes?
5. **Where the data form lives:** `LvPieData` in `lumaviz_charts` now, moving to `lumaviz_core` if funnel or treemap charts come. Or in core from the start?
6. **Patterns for colour-blind readers:** should optional hatching through `LvPieSliceRenderer` come with the first version, or later?
7. **Selection defaults:** with `LvPieSelectionBehavior` added, should a selected slice pull out (`explodeOffset: 8`, as proposed) or only get an outline, with pulling out as an option?
