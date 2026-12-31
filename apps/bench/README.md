# Lumaviz bench

Public benchmarks for Lumaviz components, starting with the chart baseline from `docs/plan.md` (weeks 3–4): a 1M-point line chart, with a naive `CustomPainter`, fl\_chart and prototypes of the planned technique. Syncfusion is not in this app (plan: "Benchmarks vs Syncfusion").

Results: [`results/summary.md`](results/summary.md).

| Candidate | Code |
| --- | --- |
| `lumaviz_stream` | `StreamFeed` and `StreamChart` in `lib/src/stream.dart`: 5 live series at 1,000 points/s each, following the newest 10 s |
| `lumaviz_sparkline` | `SparklineChart` in `lib/src/sparklines.dart`: one `LvSparkline.values` over a view of the y column, following the visible range |
| `lumaviz_sparklines` | `SparklineList` in `lib/src/sparklines.dart`: 500 rows, each a label and an `LvSparkline.values` over its share of the points, in a `ListView` |
| `lumaviz_grid` | `BenchGrid` in `lib/src/grid.dart`: `LvDataGrid.indexed` over `POINTS` rows × 20 columns, the id pinned, every cell computed from the series and the row index |
| `lumaviz_grid_content` | The same grid with `LvGridRowSizing.content`: the name column wraps to two lines where a name is too long, and every column sizes rows (the default) |
| `columns`, `mapped` (prototypes) | `lib/src/decimate.dart`, painted by `MinMaxPainter` in `lib/src/candidates.dart` |
| `naive` | `NaivePainter` in `lib/src/candidates.dart` |
| `fl_chart` | `buildChart` in `lib/src/candidates.dart` |

## Run

```sh
flutter devices                                   # find the device id
tool/run_bench.sh <device-id> <label>             # e.g. tool/run_bench.sh macos mac-1m
POINTS=100000 tool/run_bench.sh macos mac-100k    # a smaller series
dart run tool/compare.dart <label>                # Markdown tables for one label
```

`lumaviz_stream` is not in the default list; pass it as the third argument, such as `tool/run_bench.sh macos mac-1m lumaviz_stream`. It splits `POINTS` between its 5 series, fills them, and runs a `stream` scenario (600 frames, appending the points due at the start of each frame) in place of pan, zoom and full redraw.

`lumaviz_sparklines` is not in the default list either. It splits `POINTS` between its 500 rows and runs `scroll` (the whole list, top to bottom, in 120 frames, so rows scroll in and paint for the first time) and `refresh` (every row takes new data each frame, as on a live dashboard) in place of pan, zoom and full redraw. `lumaviz_sparkline` runs the usual scenarios.

`lumaviz_grid` and `lumaviz_grid_content` are not in the default list. It runs `scroll` (every row, top to bottom, in 120 frames), `fling` (160 px a frame), `scroll_x` (across every column and back) and `resize` (the name column narrowed to half and back, a new width each frame, as a drag on its header's edge does), then sorts by a number column and by a text column: at 100,000 rows, the gate's size, and at `POINTS` rows. Then it filters, at both sizes: a number range that keeps the top 0.5% (`filter_number`), a text filter that keeps names containing `lima 10` (`filter_text`, about 0.4%) and a two-word search (`search`, about 0.3%). Then it groups, at both sizes: by the name column while it holds one of 12 words, 50 rows at a time (`group_kinds`), and by the names themselves, nearly a group per row (`group_text`, the worst case). Each sort, filter and group records the wall time from the `LvGridController` call to the frame that shows the new first row, and the longest gap between frames while one is asked for on every vsync. `compare.dart` prints them in their own table. Last, `scroll_frozen` runs `scroll` again with three rows frozen under the header, `scroll_x_groups` runs `scroll_x` again under two rows of group headers (one over every column after the pinned one, and one over each run of four), and `scroll_editable` runs `scroll` again with every column editable. Then `csv_100k` and `csv` export the rows as CSV through `LvGridController.csv`, at 100,000 rows and at `POINTS` rows: the wall time from the call to the stream's end and the longest gap between frames, in the sorts' table. Then `page_turn` shows a new page of 100 rows each frame through `LvGridController.page`. Last, `scroll_rtl` runs `scroll_x` again in a right-to-left `Directionality`, where the columns run from the right edge.

Profile mode, one fresh process per candidate. Keep the window visible and the machine idle: a hidden window gets no frames (the run then records `"stalled": true` and moves on). Each scenario stops after `CAP_SECONDS` (default 20) and records how many frames it reached. For the reference devices, use the labels `mac`, `android-mid`, `android-low` and `iphone`, with the point count, such as `android-mid-1m`.

## Compare a branch with `main`

A change to a hot path needs before and after numbers ([CONTRIBUTING.md](../../CONTRIBUTING.md)). On a Mac, this measures them:

```sh
dart run tool/gate.dart                     # the working tree against main
dart run tool/gate.dart --base lumaviz_charts-v0.1.2 lumaviz_bar lumaviz_scatter
```

It builds both, runs them in turn 5 times, prints a Markdown table for the pull request, and exits with 1 if the working tree is more than 10% slower. It takes about 3 minutes a candidate. The same build varies by more than 10% between runs, so read the table too: a small slowdown can pass. It isn't part of CI, where shared machines vary more.

## Tests

`flutter test` checks that the decimation keeps the true min and max of every pixel column, that `columns` and `mapped` produce identical output, that every candidate paints and follows the visible range, and that the stream feed sends the points due and the live chart follows them.
