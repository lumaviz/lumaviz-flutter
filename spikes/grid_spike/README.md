# Grid spike (week 1)

Decides the DataGrid foundation for ADR-0003: Flutter's `TableView` (candidate A) or an own viewport on the framework's `TwoDimensionalViewport` (candidate B). See `docs/plan.md`, "Week 1".

Both candidates show 1M rows × 20 columns with a pinned header row and first column, build the same cell widget (`lib/grid_config.dart`), and paint the same row stripes. Cell text is computed from (row, column), so memory differences come from the grid alone.

| | Code |
| --- | --- |
| A · TableView 0.5.9 | `lib/candidate_a.dart` |
| B · own viewport | `lib/candidate_b/grid_b.dart`, row geometry in `lib/candidate_b/row_extents.dart` |

Syncfusion is not in this app. Any Syncfusion comparison runs in a separate local app that never enters the public repo (plan: "Benchmarks vs Syncfusion").

## Scenarios

Run twice per candidate, first with fixed 36 px rows, then with content-sized rows. TableView can't measure content, so A gets per-row heights estimated from text length; B lays out each visible row and lets its tallest cell set the height.

| Scenario | What it does |
| --- | --- |
| `first_frame_*` | Shows a fresh grid; wall time to the end of its first frame |
| `fling_*` | Four flings down at 8,000 px/s with the platform's scroll physics |
| `sustained_*` | Linear scroll at 20,000 px/s for 3 s |
| `jump_*` | Jumps to rows 900,000, 100,000, 500,000, 999,000 and 0 |
| `fling_up_*` | Two flings up from row 500,000 (B measures rows above its anchor here) |
| `reorder_*` | Applies a reversed, shuffled and identity row order, as a sort result would |
| `memory_*` | Resident memory after the scenarios |

Frame numbers come from engine `FrameTiming`s: build (UI thread) and raster in ms. `frame` is the larger of the two per frame, since a frame fits the budget only when both do. The 120 Hz budget is 8.3 ms.

## Run

```sh
flutter devices                         # find the device id
tool/run_bench.sh <device-id> <label>   # e.g. tool/run_bench.sh R58N123 android-mid
dart run tool/compare.dart              # Markdown tables for every label in results/
```

Use these labels for the reference devices: `mac`, `android-mid`, `android-low`, `iphone`. Phones: unlock, keep the screen on, and close other apps. iOS needs a development team set in Xcode (`open ios/Runner.xcworkspace`) once.

To look at both grids by hand: `flutter run --profile -d <device-id>`.

## Second spike: cell modes (for RFC-0001)

Candidate B can build its data cells five ways, picked with `CELLS` (`text`, the default, `textNoBoundary`, `leaf`, `leafBoundary` or `canvas`; see `CellMode` in `lib/grid_config.dart`):

```sh
CELLS=leaf tool/run_bench.sh macos mac-cells-leaf b
dart run tool/compare_cells.dart mac-cells     # one table across the modes
```

Keep the machine idle during runs, and the window visible. A hidden window stops getting frames, and the run stalls. The results and caveats are in `results/cells-summary.md`.

## Tests

```sh
flutter test   # row geometry vs a naive sum; both candidates: header, jump, pinning, reorder; B content sizing
```

## Spike limits

B supports what the scenarios need and no more: one pinned header row and one pinned column, left-to-right and top-to-bottom only, fixed column widths, no hit-testing work beyond the framework default, no semantics. Measured row heights belong to display positions, so a new row order resets them to the estimate. Content-sized rows are measured from the visible columns only.
