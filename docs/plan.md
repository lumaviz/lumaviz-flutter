# Lumaviz for Flutter: project plan

Dec 22, 2026 · @uveshm003 · replaces the Nov 29 "getting started" plan (working names `plumage`, `openkit`)

## TL;DR

Lumaviz is a permissively licensed (BSD-3-Clause) Flutter component suite. It starts with **Charts, DataGrid and Gauges**, which share one core engine, depend only on `package:flutter/widgets.dart`, and are benchmarked for large datasets from day one.

- **Name:** Lumaviz everywhere. GitHub org `lumaviz`, repo `lumaviz/lumaviz-flutter`, packages `lumaviz_core`, `lumaviz_charts`, `lumaviz_grid`, `lumaviz_gauges`, `lumaviz_material`, `lumaviz_cupertino`. All were free on GitHub and pub.dev on Dec 22, 2026.
- **Week 1 (Dec 22–28):** the 1M-row spike settled the DataGrid foundation: our own viewport ([ADR-0003](adr/0003-grid-foundation.md)).
- **First release:** Charts + Gauges 0.1.0, planned for May 21, 2027, was released in **December 2026**, ahead of plan, with the Material and Cupertino adapters. Its gates passed on a Mac and a Pixel 7 Pro (a 2022 flagship); the mid-range, low-end and iPhone reference devices follow in 0.1.x. All three components at 1.0 by **Dec 21, 2027** (month 12).
- **Public from the first commit.** Every decision below is final unless a later ADR changes it.

## Decisions (locked Dec 22, 2026)

| Topic | Decision |
| --- | --- |
| Name | Lumaviz for the org, repo and packages |
| GitHub | Org `lumaviz` (Free plan); repo `lumaviz/lumaviz-flutter`, so the org can host other platforms later |
| Repo | Fresh repo with the monorepo layout below. The old private `uveshm003/plumage` is archived once this plan has moved |
| Visibility | Public from creation |
| Licence | BSD-3-Clause. Copyright line: `Copyright (c) 2026, Uvesh Menpur`. Contributors keep copyright in their own work under DCO |
| Maintainers | One founding maintainer; recruit a co-maintainer by **Mar 21, 2027** (month 3) |
| pub.dev publisher | No verified publisher for now, so packages show the uploader's email. Packages can move under a verified publisher later; that needs a domain |
| AI-assisted contributions | Allowed, with disclosure: `AGENTS.md` plus a PR checkbox. A human must understand and own every line, and the clean-room rules apply to AI output too |
| Community | GitHub Discussions only. Add chat once a co-maintainer can share the load |
| Announcements | None yet. RFC-0001 collects feedback in Discussions; revisit at 0.1.0 |
| Sponsorship | Opens with 0.1.0 (GitHub Sponsors / Open Collective, `FUNDING.yml`) |
| Benchmarks vs Syncfusion | Run privately, outside the public repo. Publish Syncfusion numbers only after reading its licence for a benchmark clause. Public benchmarks compare against fl_chart and a naive `CustomPainter` |
| DataGrid foundation | Our own viewport on the framework's `TwoDimensionalViewport` ([ADR-0003](adr/0003-grid-foundation.md), Dec 22). In the spike, `TableView` took about 8× longer to apply a sort and added about 6× more memory at 1M rows |
| Reference devices | Mid-range Android (main budget target), low-end Android (worst case), older iPhone, Mac |
| CI | Free and fast for now: Linux checks on every PR; the full matrix on `main` and before every release tag. Revisit when outside contributions start |
| Flutter support | Last four stable releases; minimum Flutter 3.47 / Dart 3.13 at launch |
| Start | Week 1 begins Tue Dec 22, 2026 |

## Why build this

The gap is licensing plus performance headroom, not missing features. Syncfusion is feature-rich, but you can't freely ship, fork or tune it.

- **Licence:** each Syncfusion Flutter package is commercial and needs a Commercial or Community licence ([charts README](https://pub.dev/documentation/syncfusion_flutter_charts/latest/)).
- **Community tier limits:** under $1M annual revenue, 5 or fewer developers and 10 or fewer employees ([Syncfusion](https://www.syncfusion.com/products/communitylicense)), aggregated across a parent group.
- **Performance at scale:** users report janky pan/zoom at around 20,000 chart points ([forum](https://www.syncfusion.com/forums/152813/janky-performance-when-chart-has-many-points)), and variable-height DataGrid rows "very slow with 1k+ rows, unusable with 10k+ rows" ([forum](https://www.syncfusion.com/forums/180143/variable-height-rows-very-slow-with-1k-rows-unusable-with-10k-rows)).
- **Tied to Material:** Syncfusion's DataGrid 36.1.28 depends on `material_ui` (from its pub.dev pubspec). Flutter 3.50 deprecated the built-in Material library, so a widgets-only suite has a clear opening.

**Goals (each one measurable)**

1. **Free forever:** BSD-3-Clause, no revenue gates, no licence keys.
2. **Fast:** meet the published budgets below on the reference devices, and beat fl_chart and Syncfusion on frame time, memory and first paint.
3. **Customisable:** every visual piece replaceable through a builder or painter, with no forking.
4. **Scales:** 1M-row grids and 1M-point charts stay inside the frame budget.
5. **Community-maintainable:** any package can be owned by someone who never met the founder.
6. **Multi-version:** a rolling window of Flutter stable releases; works with or without Material.

## Landscape

| Syncfusion package | Likes / downloads | Best open-source option today | Gap Lumaviz can own |
| --- | --- | --- | --- |
| Charts | 3.64k / 224k | [fl\_chart](https://pub.dev/packages/fl_chart) (MIT, 7.2k likes) | No large-dataset story |
| Gauges | 1.15k / 75.1k | [gauge\_indicator](https://pub.dev/packages/gauge_indicator) (radial only); [gauge\_kit](https://pub.dev/packages/gauge_kit) | No widely adopted radial + linear suite with axes, ranges and annotations |
| DataGrid | 873 / 104k | [trina\_grid](https://pub.dev/packages/trina_grid) (MIT); Flutter's [TableView](https://pub.dev/documentation/two_dimensional_scrollables/) | Fast content-sized rows at 1M, with a clean data-source API and no Material dependency |
| Calendar | 1.57k / 80.8k | [kalender](https://pub.dev/packages/kalender) (MIT) | After v1, and ideally with kalender rather than against it |

Out of scope: PDF, Excel export, signature pad, sliders, date pickers.

## The first three components

| # | Package | v1 scope | Not in v1 |
| --- | --- | --- | --- |
| 1 | `lumaviz_charts` | Cartesian line, area, bar/column, scatter, step; numeric, datetime, category and log axes; zoom/pan; trackball and tooltip; legends; live streaming; LTTB downsampling; sparklines | Pie/funnel/pyramid, 3D, financial indicators |
| 2 | `lumaviz_gauges` | Radial and linear gauges; multiple axes; ranges; needle, marker and bar pointers; annotations; pointer drag | Odometer and segmented styles |
| 3 | `lumaviz_grid` | Data-source API; sort, filter, group; frozen rows and columns; stacked headers; column resize and reorder; inline editing; selection; keyboard navigation; pagination; CSV export; content-sized rows | Excel/PDF export, pivot, master-detail |

Gauges ship with Charts because they reuse the same scale and axis code in `lumaviz_core`, which proves the shared engine early.

## Week 1 (Dec 22–28): DataGrid foundation spike

**Done Dec 22.** Candidate B won on the Mac and is recorded in [ADR-0003](adr/0003-grid-foundation.md). The phone runs were skipped by decision: TableView's costs grow with row count, so slower devices can only widen the gap. The phones are still measured against the grid's release gates before `lumaviz_grid` 0.1.0. The plan as written before the spike follows.

**Day 1, 10 minutes:** create the GitHub org `lumaviz` in the browser so nobody takes the name. Everything else about the org waits until week 2.

**Why the spike comes first.** The grid's foundation shapes the data-source API in `lumaviz_core`, which RFC-0001 has to define. What the source of `two_dimensional_scrollables` 0.5.9 (Dec 14, 2026) shows:

- Row sizes can only be fixed, fractional, "remaining space" or min/max combinations of those. No row sizes itself to its content.
- With a known row count, `RenderTableViewport` builds a span config and a span object for **every** row ("Compute all the metrics if the rows are finite"), and repeats this whenever the delegate changes, which sort and filter do. An open row count keeps it lazy, but then the scrollbar can't know the full length.
- Cells are widgets built on demand, which suits customisation.
- Syncfusion's DataGrid doesn't use `TableView`. Its pubspec lists only `intl`, `collection`, `material_ui` and `syncfusion_flutter_core`, so it runs its own scrolling engine.

**Candidates**

| | Approach |
| --- | --- |
| A | `TableView` from `two_dimensional_scrollables` 0.5.9, as is |
| B | Own viewport on the framework's `TwoDimensionalViewport`: row offsets in a `Float64List` of prefix sums (fixed or variable heights), only visible rows measured, a pinned header row and first column |
| Reference (private) | Syncfusion DataGrid under a Community licence, in a separate local app that never enters the public repo. trina_grid optionally, in public |

**Scenarios,** each with 1M rows × 20 columns held in columnar typed lists:

1. Fling scroll, fixed row height.
2. Fling scroll, content-sized rows (B, and Syncfusion's per-row height callback).
3. Jump to row 900,000.
4. Apply a new row order (a sort result) and time the next frame.
5. Memory after load: Dart heap and RSS.

**Measure:** build and raster p50/p90/p99 from `flutter drive --profile` timelines, plus time to first frame, on the mid-range Android, the low-end Android, the older iPhone and the Mac.

**Decision rule:** choose **B** if A misses p95 < 8 ms on the mid-range Android in scenario 1 or 3, or spends more than one 60 Hz frame (16 ms) in scenario 4, or if B holds the budget in scenario 2, which A can't offer. Otherwise choose **A**, which means less code to own. Record the numbers and the choice in ADR-0003.

**Time box:** one week. If it runs over, ship the numbers gathered so far and decide on them.

## Weeks 2–4 (Dec 29 – Jan 21): org, repo and architecture

**Progress, Dec 22:** the org and repo setup below is done, a week early: `lumaviz/lumaviz-flutter` and `lumaviz/.github` are public, with the scaffold, CI, the `main` ruleset, private vulnerability reporting, Dependabot and secret scanning. ADR-0001 and ADR-0002 are written. Still to do in the org settings: require two-factor authentication. Next: RFC-0001 and the chart bench baseline.

**Org `lumaviz` (week 2)**

- Require two-factor authentication for members; base permission: read.
- An org profile, plus default community files in `lumaviz/.github`.

**Repo `lumaviz/lumaviz-flutter` (week 2)**

- `LICENSE` (BSD-3), `README.md`, `CONTRIBUTING.md` (design principles, clean-room rules, DCO, AI disclosure), `AGENTS.md`, `CODE_OF_CONDUCT.md` (Contributor Covenant), `SECURITY.md` with private vulnerability reporting on, `CODEOWNERS`, issue and PR templates (the PR template carries the AI and DCO checkboxes), labels including `good first issue`.
- A ruleset on `main`: pull requests and passing checks required, no force pushes. No required approvals while there is one maintainer, because GitHub won't let you approve your own PR; raise it to one approval when the co-maintainer joins.
- The pub-workspace monorepo scaffold (layout below), with Melos 8 in the root `pubspec.yaml`.
- CI: on PRs, one Linux job (format, analyze, test) and one on the minimum Flutter (analyze, test). On `main`, the full matrix: Android, iOS, Web (JS + Wasm), Windows, macOS, Linux, on minimum and latest stable Flutter, plus a non-blocking nightly beta run. Tag a release only after the full matrix passes on that commit.
- Move this plan into `docs/plan.md`, then archive `uveshm003/plumage`.

**Architecture (weeks 2–3)**

- ADR-0001 widgets layer only and ADR-0002 BSD-3. ADR-0003 (grid foundation) is done.
- **[RFC-0001 Architecture](../rfcs/0001-architecture.md)** (accepted Dec 23): layers, the data-source API, theme tokens, behaviours, the `Lv` class prefix (decided), no object per row, cell or point (decided), and the default grid cell: a widget per cell with its own repaint boundary. A second spike found that painting cells in the grid was no faster, and that boundaries make scrolling about three times cheaper ([results](../spikes/grid_spike/results/cells-summary.md)). Feedback is still welcome in Discussions; changes now go through a new RFC.

**First code (weeks 3–4)**

- Chart bench baseline in `apps/bench`: a 1M-point line chart against a naive `CustomPainter` and fl\_chart, with Syncfusion run privately. Record the numbers to beat. **Mac baseline done Dec 22** ([results](../apps/bench/results/summary.md)). The planned technique reaches about 3 ms p95 at 1M points, against 32 ms for the naive painter and 96 ms for fl\_chart. Reading a `List<T>` through mappers costs the same as typed columns. Syncfusion is not run yet; its licence must be checked first.
- `lumaviz_core` scales: linear, datetime, log, category and "nice" tick generation, fully unit-tested. Charts and Gauges both depend on them. **Done Dec 22** (#4).
- Open 10 `good first issue` tickets.

## Roadmap

Dates slip, gates don't.

| Phase | Dates | Work | Exit gate |
| --- | --- | --- | --- |
| 0. Foundations | Dec 22, 2026 – Jan 21, 2027 (month 1) | Grid spike; org, repo, CI; ADRs and RFC-0001; chart bench baseline; core scales | ADR-0003 has the numbers; RFC-0001 accepted; CI green; chart baseline recorded |
| 1. Charts + Gauges | Jan 22 – May 21, 2027 (months 2–5) | Charts and Gauges v1 scope; co-maintainer by Mar 21 | Chart and gauge budgets pass on the reference devices; 160/160 pub points; **0.1.0 on pub.dev**; sponsorship opens. 0.1.0 shipped in December 2026 with the budgets met on a Mac and a Pixel 7 Pro; the reference phones are measured for 0.1.x |
| 2. Grid | May 22 – Sep 21, 2027 (months 6–9) | Grid v1 scope on the chosen foundation; Charts and Gauges feedback releases | Grid budgets pass; `lumaviz_grid` 0.1.0 |
| 3. Toward 1.0 | Sep 22 – Dec 21, 2027 (months 10–12) | API freeze, accessibility and i18n pass, migration guide from Syncfusion concepts, docs site | **All three at 1.0**; API-diff gate on |

## Design principles

Every package follows these nine rules. They go in `CONTRIBUTING.md` and are checked in PR review.

1. **Widgets layer only.** Component packages import `package:flutter/widgets.dart`, never Material or Cupertino ([migration guide](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui)).
2. **Headless logic, thin widgets.** Scales, layout maths, sort, filter and group live in pure Dart, testable without a widget tree and runnable in an isolate.
3. **Render objects on hot paths.** Charts and gauges paint through custom `RenderBox`es. No widget per data point, ever.
4. **No state-management dependency.** State lives in controllers (`ChangeNotifier` / `ValueListenable`).
5. **Near-zero dependencies.** Only `meta` and `collection`. Formatting goes through an interface, so `intl` stays optional.
6. **Every visual is replaceable** through a builder or painter slot.
7. **Accessibility and i18n are acceptance criteria:** semantics, keyboard navigation, RTL and text scaling.
8. **No codegen for users.**
9. **Measure before merge.** A PR touching a hot path runs the benchmarks; a regression above 10% blocks it.

## Architecture

Dependencies only point down, and nothing below the adapters imports Material or Cupertino.

```text
app
 └─ lumaviz_charts · lumaviz_grid · lumaviz_gauges     lumaviz_material · lumaviz_cupertino (adapters)
     └─ lumaviz_core  (scales, data sources, theme tokens, behaviours)
         └─ package:flutter/widgets.dart
```

Components never import each other. Design-system code lives only in the two thin adapters, so a `material_ui` release can never break chart or grid code.

## Performance budgets (release gates)

Target 120 Hz: build, layout and paint share 8.3 ms. Publish p95 numbers per release from the reference devices.

| Component | Scenario | Gate |
| --- | --- | --- |
| Charts | 1M-point line series, pan and zoom | p95 frame < 8 ms |
| Charts | Live stream, 1,000 points/s, 5 series | No dropped frames at 60 Hz |
| Charts | First paint of 100k points | < 150 ms after data is ready |
| Grid | 1M rows × 20 columns, fling scroll | p95 frame < 8 ms |
| Grid | Sort 100k rows | < 100 ms, off the UI isolate |
| Gauges | Pointer animation | Only the pointer layer repaints |

**Grid on the Pixel 7 Pro (Dec 30, 2026), known misses.** A fling over fixed rows has a p95 of 6.2 ms and 100,000 numbers sort in 44 ms (74 ms with content-sized rows): both pass. Two don't: 100,000 rows of text sort in 142 ms (183 ms with content-sized rows) with all sorting off the UI isolate, and a fling over content-sized rows has a p95 of 9.5 ms. They are recorded as known misses for the `lumaviz_grid` 0.1.0 decision; the runs are in `apps/bench/results/summary.md` ("Grid on the phone").

**Techniques:** Lumaviz never keeps an object per row, cell or point: charts read the app's typed columns without copying (`Float64List`; 1M points ≈ 16 MB for x+y, owned by the app) or its models through mappers, binary-search the visible window, downsample per pixel column with LTTB or min-max, cache axes in their own layer, and stream into a ring buffer. The grid returns sort, filter and group results as index arrays computed in `Isolate.run`, so rows are never copied. Gauges use a static face layer and a live pointer layer. Profile on Impeller.

## Customisation model

| Layer | Controls | Example API |
| --- | --- | --- |
| 1. Theme tokens | Colours, typography, spacing, radii, motion | `LvTheme` (InheritedWidget); `LvGridThemeData.copyWith()` / `lerp()` |
| 2. Builders | Any widget-level piece | `cellBuilder`, `headerBuilder`, `tooltipBuilder`, `legendItemBuilder` |
| 3. Painters / renderers | Pixel-level drawing | `LvSeriesRenderer`, `LvPointerPainter` |
| 4. Behaviours | Interaction | `LvZoomBehavior`, `LvPanBehavior`, `LvTrackballBehavior` |
| 5. Controllers + data sources | State and data | `LvChartController`, `LvGridController`, `LvGridColumn<R, V>` mappers or an index callback (no row or cell objects) |

Prefer a slot to a property. Theme classes are immutable, with `copyWith`, `lerp`, `==` and `hashCode`. The adapters only map `ColorScheme` and typography onto tokens. Every public type starts with `Lv` ([RFC-0001](../rfcs/0001-architecture.md)).

## Versioning

- Support the **last four Flutter stable releases** (about 12 months). Minimum at launch: Flutter 3.47, the first with standalone `material_ui` and `cupertino_ui`. `two_dimensional_scrollables` 0.5.8+ has the same minimum.
- **Semver per package,** bumped by `melos version` from conventional commits.
- Raise the minimum SDK only in a minor release, with a CHANGELOG line.
- Keep deprecated APIs for at least two minor releases or six months, and ship `lib/fix_data.yaml` for `dart fix --apply`.
- When a package reaches 2.0, keep `release/1.x` getting crash and security fixes for six months.
- Adapters declare wide `material_ui` / `cupertino_ui` constraints, and CI tests both ends.

## Governance and quality

- `GOVERNANCE.md`: one founding maintainer, lazy consensus. A contributor becomes a package maintainer after about five merged, non-trivial PRs.
- `CODEOWNERS` per package. `lumaviz_core` needs two approvals once there are two maintainers.
- RFCs in `rfcs/` for any new component, public core API change or new dependency. ADRs in `docs/adr/`.
- CI gates: `dart format --set-exit-if-changed`, strict analysis including `public_member_api_docs`, unit, widget and golden tests, coverage of at least 90% in core and 80% in components, an API-diff check from 1.0, the benchmark gate, and 160/160 pub points before any release.
- Release from GitHub Actions with pub.dev automated publishing, so no maintainer holds a personal token.
- DCO sign-off on every commit.

## Licensing and clean-room rules

BSD-3-Clause, like Flutter. Get a short legal review once a company sponsors the project.

- Never copy, translate or paraphrase Syncfusion source, docs text, demo code or images. Public metadata (pubspecs, feature lists, observed behaviour) is fine as requirements.
- Design an own API and ship a concept-to-concept **migration guide**, not a drop-in clone.
- No "Syncfusion", "Sf" prefix or their product names in package or class names.
- AI output follows the same rules; the contributor owns its provenance.
- Check every new dependency's licence in CI.

## Repo layout

```text
lumaviz-flutter/
├─ pubspec.yaml              # workspace root + melos config
├─ packages/
│  ├─ lumaviz_core/
│  ├─ lumaviz_charts/
│  ├─ lumaviz_grid/
│  ├─ lumaviz_gauges/
│  ├─ lumaviz_material/
│  └─ lumaviz_cupertino/
├─ apps/
│  ├─ gallery/               # demos + Widget Previews
│  └─ bench/                 # public benchmarks (no Syncfusion)
├─ rfcs/   docs/adr/   .github/
```

```yaml
# pubspec.yaml (root)
name: lumaviz_workspace
publish_to: none
environment:
  sdk: ^3.13.0   # Dart that ships with Flutter 3.47
workspace:
  - packages/lumaviz_core
  - packages/lumaviz_charts
  - packages/lumaviz_grid
  - packages/lumaviz_gauges
  - packages/lumaviz_material
  - packages/lumaviz_cupertino
  - apps/gallery
  - apps/bench
dev_dependencies:
  melos: ^8.0.0
```

Don't publish empty placeholder packages; pub.dev treats that as name-squatting. The first upload is 0.1.0.

## Risks

| Risk | Mitigation |
| --- | --- |
| Scope creep | Fixed v1 scopes; any addition needs an RFC |
| Bus factor of 1 | Org from day one; co-maintainer by month 3; sponsorship from 0.1.0 |
| Legal challenge from Syncfusion | Clean-room rules, DCO, own API, private benchmarks until the licence is checked |
| Missing budgets on low-end Android or web | Grid spike in week 1, chart baseline in week 3, three phone reference devices, Wasm in CI |
| Owning a custom grid viewport (ADR-0003) | Pinning, merged cells, RTL, semantics and keyboard navigation are scheduled v1 work; `TableView`'s BSD-3 code can be borrowed with its notice |
| Flutter keeps restructuring | Widgets-only core, nightly beta CI, rolling support window |

## Open items

- [ ] Read Syncfusion's licence for a benchmark-publication clause before publishing any comparison.
- [ ] Measure charts and gauges on the three reference phones against the budgets, for a 0.1.x release (0.1.0 was measured on a Mac and a Pixel 7 Pro).
- [ ] Measure the grid on the three reference phones against the budgets, for a 0.1.x release (0.1.0 was measured on a Mac and a Pixel 7 Pro).
- [x] Decide on `lumaviz_grid` 0.1.0 with the grid's two known misses on the Pixel 7 Pro: released with both, recorded as known (Dec 30, 2026).
- [ ] The grid's known misses on the Pixel 7 Pro: the 100,000-row text sort (142 ms against 100 ms) and a fling over content-sized rows (9.5 ms p95 against 8 ms); and the one or two vsyncs a 100,000-row sort or grouping misses there.
- [ ] Revisit the CI matrix once outside contributions start.
- [ ] Decide how to announce Lumaviz at 0.1.0.
- [ ] Recruit a co-maintainer by Mar 21, 2027.
- [ ] Optional: a domain and a verified pub.dev publisher.
- [ ] Talk to the kalender maintainers before any Calendar work (after v1).

## Sources

- [two\_dimensional\_scrollables](https://pub.dev/packages/two_dimensional_scrollables) 0.5.9: changelog and `lib/src/table_view/table.dart`
- [syncfusion\_flutter\_datagrid](https://pub.dev/packages/syncfusion_flutter_datagrid) 36.1.28 pubspec (dependencies only)
- [Syncfusion forum: variable-height rows](https://www.syncfusion.com/forums/180143/variable-height-rows-very-slow-with-1k-rows-unusable-with-10k-rows) and [janky chart performance](https://www.syncfusion.com/forums/152813/janky-performance-when-chart-has-many-points)
- [Syncfusion Community License](https://www.syncfusion.com/products/communitylicense)
- [Migrate to material\_ui and cupertino\_ui](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui)
- [Melos docs](https://pub.dev/documentation/melos/latest/) (pub workspaces)
