# ADR-0003: Build the DataGrid on our own TwoDimensionalViewport

Status: Accepted · Dec 22, 2026

## Context

`lumaviz_grid` has to scroll 1M rows × 20 columns inside the frame budget, size rows to their content, and apply sort and filter results without stalling. There were two foundations to choose from:

- **A:** `TableView` from Flutter's `two_dimensional_scrollables` package (0.5.9).
- **B:** our own render object on the framework's `TwoDimensionalViewport`, the base that `TableView` also builds on.

Syncfusion's DataGrid uses neither: its pubspec lists only `intl`, `collection`, `material_ui` and `syncfusion_flutter_core`.

## Decision

Build `lumaviz_grid` on our own `RenderTwoDimensionalViewport` subclass. Row geometry lives in structures that answer in O(1) or O(log n): arithmetic for fixed heights, and a Fenwick tree over a `Float64List` for measured heights. A layout pass touches only the rows inside the viewport and cache area.

## Evidence

The week-1 spike (`spikes/grid_spike`): both candidates show 1M rows × 20 columns with a pinned header row and first column, the same cell widget and the same row stripes. macOS, profile mode, an 800×600 window, one run each.

| Scenario | A · TableView | B · own viewport |
| --- | --- | --- |
| First frame, fixed rows | 221 ms | 26 ms |
| New row order (a sort result) | 229 ms | 27 ms |
| New row order, content-sized rows | 269 ms | 29 ms |
| Fling, fixed rows, p95 frame | 2.3 ms | 1.0 ms |
| Fling, content-sized rows, p95 frame | 2.6 ms (estimated heights) | 2.8 ms (measured heights) |
| Far jump, worst frame | 26.6 ms | 24.5 ms |
| Memory added by the grid | 228 MB | 34 MB |
| Peak memory | 623 MB | 217 MB |

Why A loses:

- With a known row count, `RenderTableViewport` builds and keeps a span object for every row ("Compute all the metrics if the rows are finite"). That costs about 230 bytes per row, and the work is redone whenever the delegate changes. Sort and filter change it, and so does any parent rebuild that passes new builder closures. During a reorder, old and new spans exist side by side, hence the 623 MB peak.
- Row extents can only be fixed, fractional, "remaining space" or min/max combinations of those. No row sizes itself to its content, so apps must estimate heights for every row up front.

B meets the plan's decision rule: A spends 229 ms on a reorder against a limit of one 60 Hz frame (16 ms), and B keeps content-sized rows within budget.

**Not measured: the phones.** The spike ran on the Mac only, by decision. A's costs are per row, so slower devices widen the gap rather than close it. The grid's release gates are still measured on the reference phones (mid-range Android, low-end Android, older iPhone) before `lumaviz_grid` 0.1.0.

## Consequences

- **We own the viewport.** Leading and trailing pinned rows and columns, merged cells, reversed axes and RTL, hit testing, semantics, keyboard navigation and scroll-to-cell are all v1 work. TableView's source is a reference. It is BSD-3 ("Copyright 2013 The Flutter Authors"), so any code we borrow keeps that notice.
- **Measured heights follow data rows.** The spike resets them on a new row order; v1 keys them by data row and rebuilds the tree in display order (O(n), off the critical path). Done on Dec 26, 2026.
- **Which columns set a row's height** must be defined. The spike measures only the columns in view, so a row can grow when you scroll sideways. Defined on Dec 26, 2026: the columns with `LvGridColumn.sizesRow`, all of them by default, built even when scrolled out of view.
- **Cells must be cheap.** Far jumps and reorders cost about 20–25 ms in both candidates, because about 360 cells are built from scratch, each a `Text` inside its own repaint boundary. That is cell cost, not engine cost. RFC-0001 has to define a cheap default cell (for example, text painted by a leaf render object with no per-cell repaint boundary), and decide whether to spread cell builds over several frames.

## Sources

- `spikes/grid_spike`: code, `results/summary.md`, raw `results/mac-*.jsonl`
- `two_dimensional_scrollables` 0.5.9, `lib/src/table_view/table.dart` (`_updateRowMetrics`) and `lib/src/common/span.dart`
- `syncfusion_flutter_datagrid` 36.1.28 pubspec (dependencies only)
