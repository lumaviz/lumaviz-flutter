# Lumaviz bench

Public benchmarks for Lumaviz components, starting with the chart baseline from `docs/plan.md` (weeks 3–4): a 1M-point line chart, with a naive `CustomPainter`, fl\_chart and prototypes of the planned technique. Syncfusion is not in this app (plan: "Benchmarks vs Syncfusion").

Results: [`results/summary.md`](results/summary.md).

| Candidate | Code |
| --- | --- |
| `lumaviz_stream` | `StreamFeed` and `StreamChart` in `lib/src/stream.dart`: 5 live series at 1,000 points/s each, following the newest 10 s |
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

Profile mode, one fresh process per candidate. Keep the window visible and the machine idle: a hidden window gets no frames (the run then records `"stalled": true` and moves on). Each scenario stops after `CAP_SECONDS` (default 20) and records how many frames it reached. For the reference devices, use the labels `mac`, `android-mid`, `android-low` and `iphone`, with the point count, such as `android-mid-1m`.

## Tests

`flutter test` checks that the decimation keeps the true min and max of every pixel column, that `columns` and `mapped` produce identical output, that every candidate paints and follows the visible range, and that the stream feed sends the points due and the live chart follows them.
