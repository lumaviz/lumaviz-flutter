# RFC-0001: Architecture

Status: Accepted · Author: @uveshm003 · Date: Dec 22, 2026 · Accepted: Dec 23, 2026

Accepted by the founding maintainer, the only maintainer, before the usual 7-day window ended: there was nobody else to object, and no feedback came in. Sections 2, 5 and 6 were brought in line with the code merged in #5–#16 first.

## Summary

This RFC sets the shape every Lumaviz package follows. It covers six things:

- a public naming rule: every public type starts with `Lv`;
- a data model that never makes an object per row, cell or point;
- what the DataGrid builds for a default cell;
- theme tokens;
- behaviours;
- formatting.

The layers themselves are already fixed in [`docs/plan.md`](../docs/plan.md#architecture) and ADR-0001. This RFC fills in what goes on each layer.

## Motivation

Two problems drive this RFC.

**Memory that grows with the data.** Many grid and chart APIs ask the app to wrap each record in a row object that holds one cell object per column. Charts do the same with a point object per value. Each record then costs several heap objects before anything is drawn. 10,000 entries can mean 30,000 or more live objects, and the app also keeps its own list. At 1M rows that model is not usable on a phone. Lumaviz should read the app's data where it already lives, and keep only what is on screen.

**Names that clash.** Lumaviz widgets sit next to Flutter's and other packages' widgets. Plain names would collide with both: `DataTable` already exists in Material, and `LineChart` in fl\_chart. One short prefix avoids that everywhere.

## Design

### 1. Naming

- Every public type in a Lumaviz package starts with `Lv`. That covers classes, enums, typedefs, extension types and mixins. Examples: `LvDataGrid`, `LvGridColumn`, `LvCartesianChart`, `LvLineSeries`, `LvRadialGauge`, `LvTheme`, `LvZoomBehavior`.
- Members, parameters and named constructors carry no prefix: `LvDataGrid.indexed(...)`, not `LvDataGrid.lvIndexed(...)`.
- Package names stay `lumaviz_*`. Inside the code, "Lumaviz" appears only in docs.

### 2. Data model: no object per row, cell or point

The rule is that Lumaviz never allocates or keeps memory per record. It reads the app's data in place, through index-based access, and builds objects only for what is visible.

Memory that Lumaviz keeps, per component:

| Component | Keeps | 1M rows or points |
| --- | --- | --- |
| Grid, fixed rows | View order as an `Int32List` (only once sorted, filtered or grouped), plus visible cells | 4 MB + O(viewport) |
| Grid, content-sized rows | The above, plus measured heights as a `Float64List` | +8 MB |
| Chart, columns | Nothing: it reads the app's typed lists | O(pixel width) |
| Chart, mapped list | Nothing by default: see the open questions | O(pixel width) |

#### Grid

```dart
LvDataGrid<Order>(
  rows: orders, // the app's List<Order>: read in place, never copied
  columns: [
    LvGridColumn<Order, String>(
      id: 'id',
      label: 'Order',
      value: (Order o) => o.id,
    ),
    LvGridColumn<Order, double>(
      id: 'total',
      label: 'Total',
      value: (Order o) => o.total,
    ),
  ],
)
```

The grid calls `value` only for cells inside the viewport and cache area. Data that has no row objects at all (server pages, columns of typed lists, a database cursor) uses the index form. Here the app answers by row and column index:

```dart
LvDataGrid.indexed(
  rowCount: 1000000,
  columns: [...],
  cellValue: (int row, int column) => ...,
)
```

- **Changes** go through an `LvGridController`: `rowsInserted(index, count)`, `rowsRemoved(index, count)`, `rowChanged(index)` and `reset()`. The grid never diffs whole lists.
- **Edits** go back through the column: an editable column's `onCommit(row, value)` hands the app the accepted value, the app stores it, and the grid takes it as `rowChanged(row)`. The grid never writes to the app's data, and keeps nothing for an edit but the one cell being edited.
- **Sort, filter and group** return a view order as an `Int32List`, computed off the UI isolate. The app's list is never copied or reordered. For numeric keys, only the key column is sent to the isolate, as transferable typed data. String keys are sent as strings above a size threshold (open question 3). Filters that compare a value (a number or date range, a set of values, blanks) are tested as the values are read on the UI isolate, a slice after each frame, as long as the frame leaves free: one comparison costs less than sending the value. Text filters and searches are matched off the UI isolate above the same threshold. Grouping reads the group column once on the UI isolate, in the same slices, hashes the values into groups, sorts only the distinct values, and places the rows group by group with a counting sort; each group's header row is a negative entry in the same `Int32List`, so collapsing or expanding a group rebuilds the order in O(n) without reading values again.
- **Measured row heights** follow the data row, not the screen position, so a sort keeps them (ADR-0003).

#### Charts

Every series reads its points through an `LvXYData` from `lumaviz_core`, in one of three forms:

```dart
// Fast path, for large or streaming data: the app's typed lists, zero copy.
LvLineSeries(data: LvXYColumns(x: xs, y: ys)) // Float64List each

// Convenient path, for app models: read in place through mappers.
LvLineSeries(
  data: LvXYMapped<Sale>(
    sales,
    x: (Sale s) => s.time.millisecondsSinceEpoch.toDouble(),
    y: (Sale s) => s.amount,
  ),
)

// No list at all: values by index.
LvLineSeries(data: LvXYIndexed(length: n, x: (int i) => ..., y: (int i) => ...))
```

The data form is a separate object rather than a named constructor (`LvLineSeries.columns`), as first sketched, for two reasons. A named constructor can't introduce the `<T>` that mappers need. And a series that stored `double Function(T)` fields would fail at runtime when read through a `<dynamic>` view. A separate object also lets every series type, and later the trackball and tooltip, share one data form. Each form projects onto the screen with its own loop, so typed columns stay a direct read.

- **Mapped series** keep no copy by default. The renderer calls the mappers only for points in the visible x-range. It finds that range by binary search, which assumes x never decreases. Debug builds check this when the data object is made.
- **Unsorted data** says so with `sortedByX: false` on any data form. Only series that don't join points accept it (scatter today): they scan every point and draw at most one marker per pixel, so the cost follows the point count once and the plot's area after that. Line, step, area and bar series, and sparklines, reject it in debug builds.
- **Downsampling** keeps one min-max summary per pixel column, so its memory follows the chart's width, not the data size.
- **Streaming** uses a ring buffer over typed lists, owned by an `LvSeriesController`. The buffer, `LvXYRingBuffer`, is one more `LvXYData` form, so every series reads it. It lives in core with its controller, because `LvXYData` is sealed and only the controller may write to it. Two members on `LvXYData` let a renderer cache what it reads: `revision`, which goes up with every change and is always 0 for the fixed forms, and `changes`, a `Listenable` that notifies at most once a frame and never during build or layout (null for the fixed forms). Caches key on the data object and its revision. The buffer keeps a min and max per block of about √capacity slots, so its bounds cost about 2√capacity steps, not a read of every point.
- **LTTB** is opt-in, next to min-max: `LvLttb.select` returns the kept indices as an `Int32List`, and never copies points.

### 3. Layers, restated with what goes where

| Layer | Holds | Imports |
| --- | --- | --- |
| `lumaviz_core` | Scales and ticks, the data-access interfaces above, view-order arrays, theme tokens, behaviours, the formatter interface | `widgets.dart`, `meta`, `collection` |
| `lumaviz_charts`, `lumaviz_grid`, `lumaviz_gauges` | Render objects and thin widgets. They never import each other. | core |
| `lumaviz_material`, `lumaviz_cupertino` | They only map `ColorScheme` or Cupertino colours and typography onto `LvThemeData`. | core, `material_ui` or `cupertino_ui` |

### 4. Grid cells

**Proposal:** a default cell is a small widget, and each cell has its own repaint boundary. Any column can still replace it through `cellBuilder`. The grid does **not** paint cell text itself.

A second spike on candidate B measured four ways to build a data cell ([results](../spikes/grid_spike/results/cells-summary.md)). UI-thread time, p95, in ms, on the Mac:

| | Widget cell + boundary | Widget cell, no boundary | Leaf render object, no boundary | Grid paints the text |
| --- | --- | --- | --- | --- |
| Far jump | 10.3 | 21.3 | 18.2 | 18.2 |
| Sort result | 6.6 | 19.2 | 17.2 | 16.0 |
| Fling | 1.0 | 3.2 | 3.3 | 3.1 |

- **Boundaries pay for themselves.** With a boundary, a scroll frame only moves cached layers. Without one, every visible cell is painted again each frame, which makes scrolling about three times slower.
- **Taking widgets out did not pay.** Painting the text in the grid builds no data-cell widgets, yet it was no faster. Text layout dominates the cost of a cell, and every option does the same layout. Painting in the grid would also mean building semantics, text scaling and hit testing by hand, and the builder slot would need a second code path.
- **Caveat:** only the first option ran on an idle machine. Treat the jump and sort gaps as indicative. The fling gap follows from how layers work.

What stays open: a leaf render object that keeps its boundary was not measured. It is the remaining way to make a default cell cheaper, and it is measured on the reference phones with the rest of the grid before `lumaviz_grid` 0.1.0.

### 5. Theme tokens

- **`LvTheme`** is an `InheritedTheme` holding an `LvThemeData`. That holds `LvChartThemeData` and `LvGaugeThemeData` today, and `LvGridThemeData` with the grid.
- **Every theme class** is immutable, with `copyWith`, `lerp`, `==` and `hashCode`. Components fall back to `LvThemeData.fallback` when no `LvTheme` is above them.
- **Tokens name what they colour**, per component: a chart's `palette`, `axisLineColor`, `gridLineColor`, `labelStyle` and tooltip and legend styles; a gauge's axis line, ticks, labels, range colours, pointers, bars and focus ring. The draft proposed one shared set (`surface`, `onSurface`, `accent` …); the merged tokens are per component, and each names the part it colours. The adapters derive them from the app's design system.

### 6. Behaviours

- Interaction is configured by small immutable objects, such as `LvZoomBehavior`, `LvPanBehavior`, `LvTrackballBehavior`, `LvTooltipBehavior` and `LvFollowBehavior`, and the grid's `LvGridSelectionBehavior`.
- These objects turn gestures and keys into intents. State lives in controllers, such as `LvChartController` (visible range, selection) and `LvGridController` (scroll position, selection, sort), so apps can drive and listen to it without a state-management package.

### 7. Formatting

- Values reach the screen through `LvFormatter<T>`, an interface with `String format(T value)`.
- The defaults have no dependencies. `intl` support can come as a separate, optional package, so the core never depends on it.

## Performance

- **Retained memory becomes a gate.** At 1M rows × 20 columns, after scrolling, the Dart heap the grid keeps may be at most 40 MB over the app's own data, whatever the column count. Heap usage is read through the VM service, with process RSS reported alongside. The first spike only recorded RSS, which also counts engine and text caches. On that measure, candidate B with `Text` cells added 34 MB at the first frame with fixed rows, and 76 MB after scrolling with content-sized rows.
- **Charts:** the memory a mapped or columns series adds must not grow with the point count. Both are measured in `apps/bench`, next to the frame-time gates in the plan.
- **Mapper cost:** at 1M points, a wide zoom calls the mappers up to 1M times per frame. On the Mac this cost the same as reading typed columns, about 3 ms of UI-thread time ([chart baseline](../apps/bench/results/summary.md)). Phones are still to be measured.

## Alternatives

- **A row object holding cell objects, and a point object per value.** This is the common model and is easy to explain. It was rejected, because memory and GC time grow with the data, which is the problem in the motivation.
- **Columns only.** This is the fastest and simplest internally. It was rejected as the only form, because small charts over app models would need boilerplate. It stays as the fast path.
- **Copying mapped data into columns once.** This doubles memory, and the chart baseline shows it buys nothing on the Mac. It comes back only if phones show a real gap.
- **No prefix, or a `Luma` prefix.** Plain names clash with Material and other packages. `Luma` is longer for no gain. The `Lv` prefix was chosen on Dec 22, 2026.

## Open questions

1. **Mapped series at 1M points:** answered on the Mac. Reading a `List<T>` in place through mappers costs the same as reading typed columns: 3.0 ms against 2.9 ms of UI-thread time per frame with all 1M points visible ([chart baseline](../apps/bench/results/summary.md)). So no cached copy is needed. Still to confirm on the reference phones, where a per-pixel summary shared by both forms may be needed.
2. **Unsorted x in mapped series:** answered. Data says it is unsorted with `sortedByX: false`, and only scatter series accept it (section 2). Debug builds check sorted data when the data object is made. A live scatter plot in any order still needs a ring buffer that takes unsorted points, which would come through its own RFC.
Questions 3 to 5 belong to the grid. They are settled, with measurements on the reference phones, before `lumaviz_grid` 0.1.0; accepting this RFC doesn't decide them.

3. **Sorting string keys off the UI isolate:** answered on the Mac (Dec 24, 2026): on the UI isolate up to 5,000 rows, in a background isolate above that. Copying the strings costs far less than sorting them: on an M4 Pro (AOT), sending 1M strings blocked the UI isolate for 5 ms, while sorting 50,000 on it took 16 ms. No collation keys are needed. Still to confirm the threshold on the reference phones with the grid benchmark (`lumaviz_grid` in apps/bench).
4. **Measured row heights:** answered (Dec 26, 2026). A `Float32List` is precise enough for each row's height, but not for their running sums: at 1M rows of 36 px they reach 36M, where 32-bit floats are 4 px apart. So heights are kept per data row in a `Float32List` (4 MB at 1M rows) and offsets in a Fenwick tree over a `Float64List` (8 MB). On the Mac, a fling over 1M content-sized rows takes 3.8 ms at p95 ([grid results](../apps/bench/results/summary.md)).
5. **Grid cells:** does a leaf render object with a repaint boundary beat a plain widget cell on the reference phones? See section 4.
